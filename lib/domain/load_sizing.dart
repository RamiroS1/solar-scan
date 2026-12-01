import 'dart:convert';

import '../models.dart';
import 'solar.dart';
import 'solar_site.dart';

/// Equipo sugerido. La potencia es editable; [source] dice de dónde salió.
class LoadPreset {
  final String id;
  final String name;
  final double watts;
  final double hoursPerDay;
  final double daysPerWeek;
  final String source;

  const LoadPreset({
    required this.id,
    required this.name,
    required this.watts,
    required this.hoursPerDay,
    required this.daysPerWeek,
    required this.source,
  });

  LoadItem toItem(String id) => LoadItem(
        id: id,
        name: name,
        watts: watts,
        hoursPerDay: hoursPerDay,
        daysPerWeek: daysPerWeek,
        source: source,
      );
}

List<LoadPreset> decodeLoadPresets(String raw) {
  final list = jsonDecode(raw) as List<dynamic>;
  return [
    for (final entry in list)
      LoadPreset(
        id: (entry as Map<String, dynamic>)['id'] as String,
        name: entry['name'] as String,
        watts: (entry['watts'] as num).toDouble(),
        hoursPerDay: (entry['hoursPerDay'] as num).toDouble(),
        daysPerWeek: (entry['daysPerWeek'] as num).toDouble(),
        source: entry['source'] as String? ?? 'sin verificar',
      ),
  ];
}

/// Energía de las cargas y paneles que hacen falta.
///
/// E_día sale en Wh, como está escrito el requerimiento. Las horas sol pico
/// están en kWh/m²/día, así que el kWp usa esa energía en kWh:
/// P_kWp = (E_día / 1000) · c / (HSP · PR).
class LoadSizing {
  static const daysPerMonth = 30.0;
  static const daysPerYear = 365.0;

  /// Producto de las pérdidas fijas de hoy. No es un rendimiento medido.
  static const defaultPerformanceRatio =
      0.94 * 0.98 * 0.97 * 0.98 * 0.99 * 0.985;

  static double dailyWh(List<LoadItem> items) {
    var sum = 0.0;
    for (final item in items) {
      sum += item.quantity *
          item.watts *
          item.hoursPerDay *
          (item.daysPerWeek / 7);
    }
    return sum;
  }

  static double monthlyKwh(List<LoadItem> items) =>
      dailyWh(items) / 1000 * daysPerMonth;

  static double annualKwh(List<LoadItem> items) =>
      dailyWh(items) / 1000 * daysPerYear;

  /// Suma de cantidad × potencia, en kW. No define los paneles.
  static double installedKw(List<LoadItem> items) {
    var watts = 0.0;
    for (final item in items) {
      watts += item.quantity * item.watts;
    }
    return watts / 1000;
  }

  static double demandKw(List<LoadItem> items, {required double simultaneity}) =>
      installedKw(items) * simultaneity;

  /// Promedio anual del GHI diario. Un kWh/m²/día es una hora sol pico.
  static double? peakSunHours(SolarSiteProfile? site) {
    if (site == null || site.ghi.length != 12) return null;
    var sum = 0.0;
    for (var month = 0; month < 12; month++) {
      sum += site.ghi[month] * Solar.daysInMonth[month];
    }
    return sum / daysPerYear;
  }

  static double kwpForDailyWh({
    required double dailyWh,
    required double peakSunHours,
    double coverage = 0.90,
    double performanceRatio = defaultPerformanceRatio,
  }) {
    if (dailyWh <= 0 || peakSunHours <= 0 || performanceRatio <= 0) return 0;
    return (dailyWh / 1000) * coverage / (peakSunHours * performanceRatio);
  }

  static int panelCount({required double kwp, required double moduleWp}) {
    if (kwp <= 0 || moduleWp <= 0) return 0;
    return (kwp * 1000 / moduleWp).ceil();
  }

  /// Paneles para el cuadro de cargas. Null si el sitio no tiene GHI.
  static int? panelsForLoads(
    Project project, {
    double coverage = 0.90,
    double performanceRatio = defaultPerformanceRatio,
  }) {
    final hours = peakSunHours(project.solarSite);
    if (hours == null) return null;
    final kwp = kwpForDailyWh(
      dailyWh: dailyWh(project.loads),
      peakSunHours: hours,
      coverage: coverage,
      performanceRatio: performanceRatio,
    );
    return panelCount(kwp: kwp, moduleWp: project.module.wp);
  }
}
