import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/catalog/catalog_codec.dart';
import 'package:solarscan/catalog/equipment.dart';
import 'package:solarscan/domain/grid.dart';

void main() {
  test('labels', () {
    expect(GridType.split120_240.label, 'Bifásica 120/240 V');
    expect(GridType.tri220_127.label, 'Trifásica 220/127 V');
    expect(GridType.mono120.label, 'Monofásica 120 V');
    expect(GridType.tri208_120.label, 'Trifásica 208/120 V');
  });

  test('fromName', () {
    expect(GridType.fromName('tri208_120'), GridType.tri208_120);
    expect(GridType.fromName('x'), isNull);
    expect(GridType.fromName(null), isNull);
  });

  test('inverter json round trip keeps gridTypes', () {
    const inv = Inverter(
      id: 'a',
      brand: 'B',
      model: 'M',
      acKw: 7.6,
      acKwMax: 7.7,
      maxDcVoltage: 600,
      mpptMinV: 100,
      mpptMaxV: 550,
      startupVoltage: 80,
      maxInputCurrentA: 13.5,
      mpptCount: 2,
      inputsPerMppt: 1,
      efficiency: 0.97,
      outputVoltage: '240 V',
      phases: 1,
      datasheetUrl: 'https://example.com/ds.pdf',
      verifiedOn: '2026-12-18',
      verification: 'verificado',
      gridTypes: [GridType.split120_240, GridType.tri208_120],
    );
    final back = inverterFromJson(inverterToJson(inv));
    expect(back.id, inv.id);
    expect(back.brand, inv.brand);
    expect(back.model, inv.model);
    expect(back.acKw, inv.acKw);
    expect(back.acKwMax, inv.acKwMax);
    expect(back.maxDcVoltage, inv.maxDcVoltage);
    expect(back.mpptMinV, inv.mpptMinV);
    expect(back.mpptMaxV, inv.mpptMaxV);
    expect(back.startupVoltage, inv.startupVoltage);
    expect(back.maxInputCurrentA, inv.maxInputCurrentA);
    expect(back.mpptCount, inv.mpptCount);
    expect(back.inputsPerMppt, inv.inputsPerMppt);
    expect(back.efficiency, inv.efficiency);
    expect(back.outputVoltage, inv.outputVoltage);
    expect(back.phases, inv.phases);
    expect(back.datasheetUrl, inv.datasheetUrl);
    expect(back.verifiedOn, inv.verifiedOn);
    expect(back.verification, inv.verification);
    expect(back.gridTypes, [GridType.split120_240, GridType.tri208_120]);
  });

  test('missing gridTypes is null, empty stays empty', () {
    final base = {'id': 'a', 'brand': 'b', 'model': 'm', 'acKw': 5};
    expect(inverterFromJson(base).gridTypes, isNull);
    final empty = inverterFromJson({...base, 'gridTypes': <String>[]});
    expect(empty.gridTypes, isNotNull);
    expect(empty.gridTypes, isEmpty);
  });

  test('isCustom', () {
    const custom = Inverter(id: 'custom-1', brand: 'b', model: 'm', acKw: 1);
    const base = Inverter(id: 'fronius5', brand: 'b', model: 'm', acKw: 1);
    expect(custom.isCustom, isTrue);
    expect(base.isCustom, isFalse);
  });
}
