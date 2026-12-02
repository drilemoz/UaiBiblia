import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/bible.dart';
import 'package:uai_biblia/reading_plan.dart';

const fixture=Bible('bl','Teste','',[
  Book('GEN','Gênesis',[Chapter(1,[Verse('1','Texto')]),Chapter(2,[Verse('1','Texto')])]),
  Book('PSA','Salmos',[Chapter(23,[Verse('1','Texto')]),Chapter(27,[Verse('1','Texto')])]),
]);
void main(){
  test('Planos usam capítulos existentes e referências estáveis',(){
    expect(planChapters(fixture,'bible'),['GEN/1','GEN/2','PSA/23','PSA/27']);
    expect(planChapters(fixture,'psalms'),['PSA/23','PSA/27']);
    expect(planChapters(fixture,'faith'),['PSA/23','PSA/27']);
  });
  test('Confirmação explícita, sem contagem duplicada, e desfazer',(){
    final p=ReadingPlan(), day=DateTime(2026,12,2);
    expect(p.today(day),0);
    p.setDone('GEN/1',true,day);
    p.setDone('GEN/1',true,day.add(const Duration(days:1)));
    expect(p.today(day),1);
    expect(p.today(day.add(const Duration(days:1))),0);
    expect(p.next(planChapters(fixture,'bible'),2),['GEN/2','PSA/23']);
    p.setDone('GEN/1',false,day);
    expect(p.today(day),0);
  });
  test('Preferências e confirmações persistem, dados inválidos são ignorados',(){
    final p=ReadingPlan()..active='psalms'..goal=2;
    p.setDone('PSA/23',true,DateTime(2026,12,2));
    p.setDone('INVALID/1',true,DateTime(2026,12,2));
    final restored=ReadingPlan()..restore(p.encode(),planChapters(fixture,'bible').toSet());
    expect(restored.active,'psalms');expect(restored.goal,2);
    expect(restored.completed,{'PSA/23':'2026-12-02'});
    final invalid=ReadingPlan()..restore('{bad',{});
    expect(invalid.goal,3);expect(invalid.completed,isEmpty);
  });
  test('Sequência diária considera mudança de data, pausa e lacuna',(){
    final p=ReadingPlan();
    p.setDone('GEN/1',true,DateTime(2026,11,30));
    p.setDone('GEN/2',true,DateTime(2026,12,1));
    expect(p.streak(DateTime(2026,12,1)),2);
    expect(p.streak(DateTime(2026,12,2)),2);
    expect(p.streak(DateTime(2026,12,3)),0);
    p.setDone('PSA/23',true,DateTime(2026,12,3));
    expect(p.streak(DateTime(2026,12,3)),1);
  });
}
