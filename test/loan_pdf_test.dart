import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/proposal_pdf.dart';

void main() {
  test('el PDF compara contado y credito cuando hay plazo', () async {
    final project = Project(id: 'p', customer: 'Casa', address: 'Chapinero');
    project.finance
      ..costPerWp = 3000
      ..loanTermMonths = 60
      ..loanAnnualRate = 0.12;
    project.panels.add(
      const PanelPlacement('f', Offset(1, 1), PanelOrientation.portrait),
    );
    project.facets.add(RoofFacet(
      id: 'f',
      name: 'Sur',
      outline: const [
        Offset(0, 0),
        Offset(4, 0),
        Offset(4, 4),
        Offset(0, 4),
      ],
    ));

    final bytes = await buildProposalPdf(
      project: project,
      production: const ProductionResult([0], 0, 0),
      financial: const FinancialResult(
        capex: 12000000,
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
    expect(text, contains('[(Contado)]'));
    expect(text, contains('[(credito)]'));
    expect(text, contains('[(Cuota)]'));
    expect(text, contains('[(mensual)]'));
    expect(text, contains('[(60)]'));
  });
}
