import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/dashboard_summary.dart';
import 'package:solarscan/domain/home_board.dart';
import 'package:solarscan/models.dart';
import 'package:solarscan/painters.dart';

import '../support/dashboard_project.dart';

DashboardSummary _summary({
  double kwp = 4.4,
  double acKw = 3.6,
  int panels = 16,
  double shade = 0.04,
}) =>
    DashboardSummary(
      kwp: kwp,
      acKw: acKw,
      panels: panels,
      annualKwh: 0,
      specificYield: 0,
      shadeOnBeam: shade,
      paybackYears: null,
      coverage: null,
      monthlyKwh: const [],
      monthlyConsumptionKwh: 0,
      cumulativeFlow: const [],
      savingsOverHorizon: 0,
      horizonYears: 25,
      capex: 0,
      firstYearSavings: 0,
      npv: 0,
      irr: null,
      loanMonthlyPayment: null,
    );

void main() {
  group('resolve', () {
    final a = Project(id: 'a', customer: 'A');
    final b = Project(id: 'b', customer: 'B');

    test('no projects is empty', () {
      final v = HomeBoard.resolve(const [], null);
      expect(v.project, isNull);
      expect(v.state, HomeState.empty);
    });

    test('falls back to the first project', () {
      expect(HomeBoard.resolve([a, b], null).project, a);
    });

    test('keeps the current project', () {
      expect(HomeBoard.resolve([a, b], b).project, b);
    });

    test('ignores a current project no longer listed', () {
      final other = Project(id: 'x', customer: 'X');
      expect(HomeBoard.resolve([a], other).project, a);
    });

    test('no facets is unmeasured', () {
      expect(HomeBoard.resolve([a], a).state, HomeState.unmeasured);
    });

    test('facets without panels is unpacked', () {
      final p = dashboardProject(panels: 0);
      expect(HomeBoard.resolve([p], p).state, HomeState.unpacked);
    });

    test('panels make it ready', () {
      final p = dashboardProject();
      expect(HomeBoard.resolve([p], p).state, HomeState.ready);
    });
  });

  test('greeting follows the local hour', () {
    String g(int h, int m) => HomeBoard.greeting(DateTime(2026, 1, 1, h, m));
    expect(g(4, 59), 'Buenas noches');
    expect(g(5, 0), 'Buenos días');
    expect(g(11, 59), 'Buenos días');
    expect(g(12, 0), 'Buenas tardes');
    expect(g(18, 59), 'Buenas tardes');
    expect(g(19, 0), 'Buenas noches');
  });

  group('heroLabels', () {
    test('lists power, panels, AC and shade', () {
      expect(HomeBoard.heroLabels(_summary()),
          ['4.40 kWp', '16 paneles', '3.6 kW AC', 'sombra 4 %']);
    });

    test('drops shade when it rounds to zero', () {
      expect(HomeBoard.heroLabels(_summary(shade: 0)),
          ['4.40 kWp', '16 paneles', '3.6 kW AC']);
      expect(HomeBoard.heroLabels(_summary(shade: 0.004)).length, 3);
    });

    test('singular panel', () {
      expect(HomeBoard.heroLabels(_summary(panels: 1))[1], '1 panel');
    });
  });

  test('select sets current and notifies', () {
    final state = AppState(seedExamples: false);
    final p = Project(id: 'p', customer: 'P');
    var calls = 0;
    state.addListener(() => calls++);
    state.select(p);
    expect(state.current, p);
    expect(calls, 1);
  });

  group('missing', () {
    test('unpriced project lists tariff and cost', () {
      final p = dashboardProject();
      final m = HomeBoard.missing(p, DashboardSummary.of(p));
      expect(m, hasLength(2));
      expect(m.any((e) => e.contains('tarifa')), isTrue);
      expect(m, contains('Falta el costo por Wp del sistema.'));
    });

    test('no site: says there is no production', () {
      final p = dashboardProject(withSite: false, priced: true);
      expect(HomeBoard.missing(p, DashboardSummary.of(p)),
          ['Sin produccion estimada: falta el sitio o los paneles.']);
    });

    test('priced project with site: nothing missing', () {
      final p = dashboardProject(priced: true);
      expect(HomeBoard.missing(p, DashboardSummary.of(p)), isEmpty);
    });
  });
}
