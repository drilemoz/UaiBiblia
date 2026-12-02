import 'dart:convert';

const appId = 'br.com.uai.uai_biblia';
const appName = 'Uai Bíblia';
const sourceVersion = '0.1.0-alpha.14';
const sourceBuild = 14;
const portal = 'https://alsistemas.iguatama.online';
const developerSite = 'https://adriedsonlemos.vercel.app';
const developerName = 'Adriedson Lemos';
const brand = 'AL Sistemas';
const email = 'drilemoz@gmail.com';
const pixKey = email;
const whatsapp = 'https://wa.me/5537998747642';
const whatsappNumber = '+55 37 99874-7642';
const endpoint = String.fromEnvironment('AL_CORE_ENDPOINT');
const privacyUrl = String.fromEnvironment('AL_CORE_PRIVACY_URL');
const localNotes = '''Narração Gemini integrada à leitura, com acompanhamento aproximado dos versículos e cache de áudio; explicações em pop-up e diagnóstico nos ajustes (alpha.11).
Correções da alpha.12: importação não utilizada removida dos testes, testes institucionais independentes da versão e notas locais atualizadas. Portal institucional atualizado.
Alpha.13: testes da tela Sobre e do mural separados por tema, com navegação e rolagem explícitas; recursos do aplicativo preservados.
Alpha.14: barra de leitura com ícones e rótulos, ação Explicar para capítulos e seleções, pop-up mais amplo com formatação das explicações e player compacto.''';

bool safeHttps(String? value) {
  if (value == null || value.length > 2048 || RegExp(r'[\s\\]').hasMatch(value)) return false;
  final uri = Uri.tryParse(value);
  return uri != null && uri.scheme == 'https' && uri.hasAuthority && uri.host.isNotEmpty && uri.userInfo.isEmpty && !uri.hasPort;
}
Map<String, dynamic> object(Object? value) => value is Map<String, dynamic> ? value : throw const FormatException('Objeto JSON inválido');
String str(Map<String,dynamic> m, String k, {int max = 4000, bool optional = false}) {
  final v = m[k];
  if (v == null && optional) return '';
  if (v is! String || v.length > max || (!optional && v.trim().isEmpty)) throw FormatException('Campo inválido: $k');
  return v;
}
List<Map<String,dynamic>> records(Object? value) {
  if (value is! List || value.length > 500) throw const FormatException('Lista inválida');
  return value.map(object).toList(growable:false);
}
DateTime iso(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$').hasMatch(value)) throw const FormatException('Data inválida');
  return DateTime.parse(value).toUtc();
}
void link(Map<String,dynamic> m,String k) {if(m[k]!=null && !safeHttps(str(m,k))) throw FormatException('Link inválido: $k');}
List<String> strings(Object? value) {if(value==null)return [];if(value is! List || value.length>100 || value.any((e)=>e is! String || e.length>150))throw const FormatException('Lista de identificadores inválida');return List<String>.from(value);}
int compareVersion(String a,String b) {
  List<String> parts(String s){if(!RegExp(r'^\d+\.\d+\.\d+(?:-[0-9A-Za-z]+(?:[.-][0-9A-Za-z]+)*)?(?:\+[0-9A-Za-z.-]+)?$').hasMatch(s))throw const FormatException('Versão inválida');final v=s.split('+').first;final i=v.indexOf('-');return i<0?[v]:[v.substring(0,i),v.substring(i+1)];}
  final x=parts(a), y=parts(b);
  final xn=x.first.split('.'),yn=y.first.split('.');
  if(xn.length!=3||yn.length!=3)throw const FormatException('Versão inválida');
  for(var i=0;i<3;i++){final c=int.parse(xn[i]).compareTo(int.parse(yn[i]));if(c!=0)return c;}
  if(x.length==1||y.length==1)return (x.length==1?1:0).compareTo(y.length==1?1:0);
  final xp=x[1].split('.'),yp=y[1].split('.');
  for(var i=0;i<xp.length&&i<yp.length;i++){final xi=int.tryParse(xp[i]),yi=int.tryParse(yp[i]);final c=xi!=null&&yi!=null?xi.compareTo(yi):xi!=null?-1:yi!=null?1:xp[i].compareTo(yp[i]);if(c!=0)return c;}
  return xp.length.compareTo(yp.length);
}
class CoreConfig {
  CoreConfig._(this.data);
  final Map<String,dynamic> data;
  static CoreConfig local() => CoreConfig._({
    'schemaVersion':1,'configVersion':0,'updatedAt':'2026-12-01T00:00:00Z',
    'organization':{'name':brand,'country':'Brasil','website':portal},
    'developer':{'name':developerName,'independent':true,'website':developerSite},
    'contacts':{'email':email,'whatsapp':whatsapp,'phone':whatsappNumber},
    'donations':{'enabled':true,'pixKey':pixKey,'pixKeyType':'email','qrCode':null,'copyPaste':null},
    'supporters':[], 'applications':[], 'announcements':[],
    'appConfig':{appId:{'welcomeEnabled':true,'announcementsEnabled':true}},
    'preferences':{'refreshHours':24,'donationReminders':false},
  });
  factory CoreConfig.parse(String raw) {
    if(raw.length>524288)throw const FormatException('Configuração muito grande');
    final m=object(jsonDecode(raw));
    if(m['schemaVersion']!=1 || m['configVersion'] is! int || (m['configVersion'] as int)<0)throw const FormatException('Versão do contrato incompatível');
    iso(str(m,'updatedAt'));
    for(final k in ['organization','developer','contacts','donations','appConfig','preferences']){object(m[k]);}
    final app=object(object(m['appConfig'])[appId]??<String,dynamic>{});
    for(final k in ['welcomeEnabled','announcementsEnabled']){if(app[k]!=null&&app[k] is! bool)throw const FormatException('Preferência inválida');}
    str(app,'welcomeMessage',optional:true,max:1200);
    final ids=<String>{};
    for(final a in records(m['announcements'])){
      if(!ids.add(str(a,'id',max:100)))throw const FormatException('Comunicado duplicado');
      str(a,'title',max:150);str(a,'message');
      final start=iso(str(a,'publishedAt'));final end=a['expiresAt']==null?null:iso(str(a,'expiresAt'));
      if(end!=null&&!end.isAfter(start))throw const FormatException('Validade inválida');
      if(!['low','normal','high'].contains(a['priority']))throw const FormatException('Prioridade inválida');
      if(!['once','daily','weekly'].contains(a['frequency']))throw const FormatException('Frequência inválida');
      if(a['dismissible'] is! bool)throw const FormatException('Dispensa inválida');
      strings(a['appIds']);for(final k in ['minVersion','maxVersion']){if(a[k]!=null){final v=str(a,k);compareVersion(v,v);}}
      link(a,'url');str(a,'type',optional:true,max:80);
    }
    ids.clear();
    for(final a in records(m['applications'])){if(!ids.add(str(a,'id',max:150)))throw const FormatException('Aplicativo duplicado');str(a,'name',max:100);for(final k in ['description','platform','version']){str(a,k,optional:true,max:300);}for(final k in ['url','downloadUrl','iconUrl']){link(a,k);}}
    for(final s in records(m['supporters'])){
      str(s,'id',max:100);strings(s['appIds']);
      if(s['authorized'] is! bool || s['anonymous'] is! bool)throw const FormatException('Consentimento inválido');
      if(s['authorized']==true){if(s['anonymous']!=true)str(s,'name',max:100);str(s,'message',optional:true,max:500);if(s['dateAuthorized']==true&&s['date']!=null)iso(str(s,'date'));}
    }
    m['supporters']=records(m['supporters']).where((s)=>s['authorized']==true).map((s)=>{'id':s['id'],'authorized':true,'anonymous':s['anonymous'],if(s['anonymous']!=true)'name':s['name'],'appIds':strings(s['appIds']),if(s['message']!=null&&s['anonymous']!=true)'message':s['message'],if(s['dateAuthorized']==true&&s['date']!=null)...{'dateAuthorized':true,'date':s['date']}}).toList();
    // Payment and official contact data are pinned until authenticated configuration exists.
    final trusted=CoreConfig.local().data;
    for(final k in ['organization','developer','contacts','donations','preferences']){m[k]=trusted[k];}
    return CoreConfig._(m);
  }
  int get version=>data['configVersion'] as int;
  String get welcomeMessage=>((data['appConfig'] as Map)[appId] as Map?)?['welcomeMessage'] as String? ?? '';
  bool enabled(String key)=>((data['appConfig'] as Map)[appId] as Map?)?[key]!=false;
  List<Map<String,dynamic>> get supporters=>records(data['supporters']).where((s)=>s['authorized']==true&&targets(s)).toList();
  List<Map<String,dynamic>> get applications=>records(data['applications']).where((a)=>a['id']!=appId).toList();
  bool targets(Map<String,dynamic> a){final ids=strings(a['appIds']);return ids.isEmpty||ids.contains(appId);}
  List<Map<String,dynamic>> announcements(DateTime now,String version)=>records(data['announcements']).where((a)=>enabled('announcementsEnabled')&&targets(a)&&!iso(a['publishedAt'] as String).isAfter(now)&&(a['expiresAt']==null||iso(a['expiresAt'] as String).isAfter(now))&&(a['minVersion']==null||compareVersion(version,a['minVersion'] as String)>=0)&&(a['maxVersion']==null||compareVersion(version,a['maxVersion'] as String)<=0)).toList()..sort((a,b)=>['low','normal','high'].indexOf(b['priority'] as String).compareTo(['low','normal','high'].indexOf(a['priority'] as String)));
}
