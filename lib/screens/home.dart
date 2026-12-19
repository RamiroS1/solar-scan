import 'package:flutter/material.dart';

import '../core.dart';
import '../domain/dashboard_summary.dart';
import '../domain/finance.dart';
import '../domain/home_board.dart';
import '../models.dart';
import '../painters.dart';
import '../widgets/dashboard_charts.dart';
import '../widgets/project_hero.dart';
import '../widgets/project_list.dart';
import '../widgets/pill_nav.dart';
import 'projects.dart';
import 'shell_scope.dart';

/// Inicio: tablero del proyecto actual y, debajo, la lista de proyectos.
/// Todas las cifras salen de [DashboardSummary]; sin paneles no hay cifras.
class HomeScreen extends StatefulWidget {
  final VoidCallback? onMeasure;
  final VoidCallback? onNewProject;
  final DateTime Function()? now;

  const HomeScreen({super.key, this.onMeasure, this.onNewProject, this.now});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _listKey = GlobalKey();

  void _newProject() {
    final custom = widget.onNewProject;
    if (custom != null) return custom();
    final shell = ShellScope.maybeOf(context);
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
        builder: (_) => NewProjectScreen(
            onCreated:
                shell == null ? null : () => shell.go(ShellTab.design))));
  }

  @override
  Widget build(BuildContext context) {
    final state = Store.of(context);
    final view = HomeBoard.resolve(state.projects, state.current);
    return Ambient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: view.state == HomeState.empty
            ? _empty()
            : LayoutBuilder(
                builder: (context, c) => ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _board(view, wide: c.maxWidth >= 840),
                    const SizedBox(height: 22),
                    _projects(state, view.project),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _empty() => Center(
        key: const Key('home-empty'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 72,
                height: 72,
                decoration:
                    const BoxDecoration(color: T.ink, shape: BoxShape.circle),
                child:
                    const Icon(Icons.wb_sunny_rounded, size: 36, color: T.sun),
              ),
              const SizedBox(height: 18),
              const Text('Todavía no hay proyectos',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const Text('Crea uno para medir el techo y ver sus cifras.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: T.ink45)),
              const SizedBox(height: 22),
              Primary(label: '+  Nuevo proyecto', onTap: _newProject),
            ]),
          ),
        ),
      );

  Widget _board(HomeView view, {required bool wide}) {
    final p = view.project!;
    const gap = SizedBox(width: 12, height: 12);
    if (view.state != HomeState.ready) {
      return Column(children: [
        _hero(p, null, wide: wide),
        gap,
        _needsDesign(view.state),
      ]);
    }
    final s = DashboardSummary.of(p);
    final cur = p.finance.currency;
    final missing = HomeBoard.missing(p, s);
    final hasYield = s.annualKwh > 0;
    final hero = _hero(p, s, wide: wide, showYield: hasYield);
    // Sin producción no hay cifra honesta que mostrar: solo lo que falta.
    if (!hasYield) return Column(children: [hero, gap, _missing(missing)]);
    final priced = missing.isEmpty;
    final money = priced ? _payback(s) : _missing(missing);
    final coverage = _coverage(s);
    final monthly = _monthly(s);
    if (!wide) {
      return Column(children: [
        hero,
        gap,
        if (priced)
          IntrinsicHeight(
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: money),
              gap,
              Expanded(child: coverage),
            ]),
          )
        else ...[
          money,
          gap,
          coverage,
        ],
        gap,
        monthly,
        if (priced) ...[gap, _savings(s, cur)],
      ]);
    }
    return Column(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 7, child: hero),
        gap,
        Expanded(
          flex: 4,
          child: Column(children: [money, gap, coverage]),
        ),
      ]),
      gap,
      if (priced)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(flex: 6, child: monthly),
            gap,
            Expanded(flex: 5, child: _savings(s, cur)),
          ]),
        )
      else
        monthly,
    ]);
  }

  /// Lo que falta para ver retorno y ahorro, en lugar de ceros.
  Widget _missing(List<String> items) => Glass(
        key: const Key('home-missing'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Faltan datos para las cifras',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final m in items)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('· $m',
                    style: const TextStyle(fontSize: 12, color: T.ink70)),
              ),
          ],
        ),
      );

  Widget _hero(Project p, DashboardSummary? s,
      {required bool wide, bool showYield = true}) {
    final now = (widget.now ?? DateTime.now)();
    return ProjectHero(
      key: const Key('home-hero'),
      project: p,
      aspectRatio: wide ? 1.55 : 1.05,
      labels: s == null ? const [] : HomeBoard.heroLabels(s),
      overlay: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(HomeBoard.greeting(now),
                  style: const TextStyle(fontSize: 12, color: T.ink45)),
            ),
            GestureDetector(
              key: const Key('home-switch'),
              onTap: () {
                final ctx = _listKey.currentContext;
                if (ctx != null) {
                  Scrollable.ensureVisible(ctx,
                      duration: const Duration(milliseconds: 350));
                }
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: T.paper,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: T.edge),
                ),
                child: const Text('Cambiar',
                    style:
                        TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
          Text(p.customer,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.3)),
          if (s != null && showYield) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: wide ? 320 : 200,
              child: CountUp(s.annualKwh,
                  format: (v) => money(v), unit: 'kWh/año', size: 30),
            ),
          ],
        ],
      ),
    );
  }

  Widget _needsDesign(HomeState st) {
    final unmeasured = st == HomeState.unmeasured;
    return Glass(
      key: const Key('home-needs-design'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            unmeasured
                ? 'Mide el techo para ver cifras'
                : 'Acomoda los paneles para ver cifras',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            unmeasured
                ? 'La producción y el ahorro salen del techo medido.'
                : 'El techo ya está medido, pero no tiene paneles.',
            style: const TextStyle(fontSize: 12, color: T.ink45),
          ),
          const SizedBox(height: 14),
          Primary(
            label: unmeasured ? 'Medir techo' : 'Acomodar paneles',
            onTap: widget.onMeasure,
          ),
        ],
      ),
    );
  }

  Widget _payback(DashboardSummary s) {
    final years = s.paybackYears;
    return Glass(
      key: const Key('home-payback'),
      color: T.sun,
      border: T.sun,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Label('recuperas la inversión'),
          const SizedBox(height: 10),
          if (years != null)
            CountUp(years,
                format: (v) => v.toStringAsFixed(1), unit: 'años', size: 40)
          else
            Text('No se recupera en ${s.horizonYears} años',
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _coverage(DashboardSummary s) => Glass(
        key: const Key('home-coverage'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Label('cobertura'),
            const SizedBox(height: 8),
            if (s.coverage == null)
              const Text('Sin consumo declarado',
                  style: TextStyle(fontSize: 13, color: T.ink45))
            else
              Center(
                child: SizedBox(
                  width: 96,
                  child: CoverageRing(coverage: s.coverage),
                ),
              ),
          ],
        ),
      );

  Widget _monthly(DashboardSummary s) => Glass(
        key: const Key('home-monthly'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Label('producción mensual'),
            const SizedBox(height: 14),
            SizedBox(
              height: 150,
              child: MonthlyBars(
                monthly: s.monthlyKwh,
                reference: s.monthlyConsumptionKwh,
              ),
            ),
          ],
        ),
      );

  Widget _savings(DashboardSummary s, String cur) => Glass(
        key: const Key('home-savings'),
        color: T.night,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Ahorro el primer año',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70)),
            const SizedBox(height: 8),
            CountUp(s.firstYearSavings,
                format: (v) => '$cur${money(v)}',
                size: 32,
                color: Colors.white),
            const SizedBox(height: 10),
            Text(
                'en ${s.horizonYears} años: $cur${money(s.savingsOverHorizon)}',
                style: const TextStyle(fontSize: 12, color: Colors.white54)),
          ],
        ),
      );

  Widget _projects(AppState state, Project? shown) => Column(
        key: _listKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Expanded(child: Label('proyectos')),
            Text('${state.projects.length} activos',
                style: const TextStyle(fontSize: 12, color: T.ink45)),
          ]),
          const SizedBox(height: 10),
          ProjectList(
            projects: state.projects,
            selected: shown,
            onTap: state.select,
          ),
          const SizedBox(height: 4),
          Primary(label: '+  Nuevo proyecto', onTap: _newProject),
        ],
      );
}
