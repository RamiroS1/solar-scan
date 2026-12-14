import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/catalog/equipment.dart';
import 'package:solarscan/domain/electrical_rules.dart';
import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/domain/stringing.dart';
import 'package:solarscan/models.dart';

PanelModule _module() => const PanelModule(
      id: 't',
      brand: 'T',
      model: 'M',
      widthM: 1,
      heightM: 2,
      wp: 450,
      voc: 50,
      vmp: 40,
      isc: 10,
      tempCoeff: -0.4,
      tempCoeffVoc: -0.3,
      tempCoeffIsc: 0.05,
    );

Inverter _inverter({int? mppts = 2, double? maxI = 12}) => Inverter(
      id: 'i',
      brand: 'I',
      model: 'X',
      acKw: 5,
      maxDcVoltage: 500,
      mpptMinV: 200,
      mpptMaxV: 450,
      maxInputCurrentA: maxI,
      mpptCount: mppts,
    );

void main() {
  test('elige el mayor largo que reparte los paneles', () {
    final plan = StringPlan.configure(
      module: _module(),
      inverter: _inverter(),
      panelCount: 16,
      minTempC: 0,
      maxTempC: 60,
    );

    expect(plan.modulesInSeries, 8);
    expect(plan.parallelStrings, 2);
    expect(plan.unusedModules, 0);
    expect(
      plan.checks.where((check) => check.label == 'Voc').single.status,
      StringCheckStatus.ok,
    );
    expect(
      plan.checks.where((check) => check.label == 'Voc').single.detail,
      contains('430'),
    );
    expect(
      plan.checks.where((check) => check.label == 'MPPT').single.status,
      StringCheckStatus.ok,
    );
    expect(
      plan.checks.where((check) => check.label == 'Corriente').single.status,
      StringCheckStatus.ok,
    );
  });

  test('la corriente es Isc caliente por MPPT, sin factor extra', () {
    final plan = StringPlan.configure(
      module: _module(),
      inverter: _inverter(mppts: 1, maxI: 12),
      panelCount: 16,
      minTempC: 0,
      maxTempC: 60,
    );
    const iscHot = 10 * (1 + 0.05 / 100 * (60 - 25));
    const amps = 2 * iscHot;
    final current =
        plan.checks.where((check) => check.label == 'Corriente').single;

    expect(current.status, StringCheckStatus.fails);
    expect(current.detail, contains(amps.toStringAsFixed(1)));
    expect(current.detail, isNot(contains((amps * 1.25).toStringAsFixed(1))));
  });

  test('sin Voc no arma un string', () {
    const bare = PanelModule(
      id: 't',
      brand: 'T',
      model: 'M',
      widthM: 1,
      heightM: 2,
      wp: 450,
      vmp: 40,
      isc: 10,
    );
    final plan = StringPlan.configure(
      module: bare,
      inverter: _inverter(),
      panelCount: 16,
      minTempC: 0,
      maxTempC: 60,
    );

    expect(plan.hasSeries, isFalse);
    expect(
      plan.checks.where((check) => check.label == 'Voc').single.status,
      StringCheckStatus.missing,
    );
  });

  test('sin limites del inversor no arma un string', () {
    final plan = StringPlan.configure(
      module: _module(),
      inverter: const Inverter(id: 'b', brand: 'B', model: 'B', acKw: 5),
      panelCount: 10,
      minTempC: 10,
      maxTempC: 30,
    );

    expect(plan.hasSeries, isFalse);
    expect(
      plan.checks.any((check) => check.status == StringCheckStatus.missing),
      isTrue,
    );
  });

  test('si ningun largo divide, usa el mayor y deja el sobrante', () {
    final plan = StringPlan.configure(
      module: _module(),
      inverter: _inverter(),
      panelCount: 10,
      minTempC: 0,
      maxTempC: 60,
    );

    expect(plan.modulesInSeries, 9);
    expect(plan.parallelStrings, 1);
    expect(plan.unusedModules, 1);
  });

  test('la serie mensual no se presenta como temperatura de celda', () {
    final inverter = _inverter();
    Inverter.loaded = [inverter];
    addTearDown(() => Inverter.loaded = null);
    final project = Project(
      id: 'p',
      customer: 'Casa',
      module: _module(),
      panels: [
        for (var i = 0; i < 16; i++)
          PanelPlacement(
            'f',
            Offset(i.toDouble(), 0),
            PanelOrientation.portrait,
          ),
      ],
      solarSite: const SolarSiteProfile(
        latitude: 4.711,
        longitude: -74.072,
        regionLabel: 'Bogota',
        ghi: [5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5],
        temp: [12, 13, 14, 15, 16, 15, 14, 14, 14, 14, 13, 12],
        source: 'manual',
      ),
      system: SystemConfiguration(inverterId: inverter.id),
    );

    final plan = StringPlan.of(project);
    expect(StringPlan.ambientRange(project.solarSite)!.minC, 12);
    expect(StringPlan.ambientRange(project.solarSite)!.maxC, 16);
    expect(plan.temperatureNote, contains('serie mensual'));
    expect(plan.temperatureNote, contains('no de la celda'));
    expect(plan.modulesInSeries, 8);

    project.system
      ..designMinC = 0
      ..designMaxC = 60;
    expect(StringPlan.of(project).temperatureNote, contains('escritas'));
  });

  test('cada factor cita un articulo o queda por confirmar', () {
    expect(ElectricalRules.name, 'Borrador de strings');
    expect(ElectricalRules.version, '2026-12-13');
    expect(ElectricalRules.factors, isNotEmpty);
    for (final factor in ElectricalRules.factors) {
      expect(factor.citation.trim(), isNotEmpty);
    }
    expect(
      ElectricalRules.factors
          .any((factor) => factor.citation.contains('por confirmar')),
      isTrue,
    );
  });
}
