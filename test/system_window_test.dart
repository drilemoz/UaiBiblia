import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uai_biblia/system_window.dart';

void main() {
  testWidgets('raiz de navegação respeita barras e recortes em todas as rotas', (tester) async {
    const screen = Size(800, 600);
    const insets = EdgeInsets.fromLTRB(18, 24, 12, 40);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: const MediaQueryData(size: screen, padding: insets, viewPadding: insets),
        child: SystemWindow(child: child!),
      ),
      home: Builder(builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Inicial')),
        body: Center(child: TextButton(onPressed: () => Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('Genealogia')),
            body: Align(alignment: Alignment.bottomCenter, child: SizedBox(
              key: const ValueKey('last-item'), height: 40, width: 100,
              child: TextButton(onPressed: () => showModalBottomSheet<void>(context: context,
                builder: (_) => const SizedBox(key: ValueKey('sheet'), height: 100)),
                child: const Text('Abrir')),
            )),
          )),
        ), child: const Text('Avançar'))),
      )),
    ));
    expect(tester.getTopLeft(find.byType(Navigator)), const Offset(18, 24));
    expect(tester.getBottomRight(find.byType(Navigator)), const Offset(788, 560));
    await tester.tap(find.text('Avançar'));
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(find.byKey(const ValueKey('last-item'))).dy, 560);
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(find.byKey(const ValueKey('sheet'))).dy, 560);
    expect(tester.takeException(), isNull);
  });

  testWidgets('não duplica margens e preserva os insets do teclado', (tester) async {
    late MediaQueryData observed;
    await tester.pumpWidget(MaterialApp(home: MediaQuery(
      data: const MediaQueryData(size: Size(800, 600),
        padding: EdgeInsets.only(top: 24), viewPadding: EdgeInsets.only(top: 24, bottom: 40),
        viewInsets: EdgeInsets.only(bottom: 220)),
      child: SystemWindow(child: Builder(builder: (context) {
        observed = MediaQuery.of(context);
        return const SizedBox.expand(key: ValueKey('content'));
      })),
    )));
    expect(observed.padding, EdgeInsets.zero);
    expect(observed.viewInsets.bottom, 220);
    expect(tester.getTopLeft(find.byKey(const ValueKey('content'))).dy, 24);
    expect(tester.getBottomRight(find.byKey(const ValueKey('content'))).dy, 600);
  });
}
