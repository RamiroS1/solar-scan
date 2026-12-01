import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/catalog/catalog_codec.dart';
import 'package:solarscan/catalog/equipment.dart';
import 'package:solarscan/domain/catalog_validation.dart';
import 'package:solarscan/models.dart';

void main() {
  test('a panel whose size does not match its stated efficiency fails', () {
    const broken = PanelModule(
      id: 'bad',
      brand: 'X',
      model: '450 en un marco chico',
      widthM: 1.0,
      heightM: 1.0,
      wp: 450,
      efficiency: 22.5,
      vmp: 40,
      imp: 8,
      verification: 'verificado',
    );
    final check = checkPanel(broken);
    expect(check.passes, isFalse);
    expect(check.failures, contains('eficiencia'));
    expect(check.failures, contains('Vmp x Imp'));
  });

  test('the shipped catalog matches its datasheets or stays unverified', () {
    applyCatalogJson(File('assets/data/catalog.json').readAsStringSync());

    expect(PanelModule.catalog.length, 4);
    for (final panel in PanelModule.catalog) {
      expect(panel.datasheetUrl, isNotNull);
      expect(panel.verifiedOn, '2026-12-01');
      expect(panel.isVerified, isTrue, reason: panel.id);
      expect(checkPanel(panel).passes, isTrue, reason: panel.id);
    }

    expect(PanelModule.catalog.firstWhere((p) => p.id == 'trina450').widthM,
        closeTo(1.134, 1e-9));

    for (final inverter in Inverter.catalog) {
      expect(inverter.datasheetUrl, isNotNull, reason: inverter.id);
      expect(inverter.verifiedOn, isNotNull, reason: inverter.id);
      expect(inverter.isVerified, isTrue, reason: inverter.id);
    }

    for (final battery in BatteryPack.catalog) {
      expect(battery.verification, 'sin verificar');
    }
  });
}
