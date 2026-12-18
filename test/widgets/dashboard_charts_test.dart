import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/core.dart';
import 'package:solarscan/widgets/dashboard_charts.dart';

Widget _host(Widget child, {bool still = false}) => MaterialApp(
      theme: T.theme(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Scaffold(
          body: Center(child: SizedBox(width: 320, height: 200, child: child)),
        ),
      ),
    );

String _round(double v) => v.round().toString();

void main() {
  testWidgets('count up shows the final value when animations are off',
      (tester) async {
    await tester.pumpWidget(_host(
        const CountUp(6120, format: _round, unit: 'kWh/año'),
        still: true));
    await tester.pump();
    expect(find.textContaining(RegExp(r'^6120\s+kWh/año$'), findRichText: true),
        findsOneWidget);
  });

  testWidgets('count up lands on the value', (tester) async {
    await tester.pumpWidget(_host(const CountUp(6120, format: _round)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('6120', findRichText: true), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('6120', findRichText: true), findsOneWidget);
  });

  testWidgets('ring text is uncapped, fill is capped', (tester) async {
    await tester.pumpWidget(_host(const CoverageRing(coverage: 1.3)));
    await tester.pumpAndSettle();
    expect(find.text('130 %'), findsOneWidget);
    expect(ringFill(1.3), 1);
    expect(ringFill(0.42), .42);
    expect(ringFill(null), 0);
  });

  testWidgets('ring without consumption', (tester) async {
    await tester.pumpWidget(_host(const CoverageRing(coverage: null)));
    await tester.pumpAndSettle();
    expect(find.text('sin consumo'), findsOneWidget);
  });

  testWidgets('month initials', (tester) async {
    await tester.pumpWidget(
        _host(MonthlyBars(monthly: List.filled(12, 100.0), reference: 80)));
    await tester.pumpAndSettle();
    expect(find.text('D'), findsOneWidget);
    expect(find.text('E'), findsOneWidget);
  });

  testWidgets('flow curve paints without payback', (tester) async {
    await tester.pumpWidget(_host(const FlowCurve(
        cumulative: [-100, -80, -60, -40], payback: null)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(FlowCurve), findsOneWidget);
  });
}
