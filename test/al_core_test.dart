import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uai_biblia/al_core/config.dart';
import 'package:uai_biblia/al_core/controller.dart';
import 'package:uai_biblia/al_core/ui.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  final now=DateTime.utc(2026,12,1,12);
  CoreController controller(SharedPreferences p,{String version=sourceVersion,int build=sourceBuild,bool existing=false,String url='',FetchConfig? fetch})=>CoreController(p,version:version,build:build,abis:[],existingInstall:existing,url:url,fetch:fetch??fetchConfig);
  Map<String,dynamic> remote(){final data=CoreConfig.local().data;data['configVersion']=1;return data;}
  Map<String,dynamic> announcement(String id,{String frequency='once',String? expires})=>{'id':id,'title':'Teste','message':'Teste sintético','priority':'normal','publishedAt':'2026-11-30T00:00:00Z','expiresAt':expires,'frequency':frequency,'dismissible':true,'appIds':[appId]};
  test('fresh launch, re-open, upgrade and previous version',() async {
    SharedPreferences.setMockInitialValues({});final p=await SharedPreferences.getInstance();
    final c=controller(p,version:'0.1.0-alpha.10',build:10);expect(c.nextNotice()?.kind,'welcome');await c.acknowledge(c.nextNotice()!);expect(c.nextNotice(),isNull);c.dispose();
    final next=controller(p,version:'0.1.0-alpha.11',build:11);expect(next.nextNotice()?.kind,'update');expect(next.nextNotice()?.previous,'0.1.0-alpha.10+10');await next.acknowledge(next.nextNotice()!);expect(next.nextNotice(),isNull);next.dispose();
  });
  test('legacy installation never invents previous version or shows welcome',() async {
    SharedPreferences.setMockInitialValues({});final c=controller(await SharedPreferences.getInstance(),existing:true);expect(c.nextNotice()?.kind,'update');expect(c.nextNotice()?.previous,'Não registrada');c.dispose();
  });
  test('unsafe links and remote payment changes',(){
    final data=remote();data['donations']={'pixKey':'changed@example.com'};
    final parsed=CoreConfig.parse(jsonEncode(data));expect(parsed.data['donations']['pixKey'],pixKey);
    expect(safeHttps('javascript:alert(1)'),isFalse);expect(safeHttps('https://user@example.com'),isFalse);expect(safeHttps(portal),isTrue);
    data['announcements']=[{...announcement('a'),'url':'http://example.com'}];expect(()=>CoreConfig.parse(jsonEncode(data)),throwsFormatException);
  });
  test('supporter privacy and announcement expiry/version targeting',(){
    final data=remote();data['supporters']=[{'id':'private','authorized':false,'anonymous':false,'name':'Private'},{'id':'anonymous','authorized':true,'anonymous':true,'name':'Private','amount':42}];
    data['announcements']=[announcement('active'),announcement('expired',expires:'2026-12-01T00:00:00Z'),{...announcement('future'),'minVersion':'0.1.0-alpha.11'}];
    final c=CoreConfig.parse(jsonEncode(data));expect(c.supporters.length,1);expect(c.supporters.first.containsKey('name'),isFalse);expect(c.supporters.first.containsKey('amount'),isFalse);expect(c.announcements(now,'0.1.0-alpha.10').map((a)=>a['id']),['active']);
  });
  test('cache, timeout/failure fallback, throttling and rollback',() async {
    SharedPreferences.setMockInitialValues({});final p=await SharedPreferences.getInstance();var calls=0;var raw=jsonEncode(remote());
    final c=controller(p,url:'https://example.com/config',fetch:(_) async {calls++;return raw;});
    await c.refresh(clock:now);expect(c.config.version,1);await c.refresh(clock:now.add(const Duration(hours:2)));expect(calls,1);
    raw='invalid';await c.refresh(clock:now.add(const Duration(days:1)));expect(c.config.version,1);expect(calls,2);
    raw=jsonEncode(CoreConfig.local().data);await c.refresh(clock:now.add(const Duration(days:2)));expect(c.config.version,1);
    c.dispose();final restored=controller(p);expect(restored.config.version,1);await restored.refresh();expect(restored.config.version,1);restored.dispose();
  });
  test('once, repeat, dismiss and silence',() async {
    final data=remote();data['announcements']=[announcement('daily',frequency:'daily')];
    SharedPreferences.setMockInitialValues({'al_core_installed':'$sourceVersion+$sourceBuild','al_core_cache':jsonEncode(data)});final c=controller(await SharedPreferences.getInstance());
    expect(c.nextNotice(clock:now)?.kind,'announcement');await c.markAnnouncement('daily',now:now);expect(c.nextNotice(clock:now),isNull);expect(c.nextNotice(clock:now.add(const Duration(days:1))),isNotNull);
    await c.markAnnouncement('daily',dismiss:true,now:now);expect(c.nextNotice(clock:now.add(const Duration(days:2))),isNull);await c.setOptionalDisabled(true);expect(c.optionalDisabled,isTrue);c.dispose();
  });
  testWidgets('copy and native contact/share requests use official data',(tester) async {
    final sent=<MethodCall>[];
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel=MethodChannel('test/core/actions');
    messenger.setMockMethodCallHandler(channel,(call) async {sent.add(call);return null;});
    messenger.setMockMethodCallHandler(SystemChannels.platform,(call) async {if(call.method=='Clipboard.setData')sent.add(call);return null;});
    const actions=CoreActions(channel,'owner/repo');
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>Column(children:[TextButton(onPressed:()=>copyPix(context),child:const Text('Pix')),TextButton(onPressed:()=>actions.share(context),child:const Text('Share')),TextButton(onPressed:()=>actions.open(context,whatsapp),child:const Text('WhatsApp')),TextButton(onPressed:()=>actions.open(context,'mailto:$email'),child:const Text('Email')),TextButton(onPressed:()=>actions.open(context,portal),child:const Text('Site'))])))));
    for(final label in ['Pix','Share','WhatsApp','Email','Site']){await tester.tap(find.text(label));await tester.pump();}
    expect(sent.first.arguments['text'],pixKey);expect(sent[1].arguments['text'],contains(pixKey));expect(sent[2].arguments['url'],whatsapp);expect(sent[3].arguments['url'],'mailto:$email');expect(sent[4].arguments['url'],portal);
    await tester.pumpWidget(const SizedBox());messenger.setMockMethodCallHandler(channel,null);messenger.setMockMethodCallHandler(SystemChannels.platform,null);
  });
  // Each theme gets a fresh widget tree and navigator. Reusing the same
  // MaterialApp after visiting supporters can preserve the About scroll offset.
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('about and empty supporters: ${mode.name}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final c = controller(await SharedPreferences.getInstance());
      const actions = CoreActions(MethodChannel('test/core'), 'owner/repo');
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData.light(),
        darkTheme: ThemeData.dark(),
        themeMode: mode,
        home: AboutPage(controller: c, actions: actions, openUpdates: () {}),
      ));
      await tester.pumpAndSettle();
      final about = find.byType(AboutPage);
      expect(about, findsOneWidget);
      expect(Theme.of(tester.element(about)).brightness,
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light);
      final name = find.text(appName);
      expect(name, findsOneWidget);
      expect(find.text('${c.version} • build ${c.build}'), findsOneWidget);
      final supporters = find.text('Mural de apoiadores');
      final aboutScroll = find.descendant(
        of: about, matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(supporters, 150, scrollable: aboutScroll);
      await tester.tap(supporters);
      await tester.pumpAndSettle();
      expect(find.text('Seja um dos primeiros a apoiar nossos projetos e fazer parte dessa história.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(about, findsOneWidget);
      // Navigation may legitimately restore the previous offset. Scroll back
      // before checking the header instead of assuming it is still on screen.
      await tester.scrollUntilVisible(name, -150, scrollable: aboutScroll);
      expect(name, findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });
  }
}
