import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/grid.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/proposal_pdf.dart';
import 'package:solarscan/screens/proposal.dart';

import 'support/screen_harness.dart';

void main() {
  testWidgets('proposal screen shows grid warning', (tester) async {
    final project = Project(id: 'p', customer: 'Casa', address: 'Bogota')
      ..gridType = GridType.mono120;
    await openScreen(tester, project, const ProposalScreen());
    expect(
        find.text(
            'Ningún inversor del catálogo sirve para red Monofásica 120 V.'),
        findsOneWidget);
  });

  test('pdf shows grid', () async {
    final project = Project(id: 'p', customer: 'Casa', address: 'Bogota')
      ..gridType = GridType.split120_240;
    final bytes = await buildProposalPdf(
      project: project,
      production: const ProductionResult([0], 0, 0),
      financial: const FinancialResult(
        capex: 0,
        firstYear: 0,
        payback: 0,
        cumulative: 0,
        npv: 0,
        irr: null,
        cumulativeFlow: [],
      ),
      compress: false,
    );
    final text = latin1.decode(bytes, allowInvalid: true);
    expect(text, contains('[(Red)]'));
    expect(text, contains('Bifásica'));
    expect(text, contains('[(120/240)]'));
  });
}
