import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/climate_client.dart';
import 'package:solarscan/domain/production.dart';
import 'package:solarscan/domain/sizing.dart';
import 'package:solarscan/domain/solar.dart';
import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/models.dart';

void main() {
  final bogotaBody = File('test/fixtures/irradiance_bogota.json').readAsStringSync();
  final valleduparBody =
      File('test/fixtures/irradiance_valledupar.json').readAsStringSync();
  final geocodeBody = File('test/fixtures/geocode_bogota.json').readAsStringSync();

  test('recorded Bogotá and Valledupar series differ in GHI and kWh', () {
    final bogota = profileFromIrradiance(
      jsonDecode(bogotaBody) as Map<String, dynamic>,
      latitude: 4.711,
      longitude: -74.072,
      label: 'Bogotá',
    );
    final valledupar = profileFromIrradiance(
      jsonDecode(valleduparBody) as Map<String, dynamic>,
      latitude: 10.463,
      longitude: -73.253,
      label: 'Valledupar',
    );

    expect(bogota.source, 'PVGIS 5.3 MRcalc');
    expect(bogota.fetchedAt, DateTime.utc(2026, 12, 11, 15, 58, 20, 571));
    expect(_annualGhi(bogota), isNot(closeTo(_annualGhi(valledupar), 1)));

    final bogotaKwh = Production.estimate(_roof(bogota)).annual;
    final valleduparKwh = Production.estimate(_roof(valledupar)).annual;
    expect(bogotaKwh, greaterThan(0));
    expect(valleduparKwh, isNot(closeTo(bogotaKwh, 1)));

    expect(SizingHints.specificYieldFor(_roof(bogota)), isNot(closeTo(1500, 1)));
    expect(
      SizingHints.specificYieldFor(_roof(bogota)),
      isNot(closeTo(SizingHints.specificYieldFor(_roof(valledupar)), 1)),
    );
  });

  test('the proposal names the source and the fetch date', () {
    final site = profileFromIrradiance(
      jsonDecode(bogotaBody) as Map<String, dynamic>,
      latitude: 4.711,
      longitude: -74.072,
      label: 'Bogotá',
    );
    final lines = SolarSiteResolver.assumptionLines(
      site,
      const ProjectFinanceHints(),
    );
    expect(lines, contains('Irradiancia: PVGIS 5.3 MRcalc'));
    expect(lines, contains('Fecha de la irradiancia: 2026-12-11'));
    expect(
      lines.any((line) => line.startsWith('Temperatura: serie mensual')),
      isTrue,
    );
  });

  test('editing the twelve GHI marks the series as a manual adjustment', () {
    final site = profileFromIrradiance(
      jsonDecode(bogotaBody) as Map<String, dynamic>,
      latitude: 4.711,
      longitude: -74.072,
    );
    final edited = site.asManualAdjustment(ghi: List<double>.filled(12, 5));
    expect(edited.source, 'Ajuste manual');
    expect(edited.fetchedAt, site.fetchedAt);
    expect(edited.temp, site.temp);
  });

  test('a recorded geocode response keeps the Colombian point', () {
    final hit = geocodeFromJson(jsonDecode(geocodeBody) as Map<String, dynamic>);
    expect(hit.latitude, closeTo(4.6533817, 1e-6));
    expect(hit.longitude, closeTo(-74.0836331, 1e-6));
    expect(hit.label, contains('Bogotá'));
  });

  test('without network the rounded coordinate is served from the cache', () async {
    var online = true;
    final client = ClimateClient(
      baseUrl: 'https://example.supabase.co',
      apiKey: 'anon',
      cache: ClimateCache(),
      get: (uri, {headers}) async {
        if (!online) throw const SocketException('sin red');
        return ClimateResponse(200, bogotaBody);
      },
    );

    final first = await client.irradiance(latitude: 4.711, longitude: -74.072);
    online = false;
    final second = await client.irradiance(latitude: 4.712, longitude: -74.073);

    expect(second.ghi, first.ghi);
    expect(second.source, 'PVGIS 5.3 MRcalc');
    expect(ClimateCache.keyFor(4.711, -74.072), '4.71,-74.07');
  });

  test('without network and without cache the lookup fails', () async {
    final client = ClimateClient(
      baseUrl: 'https://example.supabase.co',
      apiKey: 'anon',
      get: (uri, {headers}) async => throw const SocketException('sin red'),
    );
    expect(
      client.irradiance(latitude: 4.711, longitude: -74.072),
      throwsA(isA<ClimateException>()),
    );
  });

  test('the local cache survives a json round trip', () {
    final site = profileFromIrradiance(
      jsonDecode(bogotaBody) as Map<String, dynamic>,
      latitude: 4.711,
      longitude: -74.072,
      label: 'Bogotá',
    );
    final cache = ClimateCache()..put(site);
    final restored = ClimateCache()..restore(cache.toJson());
    expect(restored.get(4.714, -74.069)?.regionLabel, 'Bogotá');
  });
}

double _annualGhi(SolarSiteProfile site) {
  var sum = 0.0;
  for (var month = 0; month < 12; month++) {
    sum += site.ghi[month] * Solar.daysInMonth[month];
  }
  return sum;
}

Project _roof(SolarSiteProfile site) {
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
    id: site.regionLabel,
    customer: site.regionLabel,
    latitude: site.latitude,
    longitude: site.longitude,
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
  project.panels.add(
    const PanelPlacement('f1', Offset(1, 1), PanelOrientation.portrait),
  );
  return project;
}
