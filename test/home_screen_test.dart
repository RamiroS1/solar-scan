import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/core.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/painters.dart';
import 'package:solarscan/screens/home.dart';

import 'support/dashboard_project.dart';

Future<AppState> _mount(
  WidgetTester tester,
  List<Project> projects, {
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = AppState(seedExamples: false);
  for (final p in projects.reversed) {
    state.create(p);
  }
  await tester.pumpWidget(Store(
    state: state,
    child: MaterialApp(
      theme: T.theme(),
      home: HomeScreen(now: () => DateTime(2026, 1, 1, 15)),
    ),
  ));
  await tester.pumpAndSettle();
  return state;
}

Finder _inHero(String text) => find.descendant(
    of: find.byKey(const Key('home-hero')), matching: find.text(text));

Future<void> _reach(WidgetTester tester, String key) => tester.scrollUntilVisible(
    find.byKey(Key(key)), 300,
    scrollable: find.byType(Scrollable).first);

void main() {
  testWidgets('no projects shows the empty state', (tester) async {
    await _mount(tester, const []);
    expect(find.byKey(const Key('home-empty')), findsOneWidget);
    expect(find.text('Todavía no hay proyectos'), findsOneWidget);
    expect(find.text('+  Nuevo proyecto'), findsOneWidget);
  });

  testWidgets('unmeasured project asks to measure, no figures',
      (tester) async {
    await _mount(tester, [Project(id: 'a', customer: 'Sin techo')]);
    expect(find.byKey(const Key('home-needs-design')), findsOneWidget);
    expect(find.text('Mide el techo para ver cifras'), findsOneWidget);
    expect(find.byKey(const Key('home-payback')), findsNothing);
    expect(find.textContaining('kWh/año', findRichText: true), findsNothing);
  });

  testWidgets('measured roof without panels asks to lay them out',
      (tester) async {
    await _mount(tester, [dashboardProject(panels: 0)]);
    expect(find.text('Acomoda los paneles para ver cifras'), findsOneWidget);
    expect(find.byKey(const Key('home-payback')), findsNothing);
  });

  testWidgets('phone width shows the whole dashboard', (tester) async {
    await _mount(tester, [dashboardProject()]);
    expect(_inHero('Buenas tardes'), findsOneWidget);
    expect(_inHero('Tablero'), findsOneWidget);
    expect(find.textContaining('kWh/año', findRichText: true), findsWidgets);
    for (final k in ['home-payback', 'home-coverage', 'home-monthly', 'home-savings']) {
      await _reach(tester, k);
      expect(find.byKey(Key(k)), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop puts the payback card beside the hero',
      (tester) async {
    await _mount(tester, [dashboardProject()], size: const Size(1280, 800));
    final hero = tester.getTopLeft(find.byKey(const Key('home-hero')));
    final payback = tester.getTopLeft(find.byKey(const Key('home-payback')));
    expect((hero.dy - payback.dy).abs(), lessThan(1));
    expect(payback.dx, greaterThan(hero.dx));
    expect(tester.takeException(), isNull);
  });

  testWidgets('long customer name does not overflow', (tester) async {
    await _mount(tester, [
      dashboardProject()
        ..customer = 'Ferretería y Materiales de Construcción Hermanos Villalobos'
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping another project switches the dashboard',
      (tester) async {
    final state = await _mount(
        tester, [dashboardProject(), Project(id: 'b', customer: 'Otro')]);
    expect(_inHero('Tablero'), findsOneWidget);
    await _reach(tester, 'project-b');
    await tester.tap(find.byKey(const Key('project-b')));
    await tester.pumpAndSettle();
    expect(state.current?.id, 'b');
    expect(_inHero('Otro'), findsOneWidget);
  });

  testWidgets('no declared consumption says so', (tester) async {
    await _mount(tester, [dashboardProject(consumption: 0)]);
    await _reach(tester, 'home-coverage');
    expect(
        find.descendant(
            of: find.byKey(const Key('home-coverage')),
            matching: find.text('Sin consumo declarado')),
        findsOneWidget);
  });
}
