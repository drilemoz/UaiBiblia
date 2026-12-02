import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'al_core/config.dart';
import 'home_content.dart';
import 'reading_plan.dart';
import 'study_library.dart';

const backupLimit = 4 * 1024 * 1024;
const _journal = 'backup_restore_journal_v1';
// Explicit allowlist: never export credentials, caches, update state or remote configuration.
const backupDefaults = <String, Object>{
  'version':'bl', 'book':0, 'chapter':0, 'verse':0,
  'mode':'system', 'paper':'sepia', 'font':19.0, 'spacing':1.55,
  'classic':true, 'reader_justified':false, 'compare_horizontal':false,
  'compare_id':'bpm', 'compare_enabled':false,
  'marks':'{}', 'notes':'{}', 'saved':<String>[],
  'study_folders_v1':'{"schemaVersion":1,"folders":{}}',
  'activity_chapters':<String>[], 'activity_days':<String>[], 'activity_recent':<String>[],
  'reading_plan_v1':'{"schema":1,"active":"bible","goal":3,"completed":{}}',
  'al_core_optional_disabled':false,
};

Never _invalid(String field) => throw FormatException('Campo inválido no backup: $field.');
Map<String,dynamic> _map(Object? value, String field) => value is Map<String,dynamic> ? value : _invalid(field);
Map<String,dynamic> _inner(Object? value,String field) => _map(jsonDecode(value as String),field);
bool _day(String s) {final d=DateTime.tryParse(s);return d!=null&&readingDay(d)==s;}
bool _chapter(String s)=>RegExp(r'^[A-Z0-9]+/[1-9]\d{0,3}$').hasMatch(s);
bool _verse(String s)=>s.length<=120&&RegExp(r'^[a-zA-Z0-9_-]+/[A-Z0-9]+/[1-9]\d{0,3}/[^/\s]+$').hasMatch(s);

class StudyBackup {
  StudyBackup._(this.createdAt,this.data);
  final DateTime createdAt;
  final Map<String,Object> data;
  int get favorites => (data['saved'] as List).length;
  int get notes => _inner(data['notes'],'notes').length;
  int get highlights => _inner(data['marks'],'marks').length;
  int get folders => _map(_inner(data['study_folders_v1'],'folders')['folders'],'folders').length;
  int get completed => _map(_inner(data['reading_plan_v1'],'plan')['completed'],'completed').length;
  String encode()=>jsonEncode({'schemaVersion':1,'appId':appId,'appVersion':sourceVersion,'createdAt':createdAt.toUtc().toIso8601String(),'data':data});
  static StudyBackup capture(SharedPreferences prefs,{DateTime? now})=>parse(jsonEncode({
    'schemaVersion':1,'appId':appId,'appVersion':sourceVersion,'createdAt':(now??DateTime.now()).toUtc().toIso8601String(),
    'data':{for(final key in backupDefaults.keys)key:prefs.get(key)??backupDefaults[key]},
  }));
  static StudyBackup parse(String raw) {
    if(utf8.encode(raw).length>backupLimit)throw const FormatException('Backup maior que 4 MiB.');
    final root=_map(jsonDecode(raw),'arquivo');
    if(root['schemaVersion']!=1||root['appId']!=appId)throw const FormatException('Backup incompatível com o Uai Bíblia.');
    final created=DateTime.tryParse(root['createdAt']?.toString()??'');
    if(created==null)_invalid('createdAt');
    final input=_map(root['data'],'data');
    final data=<String,Object>{};
    for(final entry in backupDefaults.entries){
      final key=entry.key, value=input[key], expected=entry.value;
      if(expected is List<String>){
        if(value is! List||value.length>70000||value.any((v)=>v is! String||v.length>120))_invalid(key);
        data[key]=List<String>.from(value);
      }else if(expected is double){
        if(value is! num||!value.isFinite)_invalid(key);
        data[key]=value.toDouble();
      }else if(expected is int){
        if(value is! int||value<0||value>10000)_invalid(key);
        data[key]=value;
      }else if(expected is bool){
        if(value is! bool)_invalid(key);
        data[key]=value;
      }else{
        if(value is! String)_invalid(key);
        data[key]=value;
      }
    }
    if(!['system','light','dark'].contains(data['mode'])||!['light','sepia','dark'].contains(data['paper']))_invalid('aparência');
    if(!['bl','bpm'].contains(data['version'])||!['bl','bpm'].contains(data['compare_id']))_invalid('tradução');
    final font=data['font'] as double, spacing=data['spacing'] as double;
    if(font<14||font>32||spacing<1.2||spacing>2)_invalid('texto');
    final saved=(data['saved'] as List<String>).toSet();
    if(saved.any((s)=>!_verse(s)))_invalid('saved');
    for(final entry in _inner(data['marks'],'marks').entries){if(!_verse(entry.key)||entry.value is! int||entry.value<0||entry.value>4)_invalid('marks');}
    for(final entry in _inner(data['notes'],'notes').entries){if(!_verse(entry.key)||entry.value is! String)_invalid('notes');}
    final folders=_inner(data['study_folders_v1'],'folders');
    if(folders['schemaVersion']!=1)_invalid('folders');
    final names=StudyFolders();
    for(final entry in _map(folders['folders'],'folders').entries){
      final items=entry.value;
      if(!names.create(entry.key)||entry.key!=entry.key.trim()||items is! List||items.any((id)=>id is! String||!saved.contains(id)))_invalid('folders');
    }
    for(final key in ['activity_chapters','activity_recent']){if((data[key] as List<String>).any((s)=>!_chapter(s)))_invalid(key);}
    if((data['activity_days'] as List<String>).any((s)=>!_day(s)))_invalid('activity_days');
    if((data['activity_recent'] as List).length>100)_invalid('activity_recent');
    final plan=_inner(data['reading_plan_v1'],'plan');
    final goal=plan['goal'];
    if(plan['schema']!=1||!planNames.containsKey(plan['active'])||goal is! int||goal<1||goal>10)_invalid('plan');
    for(final entry in _map(plan['completed'],'completed').entries){if(!_chapter(entry.key)||entry.value is! String||!_day(entry.value as String))_invalid('completed');}
    return StudyBackup._(created,Map.unmodifiable(data));
  }
}

Future<void> _write(SharedPreferences p,String key,Object? value) async {
  final bool ok;
  if(value==null){ok=await p.remove(key);}
  else if(value is bool){ok=await p.setBool(key,value);}
  else if(value is int){ok=await p.setInt(key,value);}
  else if(value is double){ok=await p.setDouble(key,value);}
  else if(value is String){ok=await p.setString(key,value);}
  else if(value is List){ok=await p.setStringList(key,List<String>.from(value));}
  else {throw const FormatException('Tipo de dado inválido.');}
  if(!ok)throw StateError('Não foi possível gravar os dados locais.');
}

/// Best-effort rollback of interrupted writes, before loading the reader state.
Future<void> recoverBackupRestore(SharedPreferences p) async {
  final raw=p.getString(_journal);if(raw==null)return;
  final before=_map(jsonDecode(raw),'recuperação');
  for(final key in backupDefaults.keys){if(!before.containsKey(key))_invalid('recuperação');await _write(p,key,before[key]);}
  await _write(p,_journal,null);
}

Future<void> restoreStudyBackup(SharedPreferences p,StudyBackup backup) async {
  // Revalidate immediately before any mutation; only allowlisted keys are written.
  final next=StudyBackup.parse(backup.encode());
  await recoverBackupRestore(p);
  await _write(p,_journal,jsonEncode({for(final key in backupDefaults.keys)key:p.get(key)}));
  try{
    for(final entry in next.data.entries){await _write(p,entry.key,entry.value);}
    await _write(p,_journal,null);
  }catch(_){await recoverBackupRestore(p);rethrow;}
}
