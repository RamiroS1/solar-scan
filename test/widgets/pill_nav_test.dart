import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/core.dart';
import 'package:solarscan/widgets/pill_nav.dart';

Future<void> _mount(
  WidgetTester tester,
  Size size, {
  ShellTab current = ShellTab.home,
  ValueChanged<ShellTab>? onSelect,
  VoidCallback? onAccount,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: T.theme(),
    home: Scaffold(
      body: PillNav(
        current: current,
        onSelect: onSelect ?? (_) {},
        onAccount: onAccount,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Color? _fill(WidgetTester tester, ShellTab tab) {
  final box = tester.widget<AnimatedContainer>(find.descendant(
      of: find.byKey(Key('tab-${tab.name}')),
      matching: find.byType(AnimatedContainer)));
  return (box.decoration as BoxDecoration?)?.color;
}

void main() {
  testWidgets('phone width shows only the active label', (tester) async {
    await _mount(tester, const Size(360, 800));
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Números'), findsNothing);
    expect(find.byTooltip('Números'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop shows every label', (tester) async {
    await _mount(tester, const Size(1280, 800));
    for (final t in ShellTab.values) {
      expect(find.text(t.label), findsOneWidget);
    }
  });

  testWidgets('active tab is ink, others are not', (tester) async {
    await _mount(tester, const Size(1280, 800));
    expect(_fill(tester, ShellTab.home), T.ink);
    expect(_fill(tester, ShellTab.numbers), isNot(T.ink));
  });

  testWidgets('tapping a tab reports it', (tester) async {
    ShellTab? got;
    await _mount(tester, const Size(360, 800), onSelect: (t) => got = t);
    await tester.tap(find.byKey(const Key('tab-numbers')));
    expect(got, ShellTab.numbers);
  });

  testWidgets('account circle calls back', (tester) async {
    var taps = 0;
    await _mount(tester, const Size(360, 800), onAccount: () => taps++);
    await tester.tap(find.byKey(const Key('nav-account')));
    expect(taps, 1);
  });

  testWidgets('account circle is announced as Cuenta', (tester) async {
    final handle = tester.ensureSemantics();
    await _mount(tester, const Size(360, 800), onAccount: () {});
    expect(find.semantics.byLabel('Cuenta'), findsOneWidget);
    handle.dispose();
  });
}
