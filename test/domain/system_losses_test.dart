import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/catalog/equipment.dart';
import 'package:solarscan/domain/dc_ac.dart';
import 'package:solarscan/domain/production.dart';
import 'package:solarscan/domain/system_losses.dart';
import 'package:solarscan/models.dart';

void main() {
  test('default losses keep the historical 14.6 percent product', () {
    expect(SystemLosses.standard.product, closeTo(0.8539317559, 1e-9));
    expect(Production.staticLosses, closeTo(SystemLosses.standard.product, 1e-12));
    expect(SystemLosses.standard.initialDegradation, 1);
  });

  test('selectForKwp uses 95 percent of kWp, not a flat 10 percent margin', () {
    expect(Inverter.selectForKwp(5).id, 'fronius5');
    expect(Inverter.selectForKwp(6).id, 'fronius8');
    expect(Inverter.selectForKwp(100).id, Inverter.catalog.last.id);

    final project = Project(id: 'p', customer: 'Casa');
    project.panels.addAll(List.generate(
      12,
      (i) => PanelPlacement('f', Offset(i.toDouble(), 0), PanelOrientation.portrait),
    ));
    // 12 × 450 W = 5.4 kWp. Target AC = 5.13 kW, so Primo 8.2, ratio ≈ 0.66.
    final check = DcAc.of(project);
    expect(check.inverter, contains('Primo 8.2'));
    expect(check.ratio, closeTo(5.4 / 8.2, 1e-9));
    expect(check.outside, isTrue);
    expect(DcAc.describe(project), contains('fuera de'));
  });
}
