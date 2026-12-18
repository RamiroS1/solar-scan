import 'dart:math' as math;

import '../models.dart';
import 'finance.dart';
import 'loan_quote.dart';
import 'production.dart';
import 'system_quote.dart';

/// Cifras que muestra el tablero de Números, todas sacadas del cálculo del
/// proyecto. La pantalla solo las pinta.
class DashboardSummary {
  final double kwp;
  final double acKw;
  final int panels;
  final double annualKwh;
  final double specificYield;
  final double shadeOnBeam;

  /// Años hasta recuperar la inversión; nulo si no ocurre en el horizonte.
  final double? paybackYears;

  /// Energía anual / consumo anual declarado, sin tope (1,3 = 130 %). Nulo si
  /// no hay consumo declarado.
  final double? coverage;
  final List<double> monthlyKwh;
  final double monthlyConsumptionKwh;

  /// Flujo acumulado neto de la inversión, año 0 incluido.
  final List<double> cumulativeFlow;

  /// Ahorro bruto acumulado en el horizonte, como el renglón histórico.
  final double savingsOverHorizon;
  final int horizonYears;
  final double capex;
  final double firstYearSavings;
  final double npv;
  final double? irr;
  final double? loanMonthlyPayment;

  const DashboardSummary({
    required this.kwp,
    required this.acKw,
    required this.panels,
    required this.annualKwh,
    required this.specificYield,
    required this.shadeOnBeam,
    required this.paybackYears,
    required this.coverage,
    required this.monthlyKwh,
    required this.monthlyConsumptionKwh,
    required this.cumulativeFlow,
    required this.savingsOverHorizon,
    required this.horizonYears,
    required this.capex,
    required this.firstYearSavings,
    required this.npv,
    required this.irr,
    required this.loanMonthlyPayment,
  });

  static DashboardSummary of(Project p) {
    final prod = Production.estimate(p);
    final fin = Finance.analyze(
        annualKwh: prod.annual, kwp: p.kwp, i: p.finance, project: p);
    final consumption = p.annualConsumptionKwh;
    final loan = LoanQuote.of(
      principal: fin.capex,
      termMonths: p.finance.loanTermMonths,
      annualRate: p.finance.loanAnnualRate,
    );
    return DashboardSummary(
      kwp: p.kwp,
      acKw: SystemQuote.resolveInverter(p).acKwForDisplay,
      panels: p.panels.length,
      annualKwh: prod.annual,
      specificYield: prod.specificYield.isFinite ? prod.specificYield : 0,
      shadeOnBeam: prod.shadeOnBeam,
      // Sin inversión o sin producción no hay nada que recuperar: Finance
      // devuelve 1 año porque el acumulado 0 ya «cruza» cero.
      paybackYears: fin.payback >= 0 && fin.capex > 0 && prod.annual > 0
          ? fin.payback
          : null,
      coverage: consumption > 0 ? prod.annual / consumption : null,
      monthlyKwh: prod.monthly,
      monthlyConsumptionKwh: consumption > 0 ? consumption / 12 : 0,
      cumulativeFlow: fin.cumulativeFlow,
      savingsOverHorizon: fin.cumulative,
      horizonYears: p.finance.horizonYears,
      capex: fin.capex,
      firstYearSavings: fin.firstYear,
      npv: fin.npv,
      irr: fin.irr,
      loanMonthlyPayment: loan?.monthlyPayment,
    );
  }
}

/// Tope del eje: el menor de 1, 2, 2,5 o 5 × 10ⁿ que alcanza a [v].
double niceAxisMax(double v) {
  if (!(v > 0)) return 1;
  final exp = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
  for (final step in const [1.0, 2.0, 2.5, 5.0, 10.0]) {
    if (step * exp >= v - 1e-9) return step * exp;
  }
  return 10 * exp;
}
