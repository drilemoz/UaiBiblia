import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uai_biblia/bible.dart';
import 'package:uai_biblia/gemini_reader.dart';
import 'package:uai_biblia/online.dart';

class FakeGemini extends Gemini {
  FakeGemini(super.prefs);
  final audioResult=Completer<File>();
  @override Future<File> audio(String text)=>audioResult.future;
}
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  const verses=[Verse('1','abc'),Verse('2','def'),Verse('3','ghi')];
  test('timeline covers start, boundaries and completion',(){
    final t=VerseTimeline(verses);
    expect(t.indexAt(0,3000),0);
    expect(t.indexAt(999,3000),0);
    expect(t.indexAt(1000,3000),1);
    expect(t.indexAt(3000,3000),2);
    expect(t.startAt(2,3000),2000);
    expect(t.indexAt(-20,3000),0);
    expect(t.indexAt(4000,3000),2);
  });
  test('chunking preserves verse boundaries and selection order',(){
    expect(narrationChunks(verses,limit:8).map((c)=>c.map((v)=>v.number).toList()).toList(),[['1','2'],['3']]);
    expect(narrationChunks([]),isEmpty);
  });
  test('only numeric token metrics retained',(){
    expect(usageNumbers({'totalTokens':42,'total_input_tokens':10,'secret':'x','bad_tokens':'oops'}),{'totalTokens':42,'total_input_tokens':10});
    expect(usageNumbers(null),isEmpty);
    expect(validWav(List.filled(45,0)),isFalse);
  });
  test('cancelling pending generation prevents native play',() async {
    SharedPreferences.setMockInitialValues({});
    final fake=FakeGemini(await SharedPreferences.getInstance());
    final calls=<String>[];
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(native,(call)async{calls.add(call.method);return null;});
    final reader=GeminiReader(fake);
    try {
      final pending=reader.start(verses);
      expect(reader.generating,isTrue);
      reader.stop();
      fake.audioResult.complete(File('/fake.wav'));
      await pending;
      expect(reader.active,isFalse);
      expect(calls, isNot(contains('play')));
    } finally {reader.dispose();messenger.setMockMethodCallHandler(native,null);}
  });
  test('diagnostics persist metadata without biblical text',() async {
    SharedPreferences.setMockInitialValues({});
    final p=await SharedPreferences.getInstance();
    await GeminiUsage.record(p,'Narração','model',100,tokens:{'totalTokens':99},bytes:123);
    await GeminiUsage.record(p,'Narração','model',0,cached:true);
    final rows=GeminiUsage.read(p);
    expect(rows.length,2);expect(rows.first['cached'],isTrue);expect(rows.last['tokens'],{'totalTokens':99});
  });
}
