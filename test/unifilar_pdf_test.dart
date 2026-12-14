import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/proposal_pdf.dart';

void main() {
  test('la hoja del unifilar lleva la marca de agua y no un precio', () async {
    final preview = await _pdf();
    final paid = await _pdf(accountHasBalance: true);
    final previewText = latin1.decode(preview, allowInvalid: true);
    final paidText = latin1.decode(paid, allowInvalid: true);

    expect(previewText, contains('[(VISTA)]'));
    expect(previewText, contains('[(PREVIA)]'));
    expect(previewText, contains('[(Seccionador)]'));
    expect(previewText, contains('[(60617,)]'));
    expect(paidText, isNot(contains('[(VISTA)]')));
    expect(paidText, contains('[(Seccionador)]'));
    expect(previewText, isNot(contains('precio del plano')));
  });
}

Future<List<int>> _pdf({bool accountHasBalance = false}) {
  return buildProposalPdf(
    project: Project(id: 'p', customer: 'Casa', address: 'Chapinero'),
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
    accountHasBalance: accountHasBalance,
    compress: false,
  );
}
