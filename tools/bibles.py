"""Convert official eBible VPL archives without changing verse text."""
import io,json,re,urllib.request,zipfile,pathlib,hashlib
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
def build():
    for key,source,name,credit in VERSIONS:
        url=f'https://ebible.org/Scriptures/{source}_vpl.zip'
        with urllib.request.urlopen(url,timeout=90) as r: raw=r.read(30_000_000)
        with zipfile.ZipFile(io.BytesIO(raw)) as z:
            names=[n for n in z.namelist() if n.lower().endswith(('.txt','.vpl')) and 'vpl' in n.lower()]
            if not names: names=[n for n in z.namelist() if n.lower().endswith('.txt')]
            candidates=[parse(z.read(n).decode('utf-8-sig')) for n in names]
        books=max(candidates,key=lambda x:sum(len(c['verses']) for b in x for c in b['chapters']))
        count=validate(books)
        data={'id':key,'name':name,'credit':credit,'source':url,'sourceSha256':hashlib.sha256(raw).hexdigest(),'books':books}
        out=ROOT/('assets/bl.json' if key=='bl' else 'release-data/bpm.json');out.parent.mkdir(exist_ok=True)
        out.write_text(json.dumps(data,ensure_ascii=False,separators=(',',':')),encoding='utf-8')
        print(f'{name}: {count} verses; {out.stat().st_size} bytes')
if __name__=='__main__': build()
