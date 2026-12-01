import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/verse_action_bar.dart';

void main() {
  const labels = ['Copiar', 'Salvar', 'Anotar', 'Ouvir', 'Explicar', 'Áudio IA'];
  const tips = ['Copiar versículos', 'Salvar versículos', 'Anotar',
    'Ouvir offline', 'Explicar IA', 'Áudio IA'];
  const icons = [Icons.copy, Icons.bookmark_border, Icons.edit_note,
    Icons.volume_up_outlined, Icons.auto_awesome, Icons.graphic_eq];

  for (final width in [304.0, 344.0, 400.0, 260.0]) {
    testWidgets('six actions on one row at $width dp', (tester) async {
      final calls = <int>[];
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
        child: SizedBox(width: width, child: VerseActionBar(actions: [
          for (var i = 0; i < labels.length; i++)
            VerseAction(icons[i], labels[i], tips[i], () => calls.add(i)),
        ])),
      ))));
      final buttons = [for (final tip in tips) find.byKey(ValueKey(tip))];
      final y = tester.getCenter(buttons.first).dy;
      for (var i = 0; i < buttons.length; i++) {
        expect(buttons[i], findsOneWidget);
        expect(find.byTooltip(tips[i]), findsOneWidget);
        expect(tester.getCenter(buttons[i]).dy, closeTo(y, 0.01));
        expect(tester.getSize(buttons[i]).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(buttons[i]).height, greaterThanOrEqualTo(48));
        if (width >= 288) { await tester.tap(buttons[i]); }
      }
      expect(calls, width >= 288 ? [0, 1, 2, 3, 4, 5] : isEmpty);
      expect(find.byType(SingleChildScrollView), width < 288 ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('large font keeps icon-only actions accessible', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2)),
      child: SizedBox(width: 344, child: VerseActionBar(actions: [
        for (var i = 0; i < labels.length; i++)
          VerseAction(icons[i], labels[i], tips[i], () {}),
      ])),
    ))));
    for (final label in labels) { expect(find.text(label), findsNothing); }
    for (final tip in tips) { expect(find.byTooltip(tip), findsOneWidget); }
    expect(tester.takeException(), isNull);
  });
}
