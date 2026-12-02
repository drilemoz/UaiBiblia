import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/bible.dart';
import 'package:uai_biblia/study_library.dart';

const oldBook = Book('PSA', 'Salmos', [Chapter(23, [
  Verse('1', 'O Senhor é meu pastor.'),
  Verse('2', 'Águas tranquilas e fé.'),
  Verse('3', 'A esperança fortalece.'),
])]);
const newBook = Book('JHN', 'João', [Chapter(3, [
  Verse('1', 'Um homem.'),
  Verse('16', 'Deus amou o mundo.'),
  Verse('17', 'Deus enviou seu Filho.'),
])]);
final fixture = Bible('bl', 'Teste', '', [oldBook, ...List.filled(38, const Book('X', 'Outro', [])), newBook]);
const first = 'bl/PSA/23/1';
const second = 'bl/PSA/23/2';

void main() {
  test('Pastas permitem múltiplas associações e nomes únicos', () {
    final folders = StudyFolders();
    expect(folders.create(' Fé '), isTrue);
    expect(folders.create('fe'), isFalse);
    expect(folders.create('Estudo'), isTrue);
    folders.add('Fé', [first, second]);
    folders.add('Estudo', [first]);
    expect(folders.rename('Fé', 'Esperança'), isTrue);
    expect(folders.folders['Esperança'], {first, second});
    folders.removeFavorite(first);
    expect(folders.folders['Esperança'], {second});
    expect(folders.folders['Estudo'], isEmpty);
  });
  test('Persistência e restauração não alteram favoritos legados', () {
    final saved = {first};
    final folders = StudyFolders()..create('Estudo')..add('Estudo', [first, second]);
    final restored = StudyFolders()..restore(folders.encode(), saved);
    expect(restored.folders['Estudo'], {first});
    expect(saved, {first});
    restored.restore('inválido', saved);
    expect(restored.folders['Estudo'], {first});
    restored.folders.remove('Estudo');
    expect(saved, {first});
  });
  test('Referência resolve tradução específica e ignora IDs inválidos', () {
    final bibles = {'bl': fixture};
    expect(StudyEntry.resolve(first, bibles)?.verse.text, oldBook.chapters.first.verses.first.text);
    expect(StudyEntry.resolve('bl/PSA', bibles), isNull);
    expect(StudyEntry.resolve('bpm/PSA/23/1', bibles), isNull);
  });
  test('Busca ignora acentos e distingue frases e palavras completas', () {
    final search = BibleSearch();
    expect(search.find(fixture, 'aguas tranquilas', SearchScope.all, SearchMode.phrase, '' ).single.id, second);
    expect(search.find(fixture, 'pastor senhor', SearchScope.all, SearchMode.words, '').single.id, first);
    expect(search.find(fixture, 'pastor senhor', SearchScope.all, SearchMode.phrase, ''), isEmpty);
    expect(search.find(fixture, 'fe', SearchScope.all, SearchMode.words, '').single.id, second);
  });
  test('Busca por referência exata, intervalo e testamento', () {
    final search = BibleSearch();
    expect(search.find(fixture, 'Joao 3:16', SearchScope.all, SearchMode.phrase, '').single.verse.number, '16');
    expect(search.find(fixture, 'JHN 3:16-17', SearchScope.newTestament, SearchMode.phrase, '').map((e) => e.verse.number), ['16','17']);
    expect(search.find(fixture, 'João 3', SearchScope.old, SearchMode.phrase, ''), isEmpty);
    expect(search.find(fixture, 'Deus', SearchScope.book, SearchMode.phrase, 'PSA'), isEmpty);
  });
  test('Cache de busca é reutilizado e invalidado por filtros', () {
    final search = BibleSearch();
    final a = search.find(fixture, 'Deus', SearchScope.all, SearchMode.phrase, '');
    expect(a.length, 2);
    expect(identical(a, search.find(fixture, 'Deus', SearchScope.all, SearchMode.phrase, '')), isTrue);
    expect(search.find(fixture, 'Deus', SearchScope.old, SearchMode.phrase, ''), isEmpty);
  });
}
