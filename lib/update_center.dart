import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'online.dart';
import 'explanation_format.dart';
import 'release_notes.dart';

String mb(int bytes)=>'${(bytes/1048576).toStringAsFixed(1)} MB';
bool validRange(String? value,int offset,int size)=>value=='bytes $offset-${size-1}/$size';

class UpdateManager extends ChangeNotifier {
  UpdateManager(this.prefs);
  final SharedPreferences prefs;
  ReleaseUpdate? release;
  int installed=0, received=0;
  String installedName='—', status='Nenhuma verificação realizada.';
  List<String> abis=[];
  DateTime? lastCheck;
  bool checking=false, downloading=false, ready=false, installing=false, cleaning=false, initialized=false, validating=false;
  bool _pause=false, _closed=false;
  String? _autoHold;
  HttpClient? _client;
  Directory? _dir;
  double speed=0;
  bool get autoCheck=>prefs.getBool('auto_updates')??true;
  bool get autoDownload=>prefs.getBool('auto_download_updates')??false;
  int get interval=>prefs.getInt('update_interval_hours')??6;
  bool get busy=>checking||downloading||installing||cleaning;
  double get progress=>release==null?0:(received/release!.size).clamp(0.0,1.0).toDouble();
  File _part(ReleaseUpdate r)=>File('${_dir!.path}/${r.name}.part');
  File _apk(ReleaseUpdate r)=>File('${_dir!.path}/${r.name}');
  void _emit(){if(!_closed)notifyListeners();}
  Future<void> init() async {
    if(initialized||busy||_closed)return;
    checking=true;_emit();
    try {
      final device=await native.invokeMapMethod<String,dynamic>('device');
      if(device==null)throw Exception('Informações do Android indisponíveis.');
      installed=device['code'] as int; installedName=device['version']?.toString()??'—';
      abis=List<String>.from(device['abis'] as List);
      _dir=Directory('${(await getApplicationSupportDirectory()).path}/updates');await _dir!.create(recursive:true);
      lastCheck=DateTime.tryParse(prefs.getString('update_last_check')??'');
      _autoHold=prefs.getString('update_auto_hold');
      final cached=prefs.getString('update_release');
      if(cached!=null){try{release=chooseRelease(jsonDecode(cached) as List,installed,abis,updateRepo);}catch(_){await prefs.remove('update_release');}}
      await _cleanupOld();await _restoreFile();
      if(release==null&&lastCheck!=null)status='Nenhuma atualização em cache. Verifique novamente.';
      initialized=true;
    }catch(e){status=friendly(e);}
    finally{checking=false;_emit();}
  }
  Future<void> _rememberNotes(ReleaseUpdate r) async {
    final versionMatch=RegExp(r'^v(.+)-\d+-\d+$').firstMatch(r.tag);
    if(versionMatch!=null){try{await prefs.setString('al_core_release_notes',jsonEncode({'code':r.code,'version':versionMatch.group(1),'notes':r.notes}));}catch(_){/* optional metadata must not block installation */}}
  }
  Future<void> _cleanupOld() async {
    if(_dir==null)return;
    await for(final f in _dir!.list()){
      if(f is File && (f.path.endsWith('.apk')||f.path.endsWith('.part')) && (release==null|| (f.path!=_apk(release!).path && f.path!=_part(release!).path)))await f.delete();
    }
  }
  Future<void> _verify(ReleaseUpdate r,File file)=>native.invokeMethod<void>('verifyUpdate',{'path':file.path,'code':r.code,'digest':r.digest});
  Future<void> _restoreFile() async {
    received=0;ready=false;final r=release;if(r==null)return;
    final apk=_apk(r),part=_part(r);
    if(await apk.exists()){
      try{if(await apk.length()!=r.size)throw Exception('Tamanho incorreto');await _verify(r,apk);received=r.size;ready=true;status='APK verificado. Pronto para instalar.';return;}
      catch(_){await apk.delete();}
    }
    if(await part.exists()){received=await part.length();if(received>r.size){await part.delete();received=0;}}
    status=received>0?'Download pausado. Continue quando quiser.':'Atualização disponível.';
  }
  Future<void> setAutoCheck(bool value) async {await prefs.setBool('auto_updates',value);_emit();}
  Future<void> setAutoDownload(bool value) async {await prefs.setBool('auto_download_updates',value);_emit();if(value&&autoCheck&&release!=null&&!busy&&!ready&&_autoHold!=release!.tag)await download(automatic:true);}
  Future<void> setInterval(int value) async {await prefs.setInt('update_interval_hours',value);_emit();}
  Future<void> check({bool manual=false}) async {
    if(busy||_closed||!initialized)return;
    if(!manual&&(!autoCheck|| (lastCheck!=null&&DateTime.now().difference(lastCheck!)<Duration(hours:interval))))return;
    checking=true;status='Consultando GitHub…';_emit();
    bool success=false;
    try{
      if(!RegExp(r'^[\w.-]+/[\w.-]+$').hasMatch(updateRepo))throw Exception('Repositório não configurado nesta compilação.');
      final data=await requestJson(Uri.https('api.github.com','/repos/$updateRepo/releases',{'per_page':'30'})) as List;
      final next=chooseRelease(data,installed,abis,updateRepo);
      // Keep only the selected, validated release metadata on disk.
      if(next!=null){await prefs.setString('update_release',jsonEncode(data.where((r)=>r is Map&&r['tag_name']==next.tag).toList()));}else{await prefs.remove('update_release');}
      release=next;lastCheck=DateTime.now();await prefs.setString('update_last_check',lastCheck!.toIso8601String());
      await _cleanupOld();await _restoreFile();
      if(next==null)status='Você está na versão mais recente disponível.';
      success=true;
    }catch(e){status='Falha na verificação: ${friendly(e)}';}
    finally{checking=false;_emit();}
    if(success&&!manual&&autoDownload&&release!=null&&!ready&&!_closed&&_autoHold!=release!.tag)await download(automatic:true);
  }
  Future<void> download({bool automatic=false}) async {
    final r=release;if(r==null||busy||ready||_closed||_dir==null||(automatic&&_autoHold==r.tag))return;
    downloading=true;_pause=false;speed=0;status='Iniciando download…';_emit();
    final client=HttpClient()..connectionTimeout=const Duration(seconds:20)..autoUncompress=false;
    _client=client;final part=_part(r);final apk=_apk(r);
    try{
      if(!automatic){_autoHold=null;await prefs.remove('update_auto_hold');}
      int offset=await part.exists()?await part.length():0;
      if(offset>r.size){await part.delete();offset=0;}
      received=offset;
      if(offset<r.size){
        final req=await client.getUrl(Uri.parse(r.url));req.headers.set('Accept-Encoding','identity');
        if(offset>0)req.headers.set('Range','bytes=$offset-');
        final res=await req.close().timeout(const Duration(seconds:45));
        if(res.statusCode==200){offset=0;received=0;}
        else if(res.statusCode!=206||!validRange(res.headers.value('content-range'),offset,r.size))throw Exception('Resposta de download inválida (HTTP ${res.statusCode}).');
        if(res.contentLength>=0&&res.contentLength!=r.size-offset)throw Exception('Tamanho de resposta inesperado.');
        if(_pause)return;
        final sink=await part.open(mode:offset==0?FileMode.write:FileMode.append);
        final watch=Stopwatch()..start();int sampled=received;
        try{
          await for(final chunk in res.timeout(const Duration(seconds:45))){
            if(_pause)break;
            if(received+chunk.length>r.size)throw Exception('APK maior que o esperado.');
            await sink.writeFrom(chunk);received+=chunk.length;
            if(watch.elapsedMilliseconds>=400){speed=(received-sampled)*1000/watch.elapsedMilliseconds;sampled=received;watch.reset();status='Baixando…';_emit();}
          }
          await sink.flush();
        }finally{await sink.close();}
      }
      if(_pause)return;
      if(received!=r.size)throw Exception('Download incompleto.');
      validating=true;status='Validando APK…';_emit();
      await part.rename(apk.path);
      try{await _verify(r,apk);}catch(e){await apk.delete();received=0;rethrow;}
      await _rememberNotes(r);ready=true;status='APK verificado. Pronto para instalar.';
    }catch(e){if(!_pause)status='Download interrompido: ${friendly(e)}';}
    finally{client.close(force:true);_client=null;downloading=false;validating=false;speed=0;if(_pause&&!ready)status='Download pausado.';_emit();}
  }
  void pause(){if(!downloading||ready||validating)return;_pause=true;_autoHold=release?.tag;if(_autoHold!=null)unawaited(prefs.setString('update_auto_hold',_autoHold!));_client?.close(force:true);status='Pausando…';_emit();}
  Future<void> discard() async {
    final r=release;if(r==null||busy)return;cleaning=true;_emit();
    try{_autoHold=r.tag;await prefs.setString('update_auto_hold',r.tag);for(final f in [_apk(r),_part(r)]){if(await f.exists())await f.delete();}received=0;ready=false;status='Download removido.';}catch(e){status=friendly(e);}finally{cleaning=false;_emit();}
  }
  Future<void> install() async {
    final r=release;if(r==null||!ready||busy)return;installing=true;_emit();
    try{await _rememberNotes(r);final file=_apk(r);final result=await native.invokeMethod<String>('install',{'path':file.path,'code':r.code,'digest':r.digest});status=result=='permission'?'Autorize esta fonte no Android e toque em Instalar novamente.':'Confirme a instalação na tela do Android.';}
    catch(e){try{await _restoreFile();}catch(_){ready=false;}status='Falha na instalação: ${friendly(e)}';}
    finally{installing=false;_emit();}
  }
  @override void dispose(){_closed=true;_pause=true;_client?.close(force:true);super.dispose();}
}

class UpdateCenter extends StatelessWidget {
  const UpdateCenter({super.key,required this.manager});
  final UpdateManager manager;
  String date(DateTime? d)=>d==null?'Nunca': '${d.day.toString().padLeft(2,'0')}/${d.month.toString().padLeft(2,'0')}/${d.year} às ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Central de atualizações')),body:ListenableBuilder(listenable:manager,builder:(context,child){
    final m=manager,r=m.release;final theme=Theme.of(context);
    return ListView(padding:const EdgeInsets.all(12),children:[
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Icon(m.ready?Icons.verified_outlined:Icons.system_update_alt,color:theme.colorScheme.primary,size:34),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Uai Bíblia ${m.installedName}',style:theme.textTheme.titleMedium),Text('Build ${m.installed} • ${m.abis.isEmpty?"—":m.abis.first}')]))]),
        const SizedBox(height:12),Text(m.status),const SizedBox(height:6),Text('Última consulta bem-sucedida: ${date(m.lastCheck)}',style:theme.textTheme.bodySmall),
        if(m.checking)const LinearProgressIndicator(),const SizedBox(height:10),
        SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:m.busy?null:() async {if(!m.initialized)await m.init();await m.check(manual:true);},icon:const Icon(Icons.refresh),label:const Text('Verificar agora'))),
      ]))),
      if(r!=null)Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Versão disponível',style:theme.textTheme.titleMedium),Text(r.tag),Text('${r.name.substring('UaiBiblia-${r.tag}-'.length).replaceFirst('.apk','')} • ${mb(r.size)}'),
        const SizedBox(height:10),LinearProgressIndicator(value:m.progress),const SizedBox(height:6),
        Row(children:[Expanded(child:Text('${mb(m.received)} / ${mb(r.size)}')),Text('${(m.progress*100).floor()}%')]),
        if(m.downloading&&m.speed>0)Text('${(m.speed/1024).toStringAsFixed(0)} KB/s • ~${((r.size-m.received)/m.speed).ceil()} s restantes'),
        const SizedBox(height:10),Row(children:[Expanded(child:FilledButton.icon(onPressed:m.validating?null:m.downloading?m.pause:m.busy?null:m.ready?m.install:()=>m.download(),icon:Icon(m.downloading?Icons.pause:m.ready?Icons.install_mobile:Icons.download),label:Text(m.validating?'Validando':m.downloading?'Pausar':m.ready?'Instalar':m.received>0?'Continuar':'Baixar'))),if(m.received>0&&!m.downloading)IconButton(onPressed:m.busy?null:()async{final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Remover download?'),content:const Text('O arquivo será apagado. A versão instalada e seus dados serão preservados.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Remover'))]));if(yes==true)await m.discard();},icon:const Icon(Icons.delete_outline),tooltip:'Remover download')]),
        ExpansionTile(tilePadding:EdgeInsets.zero,title:const Text('Notas da versão'),children:[ExplanationContent(text:currentReleaseNotes(r.notes))]),
      ]))),
      const SizedBox(height:8),Text('Preferências',style:theme.textTheme.titleMedium),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Verificar automaticamente'),subtitle:const Text('Ao abrir ou retornar ao aplicativo'),value:m.autoCheck,onChanged:m.setAutoCheck),
      ListTile(contentPadding:EdgeInsets.zero,title:const Text('Intervalo de verificação'),trailing:DropdownButton<int>(value:[1,6,12,24].contains(m.interval)?m.interval:6,items:[for(final h in [1,6,12,24])DropdownMenuItem(value:h,child:Text('$h h'))],onChanged:m.autoCheck?(v){if(v!=null)m.setInterval(v);}:null)),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Baixar automaticamente'),subtitle:const Text('Usa a conexão disponível; instalação sempre manual.'),value:m.autoDownload,onChanged:m.autoCheck?m.setAutoDownload:null),
      const Divider(),Text('Origem: GitHub • ${updateRepo.isEmpty?"Não configurado":updateRepo}',style:theme.textTheme.bodySmall),
      const SizedBox(height:6),const Text('Os downloads podem continuar ao sair desta tela. Se o Android encerrar o aplicativo, retome o arquivo parcial ao reabrir. O servidor pode exigir reiniciar o download.'),
    ]);
  }));
}
