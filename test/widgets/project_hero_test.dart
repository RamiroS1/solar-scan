import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/core.dart';
import 'package:solarscan/widgets/project_hero.dart';

import '../support/dashboard_project.dart';

Future<void> _mount(WidgetTester tester, Widget hero) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: T.theme(),
    home: Scaffold(body: ListView(children: [hero])),
  ));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('four floating labels fit at phone width', (tester) async {
    await _mount(
      tester,
      ProjectHero(
        project: dashboardProject(),
        labels: const ['4.00 kWp', '4 paneles', '3.0 kW AC', 'sombra 4 %'],
      ),
    );
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(Key('hero-label-$i')), findsOneWidget);
    }
    expect(find.text('sombra 4 %'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('only the given labels show', (tester) async {
    await _mount(
      tester,
      ProjectHero(project: dashboardProject(), labels: const ['a', 'b']),
    );
    expect(find.byKey(const Key('hero-label-1')), findsOneWidget);
    expect(find.byKey(const Key('hero-label-2')), findsNothing);
  });

  testWidgets('draws the overlay', (tester) async {
    await _mount(
      tester,
      ProjectHero(
        project: dashboardProject(),
        labels: const [],
        overlay: const Text('hola'),
      ),
    );
    expect(find.text('hola'), findsOneWidget);
  });
}
