import 'dart:math' as math;

/// Cuota fija (sistema frances). La tasa la pone el instalador; no hay
/// una cifra de mercado inventada.
class LoanQuote {
  final double principal;
  final int termMonths;
  final double annualRate;
  final double monthlyPayment;
  final double totalPaid;

  const LoanQuote({
    required this.principal,
    required this.termMonths,
    required this.annualRate,
    required this.monthlyPayment,
    required this.totalPaid,
  });

  double get interestTotal => totalPaid - principal;

  double get monthlyRate => annualRate / 12;

  static LoanQuote? of({
    required double principal,
    int? termMonths,
    double? annualRate,
  }) {
    final months = termMonths ?? 0;
    if (months <= 0 || principal < 0) return null;
    return calculate(
      principal: principal,
      termMonths: months,
      annualRate: annualRate ?? 0,
    );
  }

  static LoanQuote calculate({
    required double principal,
    required int termMonths,
    required double annualRate,
  }) {
    if (principal < 0) {
      throw ArgumentError.value(principal, 'principal');
    }
    if (termMonths <= 0) {
      throw ArgumentError.value(termMonths, 'termMonths');
    }
    if (annualRate < 0) {
      throw ArgumentError.value(annualRate, 'annualRate');
    }

    final payment = _payment(
      principal: principal,
      termMonths: termMonths,
      annualRate: annualRate,
    );
    return LoanQuote(
      principal: principal,
      termMonths: termMonths,
      annualRate: annualRate,
      monthlyPayment: payment,
      totalPaid: payment * termMonths,
    );
  }

  LoanCashCompare compareToCash() => LoanCashCompare(
        cashCapex: principal,
        monthlyPayment: monthlyPayment,
        financedTotal: totalPaid,
        extraVsCash: totalPaid - principal,
        termMonths: termMonths,
        annualRate: annualRate,
      );

  static double _payment({
    required double principal,
    required int termMonths,
    required double annualRate,
  }) {
    if (principal == 0) return 0;
    if (annualRate == 0) return principal / termMonths;
    final r = annualRate / 12;
    final growth = math.pow(1 + r, termMonths).toDouble();
    return principal * r * growth / (growth - 1);
  }
}

/// Contado frente a la misma inversion financiada.
class LoanCashCompare {
  final double cashCapex;
  final double monthlyPayment;
  final double financedTotal;
  final double extraVsCash;
  final int termMonths;
  final double annualRate;

  const LoanCashCompare({
    required this.cashCapex,
    required this.monthlyPayment,
    required this.financedTotal,
    required this.extraVsCash,
    required this.termMonths,
    required this.annualRate,
  });

  List<String> get lines => [
        'Contado: una sola cuota del capex',
        'Cuota mensual: $termMonths meses'
            '${annualRate > 0 ? ' a ${(annualRate * 100).toStringAsFixed(1)} % anual' : ' sin intereses'}',
        if (extraVsCash > 0)
          'El financiado paga ${extraVsCash.round()} mas que el contado',
      ];
}
