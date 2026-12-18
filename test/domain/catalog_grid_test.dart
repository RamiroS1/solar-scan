import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/catalog/catalog_codec.dart';
import 'package:solarscan/catalog/equipment.dart';

void main() {
  tearDown(() => Inverter.loaded = null);

  test('catalog gridTypes come from datasheets', () {
    applyCatalogJson(File('assets/data/catalog.json').readAsStringSync());
    List<Object>? grids(String id) =>
        Inverter.catalog.firstWhere((i) => i.id == id).gridTypes;

    // Fichas leídas el 2026-12-18: trifásicos 380/400 V (L-N 184-264,5 V en
    // SolarEdge). No sirven en 120, 120/240, 208/120 ni 220/127.
    expect(grids('huawei10'), isEmpty);
    expect(grids('solaredge12'), isEmpty);
    expect(grids('solaredge20'), isEmpty);
    // Fichas que no se pudieron leer: sin confirmar.
    expect(grids('huawei15'), isNull);
    expect(grids('fronius5'), isNull);
    expect(grids('fronius8'), isNull);
  });
}
