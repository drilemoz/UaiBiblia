import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/bible.dart';
import 'package:uai_biblia/study/people.dart';
import 'package:uai_biblia/study/people_ui.dart';

const fixture = Bible('bl', 'Bíblia de teste', '', [
  Book('GEN', 'Gênesis', [Chapter(17,[Verse('5','Abraão')]), Chapter(21,[Verse('3','Isaque')])]),
  Book('MAT', 'Mateus', [Chapter(1,[Verse('1','Genealogia de Jesus'),Verse('17','Gerações')])]),
  Book('LUK', 'Lucas', [Chapter(3,[Verse('23','Jesus'),Verse('38','Adão')])]),
]);

void main() {
  test('catálogo tem IDs únicos, vínculos válidos e grupos consistentes', () {
    expect(biblicalPeople.length,104);
    expect(familyGroups.length,8);
    final keys = <String>{};
    for (final entry in biblicalPeople.entries) {
      expect(entry.key,entry.value.id);
      expect(entry.value.name,isNotEmpty);
    }
    for (final link in familyLinks) {
      expect(biblicalPeople.containsKey(link.from),isTrue);
      expect(biblicalPeople.containsKey(link.to),isTrue);
      expect(link.from,isNot(link.to));
      expect(keys.add('${link.from}/${link.to}/${link.kind}'),isTrue);
      expect(link.reference.chapter,greaterThan(0));
    }
    for (final group in familyGroups) {
      expect(group.members.toSet().length,group.members.length);
      expect(group.members.every(biblicalPeople.containsKey),isTrue);
    }
  });
  test('pesquisa ignora acentos e encontra nomes alternativos e homônimos', () {
    expect(findPeople('abraao').first.id,'abraao');
    expect(findPeople('Abrão').first.id,'abraao');
    expect(findPeople('Israel').first.id,'jaco');
    expect(findPeople('José').map((p)=>p.id),containsAll(['jose','jose_maria']));
    expect(findPeople('x'),isEmpty);
  });
  test('maternidades e paternidades de Abraão não são confundidas', () {
    final children = familyLinks.where((l)=>l.kind==Kinship.parent && l.from=='abraao').map((l)=>l.to);
    expect(children.length,8);
    expect(familyLinks.where((l)=>l.kind==Kinship.parent && l.from=='sara').map((l)=>l.to),['isaque']);
    expect(familyLinks.where((l)=>l.kind==Kinship.parent && l.from=='agar').map((l)=>l.to),['ismael']);
    expect(familyLinks.where((l)=>l.kind==Kinship.parent && l.from=='quetura').length,6);
  });
  test('José não é marcado como pai biológico de Jesus', () {
    final link = familyLinks.singleWhere((l)=>l.from=='jose_maria' && l.to=='jesus');
    expect(link.kind,Kinship.familyFather);
    expect(kinshipLabel(link,'jesus'),contains('não biológico'));
    expect(familyLinks.any((l)=>l.from=='maria' && l.to=='jesus' && l.kind==Kinship.parent),isTrue);
  });
  testWidgets('catálogo inicializado pela pesquisa e abre ficha', (tester) async {
    await tester.pumpWidget(const MaterialApp(home:PeoplePage(bible:fixture,initialQuery:'Abrão')));
    expect(find.text('Abraão'),findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('person-result-abraao')));
    await tester.pumpAndSettle();
    expect(find.text('Abrir árvore genealógica'),findsOneWidget);
    await tester.tap(find.text('Abrir árvore genealógica'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer),findsOneWidget);
    expect(find.text('Família de Abraão'),findsOneWidget);
    expect(find.text('Sara'),findsOneWidget);
    expect(find.text('Isaque'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
  testWidgets('referência retorna ao leitor através das rotas de estudo', (tester) async {
    StudyRequest? result;
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(context)=>Scaffold(body:TextButton(
      onPressed:() async {result=await showPeopleStudy(context,fixture,initialQuery:'Abraão');},
      child:const Text('Abrir'))))));
    await tester.tap(find.text('Abrir')); await tester.pumpAndSettle();
    expect(find.text('Abraão'),findsNWidgets(2));
    expect(find.byKey(const ValueKey('person-result-abraao')),findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('person-result-abraao'))); await tester.pumpAndSettle();
    await tester.tap(find.text('Gênesis 17:5').first); await tester.pumpAndSettle();
    expect(result?.reference?.id,'GEN/17/5');
    expect(find.text('Abrir'),findsOneWidget);
  });
  testWidgets('Mateus e Lucas exibem somente os próprios relatos', (tester) async {
    await tester.pumpWidget(const MaterialApp(home:LineagePage(bible:fixture,matthew:true)));
    expect(find.text('Genealogia de Jesus'),findsOneWidget);
    expect(find.text('Adão'),findsNothing);
    await tester.pumpWidget(const MaterialApp(home:LineagePage(bible:fixture,matthew:false)));
    expect(find.text('Adão'),findsOneWidget);
    expect(find.text('Genealogia de Jesus'),findsNothing);
  });
}
