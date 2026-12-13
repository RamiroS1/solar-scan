import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/core.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/painters.dart';
import 'package:solarscan/screens/capture.dart';

void main() {
  testWidgets('a saved L roof opens in the editor with its area', (tester) async {
    final state = AppState();
    final project = Project(id: '1', customer: 'Techo L', annualConsumptionKwh: 0);
    project.drawMode = RoofDrawMode.freehand;
    project.facets.add(RoofFacet(
      id: 'f1',
      name: 'F',
      outline: const [
        Offset(0, 0),
        Offset(6, 0),
        Offset(6, 2),
        Offset(2, 2),
        Offset(2, 4),
        Offset(0, 4),
      ],
      tiltDeg: 0,
    ));
    state.create(project);

    await tester.pumpWidget(Store(
      state: state,
      child: MaterialApp(theme: T.theme(), home: const CaptureScreen()),
    ));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('planta 16.0'), findsOneWidget);
    expect(find.textContaining('6 vertices'), findsOneWidget);
    expect(find.text('Disenar paneles'), findsOneWidget);
  });

  testWidgets('another facet starts empty and the first one stays', (tester) async {
    final state = AppState();
    final project = Project(id: '1', customer: 'Dos aguas', annualConsumptionKwh: 0);
    project.drawMode = RoofDrawMode.freehand;
    project.facets.add(RoofFacet(
      id: 'f1',
      name: 'F',
      outline: const [
        Offset(0, 0),
        Offset(6, 0),
        Offset(6, 2),
        Offset(2, 2),
        Offset(2, 4),
        Offset(0, 4),
      ],
      tiltDeg: 0,
    ));
    state.create(project);

    await tester.pumpWidget(Store(
      state: state,
      child: MaterialApp(theme: T.theme(), home: const CaptureScreen()),
    ));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('Otro faldon'));
    await tester.pump();

    expect(find.text('Faldon 2'), findsOneWidget);
    expect(find.textContaining('0 vertices'), findsOneWidget);

    await tester.tap(find.text('F'));
    await tester.pump();
    expect(find.textContaining('planta 16.0'), findsOneWidget);
  });
}
