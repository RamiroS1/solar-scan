import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/geo.dart';
import 'package:solarscan/domain/layout.dart';
import 'package:solarscan/domain/layout_export.dart';
import 'package:solarscan/models.dart';

void main() {
  test('la leyenda cuenta los modulos y el area, en la misma planta', () {
    const module = PanelModule.trina450;
    final facet = RoofFacet(
      id: 'f',
      name: 'Agua sur',
      outline: const [
        Offset(0, 0),
        Offset(10, 0),
        Offset(10, 8),
        Offset(0, 8),
      ],
      tiltDeg: 0,
      azimuthDeg: 180,
      obstacles: [
        Obstacle(
          id: 'o',
          label: 'Chimenea',
          outline: const [
            Offset(1, 1),
            Offset(2, 1),
            Offset(2, 2),
            Offset(1, 2),
          ],
        ),
      ],
    );
    const panel = PanelPlacement(
      'f',
      Offset(5, 4),
      PanelOrientation.portrait,
    );
    final sheet = RoofPlanSheet.of(Project(
      id: 'p',
      customer: 'Casa',
      facets: [facet],
      panels: const [panel],
      module: module,
    ));

    expect(sheet.moduleCount, 1);
    expect(sheet.moduleAreaM2, closeTo(module.areaM2, 1e-9));
    expect(sheet.measuredAreaM2, closeTo(80, 1e-9));
    expect(sheet.legend, contains('Modulos: 1'));
    expect(sheet.legend, contains('Modelo: ${module.name}'));
    expect(
      sheet.legend,
      contains('Area de modulos: ${module.areaM2.toStringAsFixed(2)} m2'),
    );
    expect(sheet.legend, contains('Area medida: 80.00 m2'));
    expect(sheet.facets.single.obstacles.single, facet.obstacles.single.outline);
    expect(sheet.facets.single.modules.single, [
      for (final corner in PanelLayout.cornersOf(panel, module))
        Geo.fromRoof(corner, 180, 0),
    ]);
  });

  test('sin faldones la hoja no inventa modulos', () {
    final sheet = RoofPlanSheet.of(Project(id: 'p', customer: 'Casa'));
    expect(sheet.facets, isEmpty);
    expect(sheet.moduleCount, 0);
    expect(sheet.legend, ['Sin superficies medidas.']);
  });
}
