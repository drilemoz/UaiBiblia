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
  testWidgets('Sugestões iniciam consulta e histórico pode ser limpo', (tester) async {
    String? query;
    var cleared = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SearchStart(recent: const ['amor'],
      onSearch: (value) => query = value, onClear: () => cleared = true))));
    await tester.tap(find.text('Jo 3:16'));
    expect(query, 'Jo 3:16');
    await tester.tap(find.text('Limpar'));
    expect(cleared, isTrue);
  });
}
