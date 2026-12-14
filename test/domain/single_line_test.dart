import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/catalog/equipment.dart';
import 'package:solarscan/domain/single_line.dart';
import 'package:solarscan/domain/solar_site.dart';
import 'package:solarscan/models.dart';

PanelModule _module() => const PanelModule(
      id: 't',
      brand: 'T',
      model: 'M',
      widthM: 1,
      heightM: 2,
      wp: 450,
      voc: 50,
      vmp: 40,
      isc: 10,
      tempCoeff: -0.4,
      tempCoeffVoc: -0.3,
      tempCoeffIsc: 0.05,
    );

Inverter _inverter() => const Inverter(
      id: 'i',
      brand: 'I',
      model: 'X',
      acKw: 5,
      maxDcVoltage: 500,
      mpptMinV: 200,
      mpptMaxV: 450,
      maxInputCurrentA: 12,
      mpptCount: 2,
      verification: 'verificado',
    );

Project _project({
  int panels = 16,
  bool loads = false,
  bool battery = false,
  Inverter? inverter,
}) {
  return Project(
    id: 'p',
    customer: 'Casa',
    module: _module(),
    panels: [
      for (var i = 0; i < panels; i++)
        PanelPlacement(
          'f',
          Offset(i.toDouble(), 0),
          PanelOrientation.portrait,
        ),
    ],
    consumptionMode: loads ? ConsumptionMode.loads : ConsumptionMode.bill,
    loads: loads
        ? [
            LoadItem(
              id: 'bombillos',
              name: 'Bombillos',
              quantity: 5,
              watts: 10,
              hoursPerDay: 5,
              daysPerWeek: 7,
            ),
            LoadItem(
              id: 'nevera',
              name: 'Nevera',
              quantity: 1,
              watts: 150,
              hoursPerDay: 8,
              daysPerWeek: 7,
            ),
          ]
        : const [],
    annualConsumptionKwh: loads ? 0 : 4200,
    solarSite: const SolarSiteProfile(
      latitude: 4.711,
      longitude: -74.072,
      regionLabel: 'Bogota',
      ghi: [5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5],
      temp: [12, 13, 14, 15, 16, 15, 14, 14, 14, 14, 13, 12],
      source: 'manual',
    ),
    system: SystemConfiguration(
      inverterId: inverter?.id,
      includeBattery: battery,
      batteryId: battery ? 'byd10' : null,
    ),
  );
}

void main() {
  test('la cadena es arreglo, seccionador, inversor, proteccion, medidor y red',
      () {
    final diagram = SingleLineDiagram.of(Project(
      id: 'vacio',
      customer: 'Casa',
      annualConsumptionKwh: 0,
    ));

    expect(
      diagram.chain.map((node) => node.kind).toList(),
      SingleLineDiagram.chainKinds,
    );
    expect(diagram.preview, isTrue);
    expect(diagram.battery, isNull);
    expect(diagram.loads.lines, contains('Sin cuadro de cargas.'));
  });

  test('el arreglo usa el string calculado y no inventa calibres', () {
    final inverter = _inverter();
    Inverter.loaded = [inverter];
    addTearDown(() => Inverter.loaded = null);

    final diagram = SingleLineDiagram.of(_project(inverter: inverter));
    final pv = diagram.chain.first;
    final disconnect = diagram.chain[1];
    final protection = diagram.chain[3];

    expect(pv.lines.first, contains('8 en serie'));
    expect(pv.lines.first, contains('2 strings'));
    expect(pv.status, SingleLineStatus.project);
    expect(disconnect.status, SingleLineStatus.pending);
    expect(protection.status, SingleLineStatus.pending);
    expect(disconnect.lines.join(), isNot(contains(RegExp(r'\d'))));
    expect(protection.lines.join(), isNot(contains(RegExp(r'\d'))));
    expect(diagram.notes.join(), contains('IEC 60617'));
    expect(diagram.notes.join(), isNot(contains('precio')));
  });

  test('sin datos electricos el arreglo no finge un string', () {
    final diagram = SingleLineDiagram.of(Project(
      id: 'p',
      customer: 'Casa',
      module: const PanelModule(
        id: 'bare',
        brand: 'B',
        model: 'N',
        widthM: 1,
        heightM: 2,
        wp: 450,
      ),
    ));

    expect(diagram.chain.first.status, SingleLineStatus.missing);
    expect(diagram.chain.first.lines.first, contains('Sin configuracion'));
  });

  test('la rama de cargas usa el cuadro del paso 3', () {
    final diagram = SingleLineDiagram.of(_project(loads: true));

    expect(diagram.loads.lines, contains('1450 Wh al dia'));
    expect(diagram.loads.lines.first, contains('punto de conexion'));
    expect(diagram.loads.status, SingleLineStatus.project);
  });

  test('el recibo no se convierte en una demanda inventada', () {
    final diagram = SingleLineDiagram.of(_project());

    expect(diagram.loads.lines.join(' '), contains('4200 kWh/ano'));
    expect(diagram.loads.lines.join(' '), contains('Sin cuadro de cargas'));
    expect(diagram.loads.lines.join(' '), isNot(contains('Demanda')));
    expect(diagram.loads.lines.join(' '), isNot(contains('instalados')));
  });

  test('la bateria se dibuja solo si el proyecto la incluye', () {
    final withPack = SingleLineDiagram.of(_project(battery: true));
    final without = SingleLineDiagram.of(_project());

    expect(withPack.battery?.status, SingleLineStatus.pending);
    expect(withPack.battery?.lines.last, contains('por confirmar'));
    expect(without.battery, isNull);
  });

  test('la marca de agua sale solo mientras la cuenta no tiene saldo', () {
    final preview = SingleLineDiagram.of(Project(id: 'p', customer: 'Casa'));
    final paid = SingleLineDiagram.of(
      Project(id: 'p', customer: 'Casa'),
      accountHasBalance: true,
    );

    expect(preview.preview, isTrue);
    expect(paid.preview, isFalse);
    expect(SingleLineDiagram.watermark, 'VISTA PREVIA');
  });
}
