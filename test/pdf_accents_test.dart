import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/proposal_pdf.dart';

Future<String> _pdfText(Project project) async {
  final bytes = await buildProposalPdf(
    project: project,
    production: const ProductionResult([0], 6000, 1300),
    financial: const FinancialResult(
      capex: 12000000,
      firstYear: 1500000,
      payback: 7.5,
      cumulative: 0,
      npv: 0,
      irr: null,
      cumulativeFlow: [],
    ),
    compress: false,
  );
  return latin1.decode(bytes, allowInvalid: true);
}

void main() {
  test('the proposal PDF spells año, TÉCNICO and m² for the client', () async {
    final text = await _pdfText(
      Project(id: 'p', customer: 'Casa', address: 'Chapinero'),
    );
    expect(text, contains('kWh/año'));
    expect(text, contains('años'));
    expect(text, contains('TÉCNICO'));
    expect(text, contains('m²'));
    expect(text, isNot(contains('anos)')));
    expect(text, isNot(contains('kWh/ano')));
    expect(text, isNot(contains('TECNICO')));
  });

  test('typed text outside Latin-1 becomes a character the font can draw', () {
    expect(pdfSafeText('Muñoz — piso “A” ‘B’ …'), 'Muñoz - piso "A" \'B\' ...');
    expect(pdfSafeText('Chía, Nariño 2º 25 °C'), 'Chía, Nariño 2º 25 °C');
  });
}
