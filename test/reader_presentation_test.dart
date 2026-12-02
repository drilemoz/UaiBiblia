import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/explanation_format.dart';
import 'package:uai_biblia/reader_toolbar.dart';
import 'package:uai_biblia/verse_action_bar.dart';

void main() {
  const example = '### **Contexto**\nO Senhor é **meu pastor**.\n\n- Confiança\n2. Cuidado\n> Uma reflexão\n---\n**Aplicação**\nLeia com *atenção*.';
  test('headings, paragraphs, lists and quotes are preserved without markup', () {
    final blocks = parseExplanation(example);
    expect(blocks.map((b) => b.kind), [ExplanationKind.heading, ExplanationKind.paragraph,
      ExplanationKind.bullet, ExplanationKind.numbered, ExplanationKind.quote,
      ExplanationKind.divider, ExplanationKind.heading, ExplanationKind.paragraph]);
    expect(explanationPlainText(example), 'Contexto\n\nO Senhor é meu pastor.\n\n• Confiança\n\n2. Cuidado\n\nUma reflexão\n\nAplicação\n\nLeia com atenção.');
  });
  test('inline formatting retains ordinary text and unmatched punctuation', () {
    final spans = explanationSpans('A **fé** e a *esperança* em João 3:16. 2 * 3.').cast<TextSpan>();
    expect(spans.map((s) => s.text).join(), 'A fé e a esperança em João 3:16. 2 * 3.');
    expect(spans.firstWhere((s) => s.text == 'fé').style?.fontWeight, FontWeight.w700);
    expect(spans.firstWhere((s) => s.text == 'esperança').style?.fontStyle, FontStyle.italic);
    expect(explanationPlainText('Texto comum\nsem marcas.'), 'Texto comum\nsem marcas.');
    expect(parseExplanation('   \n').isEmpty, isTrue);
  });
  for (final brightness in Brightness.values) {
    testWidgets('formatted explanation in $brightness', (tester) async {
      await tester.pumpWidget(MaterialApp(theme: ThemeData(brightness: brightness),
        home: const Scaffold(body: SingleChildScrollView(child: ExplanationContent(text: example)))));
      expect(find.text('Contexto'), findsOneWidget);
      expect(find.text('O Senhor é meu pastor.'), findsOneWidget);
      expect(find.text('•'), findsOneWidget);
      expect(find.text('2.'), findsOneWidget);
      expect(find.text('Aplicação'), findsOneWidget);
      expect(find.text('### **Contexto**'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
  const labels = ['Versão', 'Offline', 'Gemini', 'Explicar', 'Texto', 'Comparar', 'Fundo'];
  for (final width in [360.0, 300.0]) {
    testWidgets('seven labelled actions at $width dp', (tester) async {
      final calls = <String>[];
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: width,
        child: ReaderToolbar(active: const {'Gemini'}, actions: [
          for (final label in labels) VerseAction(Icons.book, label, 'Ação $label', () => calls.add(label)),
        ]))))));
      final buttons = [for (final label in labels) find.byKey(ValueKey('Ação $label'))];
      for (var i = 0; i < buttons.length; i++) {
        expect(find.text(labels[i]), findsOneWidget);
        expect(tester.getSize(buttons[i]).width, greaterThanOrEqualTo(48));
        expect(tester.getCenter(buttons[i]).dy, closeTo(tester.getCenter(buttons.first).dy, .01));
      }
      expect(find.byType(SingleChildScrollView), width < 350 ? findsOneWidget : findsNothing);
      await tester.ensureVisible(buttons[3]);
      await tester.tap(buttons[3]);
      expect(calls, ['Explicar']);
      expect(tester.takeException(), isNull);
    });
  }
}
