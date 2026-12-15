import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/loan_quote.dart';

void main() {
  test('sin tasa la cuota reparte el principal en cuotas iguales', () {
    final loan = LoanQuote.calculate(
      principal: 12000000,
      termMonths: 60,
      annualRate: 0,
    );
    expect(loan.monthlyPayment, closeTo(200000, 1e-6));
    expect(loan.totalPaid, closeTo(12000000, 1e-6));
    expect(loan.interestTotal, closeTo(0, 1e-6));
  });

  test('con tasa positiva la cuota es la formula francesa', () {
    // 10.000.000 a 12 % anual, 12 meses.
    // r = 0.01; PMT = 10e6 * 0.01*(1.01)^12 / ((1.01)^12 - 1)
    final loan = LoanQuote.calculate(
      principal: 10000000,
      termMonths: 12,
      annualRate: 0.12,
    );
    expect(loan.monthlyPayment, closeTo(888487.88, 0.5));
    expect(loan.totalPaid, greaterThan(10000000));
    expect(loan.interestTotal, closeTo(loan.totalPaid - 10000000, 1e-6));
  });

  test('plazo invalido o principal negativo no cotiza', () {
    expect(
      () => LoanQuote.calculate(
        principal: -1,
        termMonths: 12,
        annualRate: 0.1,
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      () => LoanQuote.calculate(
        principal: 1000,
        termMonths: 0,
        annualRate: 0.1,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('la comparativa confronta contado y financiado', () {
    final loan = LoanQuote.calculate(
      principal: 12000000,
      termMonths: 60,
      annualRate: 0,
    );
    final compare = loan.compareToCash();
    expect(compare.cashCapex, 12000000);
    expect(compare.monthlyPayment, 200000);
    expect(compare.financedTotal, 12000000);
    expect(compare.extraVsCash, 0);
    expect(compare.lines, contains('Contado: una sola cuota del capex'));
    expect(compare.lines.any((l) => l.contains('Cuota mensual')), isTrue);
  });

  test('of solo arma la cuota si el plazo esta activo', () {
    expect(
      LoanQuote.of(principal: 1000, termMonths: null, annualRate: 0.1),
      isNull,
    );
    expect(
      LoanQuote.of(principal: 1000, termMonths: 0, annualRate: 0.1),
      isNull,
    );
    expect(
      LoanQuote.of(principal: 1200, termMonths: 12, annualRate: 0),
      isNotNull,
    );
  });
}
