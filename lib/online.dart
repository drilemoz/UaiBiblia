import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
String friendly(Object e)=>e is SocketException?'Sem conexão com a internet.':e is TimeoutException?'Tempo de resposta excedido.':e.toString();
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
    final data=await requestJson(Uri.https('generativelanguage.googleapis.com','/v1beta/models/$selected:generateContent'),key:k,body:{'generationConfig':explanationConfig(selected),'contents':[{'parts':[{'text':'Explique em português brasileiro a passagem abaixo. Separe significado textual, contexto histórico quando conhecido e possíveis interpretações religiosas, sem afirmar uma tradição como única verdade. Não invente fontes. Seja claro e conciso.\nReferência: $reference\nTexto: $text'}]}]});
    final candidates=data['candidates'] as List? ?? [];
    final parts=candidates.isEmpty?<dynamic>[]:(candidates.first['content']?['parts'] as List? ?? []);
    final answer=parts.whereType<Map>().where((p)=>p['thought']!=true).map((p)=>p['text']??'').join('\n').trim();if(answer.isEmpty)throw Exception('O Gemini não retornou uma explicação.');return answer;
  }
  Future<File> audio(String text) async {
    final k=await key;if(k.isEmpty)throw Exception('Configure a chave Gemini nos ajustes.');
    if(text.length>12000)throw Exception('Selecione um trecho menor para gerar o áudio.');
    final data=await requestJson(Uri.https('generativelanguage.googleapis.com','/v1beta/interactions'),key:k,body:{'model':clean(audioModel),'input':[{'type':'user_input','content':[{'type':'text','text':text,'annotations':[{'type':'speech_metadata','style':'Leia exatamente o texto em português brasileiro, de forma calma, clara e natural, sem acrescentar palavras.'}]}]}],'response_format':{'type':'audio','mime_type':'audio/wav'},'generation_config':{'speech_config':[{'voice':voice}]}});
    String? encoded;for(final step in (data['steps'] as List? ?? [])){if(step is Map&&step['type']=='model_output'){for(final part in (step['content'] as List? ?? [])){if(part is Map&&part['type']=='audio'&&part['data'] is String)encoded=part['data'] as String;}}}
    if(encoded==null)throw Exception('O Gemini não retornou áudio.');final bytes=base64Decode(encoded);
    if(bytes.length<44||ascii.decode(bytes.sublist(0,4),allowInvalid:true)!='RIFF'||ascii.decode(bytes.sublist(8,12),allowInvalid:true)!='WAVE')throw Exception('Formato de áudio não suportado.');
    final dir=Directory('${(await getTemporaryDirectory()).path}/audio');await dir.create(recursive:true);
    // Keep only the latest generated clip, with a unique name to avoid replacing a playing file.
    for(final f in dir.listSync()){if(f is File&&f.path.endsWith('.wav')){try{await f.delete();}catch(_){}}}
    final file=File('${dir.path}/${DateTime.now().millisecondsSinceEpoch}.wav');await file.writeAsBytes(bytes,flush:true);return file;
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
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Gemini • IA'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Chave pessoal do Google AI Studio. Somente os trechos selecionados são enviados ao Google quando você solicita IA. Pode haver cobrança ou limites de uso.'),const SizedBox(height:12),TextField(controller:keyController,enabled:!busy,obscureText:!show,autocorrect:false,enableSuggestions:false,onChanged:changed,decoration:InputDecoration(labelText:'Chave API',suffixIcon:IconButton(onPressed:()=>setState(()=>show=!show),icon:Icon(show?Icons.visibility_off:Icons.visibility)))),TextButton.icon(onPressed:busy?null:(){textController.text=defaultTextModel;audioController.text=defaultAudioModel;setState(()=>verified=false);},icon:const Icon(Icons.savings_outlined),label:const Text('Usar modelos econômicos')),TextField(controller:textController,enabled:!busy,onChanged:changed,decoration:const InputDecoration(labelText:'Modelo de explicação')),TextField(controller:audioController,enabled:!busy,onChanged:changed,decoration:const InputDecoration(labelText:'Modelo de áudio (Interactions API)')),DropdownButtonFormField<String>(initialValue:['Kore','Puck','Aoede','Charon','Zephyr'].contains(voice)?voice:'Kore',decoration:const InputDecoration(labelText:'Voz'),items:[for(final v in ['Kore','Puck','Aoede','Charon','Zephyr'])DropdownMenuItem(value:v,child:Text(v))],onChanged:busy?null:(v)=>setState(()=>voice=v!)),const SizedBox(height:12),if(busy)const LinearProgressIndicator(),Text(status),TextButton(onPressed:busy?null:()=>save(remove:true),child:const Text('Remover chave'))])),actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(context),child:const Text('Fechar')),OutlinedButton(onPressed:busy?null:test,child:const Text('Testar API')),FilledButton(onPressed:busy||!verified?null:()=>save(),child:const Text('Salvar'))]);
}
Future<void> passageAI(BuildContext context,SharedPreferences prefs,String label,String text,{required bool audio})=>showDialog<void>(context:context,barrierDismissible:false,builder:(_)=>PassageAI(prefs:prefs,label:label,text:text,audio:audio));
class PassageAI extends StatefulWidget{final SharedPreferences prefs;final String label,text;final bool audio;const PassageAI({super.key,required this.prefs,required this.label,required this.text,required this.audio});@override State<PassageAI> createState()=>_PassageAIState();}
class _PassageAIState extends State<PassageAI>{bool busy=true;String? answer,error;File? file;@override void initState(){super.initState();run();}
  Future<void> run() async {setState((){busy=true;error=null;});try{final g=Gemini(widget.prefs);if(widget.audio){final f=await g.audio(widget.text);if(mounted)setState(()=>file=f);}else{final a=await g.explain(widget.label,widget.text);if(mounted)setState(()=>answer=a);}}catch(e){if(mounted)setState(()=>error=friendly(e));}finally{if(mounted)setState(()=>busy=false);}}
  Future<void> play() async {try{await native.invokeMethod<void>('play',{'path':file!.path});}catch(e){if(mounted)setState(()=>error=friendly(e));}}
  @override void dispose(){if(widget.audio)unawaited(native.invokeMethod<void>('stop'));super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:Text(widget.audio?'Áudio Gemini':'Explicação Gemini'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(widget.label,style:const TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:10),if(busy)...[const LinearProgressIndicator(),const Text('Gerando…')],if(error!=null)Text(error!),if(answer!=null)...[SelectableText(answer!),const SizedBox(height:12),const Text('Conteúdo gerado por IA. Pode conter erros; confira com o texto bíblico.')],if(file!=null)...[const Text('Áudio gerado. Confira a fidelidade ao trecho original.'),Row(children:[IconButton(onPressed:play,icon:const Icon(Icons.play_arrow),tooltip:'Reproduzir'),IconButton(onPressed:()=>native.invokeMethod<void>('stop'),icon:const Icon(Icons.stop),tooltip:'Parar'),IconButton(onPressed:()async{try{await native.invokeMethod<void>('shareAudio',{'path':file!.path});}catch(e){if(mounted)setState(()=>error=friendly(e));}},icon:const Icon(Icons.share),tooltip:'Compartilhar WAV')])]])),actions:[if(answer!=null)TextButton(onPressed:()=>Clipboard.setData(ClipboardData(text:answer!)),child:const Text('Copiar')),if(error!=null&&!busy&&file==null)TextButton(onPressed:run,child:const Text('Tentar novamente')),TextButton(onPressed:busy?null:()=>Navigator.pop(context),child:const Text('Fechar'))]);}

class ReleaseUpdate {final String tag,url,name,notes;final int code,size;const ReleaseUpdate(this.tag,this.url,this.name,this.notes,this.code,this.size);}
ReleaseUpdate? chooseRelease(List releases,int installed,List<String> abis,String repo){
  ReleaseUpdate? best;final tagPattern=RegExp(r'^v\d+\.\d+\.\d+(?:-[A-Za-z0-9.]+)?-(\d+)-(\d+)$');
  for(final r in releases){if(r is! Map||r['draft']==true)continue;final tag=r['tag_name'];if(tag is! String)continue;final match=tagPattern.firstMatch(tag);if(match==null)continue;final code=int.tryParse(match.group(1)!)??0;if(code<=installed||(best!=null&&code<=best.code))continue;
    final assets=(r['assets'] as List? ?? []).whereType<Map>();
    for(final abi in [...abis.where((a)=>['arm64-v8a','armeabi-v7a','x86_64'].contains(a)),'universal']){
      final name='UaiBiblia-$tag-$abi.apk';final candidates=assets.where((a)=>a['name']==name&&a['state']=='uploaded');if(candidates.isEmpty)continue;final a=candidates.first;final url=a['browser_download_url'];final size=a['size'];if(url is! String||size is! int||size<=0||size>250*1024*1024)continue;
      if(url!='https://github.com/$repo/releases/download/$tag/$name')continue;
      best=ReleaseUpdate(tag,url,name,r['body']?.toString()??'',code,size);break;
    }
  }return best;
}
Future<ReleaseUpdate?> findUpdate() async {if(!RegExp(r'^[\w.-]+/[\w.-]+$').hasMatch(updateRepo))throw Exception('Repositório não configurado nesta compilação.');final device=await native.invokeMapMethod<String,dynamic>('device');if(device==null)throw Exception('Informações do Android indisponíveis.');final data=await requestJson(Uri.https('api.github.com','/repos/$updateRepo/releases',{'per_page':'30'}));return chooseRelease(data as List,device['code'] as int,List<String>.from(device['abis'] as List),updateRepo);}
Future<void> showUpdate(BuildContext context,ReleaseUpdate release)=>showDialog<void>(context:context,barrierDismissible:false,builder:(_)=>UpdateDialog(release:release));
class UpdateDialog extends StatefulWidget{final ReleaseUpdate release;const UpdateDialog({super.key,required this.release});@override State<UpdateDialog> createState()=>_UpdateDialogState();}
class _UpdateDialogState extends State<UpdateDialog>{bool busy=false;double progress=0;String? error;File? file;
  Future<void> install() async {setState((){busy=true;error=null;});final client=HttpClient()..connectionTimeout=const Duration(seconds:20);File? temp;try{final r=widget.release;if(file==null||!await file!.exists()){
      final dir=Directory('${(await getTemporaryDirectory()).path}/updates');await dir.create(recursive:true);for(final f in dir.listSync()){if(f is File){try{await f.delete();}catch(_){}}}
      temp=File('${dir.path}/${r.name}.part');final req=await client.getUrl(Uri.parse(r.url));final res=await req.close().timeout(const Duration(seconds:45));if(res.statusCode!=200)throw Exception('Download HTTP ${res.statusCode}');final sink=temp.openWrite();int total=0;try{await for(final chunk in res.timeout(const Duration(seconds:45))){total+=chunk.length;if(total>r.size)throw Exception('Tamanho do APK inválido.');sink.add(chunk);if(mounted)setState(()=>progress=total/r.size);}await sink.flush();}finally{await sink.close();}if(total!=r.size)throw Exception('Download incompleto.');file=await temp.rename('${dir.path}/${r.name}');}
      final result=await native.invokeMethod<String>('install',{'path':file!.path});if(mounted)setState(()=>error=result=='permission'?'Autorize a instalação desta fonte no Android, volte e toque em Instalar novamente.':'Confirme a instalação na tela do Android.');
    }catch(e){if(mounted)setState(()=>error=friendly(e));}finally{client.close(force:true);if(temp!=null&&await temp.exists())await temp.delete();if(mounted)setState(()=>busy=false);}}
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Atualização disponível'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(widget.release.tag,style:const TextStyle(fontWeight:FontWeight.bold)),Text('${widget.release.name}\n${(widget.release.size/1048576).toStringAsFixed(1)} MB'),const SizedBox(height:8),Text(widget.release.notes,maxLines:8,overflow:TextOverflow.ellipsis),if(busy)...[LinearProgressIndicator(value:progress==0?null:progress),Text('${(progress*100).round()}%')],if(error!=null)Text(error!)])),actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(context),child:const Text('Depois')),FilledButton(onPressed:busy?null:install,child:Text(file==null?'Baixar e instalar':'Instalar novamente'))]);}
