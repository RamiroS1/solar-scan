import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/core.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/painters.dart';
import 'package:solarscan/screens/capture.dart';
import 'package:solarscan/screens/design.dart';
import 'package:solarscan/screens/home.dart';
import 'package:solarscan/screens/numbers.dart';
import 'package:solarscan/screens/proposal.dart';
import 'package:solarscan/screens/shell.dart';
import 'package:solarscan/widgets/pill_nav.dart';

import 'support/dashboard_project.dart';

Future<AppState> _mount(
  WidgetTester tester,
  List<Project> projects, {
  Size size = const Size(1280, 900),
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
    child: MaterialApp(theme: T.theme(), home: const HomeShell()),
  ));
  await _settle(tester);
  return state;
}

/// Captura tiene animaciones que no terminan: se avanza un rato fijo.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _tab(WidgetTester tester, ShellTab t) async {
  await tester.tap(find.byKey(Key('tab-${t.name}')));
  await _settle(tester);
}

ShellController _shell(WidgetTester tester, Type screen) =>
    ShellScope.maybeOf(tester.element(find.byType(screen)))!;

RoofFacet _facet() => RoofFacet(
      id: 'f1',
      name: 'Agua',
      outline: const [
        Offset.zero,
        Offset(10, 0),
        Offset(10, 10),
        Offset(0, 10),
      ],
      tiltDeg: 10,
      azimuthDeg: 180,
    );

/// Proyecto medido con el módulo por defecto del catálogo, que Distribución
/// sabe mostrar en su selector.
Project _designable() {
  final p = Project(id: 'd', customer: 'Diseño')..facets.add(_facet());
  for (var i = 0; i < 2; i++) {
    p.panels.add(PanelPlacement(
        'f1', Offset(1.5 + i * 2.5, 1), PanelOrientation.portrait));
  }
  return p;
}

void main() {
  testWidgets('starts on the home tab with the bar', (tester) async {
    await _mount(tester, [dashboardProject()]);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byKey(const Key('tab-home')), findsOneWidget);
  });

  testWidgets('Numbers tab keeps the bar visible', (tester) async {
    await _mount(tester, [dashboardProject()]);
    await _tab(tester, ShellTab.numbers);
    expect(find.byType(NumbersScreen), findsOneWidget);
    expect(find.byKey(const Key('tab-home')), findsOneWidget);
  });

  testWidgets('Armar propuesta switches tab instead of stacking',
      (tester) async {
    await _mount(tester, [dashboardProject()]);
    await _tab(tester, ShellTab.numbers);
    await tester.tap(find.text('Armar propuesta'));
    await _settle(tester);
    expect(find.byType(ProposalScreen), findsOneWidget);
    final shell = _shell(tester, ProposalScreen);
    expect(shell.current, ShellTab.proposal);
    expect(shell.navigatorFor(ShellTab.numbers).canPop(), isFalse);
  });

  testWidgets('no project: Numbers shows the empty view and goes home',
      (tester) async {
    await _mount(tester, const []);
    await _tab(tester, ShellTab.numbers);
    expect(find.byKey(const Key('no-project')), findsOneWidget);
    expect(find.text('Elige o crea un proyecto en Inicio'), findsOneWidget);
    await tester.tap(find.text('Ir a Inicio'));
    await _settle(tester);
    expect(find.byKey(const Key('home-empty')), findsOneWidget);
  });

  testWidgets('unmeasured project: Numbers asks to measure, no zeros',
      (tester) async {
    await _mount(tester, [Project(id: 'a', customer: 'Sin techo')]);
    await _tab(tester, ShellTab.numbers);
    expect(find.byType(NumbersScreen), findsNothing);
    expect(find.byKey(const Key('not-ready')), findsOneWidget);
    expect(find.text('Mide el techo para ver cifras'), findsOneWidget);
    await tester.tap(find.text('Ir a Diseño'));
    await _settle(tester);
    expect(find.byType(CaptureScreen), findsOneWidget);
  });

  testWidgets('roof without panels: Propuesta asks to lay them out',
      (tester) async {
    await _mount(tester, [dashboardProject(panels: 0)]);
    await _tab(tester, ShellTab.proposal);
    expect(find.byType(ProposalScreen), findsNothing);
    expect(find.text('Acomoda los paneles para ver cifras'), findsOneWidget);
  });

  testWidgets('no project: Propuesta shows the empty view', (tester) async {
    await _mount(tester, const []);
    await _tab(tester, ShellTab.proposal);
    expect(find.byKey(const Key('no-project')), findsOneWidget);
  });

  testWidgets('switching project rebuilds Numbers for the new one',
      (tester) async {
    final state = await _mount(
        tester, [dashboardProject(), Project(id: 'b', customer: 'Otro')]);
    await _tab(tester, ShellTab.numbers);
    expect(find.byKey(const ValueKey('numbers-dash')), findsOneWidget);
    await _tab(tester, ShellTab.home);
    await tester.ensureVisible(find.byKey(const Key('project-b')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('project-b')));
    await _settle(tester);
    expect(state.current?.id, 'b');
    await _tab(tester, ShellTab.numbers);
    expect(find.byKey(const ValueKey('numbers-b')), findsOneWidget);
    expect(find.byKey(const ValueKey('numbers-dash')), findsNothing);
  });

  testWidgets('measuring the roof turns Design into the layout',
      (tester) async {
    final state = await _mount(tester, [Project(id: 'a', customer: 'Nuevo')]);
    await _tab(tester, ShellTab.design);
    expect(find.byType(CaptureScreen), findsOneWidget);
    state.current!.facets.add(_facet());
    state.touch();
    await _settle(tester);
    expect(find.byType(DesignScreen), findsOneWidget);
    expect(find.byType(CaptureScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Volver a medir stacks Capture and back pops it', (tester) async {
    await _mount(tester, [_designable()]);
    await _tab(tester, ShellTab.design);
    expect(find.byType(DesignScreen), findsOneWidget);
    await tester.ensureVisible(find.text('Volver a medir'));
    await _settle(tester);
    await tester.tap(find.text('Volver a medir'));
    await _settle(tester);
    expect(find.byType(CaptureScreen), findsOneWidget);
    expect(_shell(tester, CaptureScreen).navigatorFor(ShellTab.design).canPop(),
        isTrue);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(CaptureScreen), findsNothing);
    expect(find.byType(DesignScreen), findsOneWidget);
  });

  testWidgets('back on another tab returns home', (tester) async {
    await _mount(tester, [dashboardProject()]);
    await _tab(tester, ShellTab.numbers);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(_shell(tester, HomeScreen).current, ShellTab.home);
  });

  testWidgets('tabs stay in the semantics tree for screen readers',
      (tester) async {
    final handle = tester.ensureSemantics();
    await _mount(tester, [dashboardProject()], size: const Size(360, 800));
    for (final t in ShellTab.values) {
      expect(find.semantics.byLabel(t.label), findsOneWidget, reason: t.name);
    }
    handle.dispose();
  });

  testWidgets('phone width: every tab renders without overflow',
      (tester) async {
    await _mount(tester, [_designable()], size: const Size(360, 800));
    for (final t in ShellTab.values) {
      await _tab(tester, t);
      expect(tester.takeException(), isNull, reason: t.name);
    }
  });
}
