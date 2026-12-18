import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/core.dart';

Widget _host(Widget child) => MaterialApp(
      theme: T.theme(),
      home: Scaffold(body: Center(child: child)),
    );

BoxDecoration _decorationIn(WidgetTester tester, Finder of) {
  final boxes = tester
      .widgetList<Container>(find.descendant(of: of, matching: find.byType(Container)))
      .map((c) => c.decoration)
      .whereType<BoxDecoration>();
  return boxes.first;
}

void main() {
  testWidgets('glass has no blur and radius 24', (tester) async {
    await tester.pumpWidget(_host(const Glass(child: Text('x'))));
    expect(find.byType(BackdropFilter), findsNothing);
    final d = _decorationIn(tester, find.byType(Glass));
    expect(d.borderRadius, BorderRadius.circular(24));
  });

  testWidgets('primary is a black pill', (tester) async {
    await tester.pumpWidget(_host(Primary(label: 'Ir', onTap: () {})));
    final d = _decorationIn(tester, find.byType(Primary));
    expect(d.color, T.ink);
    expect(d.gradient, isNull);
    final r = (d.borderRadius! as BorderRadius).topLeft.x;
    expect(r, greaterThanOrEqualTo(52 / 2));
  });

  test('edge borders are visible on white cards', () {
    final onPaper = Color.alphaBlend(T.edge, T.paper);
    expect(
        (T.paper.computeLuminance() - onPaper.computeLuminance()).abs(),
        greaterThan(.02));
  });

  testWidgets('readout uses tabular sans figures', (tester) async {
    await tester.pumpWidget(_host(const Readout('4.25', unit: 'kW')));
    final rich = tester.widget<RichText>(find.descendant(
        of: find.byType(Readout), matching: find.byType(RichText)));
    final style = (rich.text as TextSpan).style!;
    expect(style.fontFamily, isNot(T.mono));
    expect(style.fontWeight, FontWeight.w800);
    expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
  });
}
