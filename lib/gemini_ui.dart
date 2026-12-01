part of 'online.dart';

Future<void> openStudio(BuildContext context, String page) async {
  try { await native.invokeMethod<void>('openAIStudio', {'page':page}); }
  catch (_) { if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Não foi possível abrir o navegador. Acesse aistudio.google.com.'))); }
}

class AIStatus extends StatelessWidget {
  final String text;
  final IconData icon;
  final bool failed;
  const AIStatus(this.text,{super.key,this.icon=Icons.info_outline,this.failed=false});
  @override Widget build(BuildContext context) {
    final colors=Theme.of(context).colorScheme;
    return Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:failed?colors.errorContainer:colors.secondaryContainer,borderRadius:BorderRadius.circular(12)),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:failed?colors.onErrorContainer:colors.onSecondaryContainer,size:20),const SizedBox(width:8),Expanded(child:Text(text,style:TextStyle(color:failed?colors.onErrorContainer:colors.onSecondaryContainer)))]));
  }
}

Future<void> geminiSettings(BuildContext context,SharedPreferences prefs)=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>GeminiSettings(prefs:prefs)));
class GeminiSettings extends StatefulWidget {
  final SharedPreferences prefs;
  const GeminiSettings({super.key,required this.prefs});
  @override State<GeminiSettings> createState()=>_GeminiSettingsState();
}
class _GeminiSettingsState extends State<GeminiSettings> {
  late final Gemini g=Gemini(widget.prefs);
  final keyController=TextEditingController();
  late final textController=TextEditingController(text:g.textModel),audioController=TextEditingController(text:g.audioModel);
  late String voice=g.voice;
  bool busy=true,show=false,verified=false,failed=false,stored=false;
  String status='Carregando…';
  ApiFailure? apiError;
  @override void initState(){super.initState();load();}
  Future<void> load() async {
    try {final k=await g.key;if(!mounted)return;keyController.text=k;setState((){stored=k.isNotEmpty;status=stored?'Chave armazenada no aparelho. Teste para verificar o acesso.':'Nenhuma chave configurada.';});}
    catch(_){if(mounted)setState((){failed=true;status='Não foi possível recuperar a chave. Insira novamente.';});}
    finally{if(mounted)setState(()=>busy=false);}
  }
  void changed([String? _]){setState((){verified=false;failed=false;apiError=null;status='Alterações não testadas. Teste antes de salvar.';});}
  Future<void> paste() async {try{final value=await Clipboard.getData(Clipboard.kTextPlain);if(!mounted||busy)return;final key=value?.text?.trim()??'';if(key.isEmpty){setState(()=>status='A área de transferência está vazia.');return;}keyController.text=key;changed();}catch(_){if(mounted)setState(()=>status='Não foi possível colar a chave.');}}
  Future<void> test() async {
    if(busy)return;
    FocusScope.of(context).unfocus();
    setState((){busy=true;verified=false;failed=false;apiError=null;status='Testando geração de texto e disponibilidade do modelo de áudio…';});
    try{await g.validate(keyController.text,textController.text,audioController.text);if(mounted)setState((){verified=true;status='Teste aprovado. Geração de texto funcionando; modelo de áudio localizado. A cota de áudio só é confirmada ao gerar.';});}
    catch(e){if(mounted)setState((){failed=true;apiError=e is ApiFailure?e:null;status=friendly(e);});}
    finally{if(mounted){setState(()=>busy=false);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(verified?'Teste aprovado: texto funcionando.':'Teste não aprovado: $status')));}}
  }
  Future<void> save({bool remove=false}) async {
    if(busy)return;
    if(remove){final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Remover chave?'),content:const Text('As funções offline continuarão disponíveis.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Remover'))]));if(ok!=true||!mounted)return;}
    setState(()=>busy=true);
    try{await native.invokeMethod<void>('setKey',{'value':remove?'':keyController.text.trim()});if(!remove){await widget.prefs.setString('gemini_text',Gemini.clean(textController.text));await widget.prefs.setString('gemini_audio',Gemini.clean(audioController.text));await widget.prefs.setString('gemini_voice',voice);}if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(remove?'Chave removida.':'Configurações salvas.')));Navigator.pop(context);}}
    catch(e){if(mounted)setState((){failed=true;status=friendly(e);});}finally{if(mounted)setState(()=>busy=false);}
  }
  @override void dispose(){keyController.dispose();textController.dispose();audioController.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Gemini • IA'),actions:[IconButton(tooltip:'Cotas e limites',onPressed:()=>openStudio(context,'limits'),icon:const Icon(Icons.speed))]),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
      Row(children:[const Icon(Icons.auto_awesome,size:30),const SizedBox(width:10),Expanded(child:Text('Inteligência artificial',style:Theme.of(context).textTheme.titleLarge))]),
      const SizedBox(height:6),const Text('A chave fica protegida no aparelho. Apenas os trechos solicitados são enviados ao Google. A API pode ter custos.'),
      const SizedBox(height:16),TextField(controller:keyController,enabled:!busy,obscureText:!show,autocorrect:false,enableSuggestions:false,onChanged:changed,decoration:InputDecoration(labelText:'Chave API',border:const OutlineInputBorder(),prefixIcon:const Icon(Icons.key),suffixIcon:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(tooltip:'Colar chave',onPressed:busy?null:paste,icon:const Icon(Icons.content_paste)),IconButton(tooltip:show?'Ocultar chave':'Mostrar chave',onPressed:()=>setState(()=>show=!show),icon:Icon(show?Icons.visibility_off:Icons.visibility))]))),
      const SizedBox(height:8),Card(child:ExpansionTile(leading:const Icon(Icons.help_outline),title:const Text('Como conseguir uma chave?'),childrenPadding:const EdgeInsets.fromLTRB(16,0,16,12),children:[const Text('1. Abra o Google AI Studio e entre na sua conta.\n2. Na área de chaves API, crie uma chave no projeto desejado.\n3. Copie a chave e volte ao Uai Bíblia.\n4. Cole, teste e salve. Confira os limites e o faturamento do projeto.'),TextButton.icon(onPressed:()=>openStudio(context,'key'),icon:const Icon(Icons.open_in_new),label:const Text('Abrir Google AI Studio'))])),
      const SizedBox(height:12),Row(children:[Expanded(child:Text('Modelos e voz',style:Theme.of(context).textTheme.titleMedium)),TextButton.icon(onPressed:busy?null:(){textController.text=defaultTextModel;audioController.text=defaultAudioModel;changed();},icon:const Icon(Icons.savings_outlined),label:const Text('Econômicos'))]),
      const SizedBox(height:8),TextField(controller:textController,enabled:!busy,onChanged:changed,decoration:const InputDecoration(labelText:'Explicação',prefixIcon:Icon(Icons.auto_awesome),border:OutlineInputBorder(),isDense:true)),
      const SizedBox(height:10),TextField(controller:audioController,enabled:!busy,onChanged:changed,decoration:const InputDecoration(labelText:'Áudio IA',prefixIcon:Icon(Icons.graphic_eq),border:OutlineInputBorder(),isDense:true)),
      const SizedBox(height:10),DropdownButtonFormField<String>(initialValue:['Kore','Puck','Aoede','Charon','Zephyr'].contains(voice)?voice:'Kore',decoration:const InputDecoration(labelText:'Voz',prefixIcon:Icon(Icons.record_voice_over),border:OutlineInputBorder(),isDense:true),items:[for(final v in ['Kore','Puck','Aoede','Charon','Zephyr'])DropdownMenuItem(value:v,child:Text(v))],onChanged:busy?null:(v){if(v!=null){voice=v;changed();}}),
      const SizedBox(height:14),if(busy)const LinearProgressIndicator(),const SizedBox(height:6),AIStatus(status,failed:failed,icon:failed?Icons.error_outline:verified?Icons.check_circle_outline:Icons.info_outline),
      if(apiError?.quota==true)TextButton.icon(onPressed:()=>openStudio(context,apiError!.code==402?'billing':'limits'),icon:const Icon(Icons.open_in_new),label:const Text('Consultar cota e cobrança')),
      if(stored)Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:busy?null:()=>save(remove:true),icon:const Icon(Icons.delete_outline),label:const Text('Remover chave'))),
    ])),
    bottomNavigationBar:SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(16,8,16,12),child:Row(children:[Expanded(child:OutlinedButton.icon(onPressed:busy?null:test,icon:const Icon(Icons.fact_check_outlined),label:const Text('Testar API'))),const SizedBox(width:8),Expanded(child:FilledButton.icon(onPressed:busy||!verified?null:()=>save(),icon:const Icon(Icons.save_outlined),label:const Text('Salvar')))]))),
  );
}

Future<void> passageAI(BuildContext context,SharedPreferences prefs,String label,String text,{required bool audio})=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>PassageAI(prefs:prefs,label:label,text:text,audio:audio)));
class PassageAI extends StatefulWidget {
  final SharedPreferences prefs;final String label,text;final bool audio;
  const PassageAI({super.key,required this.prefs,required this.label,required this.text,required this.audio});
  @override State<PassageAI> createState()=>_PassageAIState();
}
class _PassageAIState extends State<PassageAI>{
  bool busy=false,polling=false;String? answer,error;ApiFailure? apiError;File? file;Map? usage;
  late final Gemini g=Gemini(widget.prefs);
  late String model=widget.audio?g.audioModel:g.textModel;
  late String voice=g.voice;
  String playback='idle';int position=0,duration=0,bytes=0;DateTime? started,finished,retryAt;
  Timer? timer;
  @override void initState(){super.initState();timer=Timer.periodic(const Duration(seconds:1),(_){if(!mounted)return;if(busy||retryAt!=null)setState((){});if(file!=null)unawaited(poll());});if(!widget.audio)unawaited(run());}
  int get retryLeft {final ms=retryAt?.difference(DateTime.now()).inMilliseconds??0;return ms>0?(ms/1000).ceil():0;}
  int get elapsed=>started==null?0:(finished??DateTime.now()).difference(started!).inSeconds;
  Future<void> run() async {
    if(busy||retryLeft>0)return;
    setState((){busy=true;error=null;apiError=null;retryAt=null;usage=null;started=DateTime.now();finished=null;});
    try{
      if(widget.audio){final f=await g.audio(widget.text,model:model,selectedVoice:voice,onUsage:(u)=>usage=u);final length=await f.length();final ms=await wavDuration(f);if(mounted)setState((){file=f;bytes=length;duration=ms;position=0;playback='idle';});}
      else {final a=await g.explain(widget.label,widget.text,model:model,onUsage:(u)=>usage=u);if(mounted)setState(()=>answer=a);}
    }catch(e){if(mounted)setState((){error=friendly(e);apiError=e is ApiFailure?e:null;if(apiError?.retrySeconds!=null)retryAt=DateTime.now().add(Duration(seconds:apiError!.retrySeconds!));});}
    finally{if(mounted)setState((){busy=false;finished=DateTime.now();});}
  }
  Future<void> poll() async {
    if(polling)return;polling=true;
    try{final info=await native.invokeMapMethod<String,dynamic>('audioState');if(!mounted||info==null)return;setState((){playback=info['state'] as String? ?? 'idle';final d=info['duration'] as int? ?? 0;if(d>0)duration=d;position=playback=='completed'?duration:(info['position'] as int? ?? 0);if(playback=='error')error=info['error'] as String? ?? 'Falha de reprodução.';});}catch(_){}finally{polling=false;}
  }
  Future<void> action(String method,[Map<String,dynamic>? args]) async {try{await native.invokeMethod<void>(method,args);if(mounted)await poll();}catch(e){if(mounted)setState(()=>error=friendly(e));}}
  Future<void> play() async {if(file==null||playback=='preparing')return;if(error!=null)setState(()=>error=null);if(playback=='playing'){await action('pauseAudio');}else if(playback=='paused'){await action('resumeAudio');}else{await action('play',{'path':file!.path});}}
  @override void dispose(){timer?.cancel();if(widget.audio)unawaited(native.invokeMethod<void>('stop').catchError((Object _){}));super.dispose();}
  String clock(int ms){final s=ms~/1000;return '${s~/60}:${(s%60).toString().padLeft(2,'0')}';}
  Widget details()=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Detalhes',style:Theme.of(context).textTheme.titleSmall),const SizedBox(height:5),Text('Modelo: $model'),if(widget.audio)Text('Voz: $voice'),Text('Tempo de geração: ${elapsed}s'),if(file!=null)Text('WAV • ${(bytes/1024).toStringAsFixed(1)} KB • ${clock(duration)}'),if(usage!=null)...[for(final entry in usage!.entries)if(entry.value is num&&entry.key.toString().toLowerCase().contains('token'))Text('${tokenLabel(entry.key.toString())}: ${entry.value}')],const SizedBox(height:4),const Text('O consumo global e a cota restante são consultados no AI Studio.',style:TextStyle(fontSize:12))])));
  @override Widget build(BuildContext context)=>PopScope(canPop:!busy,child:Scaffold(
    appBar:AppBar(title:Text(widget.audio?'Áudio Gemini':'Explicação Gemini'),actions:[IconButton(tooltip:'Consultar limites',onPressed:()=>openStudio(context,'limits'),icon:const Icon(Icons.speed))]),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
      Text(widget.label,style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:8),
      Card(child:ExpansionTile(initiallyExpanded:false,leading:const Icon(Icons.menu_book),title:const Text('Texto bíblico original'),childrenPadding:const EdgeInsets.fromLTRB(16,0,16,12),children:[SelectableText(widget.text)])),
      if(widget.audio&&file==null&&!busy&&error==null)...[const SizedBox(height:12),AIStatus('O áudio será gerado para este trecho. Pode consumir sua cota da API. A geração começa somente ao confirmar.'),const SizedBox(height:10),if(widget.text.length>12000)const AIStatus('Trecho acima de 12.000 caracteres. Volte e selecione uma parte menor.',failed:true,icon:Icons.warning_amber),FilledButton.icon(onPressed:widget.text.length>12000?null:run,icon:const Icon(Icons.graphic_eq),label:const Text('Gerar áudio'))],
      if(busy)...[const SizedBox(height:18),const LinearProgressIndicator(),const SizedBox(height:12),AIStatus('Gerando ${widget.audio?'áudio':'explicação'}… ${elapsed}s. Aguarde a resposta do Gemini.')],
      if(error!=null)...[const SizedBox(height:12),AIStatus(error!,failed:true,icon:Icons.error_outline),if(apiError?.quota==true)...[const SizedBox(height:8),TextButton.icon(onPressed:()=>openStudio(context,apiError!.code==402?'billing':'limits'),icon:const Icon(Icons.open_in_new),label:const Text('Ver limites e faturamento'))],if(!busy&&file==null&&answer==null)OutlinedButton.icon(onPressed:retryLeft>0?null:run,icon:const Icon(Icons.refresh),label:Text(retryLeft>0?'Tente novamente em ${retryLeft}s':'Tentar novamente'))],
      if(answer!=null)...[const SizedBox(height:12),Text('Entenda a passagem',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:8),SelectableText(answer!,style:const TextStyle(fontSize:16,height:1.5)),const SizedBox(height:12),AIStatus('Conteúdo gerado por IA. Compare com o texto original; interpretações podem variar.'),TextButton.icon(onPressed:()async{await Clipboard.setData(ClipboardData(text:'${widget.label}\n${answer!}'));if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Explicação copiada.')));},icon:const Icon(Icons.copy),label:const Text('Copiar explicação')),details()],
      if(file!=null)...[const SizedBox(height:12),AIStatus('Áudio gerado. Confira se a narração corresponde ao texto.',icon:Icons.check_circle_outline),const SizedBox(height:8),Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[Text(switch(playback){'preparing'=>'Preparando…','playing'=>'Reproduzindo','paused'=>'Pausado','completed'=>'Concluído','error'=>'Falha de reprodução',_=>'Pronto para ouvir'}),Slider(value:position.clamp(0,duration>0?duration:1).toDouble(),max:duration>0?duration.toDouble():1,onChanged:duration>0&&(playback=='playing'||playback=='paused')?(v)=>unawaited(action('seekAudio',{'position':v.round()})):null),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(clock(position)),Text(clock(duration))]),Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(tooltip:'Parar',onPressed:()=>action('stop'),icon:const Icon(Icons.stop)),IconButton.filled(tooltip:playback=='playing'?'Pausar':'Reproduzir',onPressed:playback=='preparing'?null:play,icon:Icon(playback=='playing'?Icons.pause:Icons.play_arrow)),IconButton(tooltip:'Compartilhar WAV',onPressed:()=>action('shareAudio',{'path':file!.path}),icon:const Icon(Icons.share))])]))),details(),const Text('O áudio fica no cache do aplicativo. Compartilhe para guardar uma cópia.')],
      if(error!=null&&widget.audio)const Padding(padding:EdgeInsets.only(top:8),child:Text('Você pode voltar à Bíblia e usar a voz offline sem gastar cota.')),
    ])),
  ));
}

String tokenLabel(String key)=>switch(key){'promptTokenCount'||'input_tokens'=>'Tokens de entrada','candidatesTokenCount'||'output_tokens'=>'Tokens de saída','totalTokenCount'||'total_tokens'=>'Total de tokens','thoughtsTokenCount'=>'Tokens de raciocínio',_=>key};

/// Read actual RIFF chunk sizes; do not assume a fixed 44-byte header.
Future<int> wavDuration(File file) async {
  final bytes=await file.readAsBytes();if(bytes.length<12)return 0;
  final data=ByteData.sublistView(bytes);int offset=12,rate=0,size=0;
  while(offset+8<=bytes.length){final id=ascii.decode(bytes.sublist(offset,offset+4),allowInvalid:true);final n=data.getUint32(offset+4,Endian.little);final start=offset+8;if(n>bytes.length-start)break;if(id=='fmt '&&n>=16)rate=data.getUint32(start+8,Endian.little);if(id=='data')size=n;offset=start+n+(n.isOdd?1:0);}
  return rate>0?(size*1000/rate).round():0;
}
