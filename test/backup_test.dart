import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uai_biblia/backup.dart';

const verse='bpm/PSA/23/1';
Future<SharedPreferences> prefs(Map<String,Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Round trip includes studies and progress but excludes secrets and caches',() async {
    final p=await prefs({'saved':[verse],'marks':jsonEncode({verse:2}),'notes':jsonEncode({verse:'Minha nota'}),'study_folders_v1':jsonEncode({'schemaVersion':1,'folders':{'Fé':[verse]}}),'reading_plan_v1':jsonEncode({'schema':1,'active':'psalms','goal':2,'completed':{'PSA/23':'2026-12-01'}}),'gemini_key':'secret','gemini_usage_v1':'private','al_core_cache':'remote','update_release':'release'});
    final copy=StudyBackup.parse(StudyBackup.capture(p).encode());
    expect(copy.favorites,1);expect(copy.notes,1);expect(copy.highlights,1);expect(copy.folders,1);expect(copy.completed,1);
    expect(copy.data.keys.toSet(),backupDefaults.keys.toSet());
    expect(copy.encode(),isNot(contains('secret')));expect(copy.encode(),isNot(contains('private')));
  });
  test('Rejects incompatible app and schema, malformed data and invalid color',() async {
    final p=await prefs({});final raw=StudyBackup.capture(p).encode();
    final root=jsonDecode(raw) as Map<String,dynamic>;
    expect(()=>StudyBackup.parse(jsonEncode({...root,'appId':'other'})),throwsFormatException);
    expect(()=>StudyBackup.parse(jsonEncode({...root,'schemaVersion':2})),throwsFormatException);
    expect(()=>StudyBackup.parse('not json'),throwsFormatException);
    final data=root['data'] as Map<String,dynamic>;
    data['marks']=jsonEncode({verse:9});expect(()=>StudyBackup.parse(jsonEncode(root)),throwsFormatException);
    data.remove('saved');expect(()=>StudyBackup.parse(jsonEncode(root)),throwsFormatException);
  });
  test('Restore replaces study data and preserves unrelated preferences',() async {
    final p=await prefs({'saved':[verse],'font':25.0,'al_core_optional_disabled':true});
    final backup=StudyBackup.capture(p);
    await p.setStringList('saved',['bl/GEN/1/1']);await p.setString('notes','{"bl/GEN/1/1":"old"}');await p.setString('gemini_key','keep');
    await restoreStudyBackup(p,backup);
    expect(p.getStringList('saved'),[verse]);expect(p.getString('notes'),'{}');expect(p.getDouble('font'),25.0);expect(p.getBool('al_core_optional_disabled'),isTrue);expect(p.getString('gemini_key'),'keep');expect(p.containsKey('backup_restore_journal_v1'),isFalse);
  });
  test('Recovery restores the previous values after an interrupted write',() async {
    final p=await prefs({'saved':[verse],'font':22.0});
    final before={for(final key in backupDefaults.keys)key:p.get(key)};
    await p.setString('backup_restore_journal_v1',jsonEncode(before));await p.setDouble('font',30);await p.setStringList('saved',[]);await p.setBool('classic',false);
    await recoverBackupRestore(p);
    expect(p.getDouble('font'),22);expect(p.getStringList('saved'),[verse]);expect(p.containsKey('classic'),isFalse);expect(p.containsKey('backup_restore_journal_v1'),isFalse);
  });
  test('Rejects oversized and orphaned folder backups',() async {
    final p=await prefs({});final raw=StudyBackup.capture(p).encode();
    expect(()=>StudyBackup.parse('x'.padRight(backupLimit+1,'x')),throwsFormatException);
    final root=jsonDecode(raw) as Map<String,dynamic>;
    (root['data'] as Map)['study_folders_v1']=jsonEncode({'schemaVersion':1,'folders':{'Fé':[verse]}});
    expect(()=>StudyBackup.parse(jsonEncode(root)),throwsFormatException);
  });
}
