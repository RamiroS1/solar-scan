import '../catalog/equipment.dart';
import '../models.dart';
import 'electrical_rules.dart';
import 'solar_site.dart';
import 'system_quote.dart';

enum StringCheckStatus { ok, fails, missing }

class StringCheck {
  final String label;
  final StringCheckStatus status;
  final String detail;
  const StringCheck(this.label, this.status, this.detail);
}

class StringPlan {
  final int modulesInSeries;
  final int parallelStrings;
  final int unusedModules;
  final String temperatureNote;
  final List<StringCheck> checks;

  const StringPlan({
    required this.modulesInSeries,
    required this.parallelStrings,
    required this.unusedModules,
    required this.temperatureNote,
    required this.checks,
  });

  bool get hasSeries => modulesInSeries > 0 && parallelStrings > 0;

  String get summary {
    if (!hasSeries) return 'Strings: sin configuracion';
    final leftover = unusedModules > 0 ? ' · sobran $unusedModules' : '';
    return '$modulesInSeries en serie × $parallelStrings strings$leftover';
  }

  /// Mínimo y máximo de la serie mensual de ambiente. No es temperatura de celda.
  static ({double minC, double maxC})? ambientRange(SolarSiteProfile? site) {
    final temps = site?.temp;
    if (temps == null || temps.length != 12) return null;
    var minC = temps.first;
    var maxC = temps.first;
    for (final value in temps) {
      if (value < minC) minC = value;
      if (value > maxC) maxC = value;
    }
    return (minC: minC, maxC: maxC);
  }

  static StringPlan of(Project project) {
    final inverter = SystemQuote.resolveInverter(project);
    final minC = project.system.designMinC;
    final maxC = project.system.designMaxC;
    final ambient = ambientRange(project.solarSite);
    final usedMin = minC ?? ambient?.minC;
    final usedMax = maxC ?? ambient?.maxC;
    if (usedMin == null || usedMax == null) {
      return const StringPlan(
        modulesInSeries: 0,
        parallelStrings: 0,
        unusedModules: 0,
        temperatureNote:
            'Falta la temperatura minima y maxima. La serie mensual no esta cargada.',
        checks: [],
      );
    }
    final note = (minC != null && maxC != null)
        ? 'Temperaturas escritas para el proyecto.'
        : (minC != null || maxC != null)
            ? 'Una temperatura la escribio el proyecto y la otra sale de la serie mensual de ambiente, no de la celda.'
            : 'Temperaturas tomadas del minimo y maximo de la serie mensual de ambiente, no de la celda de diseno.';
    return configure(
      module: project.module,
      inverter: inverter,
      panelCount: project.panels.length,
      minTempC: usedMin,
      maxTempC: usedMax,
      temperatureNote: note,
    );
  }

  static StringPlan configure({
    required PanelModule module,
    required Inverter inverter,
    required int panelCount,
    required double minTempC,
    required double maxTempC,
    String temperatureNote = '',
  }) {
    if (minTempC > maxTempC) {
      return StringPlan(
        modulesInSeries: 0,
        parallelStrings: 0,
        unusedModules: panelCount,
        temperatureNote: temperatureNote,
        checks: const [
          StringCheck(
            'Temperatura',
            StringCheckStatus.fails,
            'La temperatura minima quedo por encima de la maxima.',
          ),
        ],
      );
    }
    final checks = <StringCheck>[];
    final vocCold = _atTemp(module.voc, module.tempCoeffVoc, minTempC);
    final vmpCold = _atTemp(module.vmp, module.tempCoeff, minTempC);
    final vmpHot = _atTemp(module.vmp, module.tempCoeff, maxTempC);
    final iscHot = _atTemp(module.isc, module.tempCoeffIsc, maxTempC);

    if (vocCold == null) {
      checks.add(const StringCheck(
        'Voc',
        StringCheckStatus.missing,
        'La ficha no trae Voc o su coeficiente.',
      ));
    }
    if (vmpCold == null || vmpHot == null) {
      checks.add(const StringCheck(
        'Vmp',
        StringCheckStatus.missing,
        'La ficha no trae Vmp o el coeficiente de Pmax.',
      ));
    }
    if (iscHot == null) {
      checks.add(const StringCheck(
        'Corriente',
        StringCheckStatus.missing,
        'La ficha no trae Isc o su coeficiente.',
      ));
    }

    final canBound = vocCold != null &&
        vocCold > 0 &&
        vmpCold != null &&
        vmpCold > 0 &&
        vmpHot != null &&
        vmpHot > 0 &&
        inverter.maxDcVoltage != null &&
        inverter.mpptMinV != null &&
        inverter.mpptMaxV != null;

    int? nMaxVoc;
    int? nMinMppt;
    int? nMaxMppt;
    if (canBound) {
      nMaxVoc = inverter.maxDcVoltage! ~/ vocCold;
      nMinMppt = (inverter.mpptMinV! / vmpHot).ceil();
      nMaxMppt = inverter.mpptMaxV! ~/ vmpCold;
    } else {
      if (inverter.maxDcVoltage == null && vocCold != null) {
        checks.add(const StringCheck(
          'Voc',
          StringCheckStatus.missing,
          'El inversor no trae tension maxima de entrada.',
        ));
      }
      if (inverter.mpptMinV == null || inverter.mpptMaxV == null) {
        checks.add(const StringCheck(
          'MPPT',
          StringCheckStatus.missing,
          'El inversor no trae el rango MPPT.',
        ));
      }
    }

    final low = nMinMppt ?? 0;
    final high = nMaxVoc == null || nMaxMppt == null
        ? 0
        : (nMaxVoc < nMaxMppt ? nMaxVoc : nMaxMppt);
    final feasible = canBound && high >= low && high >= 1 && panelCount >= low;

    var series = 0;
    var parallel = 0;
    var unused = panelCount;
    if (feasible) {
      series = _chooseSeries(low, high, panelCount);
      parallel = series == 0 ? 0 : panelCount ~/ series;
      unused = series == 0 ? panelCount : panelCount % series;
    }

    if (vocCold != null && inverter.maxDcVoltage != null && series > 0) {
      final vocString = series * vocCold;
      final ok = vocString <= inverter.maxDcVoltage!;
      checks.add(StringCheck(
        'Voc',
        ok ? StringCheckStatus.ok : StringCheckStatus.fails,
        '${vocString.toStringAsFixed(0)} V a ${minTempC.toStringAsFixed(0)} °C '
        'frente a ${inverter.maxDcVoltage!.toStringAsFixed(0)} V',
      ));
    } else if (!feasible && vocCold != null && nMaxVoc != null) {
      checks.add(StringCheck(
        'Voc',
        StringCheckStatus.fails,
        'No hay un largo de string que cumpla Voc y MPPT.',
      ));
    }

    if (vmpHot != null &&
        vmpCold != null &&
        inverter.mpptMinV != null &&
        inverter.mpptMaxV != null &&
        series > 0) {
      final hot = series * vmpHot;
      final cold = series * vmpCold;
      final ok = hot >= inverter.mpptMinV! && cold <= inverter.mpptMaxV!;
      checks.add(StringCheck(
        'MPPT',
        ok ? StringCheckStatus.ok : StringCheckStatus.fails,
        '${hot.toStringAsFixed(0)}–${cold.toStringAsFixed(0)} V '
        'frente a ${inverter.mpptMinV!.toStringAsFixed(0)}–${inverter.mpptMaxV!.toStringAsFixed(0)} V',
      ));
    }

    if (iscHot != null && series > 0) {
      final declared = inverter.mpptCount;
      final mppts = (declared == null || declared <= 0) ? 1 : declared;
      final perMppt = (parallel / mppts).ceil();
      final current = perMppt * iscHot;
      final mpptNote = declared == null
          ? ' La ficha no indica cuantos MPPT; se toma 1.'
          : '';
      if (inverter.maxInputCurrentA == null) {
        checks.add(StringCheck(
          'Corriente',
          StringCheckStatus.missing,
          '${current.toStringAsFixed(1)} A por MPPT. El inversor no trae corriente maxima.$mpptNote',
        ));
      } else {
        final ok = current <= inverter.maxInputCurrentA!;
        checks.add(StringCheck(
          'Corriente',
          ok ? StringCheckStatus.ok : StringCheckStatus.fails,
          '${current.toStringAsFixed(1)} A por MPPT '
          'frente a ${inverter.maxInputCurrentA!.toStringAsFixed(1)} A$mpptNote',
        ));
      }
    }

    return StringPlan(
      modulesInSeries: series,
      parallelStrings: parallel,
      unusedModules: unused,
      temperatureNote: temperatureNote,
      checks: checks,
    );
  }

  static List<String> assumptionLines(Project project) {
    final plan = of(project);
    return [
      plan.summary,
      if (plan.temperatureNote.isNotEmpty) plan.temperatureNote,
      ...plan.checks.map((check) => '${check.label}: ${check.detail}'),
      ElectricalRules.notice,
    ];
  }

  static int _chooseSeries(int low, int high, int panelCount) {
    if (panelCount < 1) return 0;
    for (var n = high; n >= low; n--) {
      if (panelCount % n == 0) return n;
    }
    return high;
  }

  /// [coeffPercent] es %/°C, como en la ficha. Null si falta el dato.
  static double? _atTemp(double? stc, double? coeffPercent, double tempC) {
    if (stc == null || coeffPercent == null || stc <= 0) return null;
    return stc * (1 + coeffPercent / 100 * (tempC - 25));
  }
}
