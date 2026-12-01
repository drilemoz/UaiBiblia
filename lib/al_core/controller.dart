import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';

typedef FetchConfig = Future<String> Function(Uri uri);
Future<String> fetchConfig(Uri uri) async {
  final client=HttpClient()..connectionTimeout=const Duration(seconds:8);
  try {
    return await (() async {
      final request=await client.getUrl(uri);request.followRedirects=false;
      request.headers.set('Accept','application/json');
      final response=await request.close();
      if(response.statusCode!=200)throw const HttpException('Configuração indisponível');
      final bytes=<int>[];
      await for(final chunk in response){bytes.addAll(chunk);if(bytes.length>524288)throw const FormatException('Limite de configuração excedido');}
      return utf8.decode(bytes);
    })().timeout(const Duration(seconds:15));
  } finally {client.close(force:true);}
}
class CoreNotice {
  const CoreNotice(this.kind,{this.previous='',this.notes='',this.announcement});
  final String kind,previous,notes;
  final Map<String,dynamic>? announcement;
}
class CoreController extends ChangeNotifier {
  CoreController(this.prefs,{required this.version,required this.build,required this.abis,required this.existingInstall,this.url=endpoint,this.fetch=fetchConfig,this.releaseNotes=''}) {
    try{config=CoreConfig.parse(prefs.getString('al_core_cache')??'');}catch(_){config=CoreConfig.local();}
  }
  final SharedPreferences prefs;
  final String version,url,releaseNotes;
  final int build;
  final List<String> abis;
  final bool existingInstall;
  final FetchConfig fetch;
  late CoreConfig config;
  bool refreshing=false,_disposed=false;
  String status='Informações locais disponíveis.';
  bool get optionalDisabled=>prefs.getBool('al_core_optional_disabled')??false;
  String get buildKey=>'$version+$build';
  void emit(){if(!_disposed)notifyListeners();}
  Future<void> setOptionalDisabled(bool value) async {await prefs.setBool('al_core_optional_disabled',value);emit();}
  Future<void> refresh({bool manual=false,DateTime? clock}) async {
    if(refreshing||_disposed)return;
    if(!safeHttps(url)){status='Portal sem API configurada. Modo local.';emit();return;}
    final now=clock??DateTime.now();
    final last=DateTime.tryParse(prefs.getString('al_core_attempt')??'');
    final success=DateTime.tryParse(prefs.getString('al_core_success')??'');
    if(last!=null&&now.difference(last)<const Duration(minutes:1))return;
    if(!manual&&((success!=null&&now.difference(success)<const Duration(hours:24))||(last!=null&&now.difference(last)<const Duration(hours:1))))return;
    refreshing=true;emit();
    try{
      await prefs.setString('al_core_attempt',now.toIso8601String());
      final next=CoreConfig.parse(await fetch(Uri.parse(url)));
      if(next.version<config.version)throw const FormatException('Configuração anterior à versão em cache');
      if(!await prefs.setString('al_core_cache',jsonEncode(next.data)))throw const FileSystemException('Cache indisponível');
      config=next;await prefs.setString('al_core_success',now.toIso8601String());status='Informações atualizadas.';
    }catch(_){status='Não foi possível atualizar. Informações salvas mantidas.';}
    finally{refreshing=false;emit();}
  }
  String _seenKey(String id)=>'al_core_seen_$id';
  bool read(String id)=>prefs.containsKey(_seenKey(id));
  bool dismissed(String id)=>prefs.getBool('al_core_dismissed_$id')??false;
  Future<void> markAnnouncement(String id,{bool dismiss=false,DateTime? now}) async {
    await prefs.setString(_seenKey(id),(now??DateTime.now()).toIso8601String());
    if(dismiss)await prefs.setBool('al_core_dismissed_$id',true);emit();
  }
  CoreNotice? nextNotice({DateTime? clock}) {
    final old=prefs.getString('al_core_installed');
    if(old!=buildKey){
      if(old!=null||existingInstall)return CoreNotice('update',previous:old??'Não registrada',notes:releaseNotes.isNotEmpty?releaseNotes:version==sourceVersion?localNotes:'Notas indisponíveis offline.');
      if(config.enabled('welcomeEnabled')&&!optionalDisabled)return const CoreNotice('welcome');
      return const CoreNotice('silent');
    }
    if(optionalDisabled)return null;
    final now=clock??DateTime.now();
    for(final a in config.announcements(now,version)){
      final id=a['id'] as String;if(dismissed(id))continue;
      final seen=DateTime.tryParse(prefs.getString(_seenKey(id))??'');
      final frequency=a['frequency'];
      if(seen==null||(frequency=='daily'&&now.difference(seen)>=const Duration(days:1))||(frequency=='weekly'&&now.difference(seen)>=const Duration(days:7)))return CoreNotice('announcement',announcement:a);
    }
    return null;
  }
  Future<void> acknowledge(CoreNotice notice,{bool dismiss=false}) async {
    if(notice.kind=='announcement'){await markAnnouncement(notice.announcement!['id'] as String,dismiss:dismiss);}
    else {await prefs.setString('al_core_installed',buildKey);emit();}
  }
  @override void dispose(){_disposed=true;super.dispose();}
}
