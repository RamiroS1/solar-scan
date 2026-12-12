import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/production.dart';
import 'package:solarscan/domain/solar.dart';
import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/models.dart';

/// Contraste del paso 9. Sistema de referencia: 5 kWp, 10°, azimut 180,
/// pérdidas 14,6 %, coeficiente −0,35 %/°C y NOCT 45 °C.
///
/// PVcalc se consultó el 12 de diciembre de 2026 (UTC) con `loss=14.6` y
/// aspecto 0 (sur). El plano inclinado anual del motor queda a menos de 1 %
/// de `H(i)_y` en las cinco ciudades. La energía queda dentro del 5 % en
/// cuatro. Cali queda por encima: PVcalc descuenta la incidencia y una
/// pérdida térmica mayor que este coeficiente lineal, y la fórmula de R3 no
/// agrega un factor para cerrar esa diferencia.
void main() {
  final body = jsonDecode(
    File('test/fixtures/pvcalc_contrast.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final cases = [
    for (final city in body['cities'] as List<dynamic>)
      _City(city as Map<String, dynamic>),
  ];

  test('tilted irradiation stays within 1% of PVcalc at five cities', () {
    expect(cases, hasLength(5));
    for (final city in cases) {
      final relative =
          (city.planeKwh - city.pvcalcPlaneKwh) / city.pvcalcPlaneKwh;
      expect(relative.abs(), lessThan(0.01), reason: city.name);
    }
  });

  test('annual yield stays within 5% of PVcalc except where documented', () {
    const expected = {
      'Bogotá': 6802.1154,
      'Medellín': 7477.8356,
      'Cali': 6633.4423,
      'Barranquilla': 7855.5230,
      'Valledupar': 7192.1951,
    };
    for (final city in cases) {
      final ours = Production.estimate(city.project()).annual;
      final relative = (ours - city.pvcalcAnnualKwh) / city.pvcalcAnnualKwh;
      final locked = expected[city.name];
      expect(locked, isNotNull, reason: city.name);
      expect(ours, closeTo(locked!, 0.05), reason: city.name);
      if (city.name == 'Cali') {
        expect(relative, greaterThan(0.05), reason: city.name);
        expect(city.pvcalcAoiPercent, lessThan(0));
        expect(city.pvcalcThermalPercent, lessThan(-9));
      } else {
        expect(relative.abs(), lessThan(0.05), reason: city.name);
      }
    }
  });
}

class _City {
  _City(Map<String, dynamic> json)
      : name = json['name'] as String,
        latitude = (json['latitude'] as num).toDouble(),
        longitude = (json['longitude'] as num).toDouble(),
        ghi = [
          for (final value in json['ghi'] as List<dynamic>)
            (value as num).toDouble(),
        ],
        temp = [
          for (final value in json['temp'] as List<dynamic>)
            (value as num).toDouble(),
        ],
        pvcalcAnnualKwh = (json['pvcalcAnnualKwh'] as num).toDouble(),
        pvcalcPlaneKwh = (json['pvcalcPlaneKwh'] as num).toDouble(),
        pvcalcAoiPercent = (json['pvcalcAoiPercent'] as num).toDouble(),
        pvcalcThermalPercent = (json['pvcalcThermalPercent'] as num).toDouble();

  final String name;
  final double latitude;
  final double longitude;
  final List<double> ghi;
  final List<double> temp;
  final double pvcalcAnnualKwh;
  final double pvcalcPlaneKwh;
  final double pvcalcAoiPercent;
  final double pvcalcThermalPercent;

  double get planeKwh {
    var sum = 0.0;
    for (var month = 0; month < 12; month++) {
      sum += Solar.tiltedDaily(
            ghi: ghi[month],
            lat: latitude,
            month: month,
            tilt: 10,
            azimuth: 180,
          ) *
          Solar.daysInMonth[month];
    }
    return sum;
  }

  Project project() {
    final site = SolarSiteResolver.fromFetched(
      latitude: latitude,
      longitude: longitude,
      ghiMonthly: ghi,
      tempMonthly: temp,
      source: 'PVGIS 5.3 MRcalc',
      fetchedAt: DateTime.utc(2026, 12, 12),
      address: name,
    );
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
      id: name,
      customer: name,
      latitude: latitude,
      longitude: longitude,
      module: module,
      solarSite: site,
    );
    project.facets.add(RoofFacet(
      id: 'f1',
      name: 'Agua',
      outline: const [Offset(0, 0), Offset(10, 0), Offset(10, 10)],
      tiltDeg: 10,
      azimuthDeg: 180,
    ));
    for (var i = 0; i < 5; i++) {
      project.panels.add(
        PanelPlacement('f1', Offset(1.0 + i, 1), PanelOrientation.portrait),
      );
    }
    return project;
  }
}
