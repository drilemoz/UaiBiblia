"""Convert official eBible VPL archives without changing verse text."""
import io,json,re,urllib.request,urllib.error,zipfile,pathlib,hashlib,time,sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
CODES='GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SNG ISA JER LAM EZK DAN HOS JOL AMO OBA JON MIC NAM HAB ZEP HAG ZEC MAL MAT MRK LUK JHN ACT ROM 1CO 2CO GAL EPH PHP COL 1TH 2TH 1TI 2TI TIT PHM HEB JAS 1PE 2PE 1JN 2JN 3JN JUD REV'.split()
NAMES='Gênesis|Êxodo|Levítico|Números|Deuteronômio|Josué|Juízes|Rute|1 Samuel|2 Samuel|1 Reis|2 Reis|1 Crônicas|2 Crônicas|Esdras|Neemias|Ester|Jó|Salmos|Provérbios|Eclesiastes|Cânticos|Isaías|Jeremias|Lamentações|Ezequiel|Daniel|Oseias|Joel|Amós|Obadias|Jonas|Miqueias|Naum|Habacuque|Sofonias|Ageu|Zacarias|Malaquias|Mateus|Marcos|Lucas|João|Atos|Romanos|1 Coríntios|2 Coríntios|Gálatas|Efésios|Filipenses|Colossenses|1 Tessalonicenses|2 Tessalonicenses|1 Timóteo|2 Timóteo|Tito|Filemom|Hebreus|Tiago|1 Pedro|2 Pedro|1 João|2 João|3 João|Judas|Apocalipse'.split('|')
VERSIONS=[('bl','porbr2018','Bíblia Livre','© 2018 Diego Santos, Mario Sérgio e Marco Teles. CC BY 3.0 Brasil — https://creativecommons.org/licenses/by/3.0/br/'),('bpm','porbrbsl','Bíblia Portuguesa Mundial','Domínio público. Rascunho de tradução em revisão.')]
LINE=re.compile(r'^([1-3]?[A-Z]{2,3})\s+(\d+):(\d+(?:[-–]\d+)?[a-z]?)\s+(.+)$')
def parse(text):
    books={}
    for line in text.splitlines():
        m=LINE.match(line.strip().lstrip('\ufeff'))
        if not m: continue
        code,ch,num,verse=m.groups()
        if code not in CODES: continue
        verses=books.setdefault(code,{}).setdefault(int(ch),{})
        if num in verses: raise ValueError(f'Duplicate {code} {ch}:{num}')
        verses[num]=verse.strip()
    return [{'code':code,'name':name,'chapters':[{'number':n,'verses':[{'number':v,'text':t} for v,t in verses.items()]} for n,verses in sorted(books[code].items())]} for code,name in zip(CODES,NAMES) if code in books]
def validate(books):
    assert [b['code'] for b in books]==CODES, 'Missing canonical books'
    count=sum(len(c['verses']) for b in books for c in b['chapters'])
    assert 29000 <= count <= 33000, f'Unexpected verse count: {count}'
    assert sum(len(b['chapters']) for b in books) in range(1180,1201), 'Unexpected chapter count'
    for b in books:
        assert [c['number'] for c in b['chapters']]==list(range(1,len(b['chapters'])+1))
        assert all(v['text'] for c in b['chapters'] for v in c['verses'])
    return count
MAX_BYTES=30_000_000
CORPUS_BASE='https://raw.githubusercontent.com/BibleNLP/ebible/main'

def fetch(url):
    for attempt in range(3):
        try:
            req=urllib.request.Request(url,headers={'User-Agent':'UaiBiblia/0.1 (Bible data preparation)','Accept':'*/*'})
            with urllib.request.urlopen(req,timeout=35) as response:
                raw=response.read(MAX_BYTES+1)
            if not raw or len(raw)>MAX_BYTES: raise ValueError('Invalid download size')
            return raw
        except (urllib.error.URLError,TimeoutError,OSError) as exc:
            if isinstance(exc,urllib.error.HTTPError) and exc.code not in (408,429,500,502,503,504): raise
            if attempt==2: raise
            time.sleep(2**attempt)

def parse_archive(raw):
    candidates=[]
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        for info in archive.infolist():
            if info.is_dir() or info.file_size>MAX_BYTES or not info.filename.lower().endswith(('.txt','.vpl')): continue
            try:
                books=parse(archive.read(info).decode('utf-8-sig'))
                validate(books)
                candidates.append(books)
            except (ValueError,AssertionError,UnicodeError): continue
    if not candidates: raise ValueError('No complete VPL text in archive')
    return max(candidates,key=lambda b:sum(len(c['verses']) for book in b for c in book['chapters']))

def parse_corpus(refs,text):
    refs=refs.splitlines(); text=text.splitlines()
    if len(refs)!=len(text): raise ValueError('Reference and verse files have different lengths')
    rows=[]; previous=None
    for ref,verse in zip(refs,text):
        verse=verse.strip(); ref=ref.strip().lstrip('\ufeff')
        if not verse: previous=None; continue
        if verse=='<range>':
            # Preserve an explicitly joined verse range, never duplicate its text.
            if previous is None: raise ValueError('Orphan verse range')
            book,chapter,first,last,content=previous
            m=re.fullmatch(r'([1-3]?[A-Z]{2,3}) (\d+):(\d+)',ref)
            if not m or (m[1],m[2])!=(book,chapter) or int(m[3])!=last+1: raise ValueError('Non-contiguous verse range')
            last=int(m[3]); rows[-1]=f'{book} {chapter}:{first}-{last} {content}'
            previous=(book,chapter,first,last,content); continue
        m=re.fullmatch(r'([1-3]?[A-Z]{2,3}) (\d+):(\d+)',ref)
        if not m: raise ValueError(f'Invalid corpus reference: {ref}')
        rows.append(f'{ref} {verse}')
        previous=(m[1],m[2],int(m[3]),int(m[3]),verse)
    return parse('\n'.join(rows))

def acquire(key,source):
    urls=[f'https://ebible.org/Scriptures/{source}_vpl.zip',f'https://www.ebible.org/Scriptures/{source}_vpl.zip']
    if key=='bl': urls.insert(0,'https://github.com/blivre/BibliaLivre/releases/download/2018.2.0/bliv-tr_vpl.zip')
    failures=[]
    for url in urls:
        try:
            print(f'Trying {url}',flush=True)
            raw=fetch(url); books=parse_archive(raw)
            return books,url,hashlib.sha256(raw).hexdigest(),False
        except (OSError,ValueError,AssertionError,zipfile.BadZipFile,RuntimeError) as exc:
            failures.append(f'{url}: {exc}'); print(f'Source unavailable or invalid: {exc}',flush=True)
    try:
        url=f'{CORPUS_BASE}/corpus/por-{source}.txt'; ref_url=f'{CORPUS_BASE}/metadata/vref.txt'
        print(f'Trying aligned BibleNLP corpus: {url}',flush=True)
        refs=fetch(ref_url); raw=fetch(url)
        books=parse_corpus(refs.decode('utf-8-sig'),raw.decode('utf-8-sig')); validate(books)
        return books,url,hashlib.sha256(raw).hexdigest(),True
    except (OSError,ValueError,AssertionError) as exc:
        failures.append(f'BibleNLP: {exc}')
    raise RuntimeError('All translation sources failed: '+'; '.join(failures))

def build():
    for key,source,name,credit in VERSIONS:
        out=ROOT/('assets/bl.json' if key=='bl' else 'release-data/bpm.json')
        # Never reuse an unvalidated or stale output silently.
        out.unlink(missing_ok=True)
        try:
            books,url,digest,aligned=acquire(key,source)
            count=validate(books)
        except RuntimeError as exc:
            if key=='bl': raise
            print(f'::warning::Optional BPM unavailable: {exc}',file=sys.stderr)
            continue
        if aligned: credit+=' Fonte alternativa: BibleNLP/eBible; numeração alinhada à versificação original, sem notas.'
        data={'id':key,'name':name,'credit':credit,'source':url,'sourceSha256':digest,'versification':'aligned' if aligned else 'source','books':books}
        out.parent.mkdir(exist_ok=True)
        tmp=out.with_suffix('.tmp');tmp.write_text(json.dumps(data,ensure_ascii=False,separators=(',',':')),encoding='utf-8');tmp.replace(out)
        print(f'{name}: {count} verses; {out.stat().st_size} bytes; source={url}')
if __name__=='__main__': build()
