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
enum SearchMode { phrase, words }
String searchNormalize(String value) => normalize(value).trim().replaceAll(RegExp(r'\s+'), ' ');

/// A single cached scan per query/filter/translation, not per widget rebuild.
class BibleSearch {
  Bible? _bible;
  String? _key;
  List<StudyEntry> _results = const [];

  List<StudyEntry> find(Bible bible, String query, SearchScope scope,
      SearchMode mode, String bookCode) {
    final term = searchNormalize(query);
    final key = '${scope.name}/${mode.name}/${scope == SearchScope.book ? bookCode : ''}/$term';
    if (identical(bible, _bible) && _key == key) return _results;
    _bible = bible;
    _key = key;
    final results = <StudyEntry>[];
    _results = results;
    if (term.length < 2) return results;
    final reference = RegExp(r'^(.+?)\s+(\d+)(?:\s*:\s*(\d+)(?:\s*[-–]\s*(\d+))?)?$').firstMatch(term);
    final referenceBooks = reference == null ? <Book>[] : bible.books.where((b) =>
        searchNormalize(b.name) == reference.group(1) ||
        searchNormalize(b.code) == reference.group(1)).toList();
    final wordPattern = RegExp(r'[a-z0-9]+');
    final words = wordPattern.allMatches(term).map((m) => m.group(0)!).toSet();
    for (var b = 0; b < bible.books.length; b++) {
      final book = bible.books[b];
      if (scope == SearchScope.old && b >= 39 ||
          scope == SearchScope.newTestament && b < 39 ||
          scope == SearchScope.book && book.code != bookCode) continue;
      if (referenceBooks.isNotEmpty && !referenceBooks.contains(book)) continue;
      for (var c = 0; c < book.chapters.length; c++) {
        final chapter = book.chapters[c];
        if (reference != null && referenceBooks.isNotEmpty && chapter.number != int.tryParse(reference.group(2)!)) continue;
        for (var v = 0; v < chapter.verses.length; v++) {
          final verse = chapter.verses[v];
          bool matches;
          if (reference != null && referenceBooks.isNotEmpty) {
            final first = int.tryParse(reference.group(3) ?? '');
            final last = int.tryParse(reference.group(4) ?? '') ?? first;
            final number = int.tryParse(verse.number);
            matches = first == null || (number != null && last != null && number >= first && number <= last);
          } else {
            final text = searchNormalize('${book.name} ${chapter.number}:${verse.number} ${verse.text}');
            if (mode == SearchMode.phrase) {
              matches = text.contains(term);
            } else {
              final tokens = wordPattern.allMatches(text).map((m) => m.group(0)!).toSet();
              matches = words.isNotEmpty && tokens.containsAll(words);
            }
          }
          if (matches) results.add(StudyEntry('${bible.id}/${book.code}/${chapter.number}/${verse.number}', bible, b, c, v));
        }
      }
    }
    return results;
  }
}
