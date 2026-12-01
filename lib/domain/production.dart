import '../models.dart';
import 'solar.dart';
import 'system_losses.dart';

/// Estimacion de produccion anual a partir del hardware y el sitio solar.
class Production {
  /// Producto de [SystemLosses.standard]. Se conserva para quien compare
  /// contra el factor único anterior.
  static double get staticLosses => SystemLosses.standard.product;

  static ProductionResult estimate(Project p,
      {List<double>? ghi, List<double>? temp}) {
    final site = p.solarSite;
    if (site == null) {
      return ProductionResult(List<double>.filled(12, 0), 0, 0);
    }
    final g = ghi ?? site.ghi;
    final t = temp ?? site.temp;
    final lat = site.latitude;
    if (g.length != 12 || t.length != 12) {
      return ProductionResult(List<double>.filled(12, 0), 0, 0);
    }
    final monthly = List<double>.filled(12, 0);

    for (final f in p.facets) {
      final panels = p.panelsOf(f.id);
      if (panels.isEmpty) continue;
      final kwp = panels.length * p.module.wp / 1000.0;

      for (int m = 0; m < 12; m++) {
        final tilted = Solar.tiltedDaily(
          ghi: g[m],
          lat: lat,
          month: m,
          tilt: f.tiltDeg,
          azimuth: f.azimuthDeg,
        );
        final noct = p.module.noct ?? 45;
        final cellTemp =
            t[m] + (noct - 20) / 0.8 * (tilted / 6.0).clamp(0.0, 1.5);
        final thermal =
            (1 + p.module.tempCoeff / 100 * (cellTemp - 25)).clamp(0.5, 1.1);
        monthly[m] += kwp *
            tilted *
            Solar.daysInMonth[m] *
            p.losses.product *
            thermal;
      }
    }

    final annual = monthly.fold(0.0, (a, b) => a + b);
    return ProductionResult(
        monthly, annual, p.kwp > 0 ? annual / p.kwp : 0);
  }
}
