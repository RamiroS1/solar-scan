import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/grid.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/screens/numbers.dart';

import 'support/screen_harness.dart';

Project _project({GridType? grid}) =>
    Project(id: 'p', customer: 'Casa', address: 'Bogota')..gridType = grid;

void main() {
  testWidgets('shows missing grid', (tester) async {
    await openScreen(tester, _project(), const NumbersScreen());
    expect(find.text('Falta la red del cliente.'), findsOneWidget);
    expect(find.byKey(const Key('gridType')), findsOneWidget);
  });

  testWidgets('no fit warning', (tester) async {
    await openScreen(
        tester, _project(grid: GridType.mono120), const NumbersScreen());
    expect(
        find.text(
            'Ningún inversor del catálogo sirve para red Monofásica 120 V.'),
        findsOneWidget);
  });

  testWidgets('picking an inverter pins it', (tester) async {
    final project = _project(grid: GridType.split120_240);
    await openScreen(tester, project, const NumbersScreen());
    await tester.tap(find.byKey(const Key('inverterPick')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alfa 5 · 5.0 kW').last);
    await tester.pumpAndSettle();
    expect(project.system.inverterId, 'a5');
    expect(project.system.inverterSnapshot?.id, 'a5');
  });

  testWidgets('picking a grid stores it', (tester) async {
    final project = _project();
    await openScreen(tester, project, const NumbersScreen());
    await tester.tap(find.byKey(const Key('gridType')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bifásica 120/240 V').last);
    await tester.pumpAndSettle();
    expect(project.gridType, GridType.split120_240);
  });
}
