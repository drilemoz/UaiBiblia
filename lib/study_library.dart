import 'dart:convert';
import 'bible.dart';

/// Additional organization; legacy favorites, highlights and notes keep their
/// original translation-specific keys and storage.
class StudyFolders {
  final Map<String, Set<String>> folders = {};

  bool create(String name) {
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 60 ||
        folders.keys.any((key) => normalize(key) == normalize(clean))) {
      return false;
    }
    folders[clean] = <String>{};
    return true;
  }

  bool rename(String old, String name) {
    final clean = name.trim();
    if (!folders.containsKey(old) || clean.isEmpty || clean.length > 60 ||
        folders.keys.any((key) => key != old && normalize(key) == normalize(clean))) {
      return false;
    }
    final items = folders.remove(old)!;
    folders[clean] = items;
    return true;
  }

  void add(String folder, Iterable<String> ids) {
    folders[folder]?.addAll(ids);
  }
  void removeFavorite(String id) {
    for (final entries in folders.values) {
      entries.remove(id);
    }
  }

  String encode() => jsonEncode({
    'schemaVersion': 1,
    'folders': folders.map((key, value) => MapEntry(key, value.toList())),
  });

  void restore(String? raw, Set<String> favorites) {
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['schemaVersion'] != 1 || decoded['folders'] is! Map) return;
      final next = StudyFolders();
      final entries = decoded['folders'] as Map;
      for (final entry in entries.entries) {
        final name = entry.key;
        final items = entry.value;
        if (name is String && items is List && next.create(name)) {
          next.add(name.trim(), items.whereType<String>().where(favorites.contains));
        }
      }
      folders.clear();
      folders.addAll(next.folders);
    } catch (_) {
      // Ignore invalid optional organization data; do not touch legacy records.
    }
  }
}

class StudyEntry {
  const StudyEntry(this.id, this.bible, this.b, this.c, this.v);
  final String id;
  final Bible bible;
  final int b, c, v;
  Verse get verse => bible.books[b].chapters[c].verses[v];
  String get label => '${bible.books[b].name} ${bible.books[b].chapters[c].number}:${verse.number}';
  static StudyEntry? resolve(String id, Map<String, Bible> bibles) {
    final parts = id.split('/');
    if (parts.length != 4) return null;
    final data = bibles[parts[0]];
    if (data == null) return null;
    final b = data.books.indexWhere((book) => book.code == parts[1]);
    if (b < 0) return null;
    final c = data.books[b].chapters.indexWhere((chapter) => chapter.number == int.tryParse(parts[2]));
    if (c < 0) return null;
    final v = data.books[b].chapters[c].verses.indexWhere((verse) => verse.number == parts[3]);
    return v < 0 ? null : StudyEntry(id, data, b, c, v);
  }
}

enum SearchScope { all, old, newTestament, book }
enum SearchMode { phrase, words, any, prefix }
enum SearchOrder { canonical, relevance }
String searchNormalize(String value) => normalize(value).trim().replaceAll(RegExp(r'\s+'), ' ');

final _searchTokens = RegExp(r'[a-z0-9]+');
final _searchDigits = RegExp(r'[0-9]');
List<String> searchWords(String value) => _searchTokens.allMatches(normalize(value))
    .map((match) => match.group(0)!).toList(growable: false);
String _phrase(String value) => searchWords(value).join(' ');

// Portuguese aliases, plus the canonical USFM code and installed book name.
const _aliases = <String, String>{
  'GEN':'gn ge gen', 'EXO':'ex exo', 'LEV':'lv lev', 'NUM':'nm num',
  'DEU':'dt deu', 'JOS':'js jos', 'JDG':'jz juizes', 'RUT':'rt rut',
  '1SA':'1sm 1sa', '2SA':'2sm 2sa', '1KI':'1rs 1re', '2KI':'2rs 2re',
  '1CH':'1cr', '2CH':'2cr', 'EZR':'ed edr', 'NEH':'ne nee', 'EST':'et est',
  'JOB':'job', 'PSA':'sl sal salmo', 'PRO':'pv pr prov', 'ECC':'ec ecl',
  'SNG':'ct cant cantares', 'ISA':'is isa', 'JER':'jr jer', 'LAM':'lm lam',
  'EZK':'ez eze', 'DAN':'dn dan', 'HOS':'os ose', 'JOL':'jl joel', 'AMO':'am amo',
  'OBA':'ob abd', 'JON':'jn jon', 'MIC':'mq miq', 'NAM':'na nau',
  'HAB':'hc hab', 'ZEP':'sf sof', 'HAG':'ag age', 'ZEC':'zc zac', 'MAL':'ml mal',
  'MAT':'mt mat', 'MRK':'mc mar', 'LUK':'lc luc', 'JHN':'jo joo', 'ACT':'at ato',
  'ROM':'rm rom', '1CO':'1co 1cor', '2CO':'2co 2cor', 'GAL':'gl gal',
  'EPH':'ef efe', 'PHP':'fp fl filip', 'COL':'cl col', '1TH':'1ts 1tes',
  '2TH':'2ts 2tes', '1TI':'1tm 1tim', '2TI':'2tm 2tim', 'TIT':'tt tit',
  'PHM':'fm flm', 'HEB':'hb heb', 'JAS':'tg tia', '1PE':'1pe 1ped',
  '2PE':'2pe 2ped', '1JN':'1jo 1joo', '2JN':'2jo 2joo', '3JN':'3jo 3joo',
  'JUD':'jd jud', 'REV':'ap apo',
};

String _bookKey(String value) => searchWords(value).join();
Book? _referenceBook(Bible bible, String raw) {
  final name = raw.trim().toLowerCase();
  final key = _bookKey(raw);
  // "Jo" conventionally abbreviates João; the accented Jó is Job.
  if (key == 'jo') {
    final code = name.replaceAll('.', '') == 'jó' ? 'JOB' : 'JHN';
    for (final book in bible.books) { if (book.code == code) return book; }
    return null;
  }
  for (final book in bible.books) {
    if (_bookKey(book.name) == key || book.code.toLowerCase() == key) return book;
  }
  for (final book in bible.books) {
    if ((_aliases[book.code] ?? '').split(' ').contains(key) && key.isNotEmpty) return book;
  }
  return null;
}

class _ReferenceQuery {
  const _ReferenceQuery(this.book, this.chapter, this.first, this.last);
  final Book book;
  final int? chapter, first, last;
  static _ReferenceQuery? parse(Bible bible, String query) {
    final match = RegExp(r'^(.+?)\s*(\d+)(?:\s*[:.,]\s*(\d+)(?:\s*[-–—]\s*(\d+))?)?$').firstMatch(query);
    if (match != null) {
      final book = _referenceBook(bible, match.group(1)!);
      if (book != null) {
        final first = int.tryParse(match.group(3) ?? '');
        return _ReferenceQuery(book, int.tryParse(match.group(2)!), first,
          int.tryParse(match.group(4) ?? '') ?? first);
      }
    }
    // Full book names (not short aliases) may also open the whole book.
    for (final book in bible.books) {
      if (_bookKey(query) == _bookKey(book.name) &&
          (_bookKey(query) != 'jo' || query.toLowerCase() == 'jó')) {
        return _ReferenceQuery(book, null, null, null);
      }
    }
    return null;
  }
  bool includes(String verse) {
    final start = first, end = last;
    if (start == null || end == null) return true;
    if (start < 1 || end < start) return false;
    final number = RegExp(r'^(\d+)(?:[-–](\d+))?[a-z]?$').firstMatch(verse);
    if (number == null) return false;
    final a = int.parse(number.group(1)!);
    final b = int.tryParse(number.group(2) ?? '') ?? a;
    return a <= end && b >= start;
  }
}

class _IndexedVerse {
  _IndexedVerse(this.entry) : text = ' ${_phrase(entry.verse.text)} ';
  final StudyEntry entry;
  final String text;
}

/// Lazy single-translation index and bounded last-query cache. Bible texts
/// remain untouched; punctuation is treated as a word separator for matching.
class BibleSearch {
  Bible? _bible;
  String? _key;
  List<_IndexedVerse> _index = const [];
  List<StudyEntry> _results = const [];
  final _vocabulary = <String>{};

  List<StudyEntry> find(Bible bible, String query, SearchScope scope,
      SearchMode mode, String bookCode, {SearchOrder order = SearchOrder.canonical}) {
    final term = query.trim();
    if (term.length < 2 || term.length > 160) return const [];
    if (!identical(bible, _bible)) {
      _bible = bible;
      _key = null;
      _results = const [];
      _index = [];
      _vocabulary.clear();
    }
    final key = '${scope.name}/${mode.name}/${order.name}/$bookCode/$term';
    if (_key == key) return _results;
    final ref = _ReferenceQuery.parse(bible, term);
    bool inScope(int b, Book book) => switch (scope) {
      SearchScope.all => true,
      SearchScope.old => b < 39,
      SearchScope.newTestament => b >= 39,
      SearchScope.book => book.code == bookCode,
    };
    final results = <StudyEntry>[];
    if (ref != null) {
      // Reference lookup does not require building the full text index.
      final b = bible.books.indexOf(ref.book);
      if (inScope(b, ref.book)) {
        for (var c = 0; c < ref.book.chapters.length; c++) {
          final chapter = ref.book.chapters[c];
          if (ref.chapter != null && chapter.number != ref.chapter) continue;
          for (var v = 0; v < chapter.verses.length; v++) {
            if (ref.includes(chapter.verses[v].number)) {
              results.add(_entry(bible, b, c, v));
            }
          }
        }
      }
    } else {
      final words = searchWords(term).toSet();
      if (words.isNotEmpty) {
        if (_index.isEmpty) {
          for (var b = 0; b < bible.books.length; b++) {
            for (var c = 0; c < bible.books[b].chapters.length; c++) {
              for (var v = 0; v < bible.books[b].chapters[c].verses.length; v++) {
                final indexed = _IndexedVerse(_entry(bible, b, c, v));
                _index.add(indexed);
                _vocabulary.addAll(indexed.text.trim().split(' ').where((word) => word.length >= 2 && !_searchDigits.hasMatch(word)));
              }
            }
          }
        }
        final phrase = ' ${_phrase(term)} ';
        final needles = words.map((word) => ' $word ').toList(growable: false);
        final ranked = <({StudyEntry entry, int score, int position})>[];
        for (var i = 0; i < _index.length; i++) {
          final row = _index[i];
          if (!inScope(row.entry.b, bible.books[row.entry.b])) continue;
          final exact = row.text.contains(phrase);
          final count = mode == SearchMode.prefix
              ? words.where((word) => row.text.contains(' $word')).length
              : needles.where((needle) => row.text.contains(needle)).length;
          final matches = switch (mode) {
            SearchMode.phrase => exact,
            SearchMode.words => count == needles.length,
            SearchMode.any => count > 0,
            SearchMode.prefix => count == needles.length,
          };
          if (!matches) continue;
          if (order == SearchOrder.canonical) {
            results.add(row.entry);
          } else {
            ranked.add((entry: row.entry, score: count * 2 + (exact ? 1 : 0), position: i));
          }
        }
        ranked.sort((a, b) {
          final score = b.score.compareTo(a.score);
          return score == 0 ? a.position.compareTo(b.position) : score;
        });
        results.addAll(ranked.map((row) => row.entry));
      }
    }
    _key = key;
    return _results = List.unmodifiable(results);
  }

  /// Completes the final word using the already-built local index. Does not
  /// build an index merely because the search box received focus.
  List<String> wordSuggestions(Bible bible, String query, {int limit = 5}) {
    if (!identical(bible, _bible) || limit <= 0 || query.length > 160) return const [];
    final match = RegExp(r'[a-zA-ZÀ-ÖØ-öø-ÿ]+$').firstMatch(query);
    if (match == null) return const [];
    final prefix = normalize(match.group(0)!);
    if (prefix.length < 2) return const [];
    final words = _vocabulary.where((word) => word != prefix && word.startsWith(prefix)).toList();
    words.sort((a, b) {
      final length = a.length.compareTo(b.length);
      return length == 0 ? a.compareTo(b) : length;
    });
    return words.map((word) => '${query.substring(0, match.start)}$word')
        .where((value) => value.length <= 160).take(limit).toList();
  }

  StudyEntry _entry(Bible bible, int b, int c, int v) {
    final book = bible.books[b], chapter = bible.books[b].chapters[c];
    return StudyEntry('${bible.id}/${book.code}/${chapter.number}/${chapter.verses[v].number}', bible, b, c, v);
  }
}

/// Original string offsets, so accents and punctuation remain unmodified.
List<({int start, int end})> searchHighlights(String text, String query, {bool prefix = false}) {
  final words = searchWords(query).toSet();
  return RegExp(r'[a-zA-ZÀ-ÖØ-öø-ÿ0-9]+').allMatches(text)
      .where((m) {
        final token = normalize(m.group(0)!);
        return prefix ? words.any((word) => token.startsWith(word)) : words.contains(token);
      })
      .map((m) => (start: m.start, end: m.end)).toList(growable: false);
}

bool isBibleReference(Bible bible, String query) => _ReferenceQuery.parse(bible, query.trim()) != null;

/// Suggestions use only the installed book/chapter/verse numbers. A partial
/// reference is not treated as an exact reference until the user chooses it.
List<String> referenceSuggestions(Bible bible, String query, {int limit = 5}) {
  final term = query.trim();
  if (term.isEmpty || term.length > 160 || limit <= 0) return const [];
  final match = RegExp(r'^(.+?)\s*(\d+)(?:\s*[:.,]\s*(\d*))?$').firstMatch(term);
  final suggestions = <String>[];
  if (match != null) {
    final book = _referenceBook(bible, match.group(1)!);
    if (book == null) return const [];
    final chapterPrefix = match.group(2)!;
    final versePrefix = match.group(3);
    for (final chapter in book.chapters) {
      if (versePrefix == null) {
        if (chapter.number.toString().startsWith(chapterPrefix)) {
          suggestions.add('${book.name} ${chapter.number}');
        }
      } else if (chapter.number.toString() == chapterPrefix) {
        for (final verse in chapter.verses) {
          final number = RegExp(r'^\d+').stringMatch(verse.number);
          if (number != null && number.startsWith(versePrefix)) {
            suggestions.add('${book.name} ${chapter.number}:$number');
            if (suggestions.length >= limit) break;
          }
        }
      }
      if (suggestions.length >= limit) break;
    }
  } else {
    final prefix = _bookKey(term);
    if (prefix.length < 2 || RegExp(r'[^a-zA-ZÀ-ÖØ-öø-ÿ0-9.\s]').hasMatch(term)) return const [];
    final exact = _referenceBook(bible, term);
    if (exact != null) {
      for (final chapter in exact.chapters.take(limit)) {
        suggestions.add('${exact.name} ${chapter.number}');
      }
    } else {
      for (final book in bible.books) {
        final aliases = (_aliases[book.code] ?? '').split(' ');
        if (_bookKey(book.name).startsWith(prefix) || book.code.toLowerCase().startsWith(prefix) ||
            aliases.any((alias) => alias.startsWith(prefix))) {
          suggestions.add(book.name);
          if (suggestions.length >= limit) break;
        }
      }
    }
  }
  return suggestions.toSet().take(limit).toList();
}
