import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/catalog/equipment.dart';
import 'package:solarscan/core.dart';
import 'package:solarscan/domain/grid.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/painters.dart';

/// Catálogo de prueba: no depende de las fichas reales.
const fixtureInverters = [
  Inverter(
      id: 'a5',
      brand: 'Alfa',
      model: '5',
      acKw: 5,
      gridTypes: [GridType.split120_240, GridType.tri208_120]),
  Inverter(
      id: 'a8',
      brand: 'Alfa',
      model: '8',
      acKw: 8.2,
      gridTypes: [GridType.split120_240]),
  Inverter(id: 't10', brand: 'Tri', model: '10', acKw: 10, gridTypes: []),
];

/// Monta [screen] como lo hace la app, con el catálogo de prueba.
Future<AppState> openScreen(
    WidgetTester tester, Project project, Widget screen) async {
  tester.view.physicalSize = const Size(1400, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  Inverter.loaded = fixtureInverters;
  addTearDown(() => Inverter.loaded = null);
  final state = AppState()..create(project);
  await tester.pumpWidget(Store(
    state: state,
    child: MaterialApp(theme: T.theme(), home: screen),
  ));
  await tester.pump();
  await tester.pump();
  return state;
}
