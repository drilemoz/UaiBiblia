import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uai_biblia/online.dart';
import 'package:uai_biblia/update_center.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('validates resumed range against expected total and offset',(){
    expect(validRange('bytes 50-99/100',50,100),isTrue);
    expect(validRange('bytes 0-99/100',50,100),isFalse);
    expect(validRange('bytes 50-99/101',50,100),isFalse);
    expect(validRange(null,50,100),isFalse);
  });
  test('automatic download is opt-in and preferences persist',() async {
    SharedPreferences.setMockInitialValues({});
    final prefs=await SharedPreferences.getInstance();
    final manager=UpdateManager(prefs);
    expect(manager.autoCheck,isTrue);
    expect(manager.autoDownload,isFalse);
    expect(manager.interval,6);
    await manager.setAutoDownload(true);
    await manager.setInterval(12);
    await manager.setAutoCheck(false);
    final restored=UpdateManager(prefs);
    expect(restored.autoDownload,isTrue);
    expect(restored.autoCheck,isFalse);
    expect(restored.interval,12);
    manager.dispose();restored.dispose();
  });
  testWidgets('update center shows separate download and installation actions',(tester) async {
    SharedPreferences.setMockInitialValues({});
    final manager=UpdateManager(await SharedPreferences.getInstance());
    const tag='v0.1.0-alpha.10-10-1';
    manager.release=const ReleaseUpdate(tag,'https://github.com/a/b/releases/download/$tag/UaiBiblia-$tag-arm64-v8a.apk','UaiBiblia-$tag-arm64-v8a.apk','Notas',10,1000);
    manager.initialized=true;
    await tester.pumpWidget(MaterialApp(home:UpdateCenter(manager:manager)));
    expect(find.text('Baixar'),findsOneWidget);
    expect(find.text('Instalar'),findsNothing);
    manager.received=500;await manager.setInterval(6);await tester.pump();
    expect(find.text('Continuar'),findsOneWidget);
    expect(find.text('50%'),findsOneWidget);
    manager.received=1000;manager.ready=true;await manager.setInterval(6);await tester.pump();
    expect(find.text('Instalar'),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());manager.dispose();
  });
}
