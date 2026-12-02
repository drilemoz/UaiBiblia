import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'explanation_format.dart';

const native=MethodChannel('uai_biblia/native');
const updateRepo=String.fromEnvironment('UPDATE_REPO');
const defaultTextModel='gemini-3.5-flash-lite';
const defaultAudioModel='gemini-3.8-flash-lite-tts';
// Migrate previous defaults once; preserve custom models and the local API key.
Future<void> migrateGeminiDefaults(SharedPreferences prefs) async {
  if(prefs.getBool('gemini_economy_migrated_v7')==true)return;
  final migratedV6=prefs.getBool('gemini_economy_migrated_v6')==true;
  final text=prefs.getString('gemini_text');
  if(text=='gemini-3.1-flash-lite'||(!migratedV6&&text=='gemini-3.8-flash')){
    await prefs.setString('gemini_text',defaultTextModel);
  }
  if(!migratedV6&&prefs.getString('gemini_audio')=='gemini-3.8-flash-tts'){
    await prefs.setString('gemini_audio',defaultAudioModel);
  }
  await prefs.setBool('gemini_economy_migrated_v7',true);
}
Map<String,dynamic> explanationConfig(String model)=>{
  'maxOutputTokens':1024,
  if(model==defaultTextModel||model=='gemini-3.1-flash-lite')'thinkingConfig':{'thinkingLevel':'MINIMAL'},
  if(model=='gemini-2.5-flash-lite')'thinkingConfig':{'thinkingBudget':0},
};
String friendly(Object e)=>e is SocketException?'Sem conexão com a internet.':e is TimeoutException?'Tempo de resposta excedido.':e.toString().replaceFirst(RegExp(r'^Exception: '),'');
Future<dynamic> requestJson(Uri uri,{String? key,Map<String,dynamic>? body}) async {
  final client=HttpClient()..connectionTimeout=const Duration(seconds:20);
  try {
    final req=await (body==null?client.getUrl(uri):client.postUrl(uri));
    req.headers.set('Accept','application/json');req.headers.set('User-Agent','UaiBiblia/0.1');
    if(key!=null){req.followRedirects=false;req.headers.set('x-goog-api-key',key);}
    if(body!=null){req.headers.contentType=ContentType.json;req.write(jsonEncode(body));}
    final res=await req.close().timeout(const Duration(minutes:3));
    if(res.statusCode!=200){throw Exception(switch(res.statusCode){401||403=>'Chave inválida, acesso negado ou serviço indisponível para a conta.',429=>'Limite de uso ou cota excedida.',404=>'Modelo ou repositório indisponível.',400=>'Solicitação rejeitada. Confira o modelo escolhido.',_=>'HTTP ${res.statusCode}'});}
    final data=BytesBuilder(copy:false);await for(final chunk in res.timeout(const Duration(seconds:45))){data.add(chunk);if(data.length>32*1024*1024)throw Exception('Resposta muito grande.');}
    return jsonDecode(utf8.decode(data.takeBytes()));
  } finally {client.close(force:true);}
}
Map<String,int> usageNumbers(dynamic raw) {
  if (raw is! Map) return {};
  return {for (final entry in raw.entries) if (entry.key is String && entry.value is num && (entry.key as String).toLowerCase().contains('token')) (entry.key as String): (entry.value as num).toInt()};
}
String usageError(Object e) {
  if(e is SocketException)return 'Sem conexão';
  if(e is TimeoutException)return 'Tempo excedido';
  final message=e.toString().toLowerCase();
  if(message.contains('cota')||message.contains('limite de uso'))return 'Cota ou limite';
  if(message.contains('chave'))return 'Chave ou autorização';
  if(message.contains('modelo'))return 'Modelo ou solicitação';
  if(message.contains('áudio'))return 'Resposta de áudio';
  return 'Falha na operação';
}
class GeminiUsage {
  static Future<void> _pending = Future.value();
  static List<Map<String,dynamic>> read(SharedPreferences p) {
    try { return (jsonDecode(p.getString('gemini_usage_v1') ?? '[]') as List).map((e) => Map<String,dynamic>.from(e as Map)).toList(); }
    catch (_) { return []; }
  }
  static Future<void> record(SharedPreferences p, String kind, String model, int ms, {Map<String,int> tokens = const {}, int? bytes, bool cached = false, bool failed = false, String? failure}) {
    final next = _pending.then((_) async {
      final rows = read(p);
      rows.insert(0, {'at':DateTime.now().toIso8601String(),'kind':kind,'model':model,'ms':ms,'tokens':tokens,'bytes':bytes,'cached':cached,'failed':failed,'failure':failure});
      await p.setString('gemini_usage_v1',jsonEncode(rows.take(50).toList()));
    });
    _pending = next.catchError((Object _) {});
    return _pending;
  }
}
Future<Directory> audioDirectory() async {
  final dir=Directory('${(await getTemporaryDirectory()).path}/audio');
  await dir.create(recursive:true); return dir;
}
bool validWav(List<int> bytes) => bytes.length>44 && ascii.decode(bytes.sublist(0,4),allowInvalid:true)=='RIFF' && ascii.decode(bytes.sublist(8,12),allowInvalid:true)=='WAVE';
Future<bool> cachedWav(File file) async {
  try { if(await file.length()<=44)return false; final f=await file.open();try{return validWav(await f.read(45));}finally{await f.close();} } catch (_) {return false;}
}
Future<void> trimAudioCache(Directory dir, String keep) async {
  try {
    final files = <({File file,FileStat stat})>[];
    await for(final f in dir.list()){if(f is File && f.path.endsWith('.wav'))files.add((file:f,stat:await f.stat()));}
    files.sort((a,b)=>b.stat.modified.compareTo(a.stat.modified));
    var size=0; var count=0;
    for(final item in files){size+=item.stat.size;count++;if(item.file.path!=keep&&(count>24||size>64*1024*1024)){try{await item.file.delete();}catch(_){}}}
  } catch (_) {}
}
class Gemini {
  final SharedPreferences prefs;
  Gemini(this.prefs);
  Future<String> get key async=>await native.invokeMethod<String>('getKey')??'';
  String get textModel=>prefs.getString('gemini_text')??defaultTextModel;
  String get audioModel=>prefs.getString('gemini_audio')??defaultAudioModel;
  String get voice=>prefs.getString('gemini_voice')??'Kore';
  static String clean(String model){final m=model.trim().replaceFirst(RegExp(r'^models/'),'');if(!RegExp(r'^gemini-[a-zA-Z0-9._-]+$').hasMatch(m))throw Exception('Identificador do modelo inválido.');return m;}
  Future<String> explain(String reference,String text,{String? apiKey,String? model}) async {
    final k=apiKey??await key;if(k.isEmpty)throw Exception('Configure a chave Gemini nos ajustes.');
    final selected=clean(model??textModel);
    final watch=Stopwatch()..start();
    try {
    final data=await requestJson(Uri.https('generativelanguage.googleapis.com','/v1beta/models/$selected:generateContent'),key:k,body:{'generationConfig':explanationConfig(selected),'contents':[{'parts':[{'text':'Explique em português brasileiro a passagem abaixo. Separe significado textual, contexto histórico quando conhecido e possíveis interpretações religiosas, sem afirmar uma tradição como única verdade. Não invente fontes. Seja claro e conciso. Organize em seções curtas com títulos Markdown (##), parágrafos e listas somente quando úteis. Não use tabelas, HTML ou blocos de código.\nReferência: $reference\nTexto: $text'}]}]});
    final candidates=data['candidates'] as List? ?? [];
    final parts=candidates.isEmpty?<dynamic>[]:(candidates.first['content']?['parts'] as List? ?? []);
    final answer=parts.whereType<Map>().where((p)=>p['thought']!=true).map((p)=>p['text']??'').join('\n').trim();if(answer.isEmpty)throw Exception('O Gemini não retornou uma explicação.');await GeminiUsage.record(prefs,'Explicação',selected,watch.elapsedMilliseconds,tokens:usageNumbers(data['usageMetadata']));return answer;
    } catch (e) {await GeminiUsage.record(prefs,'Explicação',selected,watch.elapsedMilliseconds,failed:true,failure:usageError(e));rethrow;}
  }
  static final _inflight=<String,Future<File>>{};
  Future<File> audio(String text) async {
    if(text.length>12000)throw Exception('Selecione um trecho menor para gerar o áudio.');
    final model=clean(audioModel), chosenVoice=voice;
    final identity=jsonEncode(['uai-tts-v1',model,chosenVoice,text]);
    final id=await native.invokeMethod<String>('audioKey',{'identity':identity});
    if(id==null||!RegExp(r'^[a-f0-9]{64}$').hasMatch(id))throw Exception('Cache de áudio indisponível.');
    final dir=await audioDirectory();final file=File('${dir.path}/$id.wav');
    if(await cachedWav(file)) {
      try{await file.setLastModified(DateTime.now());}catch(_){}
      await GeminiUsage.record(prefs,'Narração',model,0,bytes:await file.length(),cached:true);return file;
    }
    final existing=_inflight[id];if(existing!=null)return existing;
    final future=_generateAudio(text,model,chosenVoice,file,dir);
    _inflight[id]=future;
    try{return await future;}finally{_inflight.remove(id);}
  }
  Future<File> _generateAudio(String text,String model,String chosenVoice,File file,Directory dir) async {
    final watch=Stopwatch()..start();
    try {
      final k=await key;if(k.isEmpty)throw Exception('Configure a chave Gemini nos ajustes.');
      final data=await requestJson(Uri.https('generativelanguage.googleapis.com','/v1beta/interactions'),key:k,body:{'model':model,'input':[{'type':'user_input','content':[{'type':'text','text':text,'annotations':[{'type':'speech_metadata','style':'Leia exatamente o texto em português brasileiro, de forma calma, clara e natural, sem acrescentar palavras.'}]}]}],'response_format':{'type':'audio','mime_type':'audio/wav'},'generation_config':{'speech_config':[{'voice':chosenVoice}]}});
      String? encoded;for(final step in (data['steps'] as List? ?? [])){if(step is Map&&step['type']=='model_output'){for(final part in (step['content'] as List? ?? [])){if(part is Map&&part['type']=='audio'&&part['data'] is String)encoded=part['data'] as String;}}}
      if(encoded==null)throw Exception('O Gemini não retornou áudio.');final bytes=base64Decode(encoded);
      if(!validWav(bytes))throw Exception('Formato de áudio não suportado.');
      final temp=File('${file.path}.part');try{await temp.writeAsBytes(bytes,flush:true);await temp.rename(file.path);}finally{if(await temp.exists())await temp.delete();}
      await trimAudioCache(dir,file.path);
      await GeminiUsage.record(prefs,'Narração',model,watch.elapsedMilliseconds,tokens:usageNumbers(data['usage']??data['usageMetadata']),bytes:bytes.length);
      return file;
    }catch(e){await GeminiUsage.record(prefs,'Narração',model,watch.elapsedMilliseconds,failed:true,failure:usageError(e));rethrow;}
  }
  Future<void> validate(String k,String text,String audio) async {
    if(k.trim().isEmpty)throw Exception('Informe sua chave API.');
    for(final model in [text,audio]){await requestJson(Uri.https('generativelanguage.googleapis.com','/v1beta/models/${clean(model)}'),key:k.trim());}
    // An actual generation verifies text access/quota, not only model metadata.
    await explain('Teste de conexão','Paz.',apiKey:k.trim(),model:text);
  }
}
Future<void> geminiSettings(BuildContext context,SharedPreferences prefs)=>showDialog<void>(context:context,builder:(_)=>GeminiSettings(prefs:prefs));
class GeminiSettings extends StatefulWidget {final SharedPreferences prefs;const GeminiSettings({super.key,required this.prefs});@override State<GeminiSettings> createState()=>_GeminiSettingsState();}
class _GeminiSettingsState extends State<GeminiSettings>{
  late final Gemini g=Gemini(widget.prefs);final keyController=TextEditingController();late final textController=TextEditingController(text:g.textModel),audioController=TextEditingController(text:g.audioModel);late String voice=g.voice;
  bool busy=true,show=false,verified=false;String status='Carregando…';
  @override void initState(){super.initState();load();}
  Future<void> load() async {try{final k=await g.key;if(!mounted)return;keyController.text=k;setState(()=>status=k.isEmpty?'Nenhuma chave configurada.':'Chave armazenada no aparelho.');}catch(_){if(mounted)setState(()=>status='Não foi possível recuperar a chave. Insira novamente.');}finally{if(mounted)setState(()=>busy=false);}}
  void changed(String _){setState(()=>verified=false);}
  Future<void> test() async {setState((){busy=true;verified=false;status='Verificando a chave e os modelos…';});try{await g.validate(keyController.text,textController.text,audioController.text);if(mounted)setState((){verified=true;status='Chave e modelos encontrados; geração de texto aprovada. Áudio será testado ao gerar.';});}catch(e){if(mounted)setState(()=>status=friendly(e));}finally{if(mounted)setState(()=>busy=false);}}
  Future<void> save({bool remove=false}) async {setState(()=>busy=true);try{await native.invokeMethod<void>('setKey',{'value':remove?'':keyController.text.trim()});if(!remove){await widget.prefs.setString('gemini_text',Gemini.clean(textController.text));await widget.prefs.setString('gemini_audio',Gemini.clean(audioController.text));await widget.prefs.setString('gemini_voice',voice);}if(mounted)Navigator.pop(context);}catch(e){if(mounted)setState(()=>status=friendly(e));}finally{if(mounted)setState(()=>busy=false);}}
  @override void dispose(){keyController.dispose();textController.dispose();audioController.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Gemini • IA'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Chave pessoal do Google AI Studio. Somente os trechos selecionados são enviados ao Google quando você solicita IA. Pode haver cobrança ou limites de uso.'),const SizedBox(height:12),TextField(controller:keyController,enabled:!busy,obscureText:!show,autocorrect:false,enableSuggestions:false,onChanged:changed,decoration:InputDecoration(labelText:'Chave API',suffixIcon:IconButton(onPressed:()=>setState(()=>show=!show),icon:Icon(show?Icons.visibility_off:Icons.visibility)))),TextButton.icon(onPressed:busy?null:(){textController.text=defaultTextModel;audioController.text=defaultAudioModel;setState(()=>verified=false);},icon:const Icon(Icons.savings_outlined),label:const Text('Usar modelos econômicos')),TextField(controller:textController,enabled:!busy,onChanged:changed,decoration:const InputDecoration(labelText:'Modelo de explicação')),TextField(controller:audioController,enabled:!busy,onChanged:changed,decoration:const InputDecoration(labelText:'Modelo de áudio (Interactions API)')),DropdownButtonFormField<String>(initialValue:['Kore','Puck','Aoede','Charon','Zephyr'].contains(voice)?voice:'Kore',decoration:const InputDecoration(labelText:'Voz'),items:[for(final v in ['Kore','Puck','Aoede','Charon','Zephyr'])DropdownMenuItem(value:v,child:Text(v))],onChanged:busy?null:(v)=>setState(()=>voice=v!)),const SizedBox(height:12),if(busy)const LinearProgressIndicator(),Text(status),TextButton.icon(onPressed:busy?null:()=>showGeminiUsage(context,widget.prefs),icon:const Icon(Icons.analytics_outlined),label:const Text('Uso e diagnóstico')),TextButton(onPressed:busy?null:()=>save(remove:true),child:const Text('Remover chave'))])),actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(context),child:const Text('Fechar')),OutlinedButton(onPressed:busy?null:test,child:const Text('Testar API')),FilledButton(onPressed:busy||!verified?null:()=>save(),child:const Text('Salvar'))]);
}
Future<void> showGeminiUsage(BuildContext context,SharedPreferences prefs)=>showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
  final rows=GeminiUsage.read(prefs);
  return AlertDialog(title:const Text('Uso e diagnóstico'),content:SizedBox(width:460,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
    const Text('Histórico local das últimas 50 operações. Não representa a cota global da conta.'),
    Text('Gerações registradas: ${rows.where((r)=>r["cached"]!=true&&r["failed"]!=true).length} • Reutilizações: ${rows.where((r)=>r["cached"]==true).length}'),
    const SizedBox(height:8),
    FutureBuilder<int>(future:() async {try{var bytes=0;await for(final f in (await audioDirectory()).list()){if(f is File&&f.path.endsWith('.wav'))bytes+=await f.length();}return bytes;}catch(_){return 0;}}(),builder:(_,snapshot)=>Text('Cache de áudio: ${((snapshot.data??0)/1048576).toStringAsFixed(1)} MB')),
    if(rows.isEmpty)const Text('Nenhuma operação registrada.'),
    for(final r in rows)...[const Divider(),Text('${r["kind"]} • ${r["cached"]==true?"Cache":r["failed"]==true?"Falha":"Concluída"}',style:const TextStyle(fontWeight:FontWeight.bold)),Text('${r["model"]} • ${r["ms"]} ms'),if(r['failure']!=null)Text('${r["failure"]}'),if(r['bytes']!=null)Text('${((r["bytes"] as num)/1024).toStringAsFixed(1)} KB'),if(r['tokens'] is Map)for(final e in (r['tokens'] as Map).entries)Text('${e.key}: ${e.value}'),Text('${r["at"]}',style:Theme.of(ctx).textTheme.bodySmall)],
    TextButton(onPressed:()async{try{await native.invokeMethod<void>('openLink',{'url':'https://aistudio.google.com/usage'});}catch(_){if(ctx.mounted)ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content:Text('Não foi possível abrir o AI Studio.')));}},child:const Text('Consultar uso no Google AI Studio')),
  ]))),actions:[TextButton(onPressed:()async{await prefs.remove('gemini_usage_v1');if(ctx.mounted)refresh((){});},child:const Text('Limpar histórico')),FilledButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Fechar'))]);
}));

Future<void> passageAI(BuildContext context,SharedPreferences prefs,String label,String text,{required FlutterTts tts})=>showDialog<void>(context:context,builder:(_)=>PassageAI(prefs:prefs,label:label,text:text,tts:tts));
class PassageAI extends StatefulWidget {
  final SharedPreferences prefs;final String label,text;final FlutterTts tts;
  const PassageAI({super.key,required this.prefs,required this.label,required this.text,required this.tts});
  @override State<PassageAI> createState()=>_PassageAIState();
}
class _PassageAIState extends State<PassageAI> {
  bool busy=true,listening=false;String? answer,error;FlutterTts get tts=>widget.tts;int voiceEpoch=0;
  @override void initState(){super.initState();unawaited(run());}
  Future<void> run() async {setState((){busy=true;error=null;});try{final a=await Gemini(widget.prefs).explain(widget.label,widget.text);if(mounted)setState(()=>answer=a);}catch(e){if(mounted)setState(()=>error=friendly(e));}finally{if(mounted)setState(()=>busy=false);}}
  Future<void> listen() async {
    final epoch=++voiceEpoch;
    if(listening){setState(()=>listening=false);await tts.stop();return;}
    setState(()=>listening=true);
    try{await tts.setLanguage('pt-BR');await tts.awaitSpeakCompletion(true);if(mounted&&epoch==voiceEpoch)await tts.speak(explanationPlainText(answer!));}
    catch(_){if(mounted&&epoch==voiceEpoch)setState(()=>error='Voz offline indisponível.');}
    finally{if(mounted&&epoch==voiceEpoch)setState(()=>listening=false);}
  }
  @override void dispose(){voiceEpoch++;unawaited(tts.stop());super.dispose();}
  @override Widget build(BuildContext context){
    final theme=Theme.of(context);
    final colors=theme.colorScheme;
    return Dialog(
      insetPadding:const EdgeInsets.symmetric(horizontal:12,vertical:16),
      constraints:const BoxConstraints(maxWidth:560),
      clipBehavior:Clip.antiAlias,
      child: ConstrainedBox(
        constraints:BoxConstraints(maxHeight:MediaQuery.sizeOf(context).height*.85),
        child:Column(mainAxisSize:MainAxisSize.min,children:[
          Padding(padding:const EdgeInsets.fromLTRB(14,14,14,10),child:Row(children:[
            Icon(Icons.auto_awesome,color:colors.primary,size:24),const SizedBox(width:10),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('Explicação Gemini',style:theme.textTheme.titleLarge),
              const SizedBox(height:2),Text(widget.label,style:theme.textTheme.bodySmall),
            ])),
          ])),
          const Divider(height:1),
          Flexible(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(14,10,14,12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
            if(busy)...[const LinearProgressIndicator(minHeight:3),const SizedBox(height:10),const Text('Preparando explicação…')],
            if(error!=null)...[Text(error!,style:TextStyle(color:colors.error)),if(!busy&&answer==null)Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:run,icon:const Icon(Icons.refresh),label:const Text('Tentar novamente')))],
            if(answer!=null)...[ExplanationContent(text:answer!),const SizedBox(height:6),Text('Gerado por IA. Confira com o texto bíblico.',style:theme.textTheme.bodySmall?.copyWith(color:colors.onSurfaceVariant))],
          ]))),
          const Divider(height:1),
          Padding(padding:const EdgeInsets.fromLTRB(8,4,10,6),child:LayoutBuilder(builder:(ctx,constraints){
            final tools=<Widget>[
              if(answer!=null)...[
                IconButton(tooltip:'Copiar explicação',onPressed:()async{await Clipboard.setData(ClipboardData(text:explanationPlainText(answer!)));if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Explicação copiada.')));},icon:const Icon(Icons.copy_outlined)),
                IconButton(tooltip:'Compartilhar explicação',onPressed:()async{try{await native.invokeMethod<void>('shareText',{'text':'${widget.label}\n${explanationPlainText(answer!)}'});}catch(e){if(mounted)setState(()=>error=friendly(e));}},icon:const Icon(Icons.share_outlined)),
                IconButton(tooltip:listening?'Parar leitura':'Ouvir explicação offline',onPressed:listen,icon:Icon(listening?Icons.stop:Icons.volume_up_outlined)),
              ],
            ];
            final close=FilledButton(onPressed:()=>Navigator.pop(context),child:const Text('Fechar'));
            if(constraints.maxWidth<260||MediaQuery.textScalerOf(context).scale(14)>20){
              return Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[if(tools.isNotEmpty)Wrap(alignment:WrapAlignment.center,children:tools),close]);
            }
            return Row(children:[...tools,const Spacer(),close]);
          })),
        ]),
      ),
    );
  }
}

class ReleaseUpdate {final String tag,url,name,notes;final int code,size;final String? digest;const ReleaseUpdate(this.tag,this.url,this.name,this.notes,this.code,this.size,{this.digest});}
ReleaseUpdate? chooseRelease(List releases,int installed,List<String> abis,String repo){
  ReleaseUpdate? best;final tagPattern=RegExp(r'^v\d+\.\d+\.\d+(?:-[A-Za-z0-9.]+)?-(\d+)-(\d+)$');
  for(final r in releases){if(r is! Map||r['draft']==true)continue;final tag=r['tag_name'];if(tag is! String)continue;final match=tagPattern.firstMatch(tag);if(match==null)continue;final code=int.tryParse(match.group(1)!)??0;if(code<=installed||(best!=null&&code<=best.code))continue;
    final assets=(r['assets'] as List? ?? []).whereType<Map>();
    for(final abi in [...abis.where((a)=>['arm64-v8a','armeabi-v7a','x86_64'].contains(a)),'universal']){
      final name='UaiBiblia-$tag-$abi.apk';final candidates=assets.where((a)=>a['name']==name&&a['state']=='uploaded');if(candidates.isEmpty)continue;final a=candidates.first;final url=a['browser_download_url'];final size=a['size'];if(url is! String||size is! int||size<=0||size>250*1024*1024)continue;
      if(url!='https://github.com/$repo/releases/download/$tag/$name')continue;
      best=ReleaseUpdate(tag,url,name,r['body']?.toString()??'',code,size,digest:a['digest'] is String && RegExp(r'^sha256:[a-fA-F0-9]{64}$').hasMatch(a['digest'] as String)?a['digest'] as String:null);break;
    }
  }return best;
}
