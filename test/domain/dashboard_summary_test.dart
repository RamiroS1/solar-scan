import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/dashboard_summary.dart';
import 'package:solarscan/domain/finance.dart';
import 'package:solarscan/domain/production.dart';

import '../support/dashboard_project.dart';

void main() {
  test('matches Production and Finance', () {
    final p = dashboardProject();
    final s = DashboardSummary.of(p);
    final prod = Production.estimate(p);
    final fin = Finance.analyze(
        annualKwh: prod.annual, kwp: p.kwp, i: p.finance, project: p);

    expect(s.annualKwh, prod.annual);
    expect(s.savingsOverHorizon, fin.cumulative);
    expect(s.cumulativeFlow, fin.cumulativeFlow);
    expect(s.monthlyKwh.length, 12);
    expect(s.panels, 4);
    expect(s.kwp, 4.0);
    expect(s.horizonYears, p.finance.horizonYears);
  });

  test('coverage is uncapped', () {
    final annual = Production.estimate(dashboardProject()).annual;
    final s = DashboardSummary.of(dashboardProject(consumption: annual / 1.3));
    expect(s.coverage, closeTo(1.3, 1e-9));
  });

  test('no consumption gives null coverage', () {
    final s = DashboardSummary.of(dashboardProject(consumption: 0));
    expect(s.coverage, isNull);
    expect(s.monthlyConsumptionKwh, 0);
  });

  test('no site gives finite zeros', () {
    final s = DashboardSummary.of(dashboardProject(withSite: false));
    expect(s.annualKwh, 0);
    expect(s.paybackYears, isNull);
    for (final v in [
      s.kwp,
      s.acKw,
      s.annualKwh,
      s.specificYield,
      s.shadeOnBeam,
      s.monthlyConsumptionKwh,
      s.savingsOverHorizon,
      s.capex,
      s.firstYearSavings,
      s.npv,
      ...s.monthlyKwh,
      ...s.cumulativeFlow,
    ]) {
      expect(v.isFinite, isTrue);
    }
  });

  test('no investment gives no payback', () {
    final p = dashboardProject()..finance.costPerWp = 0;
    final s = DashboardSummary.of(p);
    expect(s.capex, lessThanOrEqualTo(0));
    expect(s.paybackYears, isNull);
  });

  test('no panels stays finite', () {
    final s = DashboardSummary.of(dashboardProject(panels: 0));
    expect(s.kwp, 0);
    expect(s.specificYield.isFinite, isTrue);
  });

  test('nice axis', () {
    expect(niceAxisMax(0), 1);
    expect(niceAxisMax(7), 10);
    expect(niceAxisMax(120), 200);
    expect(niceAxisMax(260), 500);
    expect(niceAxisMax(2400), 2500);
    expect(niceAxisMax(1000), 1000);
  });
}
