import 'dart:convert';
import 'bible.dart';
import 'home_content.dart';

const planNames = <String,String>{
  'bible':'Bíblia completa', 'nt':'Novo Testamento',
  'psalms':'Salmos', 'faith':'7 capítulos de fé e esperança',
};
const faithChapters = ['PSA/23','PSA/27','ISA/40','JHN/14','ROM/8','HEB/11','PHP/4'];

/// Chapter identities are independent of the selected Bible translation.
List<String> planChapters(Bible bible, String plan) {
  final result = <String>[];
  for (var i=0;i<bible.books.length;i++) {
    final book=bible.books[i];
    if (plan=='nt' && i<39) continue;
    if (plan=='psalms' && book.code!='PSA') continue;
    for (final chapter in book.chapters) {
      result.add('${book.code}/${chapter.number}');
    }
  }
  if (plan=='faith') {
    final available=result.toSet();
    return faithChapters.where(available.contains).toList();
  }
  return result;
}

/// Explicit confirmations only: opening a chapter never marks it complete.
class ReadingPlan {
  String active='bible';
  int goal=3;
  final completed=<String,String>{};

  void restore(String? raw, Set<String> valid) {
    if (raw==null) return;
    try {
      final data=jsonDecode(raw);
      if (data is! Map || data['schema']!=1) return;
      final selected=data['active'];
      final target=data['goal'];
      if (selected is String && planNames.containsKey(selected)) active=selected;
      if (target is int && target>=1 && target<=10) goal=target;
      final entries=data['completed'];
      if (entries is Map) {
        for (final entry in entries.entries) {
          final key=entry.key, value=entry.value;
          if (key is! String || !valid.contains(key) || value is! String) continue;
          final date=DateTime.tryParse(value);
          if (date!=null && readingDay(date)==value) completed[key]=value;
        }
      }
    } catch (_) { /* ignore invalid local data */ }
  }
  String encode()=>jsonEncode({'schema':1,'active':active,'goal':goal,'completed':completed});
  bool isDone(String id)=>completed.containsKey(id);
  void setDone(String id,bool done,DateTime date) {
    if (done) {completed.putIfAbsent(id,()=>readingDay(date));}
    else {completed.remove(id);}
  }
  int today(DateTime date)=>completed.values.where((day)=>day==readingDay(date)).length;
  int count(Iterable<String> chapters)=>chapters.where(isDone).length;
  List<String> next(Iterable<String> chapters,int limit)=>chapters.where((id)=>!isDone(id)).take(limit).toList();
  int streak(DateTime date) {
    final days=completed.values.toSet();
    var day=DateTime.utc(date.year,date.month,date.day);
    if (!days.contains(readingDay(day))) day=day.subtract(const Duration(days:1));
    var total=0;
    while(days.contains(readingDay(day))) {total++;day=day.subtract(const Duration(days:1));}
    return total;
  }
}
