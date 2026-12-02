import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/bible.dart';
import 'package:uai_biblia/study_library.dart';
import 'package:uai_biblia/search_ui.dart';

const data = Bible('bl', 'Bíblia de teste', '', [
  Book('JOB', 'Jó', [Chapter(1, [Verse('1', 'Um homem de fé.')])]),
  Book('PSA', 'Salmos', [Chapter(23, [Verse('1', 'O Senhor, meu pastor.'), Verse('2', 'Águas tranquilas.')])]),
  Book('JHN', 'João', [Chapter(3, [Verse('16-17', 'Deus amou o mundo.'), Verse('18a', 'A fé e o amor.')])]),
  Book('1CO', '1 Coríntios', [Chapter(13, [Verse('4', 'O amor é paciente.'), Verse('5', 'Amor, fé e esperança.')])]),
]);

void main() {
  test('Abreviações, pontuação, livros numerados e versículos unidos', () {
    final search = BibleSearch();
    List<StudyEntry> find(String q) => search.find(data, q, SearchScope.all, SearchMode.words, '');
    expect(find('Jo 3:17').single.verse.number, '16-17');
    expect(find('Jo3,18').single.verse.number, '18a');
    expect(find('Jó 1:1').single.bible.books.first.code, 'JOB');
    expect(find('Jó 1:1').single.label, 'Jó 1:1');
    expect(find('Sl 23.1').single.label, 'Salmos 23:1');
    expect(find('1Co13:4-5').map((e) => e.verse.number), ['4', '5']);
    expect(find('Jo 3:18-16'), isEmpty);
    expect(find('Jo 999:1'), isEmpty);
  });
  test('Frase ignora pontuação, palavras inteiras e prefixos são distintos', () {
    final search = BibleSearch();
    List<StudyEntry> find(String q, SearchMode mode) => search.find(data, q, SearchScope.all, mode, '');
    expect(find('senhor meu', SearchMode.phrase).single.label, 'Salmos 23:1');
    expect(find('aguas tranquilas', SearchMode.phrase).single.label, 'Salmos 23:2');
    expect(find('am', SearchMode.words), isEmpty);
    expect(find('am', SearchMode.prefix).length, 4);
    expect(find('fe amor', SearchMode.words).map((e) => e.verse.number), ['18a','5']);
  });
  test('Qualquer palavra e ordenação priorizam mais correspondências e a frase', () {
    final search = BibleSearch();
    final results = search.find(data, 'amor fé', SearchScope.all, SearchMode.any, '', order: SearchOrder.relevance);
    expect(results.first.label, '1 Coríntios 13:5');
    expect(results[1].label, 'João 3:18a');
    expect(results.length, 4);
    expect(search.find(data, 'amor fé', SearchScope.book, SearchMode.any, 'PSA'), isEmpty);
  });
  test('Cache é imutável e troca de tradução não reaproveita texto antigo', () {
    final search = BibleSearch();
    final first = search.find(data, 'amor', SearchScope.all, SearchMode.words, '');
    expect(identical(first, search.find(data, 'amor', SearchScope.all, SearchMode.words, '')), isTrue);
    expect(() => first.clear(), throwsUnsupportedError);
    const second = Bible('bpm', 'Outra', '', [Book('PSA', 'Salmos', [Chapter(1, [Verse('1', 'Alegria.')])])]);
    expect(search.find(second, 'amor', SearchScope.all, SearchMode.words, ''), isEmpty);
    expect(search.find(data, 'amor', SearchScope.all, SearchMode.words, '').length, 3);
  });
  test('Destaques preservam acentos, letras e posições originais', () {
    const text = 'Fé, café e AMOR.';
    final hits = searchHighlights(text, 'fe amor');
    expect(hits.map((hit) => text.substring(hit.start, hit.end)), ['Fé', 'AMOR']);
    expect(searchHighlights(text, 'am', prefix: true).single.start, text.indexOf('AMOR'));
  });
  testWidgets('Resultado mostra referência, texto destacado e menu de ações', (tester) async {
    final entry = BibleSearch().find(data, 'aguas', SearchScope.all, SearchMode.words, '').single;
    SearchAction? action;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SearchResultTile(entry: entry,
      query: 'aguas', mode: SearchMode.words, saved: false, onOpen: () {}, onAction: (value) => action = value))));
    expect(find.text('Salmos 23:2'), findsOneWidget);
    expect(find.text('Águas tranquilas.'), findsOneWidget);
    await tester.tap(find.byTooltip('Ações do versículo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copiar'));
    await tester.pumpAndSettle();
    expect(action, SearchAction.copy);
  });
  testWidgets('Grade de assuntos e referências iniciam consulta sem histórico visível', (tester) async {
    String? query;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SearchStart(onSearch: (value) => query = value))));
    expect(find.text('Pesquisas recentes'), findsNothing);
    expect(tester.getTopLeft(find.text('Perdão')).dy, tester.getTopLeft(find.text('Sabedoria')).dy);
    await tester.tap(find.text('Jo 3:16'));
    expect(query, 'Jo 3:16');
    await tester.tap(find.text('Sabedoria'));
    expect(query, 'Sabedoria');
    await tester.tap(find.text('Ver todos'));
    await tester.pumpAndSettle();
    expect(find.text('Assuntos bíblicos'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Coragem'), 120, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Coragem'));
    await tester.pumpAndSettle();
    expect(query, 'Coragem');
  });
  test('Completa referências parciais a partir dos livros instalados', () {
    expect(referenceSuggestions(data, 'Jo'), ['João 3']);
    expect(referenceSuggestions(data, 'Jó'), ['Jó 1']);
    expect(referenceSuggestions(data, '1Co13'), ['1 Coríntios 13']);
    expect(referenceSuggestions(data, 'Jo 3:'), ['João 3:16', 'João 3:18']);
    expect(referenceSuggestions(data, 'Salm'), ['Salmos']);
    expect(referenceSuggestions(data, 'Jo 99:'), isEmpty);
  });
  test('Completa a última palavra com vocabulário local e invalida ao trocar tradução', () {
    final search = BibleSearch();
    expect(search.wordSuggestions(data, 'am'), isEmpty);
    search.find(data, 'am', SearchScope.all, SearchMode.prefix, '');
    expect(search.wordSuggestions(data, 'am'), ['amor', 'amou']);
    expect(search.wordSuggestions(data, 'Deus am'), ['Deus amor', 'Deus amou']);
    const other = Bible('bpm', 'Outra', '', [Book('PSA', 'Salmos', [Chapter(1, [Verse('1', 'Amém.')])])]);
    expect(search.wordSuggestions(other, 'am'), isEmpty);
    search.find(other, 'am', SearchScope.all, SearchMode.prefix, '');
    expect(search.wordSuggestions(other, 'am'), ['amem']);
  });
  testWidgets('Histórico fica dentro do campo e permite excluir e selecionar', (tester) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    final recent = ['Sabedoria', 'Perdão'];
    String? submitted;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StatefulBuilder(builder: (context, refresh) =>
      ListenableBuilder(listenable: focus, builder: (context, _) => Column(children: [
        SearchInputPanel(controller: controller, focus: focus, recent: recent, suggestions: const [],
          panelHeight: 220, onChanged: (value) => refresh(() {}),
          onSearch: (value) { submitted = value; controller.text = value; focus.unfocus(); refresh(() {}); },
          onClearQuery: () { controller.clear(); refresh(() {}); },
          onRemove: (value) => refresh(() => recent.remove(value)),
          onClearHistory: () => refresh(recent.clear)),
      ]))))));
    expect(find.text('Pesquisas recentes'), findsNothing);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('Pesquisas recentes'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Excluir pesquisa: Sabedoria'));
    await tester.pumpAndSettle();
    expect(find.text('Sabedoria'), findsNothing);
    expect(focus.hasFocus, isTrue);
    await tester.tap(find.text('Perdão'));
    await tester.pumpAndSettle();
    expect(submitted, 'Perdão');
    expect(tester.takeException(), isNull);
    expect(find.text('Pesquisas recentes'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    focus.dispose();
  });
}
