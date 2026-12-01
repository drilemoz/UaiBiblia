import 'dart:convert';
class Verse {
  final String number, text;
  const Verse(this.number, this.text);
}
class Chapter {
  final int number;
  final List<Verse> verses;
  const Chapter(this.number, this.verses);
}
class Book {
  final String code, name;
  final List<Chapter> chapters;
  const Book(this.code, this.name, this.chapters);
}
class Bible {
  final String id, name, credit;
  final List<Book> books;
  const Bible(this.id, this.name, this.credit, this.books);
  factory Bible.parse(String raw, {required String expectedId}) {
    final data = jsonDecode(raw) as Map<String,dynamic>;
    if (data['id'] != expectedId) throw const FormatException('Tradução incorreta');
    final books = (data['books'] as List).map((b) => Book(b['code'] as String,b['name'] as String,(b['chapters'] as List).map((c) => Chapter(c['number'] as int,(c['verses'] as List).map((v) => Verse(v['number'] as String,v['text'] as String)).toList())).toList())).toList();
    if (books.length != 66 || books.map((b)=>b.code).toSet().length != 66 || books.any((b)=>b.chapters.isEmpty || b.chapters.any((c)=>c.verses.isEmpty || c.verses.any((v)=>v.text.trim().isEmpty)))) throw const FormatException('Bíblia incompleta');
    final total=books.fold<int>(0,(n,b)=>n+b.chapters.fold<int>(0,(m,c)=>m+c.verses.length));
    if(total<29000 || total>33000) throw const FormatException('Quantidade de versículos inválida');
    return Bible(data['id'] as String,data['name'] as String,data['credit'] as String,books);
  }
  Verse? find(String code,int chapter,String verse) {
    for(final b in books) {if(b.code!=code) continue; for(final c in b.chapters) {if(c.number!=chapter) continue;for(final v in c.verses){if(v.number==verse)return v;}}}return null;
  }
}
String normalize(String text) {
  const accented='áàâãäéèêëíìîïóòôõöúùûüç';
  const plain='aaaaaeeeeiiiiooooouuuuc';
  var result=text.toLowerCase();
  for(var i=0;i<accented.length;i++){result=result.replaceAll(accented[i],plain[i]);}
  return result;
}
