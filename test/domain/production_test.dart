import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/production.dart';
import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/domain/system_losses.dart';
import 'package:solarscan/models.dart';

/// Referencia de 1 kWp con el motor actual: latitud 4,711, inclinación 10°,
/// azimut 180, GHI 5,0 los doce meses, ambiente 20 °C y coeficiente −0,35 %/°C.
/// El anual esperado es 1.441 kWh.
///
/// La temperatura de celda usa la irradiación diaria dividida por 6 como si
/// fuera irradiancia. En este caso cae cerca de 46 °C, junto al NOCT, así que
/// el orden de magnitud no se ve disparatado. No se corrige aquí.
///
/// Las pérdidas por defecto siguen siendo el producto 0,854 (14,6 %).
/// La propuesta ya muestra ese total calculado, no el texto fijo de 13,5 %.
void main() {
  test('static losses stay the current product', () {
    expect(Production.staticLosses, closeTo(0.8539317559, 1e-9));
  });

  test('a project without a solar profile produces nothing', () {
    final p = Project(id: 'vacio', customer: 'Bogotá', address: 'Bogotá');
    final result = Production.estimate(p);
    expect(result.annual, 0);
    expect(result.monthly, everyElement(0));
  });

  test('1 kWp reference system matches the current engine', () {
    final result = Production.estimate(_reference());
    expect(result.annual, closeTo(1441.0441, 0.05));
    expect(result.specificYield, closeTo(1441.0441, 0.05));
    expect(result.monthly.length, 12);
    expect(result.monthly.every((m) => m > 0), isTrue);
  });

  test('more soiling loss lowers the annual yield', () {
    final clean = Production.estimate(_reference());
    final dirty = _reference()..losses = const SystemLosses(soiling: 0.80);
    expect(Production.estimate(dirty).annual, lessThan(clean.annual));
  });

  test('a steeper power coefficient lowers yield when the cell is above 25 C',
      () {
    final mild = Production.estimate(_reference());
    final steep = _reference()
      ..module = const PanelModule(
        id: 'steep',
        brand: 'Ref',
        model: '1000W',
        widthM: 2,
        heightM: 1,
        wp: 1000,
        tempCoeff: -0.50,
        noct: 45,
      );
    expect(Production.estimate(steep).annual, lessThan(mild.annual));
  });

  test('the same roof yields more where the manual GHI is higher', () {
    final low = Production.estimate(_reference(ghi: 4.0));
    final high = Production.estimate(_reference(ghi: 6.0));
    expect(high.annual, greaterThan(low.annual));
  });
}

Project _reference({double ghi = 5.0}) {
  const module = PanelModule(
    id: 'ref-1kw',
    brand: 'Ref',
    model: '1000W',
    widthM: 2,
    heightM: 1,
    wp: 1000,
    tempCoeff: -0.35,
  );
  final site = SolarSiteResolver.fromManual(
    latitude: 4.711,
    longitude: -74.072,
    ghiMonthly: List<double>.filled(12, ghi),
    tempMonthly: List<double>.filled(12, 20),
  );
  final project = Project(
    id: 'ref',
    customer: 'Referencia',
    latitude: 4.711,
    longitude: -74.072,
    module: module,
    solarSite: site,
  );
  project.facets.add(RoofFacet(
    id: 'f1',
    name: 'Agua',
    outline: const [Offset.zero, Offset(10, 0), Offset(10, 10)],
    tiltDeg: 10,
    azimuthDeg: 180,
  ));
  project.panels.add(
    const PanelPlacement('f1', Offset(1, 1), PanelOrientation.portrait),
  );
  return project;
}
