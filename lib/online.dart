import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'gemini_ui.dart';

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
class ApiFailure implements Exception {
  final int code;
  final int? retrySeconds;
  const ApiFailure(this.code, {this.retrySeconds});
  bool get quota => code == 429 || code == 402;
  String get message => switch(code) {
    400 => 'Solicitação rejeitada. Confira a chave e o modelo escolhido.',
    401 || 403 => 'Chave inválida ou acesso não autorizado para esta conta.',
    402 => 'Créditos ou pagamento indisponíveis. Confira o faturamento no AI Studio.',
    404 => 'Modelo ou recurso indisponível.',
    429 => 'Limite de uso atingido (HTTP 429). Confira a cota do projeto no AI Studio.',
    500 || 502 || 503 || 504 => 'Serviço temporariamente indisponível. Tente mais tarde.',
    _ => 'Falha HTTP $code.',
  };
  @override String toString() => message;
  factory ApiFailure.fromResponse(int code, String? header, dynamic body) {
    int? seconds = int.tryParse(header ?? '');
    if (body is Map && body['error'] is Map) {
      final details = body['error']['details'];
      if (details is List) {
        for (final d in details.whereType<Map>()) {
          final delay = d['retryDelay'];
          if (delay is String && delay.endsWith('s')) {
            final n = double.tryParse(delay.substring(0, delay.length - 1));
            if (n != null && n.isFinite && n >= 0 && n <= 86400) {
              final rounded = n.ceil();
              if (seconds == null || rounded > seconds) seconds = rounded;
            }
          }
        }
      }
    }
    return ApiFailure(code, retrySeconds: seconds != null && seconds > 0 && seconds <= 86400 ? seconds : null);
  }
}
String friendly(Object e)=>e is SocketException?'Sem conexão com a internet.':e is TimeoutException?'Tempo de resposta excedido.':e is ApiFailure?e.message:e is PlatformException?'Falha no Android: ${e.message ?? e.code}':e.toString().replaceFirst('Exception: ', '');
Future<dynamic> requestJson(Uri uri,{String? key,Map<String,dynamic>? body}) async {
  final client=HttpClient()..connectionTimeout=const Duration(seconds:20);
  try {
    final req=await (body==null?client.getUrl(uri):client.postUrl(uri));
    req.headers.set('Accept','application/json');req.headers.set('User-Agent','UaiBiblia/0.1');
    if(key!=null){req.followRedirects=false;req.headers.set('x-goog-api-key',key);}
    if(body!=null){req.headers.contentType=ContentType.json;req.write(jsonEncode(body));}
    final res=await req.close().timeout(const Duration(minutes:3));
    final data=BytesBuilder(copy:false);await for(final chunk in res.timeout(const Duration(seconds:45))){data.add(chunk);if(data.length>32*1024*1024)throw Exception('Resposta muito grande.');}
    if(res.statusCode<200||res.statusCode>=300){
      dynamic payload;
      try { payload=jsonDecode(utf8.decode(data.takeBytes())); } catch (_) {}
      throw ApiFailure.fromResponse(res.statusCode,res.headers.value('retry-after'),payload);
    }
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
  Future<String> explain(String reference,String text,{String? apiKey,String? model,void Function(Map)? onUsage}) async {
    final k=apiKey??await key;if(k.isEmpty)throw Exception('Configure a chave Gemini nos ajustes.');
    final selected=clean(model??textModel);
    final data=await requestJson(Uri.https('generativelanguage.googleapis.com','/v1beta/models/$selected:generateContent'),key:k,body:{'generationConfig':explanationConfig(selected),'contents':[{'parts':[{'text':'Explique em português brasileiro a passagem abaixo. Separe significado textual, contexto histórico quando conhecido e possíveis interpretações religiosas, sem afirmar uma tradição como única verdade. Não invente fontes. Seja claro e conciso. Use parágrafos curtos e títulos em linhas separadas, sem tabelas nem sintaxe Markdown.\nReferência: $reference\nTexto: $text'}]}]});
    if(data['usageMetadata'] is Map)onUsage?.call(data['usageMetadata'] as Map);
    final candidates=data['candidates'] as List? ?? [];
    final parts=candidates.isEmpty?<dynamic>[]:(candidates.first['content']?['parts'] as List? ?? []);
    final answer=parts.whereType<Map>().where((p)=>p['thought']!=true).map((p)=>p['text']??'').join('\n').trim();if(answer.isEmpty)throw Exception('O Gemini não retornou uma explicação.');return answer;
  }
  Future<File> audio(String text,{String? apiKey,String? model,String? selectedVoice,void Function(Map)? onUsage}) async {
    final k=apiKey??await key;if(k.isEmpty)throw Exception('Configure a chave Gemini nos ajustes.');
    if(text.length>12000)throw Exception('Selecione um trecho menor para gerar o áudio.');
    final data=await requestJson(Uri.https('generativelanguage.googleapis.com','/v1beta/interactions'),key:k,body:{'model':clean(model??audioModel),'input':[{'type':'user_input','content':[{'type':'text','text':text,'annotations':[{'type':'speech_metadata','style':'Leia exatamente o texto em português brasileiro, de forma calma, clara e natural, sem acrescentar palavras.'}]}]}],'response_format':{'type':'audio','mime_type':'audio/wav'},'generation_config':{'speech_config':[{'voice':selectedVoice??voice}]}});
    if(data['usage'] is Map)onUsage?.call(data['usage'] as Map);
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
