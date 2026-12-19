import 'dart:ui';

import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/models.dart';

/// Proyecto de prueba para el tablero de Números: módulo de 1000 Wp en
/// Bogotá, GHI 5 y 20 °C todo el año, faceta de 10×10 m a 10° hacia el sur.
Project dashboardProject({
  double consumption = 6000,
  bool withSite = true,
  int panels = 4,
  bool priced = false,
}) {
  const module = PanelModule(
    id: 'ref-1kw',
    brand: 'Ref',
    model: '1000W',
    widthM: 2,
    heightM: 1,
    wp: 1000,
    tempCoeff: -0.35,
  );
  final project = Project(
    id: 'dash',
    customer: 'Tablero',
    latitude: 4.711,
    longitude: -74.072,
    module: module,
    annualConsumptionKwh: consumption,
    solarSite: withSite
        ? SolarSiteResolver.fromManual(
            latitude: 4.711,
            longitude: -74.072,
            ghiMonthly: List<double>.filled(12, 5),
            tempMonthly: List<double>.filled(12, 20),
          )
        : null,
  );
  project.facets.add(RoofFacet(
    id: 'f1',
    name: 'Agua',
    outline: const [Offset.zero, Offset(10, 0), Offset(10, 10), Offset(0, 10)],
    tiltDeg: 10,
    azimuthDeg: 180,
  ));
  for (var i = 0; i < panels; i++) {
    project.panels.add(PanelPlacement(
        'f1', Offset(1.5 + i * 2.2, 1), PanelOrientation.portrait));
  }
  if (priced) {
    // Valores de prueba, no de mercado.
    project.finance.tariffPerKwh = 800;
    project.finance.costPerWp = 4000;
  }
  return project;
}
