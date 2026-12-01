import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/load_sizing.dart';
import 'package:solarscan/domain/production.dart';
import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/models.dart';

void main() {
  final example = [
    LoadItem(
      id: 'lights',
      name: 'Bombillo LED',
      quantity: 5,
      watts: 10,
      hoursPerDay: 5,
      daysPerWeek: 7,
    ),
    LoadItem(
      id: 'fridge',
      name: 'Nevera',
      quantity: 1,
      watts: 150,
      hoursPerDay: 8,
      daysPerWeek: 7,
    ),
  ];

  test('five bulbs and a fridge are 1450 Wh per day', () {
    expect(LoadSizing.dailyWh(example), closeTo(1450, 0.01));
    expect(LoadSizing.monthlyKwh(example), closeTo(43.5, 0.01));
    expect(LoadSizing.installedKw(example), closeTo(0.2, 1e-9));
    expect(
      LoadSizing.demandKw(example, simultaneity: 0.5),
      closeTo(0.1, 1e-9),
    );
  });

  test('the same loads need more panels where peak sun hours are lower', () {
    int panels(double hours) {
      final kwp = LoadSizing.kwpForDailyWh(
        dailyWh: LoadSizing.dailyWh(example),
        peakSunHours: hours,
        coverage: 0.9,
        performanceRatio: 0.8,
      );
      return LoadSizing.panelCount(kwp: kwp, moduleWp: 450);
    }

    expect(panels(3), greaterThan(panels(5)));
  });

  test('a project without GHI cannot size panels from loads', () {
    final project = Project(
      id: 'p',
      customer: 'Casa',
      consumptionMode: ConsumptionMode.loads,
      loads: example,
      module: const PanelModule(
        id: 'small',
        brand: 'Ref',
        model: '100W',
        widthM: 1,
        heightM: 1,
        wp: 100,
      ),
    );
    expect(LoadSizing.panelsForLoads(project), isNull);

    project.solarSite = SolarSiteResolver.fromManual(
      latitude: 4.711,
      longitude: -74.072,
      ghiMonthly: List<double>.filled(12, 4.5),
    );
    final low = LoadSizing.panelsForLoads(project);
    project.solarSite = SolarSiteResolver.fromManual(
      latitude: 10.463,
      longitude: -73.253,
      ghiMonthly: List<double>.filled(12, 6.0),
    );
    final high = LoadSizing.panelsForLoads(project);
    expect(low, isNotNull);
    expect(high, isNotNull);
    expect(low!, greaterThan(high!));
  });

  test('suggested appliance powers are marked unverified', () {
    final raw = File('assets/data/load_presets.json').readAsStringSync();
    final presets = decodeLoadPresets(raw);
    expect(presets.map((p) => p.name), containsAll([
      'Bombillo LED',
      'Televisor',
      'Nevera',
      'Aire acondicionado',
      'Ventilador',
      'Lavadora',
      'Computador',
    ]));
    expect(presets.every((p) => p.source == 'sin verificar'), isTrue);
    expect(presets.every((p) => p.watts > 0), isTrue);
  });

  test('the default performance ratio matches the current fixed losses', () {
    expect(
      LoadSizing.defaultPerformanceRatio,
      closeTo(Production.staticLosses, 1e-12),
    );
  });
}
