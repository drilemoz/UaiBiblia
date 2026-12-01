import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/online.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String,dynamic> release(int code,List<String> abis,{bool draft=false}){
  final tag='v0.1.0-alpha.5-$code-1';
  return {'tag_name':tag,'draft':draft,'prerelease':true,'assets':[for(final abi in abis) {'name':'UaiBiblia-$tag-$abi.apk','state':'uploaded','size':100,'browser_download_url':'https://github.com/a/b/releases/download/$tag/UaiBiblia-$tag-$abi.apk'}]};
}
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('economic defaults and model-specific thinking configuration',(){
    expect(defaultTextModel,'gemini-3.5-flash-lite');
    expect(explanationConfig('gemini-3.1-flash-lite')['thinkingConfig'],{'thinkingLevel':'MINIMAL'});
    expect(defaultAudioModel,'gemini-3.8-flash-lite-tts');
    expect(explanationConfig(defaultTextModel)['thinkingConfig'],{'thinkingLevel':'MINIMAL'});
    expect(explanationConfig('gemini-2.5-flash-lite')['thinkingConfig'],{'thinkingBudget':0});
    expect(explanationConfig('gemini-3.8-flash').containsKey('thinkingConfig'),isFalse);
    expect(explanationConfig(defaultTextModel)['maxOutputTokens'],1024);
  });
  test('migrates only previous defaults once',() async {
    SharedPreferences.setMockInitialValues({'gemini_text':'gemini-3.8-flash','gemini_audio':'gemini-3.8-flash-tts','gemini_voice':'Puck'});
    final prefs=await SharedPreferences.getInstance();
    await migrateGeminiDefaults(prefs);
    expect(Gemini(prefs).textModel,defaultTextModel);
    expect(Gemini(prefs).audioModel,defaultAudioModel);
    expect(Gemini(prefs).voice,'Puck');
    await prefs.setString('gemini_text','gemini-3.8-flash');
    await migrateGeminiDefaults(prefs);
    expect(Gemini(prefs).textModel,'gemini-3.8-flash');
  });
  test('upgrades alpha.6 default even after v6 migration',() async {
    SharedPreferences.setMockInitialValues({'gemini_economy_migrated_v6':true,'gemini_text':'gemini-3.1-flash-lite','gemini_audio':'gemini-3.8-flash-lite-tts','gemini_voice':'Puck'});
    final prefs=await SharedPreferences.getInstance();
    await migrateGeminiDefaults(prefs);
    expect(Gemini(prefs).textModel,'gemini-3.5-flash-lite');
    expect(Gemini(prefs).audioModel,'gemini-3.8-flash-lite-tts');
    expect(Gemini(prefs).voice,'Puck');
    await prefs.setString('gemini_text','gemini-3.1-flash-lite');
    await migrateGeminiDefaults(prefs);
    expect(Gemini(prefs).textModel,'gemini-3.1-flash-lite');
  });
  test('preserves custom choices after alpha.6 migration',() async {
    SharedPreferences.setMockInitialValues({'gemini_economy_migrated_v6':true,'gemini_text':'gemini-3.8-flash','gemini_audio':'gemini-3.8-flash-tts'});
    final prefs=await SharedPreferences.getInstance();
    await migrateGeminiDefaults(prefs);
    expect(Gemini(prefs).textModel,'gemini-3.8-flash');
    expect(Gemini(prefs).audioModel,'gemini-3.8-flash-tts');
  });
  test('keeps customized model',() async {
    SharedPreferences.setMockInitialValues({'gemini_text':'gemini-2.5-flash-lite'});
    final prefs=await SharedPreferences.getInstance();
    await migrateGeminiDefaults(prefs);
    expect(Gemini(prefs).textModel,'gemini-2.5-flash-lite');
    expect(Gemini(prefs).audioModel,defaultAudioModel);
  });
  test('prefers newest prerelease and matching ABI',(){final r=chooseRelease([release(6,['universal']),release(7,['universal','arm64-v8a'])],5,['arm64-v8a','armeabi-v7a'],'a/b');expect(r!.code,7);expect(r.name,endsWith('arm64-v8a.apk'));});
  test('uses universal fallback',(){expect(chooseRelease([release(6,['universal','x86_64'])],5,['armeabi-v7a'],'a/b')!.name,endsWith('universal.apk'));});
  test('ignores same version, older builds, drafts and incompatible ABI',(){expect(chooseRelease([release(5,['universal']),release(4,['universal']),release(8,['universal'],draft:true),release(7,['x86_64'])],5,['arm64-v8a'],'a/b'),isNull);});
  test('rejects different repository and bad model names',(){expect(chooseRelease([release(6,['universal'])],5,['arm64-v8a'],'c/d'),isNull);expect(()=>Gemini.clean('gemini-foo?key=x'),throwsException);expect(Gemini.clean('models/gemini-3.8-flash'),'gemini-3.8-flash');});
}
