import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/bible.dart';
import 'package:uai_biblia/home_content.dart';

const fixture=Bible('bl','Teste','',[
  Book('HEB','Hebreus',[Chapter(11,[Verse('1','Fé'),Verse('2','Testemunho')])]),
  Book('ROM','Romanos',[Chapter(10,[Verse('17','Ouvir')])]),
]);
void main(){
  test('Versículo diário estável durante o dia e rotativo',(){
    final a=dailyPassage(fixture,DateTime(2026,12,1,1));
    final b=dailyPassage(fixture,DateTime(2026,12,1,23));
    final c=dailyPassage(fixture,DateTime(2026,12,2));
    expect(a.id,b.id);expect(a.id,isNot(c.id));expect(a.text(fixture),isNotNull);
  });
  test('Sorteio retorna referências reais e evita a anterior',(){
    final r=Random(42);
    var previous=randomPassage(fixture,r);
    for(var i=0;i<10;i++){
      final next=randomPassage(fixture,r,exclude:{previous.id});
      expect(next.locate(fixture),isNotNull);expect(next.id,isNot(previous.id));previous=next;
    }
  });
  test('Referência ausente não aponta para versículo incorreto',(){
    expect(const PassageRef('HEB',11,'9').locate(fixture),isNull);
    expect(const PassageRef('HEB',11,'1').label(fixture),'Hebreus 11:1');
  });
  test('Histórico deduplica capítulos e registra dias distintos',(){
    final a=ReadingActivity();
    a.visit('ROM',10,DateTime(2026,12,1));a.visit('HEB',11,DateTime(2026,12,1));a.visit('ROM',10,DateTime(2026,12,2));
    expect(a.chapters.length,2);expect(a.days.length,2);expect(a.recent,['ROM/10','HEB/11']);
    final b=ReadingActivity()..restore(a.chapters.toList(),a.days.toList(),a.recent);
    expect(b.recent,a.recent);expect(b.chapters,a.chapters);
  });
}
