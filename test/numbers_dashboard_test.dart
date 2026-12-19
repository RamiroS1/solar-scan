import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/core.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/painters.dart';
import 'package:solarscan/screens/numbers.dart';
import 'package:solarscan/widgets/dashboard_charts.dart';

import 'support/dashboard_project.dart';

Future<void> _mount(WidgetTester tester, Size size, Project project) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = AppState()..create(project);
  await tester.pumpWidget(Store(
    state: state,
    child: MaterialApp(theme: T.theme(), home: const NumbersScreen()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('phone width renders the dashboard', (tester) async {
    await _mount(tester, const Size(360, 800), dashboardProject(priced: true));

    expect(tester.takeException(), isNull);
    expect(find.text('Números'), findsOneWidget);
    expect(find.textContaining('kWh/año', findRichText: true), findsWidgets);
    await tester.scrollUntilVisible(find.byKey(const Key('savings-card')), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Ahorro a 25 años'), findsOneWidget);
    expect(find.byType(MonthlyBars), findsOneWidget);
    expect(find.byType(FlowCurve), findsOneWidget);
    expect(find.byType(CoverageRing), findsOneWidget);
  });

  testWidgets('no unaccented año is left on the screen', (tester) async {
    await _mount(tester, const Size(360, 8000), dashboardProject());
    expect(tester.takeException(), isNull);
    expect(find.textContaining(RegExp(r'\banos?\b'), findRichText: true),
        findsNothing);
  });

  testWidgets('wide layout puts the hero beside the figures', (tester) async {
    await _mount(
        tester, const Size(1200, 900), dashboardProject(priced: true));

    expect(tester.takeException(), isNull);
    final hero = tester.getTopLeft(find.byKey(const Key('dashboard-hero')));
    final energy = tester.getTopLeft(find.byKey(const Key('kpi-energy')));
    expect(energy.dy, closeTo(hero.dy, 1));
    expect(energy.dx, greaterThan(hero.dx));
  });

  for (final entry in <String, Project Function()>{
    'without a solar site': () => dashboardProject(withSite: false),
    'without panels': () => dashboardProject(panels: 0, consumption: 0),
    'with money in the millions': () => dashboardProject()
      ..finance.costPerWp = 999999
      ..finance.tariffPerKwh = 99999
      ..finance.loanTermMonths = 60,
  }.entries) {
    testWidgets('phone width holds up ${entry.key}', (tester) async {
      await _mount(tester, const Size(360, 8000), entry.value());
      expect(tester.takeException(), isNull);
      expect(find.textContaining('NaN', findRichText: true), findsNothing);
      expect(find.textContaining('Infinity', findRichText: true), findsNothing);
    });
  }

  testWidgets('loan adds the monthly payment to the savings card',
      (tester) async {
    final p = dashboardProject(priced: true)..finance.loanTermMonths = 60;
    await _mount(tester, const Size(360, 8000), p);

    expect(
      find.descendant(
        of: find.byKey(const Key('savings-card')),
        matching: find.text('Cuota mensual'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('unpriced project lists what is missing instead of money',
      (tester) async {
    await _mount(tester, const Size(360, 8000), dashboardProject());
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('numbers-missing')), findsOneWidget);
    expect(find.textContaining('Falta el costo por Wp del sistema.'),
        findsOneWidget);
    expect(find.byKey(const Key('savings-card')), findsNothing);
    expect(find.byKey(const Key('kpi-payback')), findsNothing);
    expect(find.byKey(const Key('kpi-energy')), findsOneWidget);
    expect(find.byType(MonthlyBars), findsOneWidget);
    expect(find.text('Tarifa por kWh'), findsOneWidget);
  });

  testWidgets('no solar site hides the energy figures', (tester) async {
    await _mount(tester, const Size(360, 8000),
        dashboardProject(withSite: false, priced: true));
    expect(tester.takeException(), isNull);
    expect(
        find.textContaining(
            'Sin produccion estimada: falta el sitio o los paneles.'),
        findsOneWidget);
    expect(find.byKey(const Key('kpi-energy')), findsNothing);
    expect(find.byType(MonthlyBars), findsNothing);
    expect(find.byKey(const Key('savings-card')), findsNothing);
    expect(find.byKey(const Key('dashboard-hero')), findsOneWidget);
  });

  testWidgets('wide layout: unpriced project fits', (tester) async {
    await _mount(tester, const Size(1200, 900), dashboardProject());
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('numbers-missing')), findsOneWidget);
  });
}
