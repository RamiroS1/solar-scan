import '../catalog/equipment.dart';
import '../models.dart';
import 'electrical_rules.dart';
import 'load_sizing.dart';
import 'stringing.dart';
import 'system_quote.dart';

enum SingleLineKind {
  pvArray,
  dcDisconnect,
  inverter,
  acProtection,
  meter,
  grid,
  loads,
  battery,
}

enum SingleLineStatus { project, unverified, missing, pending, fails }

class SingleLineNode {
  final SingleLineKind kind;
  final String title;
  final List<String> lines;
  final SingleLineStatus status;

  const SingleLineNode({
    required this.kind,
    required this.title,
    required this.lines,
    required this.status,
  });

  String get statusLabel => switch (status) {
        SingleLineStatus.project => 'dato del proyecto',
        SingleLineStatus.unverified => 'sin verificar',
        SingleLineStatus.missing => 'sin datos',
        SingleLineStatus.pending => 'por confirmar',
        SingleLineStatus.fails => 'no cumple',
      };
}

/// Hoja unica del borrador. No calibra protecciones ni pone precio.
class SingleLineDiagram {
  static const watermark = 'VISTA PREVIA';

  static const chainKinds = <SingleLineKind>[
    SingleLineKind.pvArray,
    SingleLineKind.dcDisconnect,
    SingleLineKind.inverter,
    SingleLineKind.acProtection,
    SingleLineKind.meter,
    SingleLineKind.grid,
  ];

  final bool preview;
  final List<SingleLineNode> chain;
  final SingleLineNode loads;
  final SingleLineNode? battery;
  final List<String> notes;

  const SingleLineDiagram({
    required this.preview,
    required this.chain,
    required this.loads,
    required this.battery,
    required this.notes,
  });

  /// [accountHasBalance] queda en falso hasta el paso de cuentas.
  /// Con saldo, la hoja deja de llevar la marca de agua. No hay precio.
  static SingleLineDiagram of(
    Project project, {
    bool accountHasBalance = false,
  }) {
    final plan = StringPlan.of(project);
    final inverter = SystemQuote.resolveInverter(project);
    final chain = [
      _pv(project, plan),
      const SingleLineNode(
        kind: SingleLineKind.dcDisconnect,
        title: 'Seccionador DC',
        lines: ['Equipo y calibre sin especificar.'],
        status: SingleLineStatus.pending,
      ),
      _inverter(inverter),
      const SingleLineNode(
        kind: SingleLineKind.acProtection,
        title: 'Proteccion AC',
        lines: ['Equipo y calibre sin especificar.'],
        status: SingleLineStatus.pending,
      ),
      const SingleLineNode(
        kind: SingleLineKind.meter,
        title: 'Medidor',
        lines: ['Clase, cuadrantes y burden por confirmar.'],
        status: SingleLineStatus.pending,
      ),
      const SingleLineNode(
        kind: SingleLineKind.grid,
        title: 'Red',
        lines: ['Punto de conexion. Tension por confirmar.'],
        status: SingleLineStatus.pending,
      ),
    ];

    return SingleLineDiagram(
      preview: !accountHasBalance,
      chain: chain,
      loads: _loads(project),
      battery: _battery(project),
      notes: [
        '${ElectricalRules.name} ${ElectricalRules.version}.',
        ElectricalRules.notice,
        'Borrador. Lo firma un profesional con matricula.',
        'Simbologia orientada a IEC 60617, sin numero de simbolo citado.',
        'No se dibuja limitador de inyeccion ni planta de respaldo: el proyecto no los declara.',
        'La puesta a tierra y el calibre de las protecciones quedan por confirmar.',
        if (plan.temperatureNote.isNotEmpty) plan.temperatureNote,
      ],
    );
  }

  static SingleLineNode _pv(Project project, StringPlan plan) {
    final module = project.module;
    if (!plan.hasSeries) {
      return SingleLineNode(
        kind: SingleLineKind.pvArray,
        title: 'Arreglo FV',
        lines: [
          'Sin configuracion de strings.',
          '${module.name}, ${module.wp.round()} Wp, ${project.panels.length} modulos',
        ],
        status: SingleLineStatus.missing,
      );
    }
    final failed =
        plan.checks.any((check) => check.status == StringCheckStatus.fails);
    final missing =
        plan.checks.any((check) => check.status == StringCheckStatus.missing);
    return SingleLineNode(
      kind: SingleLineKind.pvArray,
      title: 'Arreglo FV',
      lines: [
        plan.summary,
        '${module.name}, ${module.wp.round()} Wp',
        ...plan.checks.map((check) => '${check.label}: ${check.detail}'),
      ],
      status: failed
          ? SingleLineStatus.fails
          : missing
              ? SingleLineStatus.missing
              : SingleLineStatus.project,
    );
  }

  static SingleLineNode _inverter(Inverter inverter) => SingleLineNode(
        kind: SingleLineKind.inverter,
        title: 'Inversor',
        lines: [
          inverter.name,
          '${inverter.acKw.toStringAsFixed(1)} kW AC',
          inverter.verification,
        ],
        status: inverter.isVerified
            ? SingleLineStatus.project
            : SingleLineStatus.unverified,
      );

  static SingleLineNode _loads(Project project) {
    if (project.consumptionMode == ConsumptionMode.loads &&
        project.loads.isNotEmpty) {
      final installed = LoadSizing.installedKw(project.loads);
      final demand = LoadSizing.demandKw(
        project.loads,
        simultaneity: project.simultaneity,
      );
      final daily = LoadSizing.dailyWh(project.loads);
      return SingleLineNode(
        kind: SingleLineKind.loads,
        title: 'Cargas',
        lines: [
          'Ramal en el punto de conexion.',
          '${installed.toStringAsFixed(2)} kW instalados',
          'Demanda ${demand.toStringAsFixed(2)} kW',
          '${daily.round()} Wh al dia',
        ],
        status: SingleLineStatus.project,
      );
    }
    if (project.annualConsumptionKwh > 0) {
      return SingleLineNode(
        kind: SingleLineKind.loads,
        title: 'Cargas',
        lines: [
          'Ramal en el punto de conexion.',
          'Consumo declarado ${project.annualConsumptionKwh.round()} kWh/ano. Sin cuadro de cargas.',
        ],
        status: SingleLineStatus.missing,
      );
    }
    return const SingleLineNode(
      kind: SingleLineKind.loads,
      title: 'Cargas',
      lines: [
        'Ramal en el punto de conexion.',
        'Sin cuadro de cargas.',
      ],
      status: SingleLineStatus.missing,
    );
  }

  static SingleLineNode? _battery(Project project) {
    if (!project.system.includeBattery) return null;
    final pack = project.system.battery;
    return SingleLineNode(
      kind: SingleLineKind.battery,
      title: 'Bateria',
      lines: [
        'Ramal en el inversor.',
        pack?.name ?? 'Incluida',
        'Acoplamiento por confirmar.',
      ],
      status: SingleLineStatus.pending,
    );
  }
}
