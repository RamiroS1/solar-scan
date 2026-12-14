import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/proposal_pdf.dart';

void main() {
  test('el PDF dibuja el faldon y la leyenda de modulos', () async {
    const module = PanelModule.trina450;
    final bytes = await buildProposalPdf(
      project: Project(
        id: 'p',
        customer: 'Casa',
        address: 'Chapinero',
        module: module,
        facets: [
          RoofFacet(
            id: 'f',
            name: 'Agua sur',
            outline: const [
              Offset(0, 0),
              Offset(10, 0),
              Offset(10, 8),
              Offset(0, 8),
            ],
            tiltDeg: 0,
            azimuthDeg: 180,
          ),
        ],
        panels: const [
          PanelPlacement('f', Offset(5, 4), PanelOrientation.portrait),
        ],
      ),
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
    expect(text, contains('[(Plano)]'));
    expect(text, contains('[(modulos)]'));
    expect(text, contains('[(Agua)]'));
    expect(text, contains('[(sur:)]'));
    expect(text, contains('[(Modulos:)]'));
    expect(text, contains('[(80.00)]'));
    expect(text, contains('0.73333 0.87059 0.98431 rg'));
    expect(text, contains('0.08235 0.39608 0.75294 rg'));
  });
}
