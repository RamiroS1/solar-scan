import '../models.dart';
import 'dashboard_summary.dart';
import 'proposal_readiness.dart';

/// Qué puede mostrar Inicio.
enum HomeState { empty, unmeasured, unpacked, ready }

class HomeView {
  final Project? project;
  final HomeState state;
  const HomeView(this.project, this.state);
}

/// Reglas de Inicio, fuera de los widgets: qué proyecto se ve, en qué estado
/// está y qué etiquetas lleva la casa.
class HomeBoard {
  /// El proyecto actual si sigue en la lista; si no, el primero. Usa la misma
  /// regla que la pestaña Diseño: sin faldones = sin medir.
  static HomeView resolve(List<Project> projects, Project? current) {
    if (projects.isEmpty) return const HomeView(null, HomeState.empty);
    final p = current != null && projects.contains(current)
        ? current
        : projects.first;
    if (p.facets.isEmpty) return HomeView(p, HomeState.unmeasured);
    if (p.panels.isEmpty) return HomeView(p, HomeState.unpacked);
    return HomeView(p, HomeState.ready);
  }

  /// Datos que faltan para mostrar cifras de dinero o producción. Usa la
  /// misma regla que bloquea la propuesta, para no mostrar ceros.
  static List<String> missing(Project p, DashboardSummary s) =>
      ProposalReadiness.missing(p, annualKwh: s.annualKwh);

  static String greeting(DateTime t) {
    if (t.hour >= 5 && t.hour < 12) return 'Buenos días';
    if (t.hour >= 12 && t.hour < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  static List<String> heroLabels(DashboardSummary s) {
    final shade = (s.shadeOnBeam * 100).round();
    return [
      '${s.kwp.toStringAsFixed(2)} kWp',
      s.panels == 1 ? '1 panel' : '${s.panels} paneles',
      '${s.acKw.toStringAsFixed(1)} kW AC',
      if (shade > 0) 'sombra $shade %',
    ];
  }
}
