import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/data/app_database.dart';
import 'package:solarscan/data/project_codec.dart';
import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/domain/system_losses.dart';
import 'package:solarscan/models.dart';

void main() {
  test('a full project survives a database round trip', () async {
    final original = _sample();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.upsertProject(original);
    final loaded = await db.loadProjects();

    expect(loaded, hasLength(1));
    expect(encodeProject(loaded.single), encodeProject(original));
  });

  test('json codec keeps facets, loads, losses and the solar profile', () {
    final original = _sample();
    final restored = decodeProject(encodeProject(original));
    expect(restored.facets.single.obstacles.single.label, 'Tanque');
    expect(restored.panels, hasLength(2));
    expect(restored.loads.single.watts, 150);
    expect(restored.losses.soiling, 0.9);
    expect(restored.solarSite?.ghi.first, 4.5);
    expect(restored.solarSite?.outsideCountry, isFalse);
    expect(restored.module.wp, 450);
    expect(restored.finance.tariffPerKwh, 700);
    expect(restored.finance.loanTermMonths, 48);
    expect(restored.finance.loanAnnualRate, closeTo(0.14, 1e-9));
    expect(restored.system.inverterId, 'fronius5');
    expect(restored.system.designMinC, 8);
    expect(restored.system.designMaxC, 40);
    expect(restored.panelCap, 8);
    expect(restored.variants.single.name, 'Basico');
    expect(restored.variants.single.panelCount, 2);
    expect(restored.selectedVariantId, 'basico');
    expect(encodeProject(restored), encodeProject(original));
  });
}

Project _sample() {
  final project = Project(
    id: 'casa-1',
    customer: 'Casa López',
    address: 'Chapinero',
    phone: '3000000000',
    latitude: 4.711,
    longitude: -74.072,
    annualConsumptionKwh: 4200,
    consumptionMode: ConsumptionMode.loads,
    loads: [
      LoadItem(
        id: 'nevera',
        name: 'Nevera',
        quantity: 1,
        watts: 150,
        hoursPerDay: 8,
        daysPerWeek: 7,
      ),
    ],
    simultaneity: 0.6,
    panelCap: 8,
    losses: const SystemLosses(soiling: 0.9),
    dcAcMin: 0.9,
    dcAcMax: 1.3,
    status: ProjectStatus.sent,
    createdAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
    archetypeIndex: 1,
    targetAreaM2: 40,
    drawMode: RoofDrawMode.freehand,
    solarSite: const SolarSiteProfile(
      latitude: 4.711,
      longitude: -74.072,
      regionLabel: 'Chapinero',
      ghi: [4.5, 4.6, 4.7, 4.4, 4.3, 4.2, 4.5, 4.6, 4.4, 4.3, 4.2, 4.4],
      temp: [14, 14, 15, 15, 15, 14, 14, 14, 14, 14, 14, 14],
      source: 'Ajuste manual',
    ),
  );
  project.finance
    ..tariffPerKwh = 700
    ..costPerWp = 3200
    ..currency = 'COP '
    ..loanTermMonths = 48
    ..loanAnnualRate = 0.14;
  project.system
    ..includeBattery = true
    ..batteryId = 'byd10'
    ..inverterId = 'fronius5'
    ..designMinC = 8
    ..designMaxC = 40;
  project.facets.add(RoofFacet(
    id: 'f1',
    name: 'Agua sur',
    outline: const [
      Offset(0, 0),
      Offset(6, 0),
      Offset(6, 4),
      Offset(0, 4),
    ],
    tiltDeg: 12,
    azimuthDeg: 170,
    mode: CaptureMode.satellite,
    obstacles: [
      Obstacle(
        id: 'tanque',
        label: 'Tanque',
        outline: const [Offset(1, 1), Offset(2, 1), Offset(1.5, 2)],
        heightM: 1.2,
        clearanceM: 0.4,
      ),
    ],
  ));
  project.panels.addAll(const [
    PanelPlacement('f1', Offset(1, 1), PanelOrientation.portrait),
    PanelPlacement('f1', Offset(2, 1), PanelOrientation.landscape),
  ]);
  project.variants.add(ProposalVariant(
    id: 'basico',
    name: 'Basico',
    panelCount: 2,
    includeBattery: false,
    costPerWp: 3100,
  ));
  project.selectedVariantId = 'basico';
  return project;
}
