import 'dart:ui';

import '../models.dart';
import 'geo.dart';
import 'layout.dart';

/// Planta de un faldon, en los mismos metros que dibuja la pantalla de diseño.
class FacetPlan {
  final String name;
  final List<Offset> outline;
  final List<List<Offset>> obstacles;
  final List<List<Offset>> modules;
  final int moduleCount;
  final double moduleAreaM2;
  final double facetAreaM2;

  const FacetPlan({
    required this.name,
    required this.outline,
    required this.obstacles,
    required this.modules,
    required this.moduleCount,
    required this.moduleAreaM2,
    required this.facetAreaM2,
  });

  /// Esquinas de cada modulo en planta. Es el mismo paso que usa el pintor
  /// del techo: del plano del faldon de vuelta a la proyeccion horizontal.
  static List<List<Offset>> moduleRings(
    RoofFacet facet,
    List<PanelPlacement> panels,
    PanelModule module,
  ) {
    return [
      for (final panel in panels)
        if (panel.facetId == facet.id)
          [
            for (final corner in PanelLayout.cornersOf(panel, module))
              Geo.fromRoof(corner, facet.azimuthDeg, facet.tiltDeg),
          ],
    ];
  }
}

/// Hoja del plano: figuras por faldon y la leyenda de modulos y area.
class RoofPlanSheet {
  final List<FacetPlan> facets;
  final String moduleName;
  final int moduleCount;
  final double moduleAreaM2;
  final double measuredAreaM2;
  final List<String> legend;

  const RoofPlanSheet({
    required this.facets,
    required this.moduleName,
    required this.moduleCount,
    required this.moduleAreaM2,
    required this.measuredAreaM2,
    required this.legend,
  });

  factory RoofPlanSheet.of(Project project) {
    final facets = <FacetPlan>[];
    for (final facet in project.facets) {
      final modules =
          FacetPlan.moduleRings(facet, project.panels, project.module);
      if (facet.outline.length < 2 && modules.isEmpty) continue;
      facets.add(FacetPlan(
        name: facet.name,
        outline: List<Offset>.from(facet.outline),
        obstacles: [
          for (final obstacle in facet.obstacles)
            if (obstacle.outline.length >= 3)
              List<Offset>.from(obstacle.outline),
        ],
        modules: modules,
        moduleCount: modules.length,
        moduleAreaM2: modules.length * project.module.areaM2,
        facetAreaM2: Geo.facetArea(facet),
      ));
    }

    final moduleCount =
        facets.fold<int>(0, (sum, facet) => sum + facet.moduleCount);
    final moduleArea = moduleCount * project.module.areaM2;
    final measured =
        facets.fold<double>(0, (sum, facet) => sum + facet.facetAreaM2);
    final legend = facets.isEmpty
        ? const ['Sin superficies medidas.']
        : [
            'Modulos: $moduleCount',
            'Modelo: ${project.module.name}',
            'Area de modulos: ${_m2(moduleArea)} m2',
            'Area medida: ${_m2(measured)} m2',
            'Planta horizontal. Norte hacia arriba.',
          ];

    return RoofPlanSheet(
      facets: facets,
      moduleName: project.module.name,
      moduleCount: moduleCount,
      moduleAreaM2: moduleArea,
      measuredAreaM2: measured,
      legend: legend,
    );
  }
}

String _m2(double value) => value.toStringAsFixed(2);
