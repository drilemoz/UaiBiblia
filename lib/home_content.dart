import 'dart:math';
import 'bible.dart';

/// Stable reference independent of translation and list position.
class PassageRef {
  const PassageRef(this.book, this.chapter, this.verse);
  final String book, verse;
  final int chapter;
  String get id => '$book/$chapter/$verse';
  ({int b, int c, int v})? locate(Bible bible) {
    final b = bible.books.indexWhere((item) => item.code == book);
    if (b < 0) return null;
    final c = bible.books[b].chapters.indexWhere((item) => item.number == chapter);
    if (c < 0) return null;
    final v = bible.books[b].chapters[c].verses.indexWhere((item) => item.number == verse);
    return v < 0 ? null : (b:b,c:c,v:v);
  }
  Verse? text(Bible bible) => bible.find(book,chapter,verse);
  String label(Bible bible) {
    final position=locate(bible);
    return '${position == null ? book : bible.books[position.b].name} $chapter:$verse';
  }
}

const themes = <String,List<PassageRef>>{
  'Fé': [PassageRef('HEB',11,'1'),PassageRef('ROM',10,'17'),PassageRef('MRK',11,'24'),PassageRef('PRO',3,'5')],
  'Esperança': [PassageRef('ROM',15,'13'),PassageRef('ISA',40,'31'),PassageRef('PSA',42,'11'),PassageRef('LAM',3,'22')],
  'Amor': [PassageRef('JHN',3,'16'),PassageRef('1CO',13,'4'),PassageRef('1JN',4,'19'),PassageRef('ROM',12,'10')],
  'Paz': [PassageRef('JHN',14,'27'),PassageRef('PHP',4,'7'),PassageRef('PSA',4,'8'),PassageRef('MAT',5,'9')],
  'Perdão': [PassageRef('EPH',4,'32'),PassageRef('COL',3,'13'),PassageRef('1JN',1,'9'),PassageRef('MAT',6,'14')],
  'Coragem': [PassageRef('JOS',1,'9'),PassageRef('PSA',27,'1'),PassageRef('PHP',4,'13'),PassageRef('ISA',41,'10')],
  'Gratidão': [PassageRef('PSA',100,'4'),PassageRef('1TH',5,'18'),PassageRef('COL',3,'15'),PassageRef('PSA',118,'24')],
};

String readingDay(DateTime date) => '${date.year.toString().padLeft(4,'0')}-${date.month.toString().padLeft(2,'0')}-${date.day.toString().padLeft(2,'0')}';
PassageRef dailyPassage(Bible bible, DateTime date) {
  final candidates=themes.values.expand((items)=>items).where((r)=>r.text(bible)!=null).toList();
  final day=DateTime.utc(date.year,date.month,date.day).difference(DateTime.utc(2020)).inDays;
  if(candidates.isNotEmpty)return candidates[day % candidates.length];
  final b=bible.books.first,c=b.chapters.first;
  return PassageRef(b.code,c.number,c.verses.first.number);
}

/// Uniform random verse, without building a second copy of the entire Bible.
PassageRef randomPassage(Bible bible, Random random, {Set<String> exclude=const {}}) {
  var total=0;
  for(final b in bible.books){for(final c in b.chapters){total+=c.verses.length;}}
  PassageRef? candidate;
  for(var attempt=0;attempt<12;attempt++){
    var index=random.nextInt(total);
    outer:for(final b in bible.books){for(final c in b.chapters){
      if(index<c.verses.length){candidate=PassageRef(b.code,c.number,c.verses[index].number);break outer;}
      index-=c.verses.length;
    }}
    if(candidate!=null&&!exclude.contains(candidate.id))return candidate;
  }
  // Ensure an eligible verse is used even if all random attempts hit exclusions.
  for(final b in bible.books){for(final c in b.chapters){for(final v in c.verses){
    final fallback=PassageRef(b.code,c.number,v.number);
    if(!exclude.contains(fallback.id))return fallback;
  }}}
  return candidate!;
}

/// Records visits, not an unsupported claim that a chapter was read completely.
class ReadingActivity {
  final chapters=<String>{};
  final days=<String>{};
  final recent=<String>[];
  void restore(List<String> chapterIds,List<String> dates,List<String> visits){
    chapters.addAll(chapterIds.where((id)=>RegExp(r'^[A-Z0-9]+/[1-9]\d*$').hasMatch(id)));
    days.addAll(dates.where((id)=>RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(id)));
    recent.addAll(visits.where((id)=>RegExp(r'^[A-Z0-9]+/[1-9]\d*$').hasMatch(id)).take(100));
  }
  void visit(String book,int chapter,DateTime date){
    final id='$book/$chapter';
    chapters.add(id);days.add(readingDay(date));
    recent.remove(id);recent.insert(0,id);
    if(recent.length>100)recent.removeLast();
  }
}
