import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/core.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/painters.dart';
import 'package:solarscan/screens/proposal.dart';

Future<void> _open(WidgetTester tester, Project project) async {
  tester.view.physicalSize = const Size(1400, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = AppState()..create(project);
  await tester.pumpWidget(Store(
    state: state,
    child: MaterialApp(theme: T.theme(), home: const ProposalScreen()),
  ));
  await tester.pump();
  await tester.pump();
}

VoidCallback? _tapOf(WidgetTester tester, String label) {
  final primary = find.widgetWithText(Primary, label);
  if (primary.evaluate().isNotEmpty) {
    return tester.widget<Primary>(primary).onTap;
  }
  return tester.widget<Ghost>(find.widgetWithText(Ghost, label)).onTap;
}

void main() {
  testWidgets('without tariff and cost per Wp the proposal cannot be sent',
      (tester) async {
    await _open(tester, Project(id: 'p', customer: 'Casa', address: 'Bogota'));

    expect(find.textContaining('Falta la tarifa'), findsOneWidget);
    expect(find.textContaining('Falta el costo por Wp'), findsOneWidget);
    expect(_tapOf(tester, 'Enviar PDF'), isNull);
    expect(_tapOf(tester, 'Vista previa'), isNull);
    expect(_tapOf(tester, 'Link web'), isNull);
  });
}
