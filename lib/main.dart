import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'bible.dart';
import 'backup.dart';
import 'backup_ui.dart';
import 'home_content.dart';
import 'reading_plan.dart';
import 'reading_plan_ui.dart';
import 'study_library.dart';
import 'search_ui.dart';
import 'study/people.dart';
import 'study/people_ui.dart';
import 'study/timeline_ui.dart';
import 'study/atlas.dart';
import 'study/atlas_ui.dart';
import 'system_window.dart';
import 'online.dart';
import 'gemini_reader.dart';
import 'verse_action_bar.dart';
import 'reader_toolbar.dart';
import 'reader_preferences.dart';
import 'update_center.dart';
import 'al_core/config.dart';
import 'al_core/controller.dart';
import 'al_core/ui.dart';

void main() {WidgetsFlutterBinding.ensureInitialized();runApp(const UaiBiblia());}
const gold=Color(0xff9c7136);
const highlights=[Color(0xffffe29a),Color(0xffc5e5bf),Color(0xffbbdafa),Color(0xfff2c7d5),Color(0xffdbcaf4)];
const downloadUrl=String.fromEnvironment('BIBLE_DOWNLOAD_URL');
class UaiBiblia extends StatefulWidget {const UaiBiblia({super.key});@override State<UaiBiblia> createState()=>_UaiBibliaState();}
class _UaiBibliaState extends State<UaiBiblia> with WidgetsBindingObserver {
  UpdateManager? updates;
  CoreController? core;
  bool coreShowing=false;
  final coreActions=const CoreActions(native,updateRepo);
  Future<void> initCore(SharedPreferences p) async {
    final cached=p.getString('update_release');
    final existing=p.containsKey('version')||p.containsKey('book');
    Map<String,dynamic>? device;
    try{device=await native.invokeMapMethod<String,dynamic>('device');}catch(_){}
    if(!mounted)return;
    final installed=device?['version']?.toString()??sourceVersion;
    final code=(device?['code'] as int?)??sourceBuild;
    final abis=List<String>.from(device?['abis'] as List? ?? []);
    String notes='';
    try{
      for(final key in ['al_core_release_notes','al_core_installed_notes']){
        final pending=p.getString(key);if(pending==null)continue;
        final m=jsonDecode(pending) as Map;if(m['code']==code&&m['version']==installed){notes=m['notes'] as String;break;}
      }
      if(notes.isEmpty&&cached!=null){final r=chooseRelease(jsonDecode(cached) as List,code-1,abis,updateRepo);if(r!=null&&r.code==code&&r.tag.startsWith('v$installed-'))notes=r.notes;}
    }catch(_){}
    if(notes.isNotEmpty){try{await p.setString('al_core_installed_notes',jsonEncode({'code':code,'version':installed,'notes':notes}));}catch(_){}}
    if(!mounted)return;
    core=CoreController(p,version:installed,build:code,abis:abis,existingInstall:existing||device?['updated']==true,releaseNotes:notes);
    // Do not wait for the network before the local welcome/update.
    unawaited(core!.refresh());
  }
  Future<void> coreTick() async {
    final c=core;
    if(!mounted||c==null||ui==null||loading||error!=null||!foreground)return;
    unawaited(c.refresh());
    if(coreShowing||centerOpen||backupOpen||tab!=0||speaking||geminiActive||downloading||updates?.busy==true||ModalRoute.of(pageContext)?.isCurrent!=true)return;
    final n=c.nextNotice();if(n==null)return;
    coreShowing=true;
    try{await showCoreNotice(pageContext,c,coreActions,n);}finally{coreShowing=false;}
  }
  Future<void> openAbout() async {
    final c=core;if(c==null||!mounted)return;
    await Navigator.of(pageContext).push(MaterialPageRoute<void>(builder:(ctx)=>AboutPage(controller:c,actions:coreActions,openUpdates:(){Navigator.pop(ctx);unawaited(openUpdates());})));
  }
  Timer? updateTimer;
  Timer? dayTimer;
  final activity=ReadingActivity();
  final readingPlan=ReadingPlan();
  void persistPlan(){
    final p=prefs;
    if(p!=null)unawaited(p.setString('reading_plan_v1',readingPlan.encode()));
  }
  void toggleChapterRead(){
    final id='${book.code}/${chapter.number}';
    final done=!readingPlan.isDone(id);
    setState(()=>readingPlan.setDone(id,done,DateTime.now()));
    persistPlan();
    message(done?'Leitura confirmada.':'Confirmação removida.');
  }
  Future<void> openReadingPlan() async {
    await showModalBottomSheet<void>(context:pageContext,isScrollControlled:true,showDragHandle:true,builder:(ctx)=>ReadingPlanPanel(plan:readingPlan,bible:bible,label:(id)=>historyItem(id)?.label??id,onChanged:(){if(mounted){setState((){});persistPlan();}},openChapter:(id){final item=historyItem(id);if(item!=null){Navigator.pop(ctx);go(item.b,item.c);}}));
  }
  Future<void> dailyReflection() async {
    final passage=dailyPassage(bible,DateTime.now());
    final verse=passage.text(bible)!;
    final label=passage.label(bible);
    await showModalBottomSheet<void>(context:pageContext,isScrollControlled:true,showDragHandle:true,builder:(ctx)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(16,0,16,16),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[const Icon(Icons.wb_sunny_outlined),const SizedBox(width:8),Expanded(child:Text('Devocional diário',style:Theme.of(ctx).textTheme.titleLarge)),IconButton(tooltip:'Fechar',onPressed:()=>Navigator.pop(ctx),icon:const Icon(Icons.close))]),
      Text(verse.text,style:const TextStyle(fontSize:20,fontFamily:'serif')),const SizedBox(height:6),Text('$label • ${bible.name}'),const Divider(),
      Text('Para refletir',style:Theme.of(ctx).textTheme.titleMedium),const SizedBox(height:6),
      const Text('O que esta passagem ensina no seu contexto?\n\nComo posso aplicar esse ensinamento hoje?\n\nReserve um momento para oração ou reflexão.'),
      const SizedBox(height:12),FilledButton.icon(onPressed:(){Navigator.pop(ctx);openPassage(passage);},icon:const Icon(Icons.menu_book),label:const Text('Ler capítulo')),
    ]))));
  }
  Widget planHomeCard(){
    final chapters=planChapters(bible,readingPlan.active);
    final count=readingPlan.count(chapters);
    final today=readingPlan.today(DateTime.now());
    final colors=Theme.of(pageContext).colorScheme;
    return Card(child:InkWell(borderRadius:BorderRadius.circular(12),onTap:openReadingPlan,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Icon(Icons.calendar_month_outlined,color:colors.primary),const SizedBox(width:8),const Expanded(child:Text('Plano de leitura',style:TextStyle(fontWeight:FontWeight.w600))),const Icon(Icons.chevron_right)]),
      const SizedBox(height:5),Text('${planNames[readingPlan.active]} • $count/${chapters.length} capítulos'),
      const SizedBox(height:6),LinearProgressIndicator(value:chapters.isEmpty?0:count/chapters.length,minHeight:4),
      const SizedBox(height:8),Row(children:[Expanded(child:Text('Hoje: $today/${readingPlan.goal} capítulos')),if(today>=readingPlan.goal)Icon(Icons.check_circle_outline,color:colors.primary),Text('${readingPlan.streak(DateTime.now())} dias seguidos',style:Theme.of(pageContext).textTheme.labelSmall)]),
    ]))));
  }
  final random=Random();
  final recentRandom=<String>[];
  PassageRef? shuffledPassage;
  String homeDate=readingDay(DateTime.now());
  void refreshHomeDate(){
    final today=readingDay(DateTime.now());
    if(mounted&&today!=homeDate)setState((){homeDate=today;shuffledPassage=null;});
  }
  void recordVisit(){
    if(loading||error!=null||prefs==null)return;
    activity.visit(book.code,chapter.number,DateTime.now());
    final p=prefs!;
    unawaited(p.setStringList('activity_chapters',activity.chapters.toList()));
    unawaited(p.setStringList('activity_days',activity.days.toList()));
    unawaited(p.setStringList('activity_recent',activity.recent.toList()));
  }
  void shuffleHome(){
    final current=shuffledPassage??dailyPassage(bible,DateTime.now());
    final chosen=randomPassage(bible,random,exclude:{current.id,...recentRandom});
    setState((){shuffledPassage=chosen;recentRandom.add(chosen.id);if(recentRandom.length>20)recentRandom.removeAt(0);});
  }
  void openPassage(PassageRef passage){final at=passage.locate(bible);if(at!=null)go(at.b,at.c,v:at.v);}
  Future<void> sharePassage(PassageRef passage,Verse verse) async {
    try{await native.invokeMethod<void>('shareText',{'text':'${verse.text}\n${passage.label(bible)} — ${bible.name}'});}catch(_){message('Compartilhamento indisponível.');}
  }
  Future<void> readingHistory() async {
    await showModalBottomSheet<void>(context:pageContext,isScrollControlled:true,showDragHandle:true,builder:(ctx)=>SafeArea(child:FractionallySizedBox(heightFactor:.65,child:Column(children:[
      Text('Histórico de leitura',style:Theme.of(ctx).textTheme.titleLarge),
      Expanded(child:activity.recent.isEmpty?const Center(child:Text('Os capítulos abertos aparecem aqui.')):ListView(children:[for(final id in activity.recent)if(historyItem(id)!=null)ListTile(leading:const Icon(Icons.history),title:Text(historyItem(id)!.label),trailing:const Icon(Icons.chevron_right),onTap:(){final item=historyItem(id)!;Navigator.pop(ctx);go(item.b,item.c);})])),
    ]))));
  }
  ({int b,int c,String label})? historyItem(String id){
    final parts=id.split('/');if(parts.length!=2)return null;
    final b=bible.books.indexWhere((item)=>item.code==parts[0]);if(b<0)return null;
    final c=bible.books[b].chapters.indexWhere((item)=>item.number==int.tryParse(parts[1]));if(c<0)return null;
    return (b:b,c:c,label:'${bible.books[b].name} ${bible.books[b].chapters[c].number}');
  }
  Future<void> exploreThemes() async {
    final theme=await showModalBottomSheet<String>(context:pageContext,showDragHandle:true,builder:(ctx)=>SafeArea(child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[Text('Temas bíblicos',style:Theme.of(ctx).textTheme.titleLarge),for(final entry in themes.entries)ListTile(leading:const Icon(Icons.bookmark_outline),title:Text(entry.key),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.pop(ctx,entry.key))]))));
    if(theme==null||!mounted)return;
    await showModalBottomSheet<void>(context:pageContext,isScrollControlled:true,showDragHandle:true,builder:(ctx)=>SafeArea(child:FractionallySizedBox(heightFactor:.65,child:Column(children:[Text(theme,style:Theme.of(ctx).textTheme.titleLarge),Expanded(child:ListView(children:[for(final passage in themes[theme]!)if(passage.text(bible)!=null)ListTile(title:Text(passage.label(bible)),subtitle:Text(passage.text(bible)!.text),onTap:(){Navigator.pop(ctx);openPassage(passage);})]))]))));
  }

  bool foreground=true;
  bool centerOpen=false;
  bool backupOpen=false;
  String? notifiedTag;
  Future<void> openUpdates() async {
    final manager=updates;if(!mounted||ui==null||manager==null||centerOpen||backupOpen)return;
    centerOpen=true;
    try{await Navigator.of(pageContext).push(MaterialPageRoute<void>(builder:(_)=>UpdateCenter(manager:manager)));}
    finally{centerOpen=false;}
  }
  Future<void> checkUpdates() async {
    final manager=updates;if(!mounted||ui==null||loading||error!=null||!foreground||manager==null)return;
    await manager.check();
    if(!mounted||!foreground||centerOpen||backupOpen)return;
    final r=manager.release;
    if(r!=null&&manager.autoCheck&&notifiedTag!=r.tag){
      notifiedTag=r.tag;
      ScaffoldMessenger.of(pageContext).showSnackBar(SnackBar(content:Text(manager.ready?'Atualização pronta para instalar.':'Nova versão disponível.'),action:SnackBarAction(label:'Abrir',onPressed:()=>unawaited(openUpdates()))));
    }
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){foreground=state==AppLifecycleState.resumed;if(foreground){refreshHomeDate();if(tab==1&&!backupOpen)recordVisit();unawaited(coreTick());unawaited(checkUpdates());}}
  GeminiReader? geminiReader;
  String? lastSpokenVerse;
  bool lastGeminiActive=false;
  double? dragAudioPosition;
  final spokenAnchor=GlobalKey();
  bool get geminiActive=>geminiReader?.active==true;
  void onGeminiChanged(){
    if(!mounted)return;
    final g=geminiReader!;
    final spoken=g.active?g.currentVerse:null;
    final changed=spoken!=lastSpokenVerse;
    if(changed||lastGeminiActive!=g.active){setState((){lastSpokenVerse=spoken;lastGeminiActive=g.active;if(!g.active)dragAudioPosition=null;});}
    if(changed&&spoken!=null&&tab==1){
      WidgetsBinding.instance.addPostFrameCallback((_){if(mounted&&tab==1&&lastSpokenVerse==spoken&&spokenAnchor.currentContext!=null)Scrollable.ensureVisible(spokenAnchor.currentContext!,alignment:.30,duration:const Duration(milliseconds:260));});
    }
  }
  bool explanationOpen=false;
  Future<void> useAI(String label,String text) async {
    final p=prefs;if(p==null||!mounted||explanationOpen)return;
    explanationOpen=true;
    try {
      stopSpeech();
      try{if((await Gemini(p).key).isEmpty){if(mounted)await geminiSettings(pageContext,p);return;}}catch(_){if(mounted)await geminiSettings(pageContext,p);return;}
      if(mounted)await passageAI(pageContext,p,label,text,tts:tts);
    } finally {explanationOpen=false;}
  }
  Future<void> explainReading([List<Verse>? passage]) async {
    final verses=passage??(selected.isEmpty?chapter.verses:chapter.verses.where((v)=>selected.contains(v.number)).toList());
    if(verses.isEmpty)return;
    final numbers=verses.length==chapter.verses.length?'':':${verses.map((v)=>v.number).join(',')}';
    await useAI('$reference$numbers — ${bible.name}',verses.map((v)=>'${v.number} ${v.text}').join('\n'));
  }
  Future<void> narrateGemini(List<Verse> verses) async {
    final g=geminiReader;if(g==null||!mounted||verses.isEmpty)return;
    final requested=List<Verse>.of(verses);
    stopSpeech();
    await g.start(requested);
  }
  String audioTime(int ms){final sec=ms~/1000;return '${sec~/60}:${(sec%60).toString().padLeft(2,'0')}';}
  Widget geminiPlayer(){
    final g=geminiReader;if(g==null)return const SizedBox.shrink();
    return ListenableBuilder(listenable:g,builder:(_,child)=>geminiPlayerContent(g));
  }
  Widget geminiPlayerContent(GeminiReader g){
    if(!g.active&&g.file==null&&g.error==null)return const SizedBox.shrink();
    return Material(color:Theme.of(pageContext).colorScheme.surfaceContainerLow,child:Padding(padding:const EdgeInsets.fromLTRB(10,0,10,3),child:Column(mainAxisSize:MainAxisSize.min,children:[
      Row(children:[const Icon(Icons.graphic_eq,size:19),const SizedBox(width:6),Expanded(child:Text(g.error!=null?g.error!:g.generating?'Gerando narração…':!g.ready?'Preparando áudio…':!g.active?'Narração concluída':g.currentVerse!=null?'Versículo ${g.currentVerse}${g.parts>1?' • Parte ${g.part}/${g.parts}':''}':'Voz Gemini',style:const TextStyle(fontSize:13))),
        if(g.error!=null&&!g.active)IconButton(tooltip:'Tentar novamente',onPressed:()=>narrateGemini(g.selection),icon:const Icon(Icons.refresh,size:20)),
        if(g.error!=null)IconButton(tooltip:'Ajustes Gemini',onPressed:()=>geminiSettings(pageContext,prefs!),icon:const Icon(Icons.settings_outlined,size:20)),
        IconButton(tooltip:'Fechar narração',onPressed:g.stop,icon:const Icon(Icons.close,size:21))]),
      if(g.generating||(!g.ready&&g.active))const LinearProgressIndicator(minHeight:2),
      if(g.ready)...[SizedBox(height:32,child:Row(children:[Text(audioTime(g.position),style:const TextStyle(fontSize:11)),Expanded(child:StatefulBuilder(builder:(_,refresh)=>Slider(value:(dragAudioPosition??g.position.toDouble()).clamp(0.0,g.duration.toDouble()).toDouble(),max:g.duration.toDouble(),onChanged:g.active?(v)=>refresh(()=>dragAudioPosition=v):null,onChangeEnd:g.active?(v){refresh(()=>dragAudioPosition=null);unawaited(g.seek(v.round()));}:null))),Text(audioTime(g.duration),style:const TextStyle(fontSize:11))])),
        Wrap(alignment:WrapAlignment.center,crossAxisAlignment:WrapCrossAlignment.center,children:[IconButton(tooltip:'Voltar 10 segundos',onPressed:g.active?()=>g.seek(g.position-10000):null,icon:const Icon(Icons.replay_10)),IconButton.filled(tooltip:g.playing?'Pausar':'Reproduzir',onPressed:g.active?g.toggle:()=>narrateGemini(g.selection),icon:Icon(g.playing?Icons.pause:Icons.play_arrow)),IconButton(tooltip:'Avançar 10 segundos',onPressed:g.active?()=>g.seek(g.position+10000):null,icon:const Icon(Icons.forward_10)),IconButton(tooltip:'Compartilhar áudio desta parte',onPressed:g.share,icon:const Icon(Icons.share_outlined)),IconButton(tooltip:'Explicar trecho narrado',onPressed:()=>unawaited(explainReading(g.selection)),icon:const Icon(Icons.auto_awesome))])],
    ])));
  }
  final bibles=<String,Bible>{};
  final tts=FlutterTts();
  final query=TextEditingController();
  final searchFocus=FocusNode(debugLabel: 'Pesquisa bíblica');
  final scroll=ScrollController();
  final anchor=GlobalKey();
  SharedPreferences? prefs;
  String version='bl', mode='system', paper='sepia';
  String? error;
  bool loading=true, downloading=false, classic=true, speaking=false, compare=false, justified=false, compareHorizontal=false;
  String compareId='bpm';
  String? get alternateId=>comparisonTranslation(version,compareId,bibles.keys);
  TextAppearance get appearance=>TextAppearance(font:font,spacing:spacing,classic:classic,justified:justified);
  TextAlign get textAlignment=>appearance.alignment;
  int tab=0,bookIndex=0,chapterIndex=0,verseIndex=0;
  double font=19, spacing=1.55;
  final marks=<String,int>{}; final notes=<String,String>{}; final saved=<String>{}; final selected=<String>{};
  String searchTerm=''; int speechToken=0;
  final studyFolders = StudyFolders();
  final bibleSearch = BibleSearch();
  final studyQueryController = TextEditingController();
  String studyFilter = 'all', studyQuery = '';
  String? selectedFolder, searchBook;
  int? studyColor;
  SearchScope searchScope = SearchScope.all;
  SearchMode searchMode = SearchMode.words;
  SearchOrder searchOrder = SearchOrder.relevance;
  String? searchTranslation;
  final searchHistory = <String>[];
  static const searchPageSize = 80;
  int searchLimit = searchPageSize;
  Timer? searchDebounce;
  Bible get bible=>bibles[version]!;
  Book get book=>bible.books[bookIndex];
  Chapter get chapter=>book.chapters[chapterIndex];
  String get reference=>'${book.name} ${chapter.number}';
  String key(Verse v)=>'$version/${book.code}/${chapter.number}/${v.number}';
  @override void initState(){super.initState();searchFocus.addListener(onSearchFocus);WidgetsBinding.instance.addObserver(this);init();dayTimer=Timer.periodic(const Duration(minutes:1),(_){if(foreground)refreshHomeDate();});updateTimer=Timer.periodic(const Duration(minutes:15),(_){unawaited(coreTick());unawaited(checkUpdates());});}
  Future<File> localBible() async=>File('${(await getApplicationDocumentsDirectory()).path}/bpm.json');
  Future<void> init() async {
    try {
      prefs=await SharedPreferences.getInstance();
      final p=prefs!;
      await recoverBackupRestore(p);
      await migrateGeminiDefaults(p);
      geminiReader=GeminiReader(Gemini(p))..addListener(onGeminiChanged);
      await initCore(p);
      updates=UpdateManager(p);unawaited(updates!.init().then((_) async {unawaited(coreTick());await checkUpdates();unawaited(coreTick());}));
      bibles['bl']=Bible.parse(await rootBundle.loadString('assets/bl.json'),expectedId:'bl');
      try{final f=await localBible();if(await f.exists()){bibles['bpm']=Bible.parse(await f.readAsString(),expectedId:'bpm');}}catch(_){/* invalid cache is ignored; download again */}
      loadLocalState(p);
      searchHistory.addAll((p.getStringList('search_history_v1') ?? [])
        .where((term) => term.trim().length >= 2 && term.length <= 160).take(12));
    }catch(e){error='Não foi possível iniciar a biblioteca: $e';}
    if(mounted){setState(()=>loading=false);WidgetsBinding.instance.addPostFrameCallback((_){unawaited(coreTick());unawaited(checkUpdates());});}
  }
  void loadLocalState(SharedPreferences p) {
    marks.clear();notes.clear();saved.clear();studyFolders.folders.clear();
    activity.chapters.clear();activity.days.clear();activity.recent.clear();
    readingPlan.completed.clear();readingPlan.active='bible';readingPlan.goal=3;
      version=p.getString('version')??'bl';final missing=!bibles.containsKey(version);if(missing)version='bl';
      bookIndex=(missing?0:(p.getInt('book')??0)).clamp(0,bible.books.length-1).toInt();chapterIndex=(missing?0:(p.getInt('chapter')??0)).clamp(0,book.chapters.length-1).toInt();verseIndex=(missing?0:(p.getInt('verse')??0)).clamp(0,chapter.verses.length-1).toInt();
      mode=p.getString('mode')??'system';paper=p.getString('paper')??'sepia';font=(p.getDouble('font')??19).clamp(14,32).toDouble();classic=p.getBool('classic')??true;spacing=(p.getDouble('spacing')??1.55).clamp(1.2,2).toDouble();
      justified=p.getBool('reader_justified')??false;compareHorizontal=p.getBool('compare_horizontal')??false;compareId=p.getString('compare_id')??'bpm';compare=(p.getBool('compare_enabled')??false)&&alternateId!=null;
      marks.addAll(Map<String,int>.from(jsonDecode(p.getString('marks')??'{}') as Map));notes.addAll(Map<String,String>.from(jsonDecode(p.getString('notes')??'{}') as Map));saved.addAll(p.getStringList('saved')??[]);
      studyFolders.restore(p.getString('study_folders_v1'), saved);
      activity.restore(p.getStringList('activity_chapters')??[],p.getStringList('activity_days')??[],p.getStringList('activity_recent')??[]);
      readingPlan.restore(p.getString('reading_plan_v1'),bibles.values.expand((b)=>planChapters(b,'bible')).toSet());
  }
  Future<void> openBackup() async {
    final p=prefs;if(p==null||!mounted||backupOpen)return;
    backupOpen=true;
    // A non-dismissible sheet prevents background edits during restore.
    try {await showModalBottomSheet<void>(context:pageContext,isScrollControlled:true,
      isDismissible:false,enableDrag:false,showDragHandle:false,
      builder:(ctx)=>BackupPanel(prefs:p,prepare:() async {
        await persist(strict:true);
        final ok=await Future.wait([p.setString('reading_plan_v1',readingPlan.encode()),
          p.setStringList('activity_chapters',activity.chapters.toList()),
          p.setStringList('activity_days',activity.days.toList()),
          p.setStringList('activity_recent',activity.recent.toList())]);
        if(ok.any((v)=>!v))throw StateError('Falha ao salvar dados locais.');
      },restored:(){
        if(!mounted)return;
        stopSpeech();searchDebounce?.cancel();
        setState((){loadLocalState(p);selected.clear();selectedFolder=null;tab=0;
          studyFilter='all';studyColor=null;studyQuery='';studyQueryController.clear();
          searchTerm='';query.clear();searchBook=null;searchScope=SearchScope.all;
          searchMode=SearchMode.words;searchOrder=SearchOrder.relevance;searchTranslation=null;
          searchLimit=searchPageSize;shuffledPassage=null;});
        core?.emit();
      }));} finally {backupOpen=false;}
  }
  Future<void> persist({bool strict=false}) async {final p=prefs;if(p==null)return;final results=await Future.wait([p.setString('version',version),p.setInt('book',bookIndex),p.setInt('chapter',chapterIndex),p.setInt('verse',verseIndex),p.setString('mode',mode),p.setString('paper',paper),p.setDouble('font',font),p.setBool('classic',classic),p.setDouble('spacing',spacing),p.setBool('reader_justified',justified),p.setBool('compare_horizontal',compareHorizontal),p.setString('compare_id',compareId),p.setBool('compare_enabled',compare),p.setString('marks',jsonEncode(marks)),p.setString('notes',jsonEncode(notes)),p.setStringList('saved',saved.toList()),p.setString('study_folders_v1',studyFolders.encode())]);if(strict&&results.any((v)=>!v))throw StateError('Falha ao salvar dados locais.');}
  void update(VoidCallback f){setState(f);unawaited(persist());}
  // A separate context below MaterialApp is used for modal routes and messages.
  BuildContext? ui;
  BuildContext get pageContext=>ui!;
  void message(String s){if(mounted&&ui!=null)ScaffoldMessenger.of(pageContext).showSnackBar(SnackBar(content:Text(s)));}
  Future<void> download() async {
    if(downloading)return;if(downloadUrl.isEmpty){message('Tradução opcional indisponível nesta compilação.');return;}
    setState(()=>downloading=true);final client=HttpClient()..connectionTimeout=const Duration(seconds:20);
    try{
      final req=await client.getUrl(Uri.parse(downloadUrl));final res=await req.close().timeout(const Duration(seconds:30));if(res.statusCode!=200)throw HttpException('HTTP ${res.statusCode}');
      final bytes=<int>[];await for(final chunk in res.timeout(const Duration(seconds:30))){bytes.addAll(chunk);if(bytes.length>20*1024*1024)throw const FormatException('Arquivo muito grande');}
      final raw=utf8.decode(bytes);final data=Bible.parse(raw,expectedId:'bpm');final f=await localBible();final temp=File('${f.path}.tmp');await temp.writeAsString(raw,flush:true);await temp.rename(f.path);
      if(mounted){setState(()=>bibles['bpm']=data);message('Bíblia instalada para leitura offline.');}
    }catch(e){message('Falha no download. Tente novamente. $e');}finally{client.close(force:true);if(mounted)setState(()=>downloading=false);}
  }
  void go(int b,int c,{int v=0}){stopSpeech();update((){bookIndex=b;chapterIndex=c;verseIndex=v;selected.clear();tab=1;});recordVisit();WidgetsBinding.instance.addPostFrameCallback((_){if(v==0&&scroll.hasClients){scroll.jumpTo(0);}else if(anchor.currentContext!=null){Scrollable.ensureVisible(anchor.currentContext!,alignment:.08);}});}
  void step(int delta){var b=bookIndex,c=chapterIndex+delta;if(c<0){if(b==0)return;b--;c=bible.books[b].chapters.length-1;}else if(c>=book.chapters.length){if(b==bible.books.length-1)return;b++;c=0;}go(b,c);}
  void switchVersion(String id){if(!bibles.containsKey(id))return;stopSpeech();final code=book.code;final old=chapterIndex;final oldVerse=chapter.verses[verseIndex.clamp(0,chapter.verses.length-1).toInt()].number;final previous=version;update((){version=id;bookIndex=bible.books.indexWhere((b)=>b.code==code);if(bookIndex<0)bookIndex=0;chapterIndex=old.clamp(0,book.chapters.length-1).toInt();final match=chapter.verses.indexWhere((v)=>v.number==oldVerse);verseIndex=match<0?0:match;if(compareId==id)compareId=previous;selected.clear();});WidgetsBinding.instance.addPostFrameCallback((_){if(mounted&&anchor.currentContext!=null)Scrollable.ensureVisible(anchor.currentContext!,alignment:.08);});}
  void stopSpeech(){dragAudioPosition=null;geminiReader?.stop();speechToken++;unawaited(tts.stop());if(mounted&&speaking)setState(()=>speaking=false);}
  Future<void> speak(List<Verse> verses) async {if(speaking){stopSpeech();return;}geminiReader?.stop();final token=++speechToken;setState(()=>speaking=true);try{await tts.setLanguage('pt-BR');await tts.setSpeechRate(0.45);await tts.awaitSpeakCompletion(true);for(final v in verses){if(token!=speechToken)break;await tts.speak(v.text);}}catch(_){message('Narração indisponível. Verifique a voz de português do Android.');}finally{if(mounted&&token==speechToken)setState(()=>speaking=false);}}
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);updateTimer?.cancel();dayTimer?.cancel();updates?.dispose();core?.dispose();geminiReader?.removeListener(onGeminiChanged);geminiReader?.dispose();searchDebounce?.cancel();studyQueryController.dispose();searchFocus.removeListener(onSearchFocus);searchFocus.dispose();query.dispose();scroll.dispose();unawaited(tts.stop());super.dispose();}
  @override Widget build(BuildContext context)=>MaterialApp(builder: (context, child) => SystemWindow(child: child ?? const SizedBox.shrink()),debugShowCheckedModeBanner:false,title:appName,theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:gold),useMaterial3:true),darkTheme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:gold,brightness:Brightness.dark),useMaterial3:true),themeMode:mode=='dark'?ThemeMode.dark:mode=='light'?ThemeMode.light:ThemeMode.system,home:Builder(builder:(ctx){ui=ctx;return loading?const Scaffold(body:Center(child:CircularProgressIndicator())):error!=null?Scaffold(body:Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(error!)))):Scaffold(appBar:AppBar(title:tab==1?InkWell(onTap:chooseBook,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(mainAxisSize:MainAxisSize.min,children:[Flexible(child:Text(reference,style:const TextStyle(fontSize:20))),const Icon(Icons.expand_more,size:19)]),Text(bible.name,style:const TextStyle(fontSize:11))])):Text(['Uai Bíblia','Leitura','Buscar','Salvos'][tab]),actions:[IconButton(tooltip:'Traduções',icon:const Icon(Icons.translate),onPressed:library),IconButton(tooltip:'Ajustes',icon:const Icon(Icons.settings_outlined),onPressed:settings)]),body:[home,reader,search,savedPage][tab](),bottomNavigationBar:NavigationBar(height:64,selectedIndex:tab,onDestinationSelected:(i){if(i!=2)searchFocus.unfocus();if(i!=1)stopSpeech();setState(()=>tab=i);if(i==1)recordVisit();if(i==0)refreshHomeDate();if(i==0)WidgetsBinding.instance.addPostFrameCallback((_)=>unawaited(coreTick()));},destinations:const [NavigationDestination(icon:Icon(Icons.home_outlined),label:'Início'),NavigationDestination(icon:Icon(Icons.menu_book),label:'Bíblia'),NavigationDestination(icon:Icon(Icons.search),label:'Buscar'),NavigationDestination(icon:Icon(Icons.bookmark_border),label:'Salvos')]));}));
  Widget home(){
    final randomVisible=shuffledPassage!=null&&shuffledPassage!.text(bible)!=null;
    final passage=randomVisible?shuffledPassage!:dailyPassage(bible,DateTime.now());
    final verse=passage.text(bible)!;
    final id='$version/${passage.id}',label=passage.label(bible);
    final colors=Theme.of(pageContext).colorScheme;
    return ListView(padding:const EdgeInsets.fromLTRB(12,8,12,16),children:[
      Card(child:Padding(padding:const EdgeInsets.fromLTRB(14,6,14,8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(randomVisible?'VERSÍCULO ALEATÓRIO':'VERSÍCULO DO DIA',style:TextStyle(color:colors.primary,fontSize:12,fontWeight:FontWeight.bold,letterSpacing:1))),if(shuffledPassage!=null)IconButton(tooltip:'Voltar ao versículo do dia',onPressed:()=>setState(()=>shuffledPassage=null),icon:const Icon(Icons.today_outlined)),IconButton(tooltip:'Sortear outro versículo',onPressed:shuffleHome,icon:const Icon(Icons.shuffle))]),
        Text(verse.text,style:const TextStyle(fontSize:22,fontFamily:'serif')),
        const SizedBox(height:6),Text('$label • ${version.toUpperCase()}',style:Theme.of(pageContext).textTheme.bodySmall),
        Wrap(alignment:WrapAlignment.spaceBetween,crossAxisAlignment:WrapCrossAlignment.center,children:[
          IconButton(tooltip:saved.contains(id)?'Remover favorito':'Salvar versículo',onPressed:()=>update((){if(!saved.add(id))removeFavorite(id);}),icon:Icon(saved.contains(id)?Icons.bookmark:Icons.bookmark_border)),
          IconButton(tooltip:'Compartilhar versículo',onPressed:()=>sharePassage(passage,verse),icon:const Icon(Icons.share_outlined)),
          IconButton(tooltip:'Explicar versículo',onPressed:()=>useAI('$label — ${bible.name}',verse.text),icon:const Icon(Icons.auto_awesome)),
          TextButton.icon(onPressed:()=>openPassage(passage),icon:const Icon(Icons.arrow_forward,size:18),label:const Text('Ler capítulo')),
        ]),
      ]))),
      ListTile(contentPadding:const EdgeInsets.symmetric(horizontal:8),leading:const Icon(Icons.menu_book),title:const Text('Continue lendo'),subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('$reference • ${bible.name}'),const SizedBox(height:5),LinearProgressIndicator(value:(chapterIndex+1)/book.chapters.length,minHeight:3),Text('Capítulo ${chapterIndex+1} de ${book.chapters.length}',style:Theme.of(pageContext).textTheme.labelSmall)]),trailing:const Icon(Icons.chevron_right),onTap:()=>go(bookIndex,chapterIndex,v:verseIndex)),
      planHomeCard(),
      const Divider(),Padding(padding:const EdgeInsets.symmetric(vertical:6,horizontal:4),child:Text('Explore a Bíblia',style:Theme.of(pageContext).textTheme.titleMedium)),
      LayoutBuilder(builder:(ctx,limits)=>GridView.count(crossAxisCount:limits.maxWidth<280?2:3,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),mainAxisSpacing:6,crossAxisSpacing:6,mainAxisExtent:96,children:[
        homeShortcut(Icons.menu_book,'Antigo Testamento',()=>chooseBook(testament:0)),
        homeShortcut(Icons.book_outlined,'Novo Testamento',()=>chooseBook(testament:1)),
        homeShortcut(Icons.shuffle,'Versículo aleatório',shuffleHome),
        homeShortcut(Icons.history,'Histórico',readingHistory),
        homeShortcut(Icons.favorite_outline,'Temas bíblicos',exploreThemes),
        homeShortcut(Icons.wb_sunny_outlined,'Devocional',dailyReflection),
        homeShortcut(Icons.account_tree_outlined,'Personagens e genealogias',()=>unawaited(openPeople())),
        homeShortcut(Icons.timeline,'Cronologia bíblica',()=>unawaited(openTimeline())),
        homeShortcut(Icons.map_outlined,'Atlas bíblico',()=>unawaited(openAtlas())),
      ])),
      const SizedBox(height:14),Padding(padding:const EdgeInsets.symmetric(horizontal:4),child:Text('Sua atividade',style:Theme.of(pageContext).textTheme.titleMedium)),
      Card(child:Padding(padding:const EdgeInsets.symmetric(vertical:12,horizontal:4),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        homeStat(activity.chapters.length,'Capítulos abertos'),homeStat(activity.days.length,'Dias de leitura'),homeStat(saved.length,'Versículos salvos'),
      ]))),
      const SizedBox(height:6),Text('Leitura offline • ${bible.books.length} livros',style:Theme.of(pageContext).textTheme.bodySmall),
    ]);
  }
  Future<void> openPeople({BiblicalPerson? person, String initialQuery = ''}) async {
    searchFocus.unfocus();
    stopSpeech();
    final request = await showPeopleStudy(pageContext, bible, person: person, initialQuery: initialQuery);
    await handleStudyRequest(request);
  }
  Future<void> openTimeline() async {
    searchFocus.unfocus();
    stopSpeech();
    final request = await showTimelineStudy(pageContext, bible);
    await handleStudyRequest(request);
  }
  Future<void> openAtlas({AtlasPlace? place, String initialQuery = ''}) async {
    searchFocus.unfocus();
    stopSpeech();
    final request = await showAtlasStudy(pageContext, bible, place: place, initialQuery: initialQuery);
    await handleStudyRequest(request);
  }
  Future<void> handleStudyRequest(StudyRequest? request) async {
    if (!mounted || request == null) return;
    final ref = request.reference;
    if (ref != null) {
      openPassage(ref);
      return;
    }
    final selectedPerson = request.person;
    if (selectedPerson != null) {
      final passage = selectedPerson.reference;
      final text = passage.text(bible);
      if (text == null) { message('Passagem indisponível nesta tradução.'); return; }
      await useAI('${selectedPerson.name} — ${passage.label(bible)} — ${bible.name}', text.text);
    }
  }
  Widget homeShortcut(IconData icon, String label, VoidCallback onTap) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Theme.of(pageContext).colorScheme.primary),
              const SizedBox(height: 4),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(pageContext).textTheme.labelMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget homeStat(int count,String label)=>Expanded(child:Column(children:[Text('$count',style:Theme.of(pageContext).textTheme.titleLarge?.copyWith(color:Theme.of(pageContext).colorScheme.primary)),Text(label,textAlign:TextAlign.center,style:Theme.of(pageContext).textTheme.labelSmall)]));
  Widget reader(){final dark=paper=='dark';final bg=dark?const Color(0xff171a1d):paper=='sepia'?const Color(0xfffaf5e8):Colors.white;final fg=dark?const Color(0xffe8e5df):const Color(0xff29251f);final other=bibles[alternateId];return Column(children:[ReaderToolbar(active:{if(speaking)'Offline',if(geminiActive)'Gemini',if(compare)'Comparar'},actions:[
    VerseAction(Icons.translate,'Versão','Escolher tradução: ${bible.name}',()=>unawaited(library())),
    VerseAction(speaking?Icons.stop_circle_outlined:Icons.headphones,'Offline',speaking?'Parar voz offline':'Ouvir capítulo offline',()=>unawaited(speak(chapter.verses))),
    VerseAction(geminiActive?Icons.stop_circle:Icons.graphic_eq,'Gemini',geminiActive?'Parar voz Gemini':'Ouvir capítulo com Gemini',(){if(geminiActive){geminiReader!.stop();}else{unawaited(narrateGemini(chapter.verses));}}),
    VerseAction(Icons.auto_awesome,'Explicar','Explicar capítulo ou seleção com Gemini',()=>unawaited(explainReading())),
    VerseAction(Icons.text_fields,'Texto','Personalizar leitura',()=>unawaited(textSettings())),
    VerseAction(compare?Icons.view_agenda:Icons.view_agenda_outlined,'Comparar','Comparar traduções',()=>unawaited(comparisonSettings())),
    VerseAction(Icons.contrast,'Fundo','Fundo de leitura',()=>update(()=>paper=paper=='sepia'?'dark':paper=='dark'?'light':'sepia')),
  ]),if(selected.isNotEmpty)Material(color:Theme.of(pageContext).colorScheme.secondaryContainer,child:Row(children:[IconButton(onPressed:()=>setState(selected.clear),icon:const Icon(Icons.close)),Expanded(child:Text('${selected.length} selecionado(s)')),TextButton(onPressed:()=>verseActions(chapter.verses.where((v)=>selected.contains(v.number)).toList()),child:const Text('Ações'))])),Expanded(child:ColoredBox(color:bg,child:GestureDetector(onHorizontalDragEnd:(d){if((d.primaryVelocity??0).abs()>250)step(d.primaryVelocity!<0?1:-1);},child:SingleChildScrollView(key:ValueKey('$version/$bookIndex/$chapterIndex'),controller:scroll,padding:const EdgeInsets.fromLTRB(18,20,18,30),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:List.generate(chapter.verses.length+2,(i){if(i==chapter.verses.length+1){final done=readingPlan.isDone('${book.code}/${chapter.number}');return Padding(padding:const EdgeInsets.only(top:12),child:OutlinedButton.icon(style:OutlinedButton.styleFrom(foregroundColor:fg),onPressed:toggleChapterRead,icon:Icon(done?Icons.check_circle:Icons.check_circle_outline),label:Text(done?'Capítulo lido • desfazer':'Marcar capítulo como lido')));}if(i==0)return Padding(padding:const EdgeInsets.only(bottom:18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(book.name.toUpperCase(),style:TextStyle(color:fg.withValues(alpha:.65),fontSize:12,letterSpacing:1.4)),Text('Capítulo ${chapter.number}',style:TextStyle(color:fg,fontSize:30,fontFamily:classic?'serif':null))]));final v=chapter.verses[i-1];final id=key(v);final color=marks[id];final alternate=other?.find(book.code,chapter.number,v.number);return InkWell(key:lastSpokenVerse==v.number?spokenAnchor:i-1==verseIndex?anchor:null,onLongPress:()=>setState(()=>selected.add(v.number)),onTap:(){update(()=>verseIndex=i-1);if(selected.isNotEmpty){setState((){if(!selected.add(v.number))selected.remove(v.number);});}else{verseActions([v]);}},child:Container(margin:const EdgeInsets.only(bottom:5),padding:const EdgeInsets.symmetric(vertical:5,horizontal:5),decoration:BoxDecoration(border:lastSpokenVerse==v.number?Border.all(color:gold,width:1.5):null,color:lastSpokenVerse==v.number?gold.withValues(alpha:.24):selected.contains(v.number)?gold.withValues(alpha:.28):color!=null&&color>=0&&color<highlights.length?highlights[color].withValues(alpha:dark ? .35 : .65):null,borderRadius:BorderRadius.circular(6)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[if(compare&&other!=null)VerseComparison(primary:verseText(v,fg,dark),alternate:Text(alternate?.text??'Sem correspondência exata',textAlign:textAlignment,style:TextStyle(fontSize:font,height:spacing,color:fg,fontFamily:classic?'serif':null)),primaryLabel:version.toUpperCase(),alternateLabel:other.id.toUpperCase(),horizontal:compareHorizontal,color:dark?const Color(0xffe1ba78):gold)else verseText(v,fg,dark),if(saved.contains(id)||notes.containsKey(id))Icon(notes.containsKey(id)?Icons.sticky_note_2_outlined:Icons.bookmark,size:14,color:gold)])));})))))),geminiPlayer(),Row(children:[IconButton(tooltip:'Capítulo anterior',onPressed:bookIndex==0&&chapterIndex==0?null:()=>step(-1),icon:const Icon(Icons.chevron_left)),Expanded(child:Column(mainAxisSize:MainAxisSize.min,children:[Text('Capítulo ${chapter.number} de ${book.chapters.length}',style:const TextStyle(fontSize:12)),LinearProgressIndicator(value:(chapterIndex+1)/book.chapters.length,minHeight:2)])),IconButton(tooltip:'Próximo capítulo',onPressed:bookIndex==bible.books.length-1&&chapterIndex==book.chapters.length-1?null:()=>step(1),icon:const Icon(Icons.chevron_right))])]);}
  Widget verseText(Verse v,Color fg,bool dark)=>Text.rich(TextSpan(style:TextStyle(fontSize:font,height:spacing,color:fg,fontFamily:classic?'serif':null),children:[TextSpan(text:'${v.number}  ',style:TextStyle(color:dark?const Color(0xffe1ba78):gold,fontSize:font*.65,fontWeight:FontWeight.bold)),TextSpan(text:v.text)]),textAlign:textAlignment);
  Future<void> textSettings() async {
    final dark=paper=='dark';
    await showModalBottomSheet<void>(context:pageContext,isScrollControlled:true,showDragHandle:true,builder:(ctx)=>TextAppearancePanel(initial:appearance,preview:chapter.verses.first.text,background:dark?const Color(0xff171a1d):paper=='sepia'?const Color(0xfffaf5e8):Colors.white,foreground:dark?const Color(0xffe8e5df):const Color(0xff29251f),onChanged:(v){if(mounted)update((){font=v.font;spacing=v.spacing;classic=v.classic;justified=v.justified;});}));
  }
  Future<void> comparisonSettings() async {
    await showModalBottomSheet<void>(context:pageContext,isScrollControlled:true,showDragHandle:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
      final available=alternateId;
      return SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(16,0,16,12),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Row(children:[const Icon(Icons.view_agenda_outlined),const SizedBox(width:8),Expanded(child:Text('Comparar traduções',style:Theme.of(ctx).textTheme.titleLarge)),IconButton(tooltip:'Fechar',onPressed:()=>Navigator.pop(ctx),icon:const Icon(Icons.close))]),
        Text('Principal: ${bible.name}'),
        if(available==null)...[const Text('Instale outra tradução na biblioteca para comparar offline.'),TextButton.icon(onPressed:(){Navigator.pop(ctx);unawaited(library());},icon:const Icon(Icons.library_books_outlined),label:const Text('Abrir biblioteca'))]else...[SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Ativar comparação'),value:compare,onChanged:(v){update(()=>compare=v);refresh((){});}),const Text('Tradução para comparação'),Wrap(spacing:8,children:[for(final entry in bibles.entries.where((e)=>e.key!=version))ChoiceChip(label:Text(entry.value.name),selected:available==entry.key,onSelected:(_){update(()=>compareId=entry.key);refresh((){});})]),
        TextButton.icon(onPressed:(){Navigator.pop(ctx);switchVersion(available);},icon:const Icon(Icons.swap_horiz),label:const Text('Inverter traduções')),
        const Text('Apresentação'),Wrap(spacing:8,children:[ChoiceChip(label:const Text('Vertical'),selected:!compareHorizontal,onSelected:(_){update(()=>compareHorizontal=false);refresh((){});}),ChoiceChip(label:const Text('Lado a lado'),selected:compareHorizontal,onSelected:(_){update(()=>compareHorizontal=true);refresh((){});})]),const Text('Em telas estreitas, a comparação fica na vertical.',style:TextStyle(fontSize:12))],
        Align(alignment:Alignment.centerRight,child:FilledButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Concluir')))
      ])));
    }));
  }
  Future<void> chooseBook({int? testament}) async {
    final indices=List<int>.generate(bible.books.length,(i)=>i).where((i)=>testament==null||(testament==0?i<39:i>=39)).toList();
    final chosen=await showModalBottomSheet<int>(context:pageContext,isScrollControlled:true,builder:(ctx)=>FractionallySizedBox(heightFactor:.85,child:Column(children:[Padding(padding:const EdgeInsets.all(16),child:Text(testament==0?'Antigo Testamento':testament==1?'Novo Testamento':'Escolha o livro',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold))),Expanded(child:ListView.builder(itemCount:indices.length,itemBuilder:(c,index){final i=indices[index];return Column(children:[if(testament==null&&(i==0||i==39))Padding(padding:const EdgeInsets.all(10),child:Text(i==0?'ANTIGO TESTAMENTO':'NOVO TESTAMENTO',style:const TextStyle(color:gold,fontWeight:FontWeight.bold))),ListTile(title:Text(bible.books[i].name),trailing:Text('${bible.books[i].chapters.length} cap.'),selected:i==bookIndex,onTap:()=>Navigator.pop(ctx,i))]);}))])));if(chosen==null||!mounted)return;final c=await showModalBottomSheet<int>(context:pageContext,isScrollControlled:true,builder:(ctx)=>FractionallySizedBox(heightFactor:.65,child:Column(children:[Padding(padding:const EdgeInsets.all(16),child:Text(bible.books[chosen].name,style:const TextStyle(fontSize:20))),Expanded(child:GridView.builder(padding:const EdgeInsets.all(12),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:6,crossAxisSpacing:6,mainAxisSpacing:6),itemCount:bible.books[chosen].chapters.length,itemBuilder:(ctx,i)=>OutlinedButton(style:OutlinedButton.styleFrom(padding:EdgeInsets.zero),onPressed:()=>Navigator.pop(ctx,i),child:Text('${i+1}'))))])));if(c!=null&&mounted)go(chosen,c);}
  Future<void> verseActions(List<Verse> verses) async {
    final ids = verses.map(key).toList();
    final text = verses.map((v) => v.text).join('\n');
    final label = '$reference:${verses.map((v) => v.number).join(',')}';
    final allSaved = ids.every(saved.contains);
    const colorNames = ['Amarelo', 'Verde', 'Azul', 'Rosa', 'Lilás'];
    await showModalBottomSheet<void>(
      context: pageContext,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(text, maxLines: 4, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var i = 0; i < highlights.length; i++)
                    Expanded(
                      child: IconButton(
                        tooltip: 'Destacar: ${colorNames[i]}',
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          update(() {
                            for (final id in ids) { marks[id] = i; }
                          });
                          Navigator.pop(ctx);
                        },
                        icon: CircleAvatar(radius: 13, backgroundColor: highlights[i]),
                      ),
                    ),
                  Expanded(
                    child: IconButton(
                      tooltip: 'Remover destaque',
                      padding: EdgeInsets.zero,
                      onPressed: () {
                        update(() {
                          for (final id in ids) { marks.remove(id); }
                        });
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.format_color_reset, size: 22),
                    ),
                  ),
                ],
              ),
              const Divider(height: 1),
              VerseActionBar(actions: [
                VerseAction(Icons.copy, 'Copiar', 'Copiar versículos', () {
                  Clipboard.setData(ClipboardData(text: '$text\n$label — ${bible.name}'));
                  Navigator.pop(ctx);
                  message('Copiado.');
                }),
                VerseAction(allSaved ? Icons.bookmark : Icons.bookmark_border,
                    allSaved ? 'Remover' : 'Salvar',
                    allSaved ? 'Remover dos salvos' : 'Salvar versículos', () {
                  update(() {
                    final remove = ids.every(saved.contains);
                    for (final id in ids) {
                      if (remove) { removeFavorite(id); } else { saved.add(id); }
                    }
                  });
                  Navigator.pop(ctx);
                }),
                VerseAction(Icons.folder_outlined, 'Pasta', 'Adicionar à pasta', () {
                  Navigator.pop(ctx);
                  unawaited(organizeFavorites(ids));
                }),
                VerseAction(Icons.edit_note, 'Anotar', 'Anotar', () {
                  Navigator.pop(ctx);
                  unawaited(editNote(ids));
                }),
                VerseAction(Icons.volume_up_outlined, 'Ouvir', 'Ouvir offline', () {
                  Navigator.pop(ctx);
                  unawaited(speak(verses));
                }),
                VerseAction(Icons.auto_awesome, 'Explicar', 'Explicar IA', () {
                  Navigator.pop(ctx);
                  unawaited(useAI('$label — ${bible.name}', text));
                }),
                VerseAction(Icons.graphic_eq, 'Áudio IA', 'Áudio IA', () {
                  Navigator.pop(ctx);
                  unawaited(narrateGemini(verses));
                }),
              ]),
            ],
          ),
        ),
      ),
    );
    if (mounted) setState(selected.clear);
  }
  void removeFavorite(String id) {
    saved.remove(id);
    studyFolders.removeFavorite(id);
  }

  Future<String?> folderName({String? old}) async {
    var name = old ?? '';
    return showDialog<String>(context: pageContext, builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) {
        final valid = name.trim().isNotEmpty && name.trim().length <= 60 &&
            !studyFolders.folders.keys.any((key) => key != old && normalize(key) == normalize(name.trim()));
        return AlertDialog(
          title: Text(old == null ? 'Nova pasta' : 'Renomear pasta'),
          content: TextFormField(initialValue: name, autofocus: true, maxLength: 60,
            decoration: const InputDecoration(labelText: 'Nome da pasta'),
            onChanged: (value) => refresh(() => name = value)),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: valid ? () => Navigator.pop(ctx, name.trim()) : null, child: const Text('Salvar'))],
        );
      },
    ));
  }

  Future<void> manageFolder([String? old]) async {
    final name = await folderName(old: old);
    if (name == null || !mounted) return;
    update(() {
      if (old == null) {
        studyFolders.create(name);
      } else {
        studyFolders.rename(old, name);
      }
      selectedFolder = name;
      studyFilter = 'favorites';
    });
  }

  Future<bool> confirmStudy(String title, String description) async =>
    await showDialog<bool>(context: pageContext, builder: (ctx) => AlertDialog(
      title: Text(title), content: Text(description), actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirmar')),
      ],
    )) ?? false;

  Future<void> deleteFolder(String folder) async {
    if (!await confirmStudy('Excluir pasta?', 'Os versículos favoritos, notas e destaques serão mantidos.') || !mounted) return;
    update(() {
      studyFolders.folders.remove(folder);
      if (selectedFolder == folder) selectedFolder = null;
    });
  }

  Future<void> organizeFavorites(List<String> ids) async {
    if (ids.isEmpty) return;
    final choice = await showModalBottomSheet<({String? folder, bool create})>(
      context: pageContext, showDragHandle: true, isScrollControlled: true,
      builder: (ctx) => SafeArea(child: FractionallySizedBox(heightFactor: .65,
        child: Column(children: [
          Text('Adicionar à pasta', style: Theme.of(ctx).textTheme.titleLarge),
          ListTile(leading: const Icon(Icons.create_new_folder_outlined), title: const Text('Nova pasta'),
            onTap: () => Navigator.pop(ctx, (folder: null, create: true))),
          Expanded(child: ListView(children: [
            for (final entry in studyFolders.folders.entries)
              ListTile(leading: const Icon(Icons.folder_outlined), title: Text(entry.key),
                subtitle: Text('${entry.value.length} versículos'),
                trailing: ids.every(entry.value.contains) ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(ctx, (folder: entry.key, create: false))),
          ])),
        ]),
      )),
    );
    if (choice == null || !mounted) return;
    final name = choice.create ? await folderName() : choice.folder;
    if (name == null || !mounted) return;
    update(() {
      if (choice.create) studyFolders.create(name);
      saved.addAll(ids);
      studyFolders.add(name, ids);
    });
    message('Salvo em $name.');
  }

  Future<void> editNote(List<String> ids) async {
    if (ids.isEmpty) return;
    // Multi-selection with distinct notes must not silently overwrite them.
    final existing = ids.map((id) => notes[id] ?? '').toSet();
    final original = existing.length == 1 ? existing.first : '';
    var draft = original;
    final first = StudyEntry.resolve(ids.first, bibles);
    final result = await showDialog<String>(context: pageContext, builder: (ctx) => AlertDialog(
      title: const Text('Anotação pessoal'),
      content: SizedBox(width: 480, child: SingleChildScrollView(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min,
        children: [
          Text(ids.length == 1 ? (first?.label ?? ids.first) : '${ids.length} versículos selecionados'),
          if (existing.length > 1) const Text('Existem anotações diferentes. Salvar substituirá todas por esta nova anotação.'),
          if (ids.length == 1 && first != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(first.verse.text, style: Theme.of(ctx).textTheme.bodySmall)),
          TextFormField(initialValue: original, minLines: 4, maxLines: 8,
            autofocus: true, onChanged: (value) => draft = value,
            decoration: const InputDecoration(hintText: 'Escreva sua reflexão…', border: OutlineInputBorder())),
          const SizedBox(height: 6),
          const Text('Anotação privada, armazenada neste aparelho.', style: TextStyle(fontSize: 11)),
        ],
      ))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, draft.trim()), child: const Text('Salvar'))],
    ));
    if (result == null || !mounted) return;
    if (result.isEmpty && ids.any(notes.containsKey)) {
      if (!await confirmStudy('Remover anotação?', 'Somente as anotações selecionadas serão removidas.') || !mounted) return;
    }
    update(() {
      for (final id in ids) {
        if (result.isEmpty) { notes.remove(id); } else { notes[id] = result; }
      }
    });
  }

  void onSearchFocus() { if (mounted) setState(() {}); }

  void persistSearchHistory() {
    final p = prefs;
    if (p != null) unawaited(p.setStringList('search_history_v1', List.of(searchHistory)));
  }

  void removeSearchHistory(String value) {
    setState(() => searchHistory.remove(value));
    persistSearchHistory();
  }

  void clearSearchHistory() {
    setState(searchHistory.clear);
    persistSearchHistory();
  }

  void changeSearch(String value) {
    searchDebounce?.cancel();
    // Hide stale results during typing instead of opening the previous query.
    setState(() {});
    searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() { searchTerm = value; searchLimit = searchPageSize; });
    });
  }

  void rememberSearch(String value) {
    final term = value.trim();
    if (term.length < 2 || term.length > 160) return;
    searchHistory.removeWhere((item) => item.toLowerCase() == term.toLowerCase());
    searchHistory.insert(0, term);
    if (searchHistory.length > 12) searchHistory.removeRange(12, searchHistory.length);
    persistSearchHistory();
  }

  void submitSearch(String value) {
    searchDebounce?.cancel();
    searchFocus.unfocus();
    setState(() {
      query.text = value;
      query.selection = TextSelection.collapsed(offset: value.length);
      searchTerm = value; searchLimit = searchPageSize;
      rememberSearch(value);
    });
  }

  Future<void> editSearchFilters() async {
    searchFocus.unfocus();
    final options = await showSearchFilters(pageContext,
      SearchOptions(searchScope, searchMode, searchOrder, searchBook ?? book.code, searchTranslation),
      bibles, version);
    if (!mounted || options == null) return;
    searchDebounce?.cancel();
    setState(() {
      searchScope = options.scope; searchMode = options.mode; searchOrder = options.order;
      searchBook = options.book; searchTranslation = options.translation;
      searchTerm = query.text; searchLimit = searchPageSize;
    });
  }

  Future<void> searchAction(StudyEntry entry, SearchAction action) async {
    setState(() => rememberSearch(searchTerm));
    final text = '${entry.verse.text}\n${entry.label} — ${entry.bible.name}';
    switch (action) {
      case SearchAction.favorite:
        update(() { if (!saved.add(entry.id)) removeFavorite(entry.id); });
        break;
      case SearchAction.copy:
        await Clipboard.setData(ClipboardData(text: text));
        message('Versículo copiado.');
        break;
      case SearchAction.share:
        try { await native.invokeMethod<void>('shareText', {'text': text}); }
        catch (_) { message('Compartilhamento indisponível.'); }
        break;
      case SearchAction.explain:
        await useAI('${entry.label} — ${entry.bible.name}', entry.verse.text);
        break;
    }
  }

  Widget search() {
    final data = bibles[searchTranslation] ?? bible;
    final code = searchBook ?? book.code;
    final pending = query.text != searchTerm;
    final started = searchTerm.trim().length >= 2;
    final results = pending || !started ? const <StudyEntry>[] : bibleSearch.find(data,
      searchTerm, searchScope, searchMode, code, order: searchOrder);
    final people = pending || !started ? const <BiblicalPerson>[] : findPeople(searchTerm);
    final count = min(results.length, searchLimit);
    final hasMore = count < results.length;
    final highlightQuery = results.isNotEmpty && isBibleReference(data, searchTerm) ? '' : searchTerm;
    final scopeLabel = searchScope == SearchScope.book
      ? data.books.firstWhere((b) => b.code == code, orElse: () => data.books.first).name
      : searchScopeLabels[searchScope]!;
    final scheme = Theme.of(pageContext).colorScheme;
    final activeFilters = (searchScope != SearchScope.all ? 1 : 0) +
      (searchMode != SearchMode.words ? 1 : 0) + (searchOrder != SearchOrder.relevance ? 1 : 0) +
      (searchTranslation != null ? 1 : 0);
    final suggestions = <String>[];
    if (searchFocus.hasFocus && query.text.trim().isNotEmpty) {
      suggestions.addAll(referenceSuggestions(data, query.text));
      if (!pending && suggestions.length < 5) {
        suggestions.addAll(bibleSearch.wordSuggestions(data, query.text, limit: 5 - suggestions.length));
      }
    }
    return LayoutBuilder(builder: (ctx, constraints) {
      final compact = constraints.maxHeight < 240 && searchFocus.hasFocus;
      final panelHeight = min(190.0, max(0.0, constraints.maxHeight - (compact ? 80.0 : 180.0)));
      return Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 5, 12, 3), child: SearchInputPanel(
          controller: query, focus: searchFocus, recent: searchHistory, suggestions: suggestions,
          onChanged: changeSearch, onSearch: submitSearch, onRemove: removeSearchHistory,
          onClearHistory: clearSearchHistory, panelHeight: panelHeight,
          onClearQuery: () {
            searchDebounce?.cancel(); query.clear();
            setState(() { searchTerm = ''; searchLimit = searchPageSize; });
            searchFocus.requestFocus();
          })),
        if (!compact) Padding(padding: const EdgeInsets.fromLTRB(12, 0, 8, 0), child: Row(children: [
          Expanded(child: Text('${data.id.toUpperCase()} · $scopeLabel · ${searchModeLabels[searchMode]}',
            maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(ctx).textTheme.bodySmall)),
          TextButton.icon(onPressed: editSearchFilters, icon: const Icon(Icons.tune, size: 18),
            style: activeFilters == 0 ? null : TextButton.styleFrom(backgroundColor: scheme.primaryContainer,
              foregroundColor: scheme.onPrimaryContainer),
            label: Text(activeFilters == 0 ? 'Filtros' : 'Filtros ($activeFilters)')),
        ])),
      if (pending) const LinearProgressIndicator(minHeight: 2),
      if (!compact && !pending && started) Padding(padding: const EdgeInsets.fromLTRB(14, 4, 14, 4), child: Row(children: [
        Expanded(child: Text('${results.length} ${results.length == 1 ? 'resultado' : 'resultados'}',
          style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600))),
        Text(searchOrderLabels[searchOrder]!, style: Theme.of(pageContext).textTheme.bodySmall),
      ])),
      if (!compact && people.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Card(child: ListTile(
        dense: true, leading: const Icon(Icons.people_outline), title: Text(people.length == 1 ? people.first.name : '${people.length} personagens'),
        subtitle: const Text('Catálogo de personagens • independente dos filtros de versículos'), trailing: const Icon(Icons.chevron_right),
        onTap: () { rememberSearch(searchTerm); unawaited(openPeople(person: people.length == 1 ? people.first : null, initialQuery: searchTerm)); },
      ))),
      Expanded(child: pending ? const Center(child: Text('Buscando…')) : !started ? SearchStart(onSearch: submitSearch) : count == 0 ? Center(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(
          mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.search_off, size: 38),
            const Text('Nenhum versículo encontrado.'),
            const Text('Revise a referência ou tente outros filtros.', textAlign: TextAlign.center),
            TextButton(onPressed: () => editSearchFilters(), child: const Text('Alterar filtros')),
          ]))) : ListView.separated(
        key: PageStorageKey('search/${data.id}/$searchTerm/$searchScope/$searchMode/$searchOrder/$code'),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: count + (hasMore ? 1 : 0), separatorBuilder: (context, index) => const Divider(height: 1, indent: 14, endIndent: 14),
        itemBuilder: (ctx, i) {
          if (i == count) return TextButton(onPressed: () => setState(() => searchLimit += searchPageSize),
            child: Text('Mostrar mais ($count de ${results.length})'));
          final entry = results[i];
          return SearchResultTile(entry: entry, query: highlightQuery, mode: searchMode, saved: saved.contains(entry.id),
            onOpen: () {
              rememberSearch(searchTerm);
              searchFocus.unfocus();
              if (entry.bible.id != version) switchVersion(entry.bible.id);
              go(entry.b, entry.c, v: entry.v);
            }, onAction: (action) => unawaited(searchAction(entry, action)));
        },
      )),
      ]);
    });
  }

  Future<void> studyEntryActions(String id) async {
    final action = await showModalBottomSheet<String>(context: pageContext, showDragHandle: true,
      builder: (ctx) => SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.edit_note), title: Text(notes.containsKey(id) ? 'Editar anotação' : 'Anotar'), onTap: () => Navigator.pop(ctx, 'note')),
        ListTile(leading: const Icon(Icons.folder_outlined), title: const Text('Adicionar à pasta'), onTap: () => Navigator.pop(ctx, 'folder')),
        if (selectedFolder != null) ListTile(leading: const Icon(Icons.folder_open), title: const Text('Retirar desta pasta'), onTap: () => Navigator.pop(ctx, 'unfolder')),
        if (saved.contains(id)) ListTile(leading: const Icon(Icons.bookmark_border), title: const Text('Remover favorito'), onTap: () => Navigator.pop(ctx, 'favorite')),
        if (marks.containsKey(id)) ListTile(leading: const Icon(Icons.format_color_reset), title: const Text('Remover destaque'), onTap: () => Navigator.pop(ctx, 'highlight')),
        if (notes.containsKey(id)) ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Excluir anotação'), onTap: () => Navigator.pop(ctx, 'deleteNote')),
      ]))),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'note': await editNote([id]); break;
      case 'folder': await organizeFavorites([id]); break;
      case 'unfolder': update(() => studyFolders.folders[selectedFolder]?.remove(id)); break;
      case 'favorite': update(() => removeFavorite(id)); break;
      case 'highlight': update(() => marks.remove(id)); break;
      case 'deleteNote':
        if (await confirmStudy('Excluir anotação?', 'O favorito e o destaque serão mantidos.') && mounted) update(() => notes.remove(id));
        break;
    }
  }

  Widget savedPage() {
    final ids = switch (studyFilter) {
      'favorites' => selectedFolder == null ? saved : (studyFolders.folders[selectedFolder] ?? <String>{}),
      'notes' => notes.keys.toSet(),
      'highlights' => marks.keys.where((id) => studyColor == null || marks[id] == studyColor).toSet(),
      _ => {...saved, ...marks.keys, ...notes.keys},
    };
    final term = searchNormalize(studyQuery);
    final filtered = ids.where((id) {
      if (term.isEmpty) return true;
      final entry = StudyEntry.resolve(id, bibles);
      return searchNormalize('${entry?.label ?? id} ${entry?.verse.text ?? ''} ${notes[id] ?? ''}').contains(term);
    }).toList();
    return Column(children: [
      SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
        for (final item in {'all': 'Todos', 'favorites': 'Favoritos', 'notes': 'Anotações', 'highlights': 'Destaques'}.entries)
          Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(item.value), selected: studyFilter == item.key,
            onSelected: (_) => setState(() { studyFilter = item.key; if (item.key != 'favorites') selectedFolder = null; }))),
      ])),
      if (studyFilter == 'favorites') Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
        Expanded(child: DropdownButton<String>(isExpanded: true, value: selectedFolder ?? '',
          items: [const DropdownMenuItem(value: '', child: Text('Todas as pastas')), for (final name in studyFolders.folders.keys) DropdownMenuItem(value: name, child: Text(name, overflow: TextOverflow.ellipsis))],
          onChanged: (value) => setState(() => selectedFolder = value == '' ? null : value))),
        IconButton(tooltip: 'Nova pasta', onPressed: () => manageFolder(), icon: const Icon(Icons.create_new_folder_outlined)),
        if (selectedFolder != null) ...[
          IconButton(tooltip: 'Renomear pasta', onPressed: () => manageFolder(selectedFolder), icon: const Icon(Icons.edit_outlined)),
          IconButton(tooltip: 'Excluir pasta', onPressed: () => deleteFolder(selectedFolder!), icon: const Icon(Icons.delete_outline)),
        ],
      ])),
      if (studyFilter == 'highlights') Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
        Expanded(child: TextButton(onPressed: () => setState(() => studyColor = null), child: Text(studyColor == null ? 'Todas ✓' : 'Todas'))),
        for (var i = 0; i < highlights.length; i++) Expanded(child: IconButton(
          tooltip: ['Amarelo', 'Verde', 'Azul', 'Rosa', 'Lilás'][i],
          onPressed: () => setState(() => studyColor = i),
          icon: CircleAvatar(radius: 12, backgroundColor: highlights[i], child: studyColor == i ? const Icon(Icons.check, size: 15, color: Colors.black) : null),
        )),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 4), child: TextField(
        key: const ValueKey('study-query'), controller: studyQueryController,
        onChanged: (value) => setState(() => studyQuery = value),
        decoration: InputDecoration(isDense: true, prefixIcon: const Icon(Icons.search), hintText: 'Buscar nos salvos',
          suffixIcon: IconButton(tooltip: 'Limpar filtro', icon: const Icon(Icons.clear), onPressed: () { studyQueryController.clear(); setState(() => studyQuery = ''); }), border: const OutlineInputBorder()),
      )),
      Text('${filtered.length} registros', style: Theme.of(pageContext).textTheme.bodySmall),
      Expanded(child: filtered.isEmpty ? const Center(child: Text('Nenhum registro neste filtro.')) : ListView.builder(
        itemCount: filtered.length, itemBuilder: (ctx, i) {
          final id = filtered[i];
          final entry = StudyEntry.resolve(id, bibles);
          final color = marks[id];
          return ListTile(
            leading: Icon(notes.containsKey(id) ? Icons.edit_note : saved.contains(id) ? Icons.bookmark : Icons.highlight,
              color: color != null && color >= 0 && color < highlights.length ? highlights[color] : gold),
            title: Text(entry == null ? id : '${entry.label} • ${entry.bible.id.toUpperCase()}'),
            subtitle: Text([entry?.verse.text ?? 'Tradução ou referência indisponível.', if (notes.containsKey(id)) 'Nota: ${notes[id]}'].join('\n'), maxLines: 6, overflow: TextOverflow.ellipsis),
            onTap: entry == null ? null : () { switchVersion(entry.bible.id); go(entry.b, entry.c, v: entry.v); },
            trailing: IconButton(tooltip: 'Opções do registro', icon: const Icon(Icons.more_vert), onPressed: () => studyEntryActions(id)),
          );
        },
      )),
    ]);
  }
  Future<void> library() async {await showModalBottomSheet<void>(context:pageContext,showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Biblioteca de Bíblias',style:TextStyle(fontSize:21,fontWeight:FontWeight.bold)),for(final id in ['bl','bpm'])ListTile(leading:const Icon(Icons.menu_book,color:gold),title:Text(id=='bl'?'Bíblia Livre':'Bíblia Portuguesa Mundial'),subtitle:Text(bibles.containsKey(id)?'Instalada • 66 livros • Offline':downloading?'Baixando…':downloadUrl.isEmpty?'Indisponível nesta versão':'Download • Tradução em revisão'),trailing:Icon(bibles.containsKey(id)?(id==version?Icons.check_circle:Icons.chevron_right):Icons.download),onTap:(){Navigator.pop(ctx);if(bibles.containsKey(id)){switchVersion(id);}else{unawaited(download());}}),const Divider(),Text(bibles['bl']!.credit,style:const TextStyle(fontSize:11)),if(bibles.containsKey('bpm'))Text(bibles['bpm']!.credit,style:const TextStyle(fontSize:11)),const Text('BPM: domínio público, em revisão.',style:TextStyle(fontSize:11))]))));}
  Future<void> settings() async {await showModalBottomSheet<void>(context:pageContext,isScrollControlled:true,showDragHandle:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[const Text('Ajustes',style:TextStyle(fontSize:23,fontWeight:FontWeight.bold)),const SizedBox(height:14),const Text('Tema do aplicativo'),Wrap(spacing:6,children:[for(final item in ['system','light','dark'])ChoiceChip(label:Text({'system':'Sistema','light':'Claro','dark':'Escuro'}[item]!),selected:mode==item,onSelected:(_){update(()=>mode=item);refresh((){});})]),const SizedBox(height:12),const Text('Fundo de leitura'),Wrap(spacing:6,children:[for(final item in ['light','sepia','dark'])ChoiceChip(label:Text({'light':'Claro','sepia':'Sépia','dark':'Escuro'}[item]!),selected:paper==item,onSelected:(_){update(()=>paper=item);refresh((){});})]),ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.text_fields),title:const Text('Aparência do texto'),subtitle:const Text('Fonte, tamanho, espaçamento e alinhamento'),trailing:const Icon(Icons.chevron_right),onTap:(){Navigator.pop(ctx);unawaited(textSettings());}),const Divider(),ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.auto_awesome),title:const Text('Gemini • Inteligência artificial'),subtitle:const Text('Chave API, modelos, voz e diagnóstico'),trailing:const Icon(Icons.chevron_right),onTap:(){Navigator.pop(ctx);if(prefs!=null)unawaited(geminiSettings(pageContext,prefs!));}),ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.system_update),title:const Text('Central de atualizações'),subtitle:const Text('Versões, downloads e preferências'),trailing:const Icon(Icons.chevron_right),onTap:(){Navigator.pop(ctx);unawaited(openUpdates());}),ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.backup_outlined),title:const Text('Backup e restauração'),subtitle:const Text('Exportar ou recuperar seus estudos'),trailing:const Icon(Icons.chevron_right),onTap:(){Navigator.pop(ctx);unawaited(openBackup());}),ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.info_outline),title:const Text('Sobre e apoio'),subtitle:const Text('AL Sistemas • Doações e informações'),trailing:const Icon(Icons.chevron_right),onTap:(){Navigator.pop(ctx);unawaited(openAbout());}),const Divider(),const Text('$appName • $sourceVersion'),const Text('Leitura offline. Narração depende da voz instalada no Android.')])))));}
}
