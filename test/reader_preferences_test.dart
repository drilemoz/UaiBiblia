import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/reader_preferences.dart';
import 'package:uai_biblia/release_notes.dart';
import 'package:uai_biblia/explanation_format.dart';

void main() {
  test('comparison excludes primary and missing translations', () {
    expect(comparisonTranslation('bl','bpm',['bl']), isNull);
    expect(comparisonTranslation('bl','bpm',['bl','bpm']), 'bpm');
    expect(comparisonTranslation('bpm','bpm',['bl','bpm']), 'bl');
  });
  test('legacy history and distribution footer are excluded from the notice', () {
    const notes='## Uai Bíblia\n### Novidades\n- **Texto**\n\n### Histórico da alpha.14\n- Antiga';
    expect(explanationPlainText(currentReleaseNotes(notes)), 'Uai Bíblia\n\nNovidades\n\n• Texto');
    expect(currentReleaseNotes('Atual\n\nAPKs Android assinados, detalhes'), 'Atual');
    expect(currentReleaseNotes('   '), 'Notas desta versão indisponíveis.');
  });
  testWidgets('text panel changes appearance and restores defaults', (tester) async {
    TextAppearance? changed;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:TextAppearancePanel(initial:const TextAppearance(font:24),onChanged:(v)=>changed=v,preview:'Texto bíblico',background:Colors.white,foreground:Colors.black))));
    expect(find.text('Tamanho do texto: 24'), findsOneWidget);
    expect(find.text('Gemini • Inteligência artificial'), findsNothing);
    await tester.tap(find.text('Justificado'));
    await tester.pump();
    expect(changed?.alignment, TextAlign.justify);
    final reset=find.text('Restaurar padrão');
    await tester.ensureVisible(reset);
    await tester.tap(reset);
    await tester.pump();
    expect(changed?.font,19);
    expect(changed?.justified,false);
    expect(tester.takeException(),isNull);
  });
  for(final width in [260.0,340.0]) {
    testWidgets('comparison adapts at $width dp', (tester) async {
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:width,child:const VerseComparison(primary:Text('Primária'),alternate:Text('Alternativa'),primaryLabel:'BL',alternateLabel:'BPM',horizontal:true,color:Colors.brown))))));
      final a=tester.getTopLeft(find.text('BL'));
      final b=tester.getTopLeft(find.text('BPM'));
      if(width<300){expect(b.dy,greaterThan(a.dy));}else{expect(b.dy,closeTo(a.dy,.01));expect(b.dx,greaterThan(a.dx));}
      expect(tester.takeException(),isNull);
    });
  }
}
