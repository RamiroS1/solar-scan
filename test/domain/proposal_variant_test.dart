import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/finance.dart';
import 'package:solarscan/domain/production.dart';
import 'package:solarscan/domain/proposal_variant.dart';
import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/domain/system_quote.dart';
import 'package:solarscan/models.dart';

void main() {
  test('aplicar una variante reduce paneles y puede incluir bateria', () {
    final project = _project(panels: 10);
    final variant = ProposalVariant(
      id: 'v1',
      name: 'Basico',
      panelCount: 6,
      includeBattery: true,
    );

    final quoted = ProposalVariants.apply(project, variant);

    expect(quoted.panels, hasLength(6));
    expect(quoted.kwp, closeTo(2.7, 1e-9));
    expect(quoted.system.includeBattery, isTrue);
    expect(project.panels, hasLength(10));
    expect(project.system.includeBattery, isFalse);
  });

  test('el tope de paneles no supera el layout del techo', () {
    final project = _project(panels: 4);
    final quoted = ProposalVariants.apply(
      project,
      ProposalVariant(
        id: 'v',
        name: 'Grande',
        panelCount: 99,
        includeBattery: false,
      ),
    );
    expect(quoted.panels, hasLength(4));
  });

  test('costPerWp propio cambia el capex sin tocar el proyecto', () {
    final project = _project(panels: 4)..finance.costPerWp = 1000;
    final variant = ProposalVariant(
      id: 'v',
      name: 'Premium',
      panelCount: 4,
      includeBattery: false,
      costPerWp: 2000,
    );
    final quoted = ProposalVariants.apply(project, variant);
    final prod = Production.estimate(quoted);
    final fin = Finance.analyze(
      annualKwh: prod.annual,
      kwp: quoted.kwp,
      i: quoted.finance,
      project: quoted,
    );

    expect(project.finance.costPerWp, 1000);
    expect(quoted.finance.costPerWp, 2000);
    expect(fin.capex, greaterThan(0));
    expect(
      SystemQuote.buildBreakdown(quoted).total,
      closeTo(fin.breakdown!.total, 1e-6),
    );
  });

  test('defaults arma basico, estandar y premium desde el layout', () {
    final project = _project(panels: 10);
    final variants = ProposalVariants.defaultsFor(project);

    expect(variants.map((v) => v.name).toList(),
        ['Basico', 'Estandar', 'Premium']);
    expect(variants[0].panelCount, 7);
    expect(variants[0].includeBattery, isFalse);
    expect(variants[1].panelCount, 10);
    expect(variants[1].includeBattery, isFalse);
    expect(variants[2].panelCount, 10);
    expect(variants[2].includeBattery, isTrue);
  });

  test('ensureDefaults solo rellena cuando no hay variantes', () {
    final project = _project(panels: 8);
    expect(ProposalVariants.ensureDefaults(project), isTrue);
    expect(project.variants, hasLength(3));
    expect(project.selectedVariantId, project.variants.first.id);
    expect(ProposalVariants.ensureDefaults(project), isFalse);
    expect(project.variants, hasLength(3));
  });

  test('selectedProject usa la variante activa', () {
    final project = _project(panels: 10);
    ProposalVariants.ensureDefaults(project);
    project.selectedVariantId = project.variants.first.id;

    final selected = ProposalVariants.selectedProject(project);
    expect(selected.panels, hasLength(7));
    expect(selected.system.includeBattery, isFalse);
  });
}

Project _project({required int panels}) {
  final project = Project(
    id: 'p',
    customer: 'Casa',
    facets: [
      RoofFacet(
        id: 'f',
        name: 'Sur',
        outline: const [
          Offset(0, 0),
          Offset(20, 0),
          Offset(20, 10),
          Offset(0, 10),
        ],
        tiltDeg: 10,
        azimuthDeg: 180,
      ),
    ],
    panels: [
      for (var i = 0; i < panels; i++)
        PanelPlacement(
          'f',
          Offset(1 + i * 1.2, 2),
          PanelOrientation.portrait,
        ),
    ],
    solarSite: const SolarSiteProfile(
      latitude: 4.711,
      longitude: -74.072,
      regionLabel: 'Bogota',
      ghi: [4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5],
      temp: [14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14],
      source: 'Prueba',
    ),
  );
  project.finance.costPerWp = 3000;
  return project;
}
