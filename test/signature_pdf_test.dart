import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/proposal_signature.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/proposal_pdf.dart';

void main() {
  test('el PDF incluye la hoja de aceptacion cuando hay firma', () async {
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    );
    final signature = ProposalSignature(
      signerName: 'Ana Lopez',
      signedAt: DateTime.utc(2026, 12, 15, 16, 30),
      pngBytes: png,
    );
    final bytes = await buildProposalPdf(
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
      signature: signature,
      compress: false,
    );
    final text = latin1.decode(bytes, allowInvalid: true);
    expect(text, contains('[(Aceptación)]'));
    expect(text, contains('[(APROBADO)]'));
    expect(text, contains('[(Ana)]'));
    expect(text, contains('[(Lopez)]'));
    expect(text, contains('[(2026-12-15)]'));
  });
}
