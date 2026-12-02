import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/bible.dart';
import 'package:uai_biblia/study/atlas.dart';
import 'package:uai_biblia/study/atlas_ui.dart';
import 'package:uai_biblia/study/people.dart';
import 'package:uai_biblia/study/people_ui.dart';
import 'package:uai_biblia/study/timeline.dart';
import 'package:uai_biblia/study/timeline_ui.dart';

const fixture = Bible('bl', 'Bíblia de teste', '', [
  Book('GEN', 'Gênesis', [Chapter(12, [Verse('1', 'Chamado de Abrão'), Verse('5', 'Canaã')])]),
  Book('LUK', 'Lucas', [Chapter(2, [Verse('7', 'Nascimento de Jesus em Belém')])]),
]);
void main() {
  test('atlas tem IDs, referências, coordenadas e vínculos consistentes', () {
    expect(atlasPlaces.length, 34);
    expect(atlasPlaces.map((p) => p.id).toSet().length, atlasPlaces.length);
    final events = timelineEvents.map((e) => e.id).toSet();
    for (final p in atlasPlaces) {
      expect(p.references, isNotEmpty);
      expect(p.people.every(biblicalPeople.containsKey), isTrue);
      expect(p.events.every(events.contains), isTrue);
      if (p.kind == AtlasKind.uncertain || p.kind == AtlasKind.region) expect(p.point, isNull);
      if (p.point != null) {
        expect(p.point!.lon, inInclusiveRange(-180,180));
        expect(p.point!.lat, inInclusiveRange(-90,90));
      }
    }
    expect(atlasJourneys.length, 6);
    for (final journey in atlasJourneys) {
      expect(journey.stops.length, greaterThan(1));
      for (final stop in journey.stops) {
        expect(atlasPlace(stop.placeId).id, stop.placeId);
        expect(stop.reference.chapter, greaterThan(0));
      }
    }
  });
  test('busca normalizada e filtros de vínculos', () {
    expect(findAtlasPlaces('Cafarnaum').map((p) => p.id), ['cafarnaum']);
    expect(findAtlasPlaces('belem').map((p) => p.id), contains('belem'));
    expect(findAtlasPlaces('Abrão').map((p) => p.id), contains('hara'));
    expect(findAtlasPlaces('', eventId: 'birth').map((p) => p.id), ['belem']);
    expect(findAtlasPlaces('', personId: 'jesus').map((p) => p.id), contains('nazare'));
    expect(findAtlasPlaces('Sinai', kind: AtlasKind.city), isEmpty);
  });
  testWidgets('pesquisa abre ficha e devolve passagem ao leitor', (tester) async {
    StudyRequest? result;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(body: TextButton(
      onPressed: () async { result = await showAtlasStudy(context, fixture); }, child: const Text('Abrir atlas'))))));
    await tester.tap(find.text('Abrir atlas'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('atlas-search')), 'belem');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('atlas-belem')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('atlas-read-LUK/2/7')));
    await tester.tap(find.byKey(const ValueKey('atlas-read-LUK/2/7')));
    await tester.pumpAndSettle();
    expect(result?.reference?.id, 'LUK/2/7');
    expect(tester.takeException(), isNull);
  });
  testWidgets('mapa e viagens são acessíveis em abas', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AtlasPage(bible: fixture)));
    await tester.tap(find.text('Mapa'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Restaurar mapa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Viagens'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A viagem da família de Abraão'));
    await tester.pumpAndSettle();
    expect(find.text('Ur dos caldeus'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('cronologia abre local e propaga referência', (tester) async {
    StudyRequest? result;
    final event = timelineEvents.singleWhere((e) => e.id == 'birth');
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(body: TextButton(
      onPressed: () async { result = await Navigator.of(context).push<StudyRequest>(MaterialPageRoute(builder: (_) => TimelineEventPage(bible: fixture, event: event))); },
      child: const Text('Abrir evento'))))));
    await tester.tap(find.text('Abrir evento'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('atlas-belem')), 100);
    await tester.tap(find.byKey(const ValueKey('atlas-belem')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('atlas-read-LUK/2/7')));
    await tester.tap(find.byKey(const ValueKey('atlas-read-LUK/2/7')));
    await tester.pumpAndSettle();
    expect(result?.reference?.id, 'LUK/2/7');
    expect(tester.takeException(), isNull);
  });
}
