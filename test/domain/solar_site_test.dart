import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/finance.dart';
import 'package:solarscan/domain/locale_config.dart';
import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/models.dart';

void main() {
  test('Colombia profile formats money and does not invent a tariff', () {
    expect(LocaleConfig.current.countryName, 'Colombia');
    expect(LocaleConfig.current.currencyCode, 'COP');
    expect(money(1234567), '1.234.567');
    expect(money(-1500), '-1.500');
    expect(money(0), '0');
    expect(money(12.6), '13');

    final finance = FinancialInputs();
    expect(finance.currency, 'COP ');
    expect(finance.tariffPerKwh, 0);
    expect(finance.costPerWp, 0);
  });

  test('Bogota is inside the country box and San Jose is not', () {
    expect(LocaleConfig.current.contains(4.711, -74.072), isTrue);
    expect(LocaleConfig.current.contains(10.463, -73.253), isTrue);
    expect(LocaleConfig.current.contains(9.93, -84.14), isFalse);
  });

  test('an address alone does not invent a solar profile', () {
    expect(
      SolarSiteResolver.fromManual(
        latitude: null,
        longitude: null,
        ghiMonthly: List<double>.filled(12, 5),
        address: 'Bogotá',
      ),
      isNull,
    );
    expect(
      SolarSiteResolver.parseMonthly(['5', '5,5', '4']),
      isNull,
    );
  });

  test('manual GHI outside Colombia is kept and flagged', () {
    final site = SolarSiteResolver.fromManual(
      latitude: 9.93,
      longitude: -84.14,
      ghiMonthly: List<double>.filled(12, 5),
      address: 'Punto externo',
    );
    expect(site, isNotNull);
    expect(site!.outsideCountry, isTrue);
    expect(site.source, 'Ajuste manual');
    expect(site.ghi, everyElement(5));
  });

  test('lib no longer names Costa Rica, Escazu or the colon sign', () {
    final hits = <String>[];
    final lib = Directory('lib');
    for (final entity in lib.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final text = entity.readAsStringSync();
      for (final needle in ['Costa Rica', 'Escazu', 'Escazú', '₡', 'Volt CR']) {
        if (text.contains(needle)) hits.add('${entity.path}: $needle');
      }
    }
    expect(hits, isEmpty);
  });
}
