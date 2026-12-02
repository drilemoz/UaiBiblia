import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/bible.dart';
import 'package:uai_biblia/study/people.dart';
import 'package:uai_biblia/study/people_ui.dart';
import 'package:uai_biblia/study/timeline.dart';
import 'package:uai_biblia/study/timeline_ui.dart';

const fixture = Bible('bl', 'Bíblia de teste', '', [
  Book('GEN', 'Gênesis', [Chapter(1, [Verse('1', 'Criação')]), Chapter(12, [Verse('1', 'Chamado de Abrão')])]),
]);

void main() {
  test('eventos têm IDs únicos, referências e vínculos válidos em ordem de períodos', () {
    expect(timelineEvents.length, 36);
    expect(timelineEvents.map((e) => e.id).toSet().length, timelineEvents.length);
    expect(timelineEvents.map((e) => e.era).toSet(), BibleEra.values.toSet());
    var last = 0;
    for (final event in timelineEvents) {
      expect(event.era.index, greaterThanOrEqualTo(last));
      expect(event.people.every(biblicalPeople.containsKey), isTrue);
      expect(event.reference.chapter, greaterThan(0));
      last = event.era.index;
    }
  });
  test('pesquisa ignora acentos, usa nomes alternativos e combina filtros', () {
    expect(findTimelineEvents('chamado abraao').map((e) => e.id), ['call-abraham']);
    expect(findTimelineEvents('Abrão').map((e) => e.id), contains('call-abraham'));
    expect(findTimelineEvents('', personId: 'joao_batista').map((e) => e.id), ['baptism']);
    expect(findTimelineEvents('', era: BibleEra.origins).length, 4);
    expect(findTimelineEvents('', newTestament: true).every((e) => e.era.newTestament), isTrue);
    expect(findTimelineEvents('Moisés', newTestament: true), isEmpty);
  });
  testWidgets('pesquisa e referência retornam ao leitor', (tester) async {
    StudyRequest? result;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
      body: TextButton(onPressed: () async { result = await showTimelineStudy(context, fixture); },
        child: const Text('Abrir cronologia')),
    ))));
    await tester.tap(find.text('Abrir cronologia'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('timeline-search')), 'chamado abraao');
    await tester.pumpAndSettle();
    expect(find.text('1 acontecimento • offline'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('timeline-call-abraham')));
    await tester.pumpAndSettle();
    expect(find.text('Personagens relacionados'), findsOneWidget);
    expect(find.text('Abraão'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('timeline-open-passage')));
    await tester.pumpAndSettle();
    expect(result?.reference?.id, 'GEN/12/1');
    expect(tester.takeException(), isNull);
  });
}
