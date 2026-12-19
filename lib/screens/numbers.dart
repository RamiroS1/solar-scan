import 'package:flutter/material.dart';

import '../catalog/equipment.dart';
import '../core.dart';
import '../domain/grid.dart';
import '../domain/inverter_choice.dart';
import '../domain/system_quote.dart';
import '../domain/locale_config.dart';
import '../models.dart';
import '../painters.dart';
import '../services.dart';
import '../domain/catalog_validation.dart';
import '../domain/dashboard_summary.dart';
import '../domain/dc_ac.dart';
import '../domain/proposal_readiness.dart';
import '../scene3d/scene_model.dart';
import '../scene3d/scene_view.dart';
import '../widgets/dashboard_charts.dart';
import '../widgets/loss_editor.dart';
import '../widgets/proposal_sections.dart';
import '../widgets/solar_profile_form.dart';
import 'proposal.dart';

class NumbersScreen extends StatefulWidget {
  const NumbersScreen({super.key});
  @override
  State<NumbersScreen> createState() => _NumbersScreenState();
}

class _NumbersScreenState extends State<NumbersScreen> {
  final _tariff = TextEditingController();
  final _cost = TextEditingController();
  final _esc = TextEditingController();
  final _loanTerm = TextEditingController();
  final _loanRate = TextEditingController();
  final _tMin = TextEditingController();
  final _tMax = TextEditingController();
  bool _loaded = false;

  // No se puede llamar a Store.of(context) desde initState: depender de un
  // InheritedWidget solo es valido a partir de didChangeDependencies.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final f = Store.of(context).current?.finance ?? FinancialInputs();
    _tariff.text = f.tariffPerKwh.toString();
    _cost.text = f.costPerWp.toString();
    _esc.text = (f.escalation * 100).toStringAsFixed(1);
    _loanTerm.text = f.loanTermMonths.toString();
    _loanRate.text = (f.loanAnnualRate * 100).toStringAsFixed(1);
    final system = Store.of(context).current?.system;
    if (system?.designMinC != null) {
      _tMin.text = system!.designMinC!.toString();
    }
    if (system?.designMaxC != null) {
      _tMax.text = system!.designMaxC!.toString();
    }
  }

  @override
  void dispose() {
    _tariff.dispose();
    _cost.dispose();
    _esc.dispose();
    _loanTerm.dispose();
    _loanRate.dispose();
    _tMin.dispose();
    _tMax.dispose();
    super.dispose();
  }

  double _num(TextEditingController c, double fallback) =>
      double.tryParse(c.text.replaceAll(',', '.')) ?? fallback;

  @override
  Widget build(BuildContext context) {
    final state = Store.of(context);
    final p = state.current;
    if (p == null) return const Scaffold(body: SizedBox());

    final prod = Production.estimate(p);
    final fin = Finance.analyze(
        annualKwh: prod.annual, kwp: p.kwp, i: p.finance, project: p);
    final cur = p.finance.currency;
    final breakdown = fin.breakdown ?? SystemQuote.buildBreakdown(p);
    final loan = LoanQuote.of(
      principal: fin.capex,
      termMonths: p.finance.loanTermMonths,
      annualRate: p.finance.loanAnnualRate,
    );

    final summary = DashboardSummary.of(p);

    return Ambient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Números')),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  children: [
                    LayoutBuilder(
                      builder: (context, c) =>
                          _dashboard(p, summary, cur, wide: c.maxWidth >= 840),
                    ),
                    const SizedBox(height: 20),
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: Label('detalle técnico'),
                    ),
                    const SizedBox(height: 8),
                    Glass(
                      child: SolarProfileForm(
                        latitude: p.latitude,
                        longitude: p.longitude,
                        ghi: p.solarSite?.ghi,
                        address: p.address,
                        onAddress: (value) {
                          p.address = value;
                          state.touch();
                        },
                        onChanged: (lat, lon, profile) {
                          p.latitude = lat;
                          p.longitude = lon;
                          p.solarSite = profile;
                          state.touch();
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Glass(
                      child: LossEditor(
                        losses: p.losses,
                        onChanged: (losses) {
                          p.losses = losses;
                          state.touch();
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Glass(child: _dcAcCard(p, state.touch)),
                    const SizedBox(height: 10),
                    Glass(child: _stringsCard(p, state.touch)),
                    const SizedBox(height: 10),
                    Glass(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Label(
                              'supuestos · editables · ${LocaleConfig.current.currencyCode}'),
                          const SizedBox(height: 8),
                          _numField('Tarifa por kWh', _tariff, (v) {
                            p.finance.tariffPerKwh = v;
                            state.touch();
                          }),
                          _numField('Costo por Wp', _cost, (v) {
                            p.finance.costPerWp = v;
                            state.touch();
                          }),
                          _numField('Alza anual %', _esc, (v) {
                            p.finance.escalation = v / 100;
                            state.touch();
                          }),
                          _numField('Plazo crédito (meses)', _loanTerm, (v) {
                            p.finance.loanTermMonths = v.round().clamp(0, 600);
                            state.touch();
                          }),
                          _numField('Tasa crédito % anual', _loanRate, (v) {
                            p.finance.loanAnnualRate = (v / 100).clamp(0, 2);
                            state.touch();
                          }),
                          const SizedBox(height: 4),
                          const Text(
                            'La tasa la pone el instalador. Defecto 0: no inventa un interes de mercado.',
                            style: TextStyle(fontSize: 11, color: T.ink45),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    CalculationAssumptionsSection(project: p),
                    const SizedBox(height: 10),
                    InvestmentBreakdownSection(
                      breakdown: breakdown,
                      currency: cur,
                    ),
                    if (loan != null) ...[
                      const SizedBox(height: 10),
                      Glass(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Label('crédito'),
                            const SizedBox(height: 8),
                            KV('Cuota mensual',
                                '$cur${money(loan.monthlyPayment)}'),
                            KV('Plazo', '${loan.termMonths} meses'),
                            KV(
                              'Tasa anual',
                              '${(loan.annualRate * 100).toStringAsFixed(1)} %',
                            ),
                            KV('Total financiado',
                                '$cur${money(loan.totalPaid)}'),
                            KV('Contado', '$cur${money(fin.capex)}'),
                            if (loan.interestTotal > 0)
                              KV('Intereses',
                                  '$cur${money(loan.interestTotal)}',
                                  color: T.clay),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                child: Primary(
                  label: 'Armar propuesta',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const ProposalScreen())),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  /// Sin producción o sin precio, las cifras saldrían en cero: se muestra lo
  /// que falta (la misma regla que bloquea la propuesta) en su lugar.
  Widget _dashboard(Project p, DashboardSummary s, String cur,
      {required bool wide}) {
    const gap = SizedBox(width: 12, height: 12);
    final missing = ProposalReadiness.missing(p, annualKwh: s.annualKwh);
    final hasYield = s.annualKwh > 0;
    final priced = p.finance.tariffPerKwh > 0 && p.finance.costPerWp > 0;
    final hero = _hero(p, s);
    final side = hasYield
        ? Column(children: [
            _kpis(p, s, priced: priced),
            if (missing.isNotEmpty) ...[gap, _missingCard(missing)],
          ])
        : _missingCard(missing);
    final monthly = hasYield ? _monthlyCard(s) : null;
    final savings = priced && hasYield ? _savingsCard(s, cur) : null;
    if (!wide) {
      return Column(children: [
        hero,
        gap,
        side,
        if (monthly != null) ...[gap, monthly],
        if (savings != null) ...[gap, savings],
      ]);
    }
    return Column(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 5, child: hero),
        gap,
        Expanded(flex: 6, child: side),
      ]),
      if (monthly != null) ...[
        gap,
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 6, child: monthly),
          if (savings != null) ...[gap, Expanded(flex: 5, child: savings)],
        ]),
      ],
    ]);
  }

  Widget _missingCard(List<String> items) => Glass(
        key: const Key('numbers-missing'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Faltan datos para las cifras',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
                'Complétalos más abajo, en el perfil solar y en los supuestos.',
                style: TextStyle(fontSize: 12, color: T.ink45)),
            const SizedBox(height: 6),
            for (final m in items)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('· $m',
                    style: const TextStyle(fontSize: 12, color: T.ink70)),
              ),
          ],
        ),
      );

  Widget _hero(Project p, DashboardSummary s) {
    final archetype = Archetype
        .values[p.archetypeIndex.clamp(0, Archetype.values.length - 1)];
    return Glass(
      key: const Key('dashboard-hero'),
      padding: const EdgeInsets.all(8),
      child: AspectRatio(
        aspectRatio: 1.3,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFDFBF6), Color(0xFFEDE7D9)],
                  ),
                ),
                child: SceneView(
                  archetype: archetype,
                  panels: s.panels.clamp(0, archetype.maxPanels),
                  interactive: false,
                ),
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                _pill('${s.kwp.toStringAsFixed(2)} kWp'),
                _pill('${s.acKw.toStringAsFixed(1)} kW AC'),
                _pill('${s.panels} paneles'),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _pill(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: T.paper.withValues(alpha: .94),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: T.hair),
        ),
        child: Text(text,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()])),
      );

  Widget _tile(Key key, String label, List<Widget> body) => Glass(
        key: key,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Label(label), const SizedBox(height: 10), ...body],
        ),
      );

  Widget _kpis(Project p, DashboardSummary s, {required bool priced}) {
    const gap = SizedBox(width: 12, height: 12);
    final payback = s.paybackYears;
    final energy = _tile(const Key('kpi-energy'), 'energía', [
      CountUp(s.annualKwh,
          format: (v) => v.round().toString(), unit: 'kWh/año', size: 26),
      if (s.shadeOnBeam > 0)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Sombra: ${(s.shadeOnBeam * 100).toStringAsFixed(1)} % del haz',
            style: const TextStyle(fontSize: 11, color: T.clay),
          ),
        ),
      if (!p.module.isVerified || !checkPanel(p.module).passes)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text(
            'Panel sin verificar: la ficha no confirma la potencia.',
            style: TextStyle(fontSize: 11, color: T.clay),
          ),
        ),
    ]);
    final yieldTile = _tile(const Key('kpi-yield'), 'rendimiento', [
      CountUp(s.specificYield,
          format: (v) => v.round().toString(), unit: 'kWh/kWp', size: 26),
    ]);
    final paybackTile = _tile(const Key('kpi-payback'), 'retorno', [
      payback == null
          ? const Readout('—', unit: 'años', size: 26)
          : CountUp(payback,
              format: (v) => v.toStringAsFixed(1), unit: 'años', size: 26),
    ]);
    final coverageTile = _tile(const Key('kpi-coverage'), 'cobertura', [
      Center(
        child: SizedBox(
            height: 92, child: CoverageRing(coverage: s.coverage)),
      ),
    ]);
    Widget pair(Widget a, Widget b) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Expanded(child: a), gap, Expanded(child: b)],
          ),
        );
    return Column(children: [
      pair(energy, yieldTile),
      gap,
      // Sin tarifa o sin costo el retorno no se conoce: no se muestra.
      priced ? pair(paybackTile, coverageTile) : coverageTile,
    ]);
  }

  Widget _monthlyCard(DashboardSummary s) => Glass(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Expanded(child: Label('producción mensual')),
              if (s.monthlyConsumptionKwh > 0)
                const Text('- - consumo',
                    style: TextStyle(fontSize: 11, color: T.ink70)),
            ]),
            const SizedBox(height: 14),
            SizedBox(
              height: 160,
              child: MonthlyBars(
                monthly: s.monthlyKwh,
                reference: s.monthlyConsumptionKwh,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              s.coverage != null
                  ? 'Cubre el ${(s.coverage! * 100).round()} % del consumo anual declarado.'
                  : 'Sin consumo declarado.',
              style: const TextStyle(fontSize: 11.5, color: T.ink70),
            ),
          ],
        ),
      );

  Widget _savingsCard(DashboardSummary s, String cur) {
    final payback = s.paybackYears;
    const small = TextStyle(fontSize: 11, color: Colors.white54);
    return Glass(
      key: const Key('savings-card'),
      color: T.night,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ahorro a ${s.horizonYears} años',
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70)),
          const SizedBox(height: 8),
          CountUp(s.savingsOverHorizon,
              format: (v) => '$cur${money(v)}', size: 32, color: Colors.white),
          const SizedBox(height: 16),
          SizedBox(
            height: 110,
            child: FlowCurve(cumulative: s.cumulativeFlow, payback: payback),
          ),
          const SizedBox(height: 6),
          Row(children: [
            const Text('año 0', style: small),
            Expanded(
              child: Text(
                payback != null
                    ? 'flujo acumulado · retorno en ${payback.toStringAsFixed(1)} años'
                    : 'flujo acumulado · sin retorno en el horizonte',
                textAlign: TextAlign.center,
                style: small,
              ),
            ),
            Text('año ${s.horizonYears}', style: small),
          ]),
          const SizedBox(height: 14),
          _darkKV('Inversión', '$cur${money(s.capex)}'),
          _darkKV('Ahorro primer año', '$cur${money(s.firstYearSavings)}'),
          _darkKV('VPN', '$cur${money(s.npv)}'),
          _darkKV('TIR',
              s.irr != null ? '${(s.irr! * 100).toStringAsFixed(1)} %' : 'n/d'),
          if (s.loanMonthlyPayment != null)
            _darkKV('Cuota mensual', '$cur${money(s.loanMonthlyPayment!)}'),
        ],
      ),
    );
  }

  Widget _darkKV(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(
            child: Text(k,
                style: const TextStyle(fontSize: 12.5, color: Colors.white60)),
          ),
          Text(v,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()])),
        ]),
      );

  Widget _dcAcCard(Project project, VoidCallback onChanged) {
    final check = DcAc.of(project);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('relacion dc/ac'),
        const SizedBox(height: 6),
        Text(
          project.kwp <= 0
              ? 'Sin paneles todavia.'
              : '${check.ratio.toStringAsFixed(2)} · ${check.inverter} · ${check.acKw.toStringAsFixed(1)} kW AC',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _inverterPicker(project, onChanged),
        const SizedBox(height: 4),
        Text(
          'En automatico, el inversor es el menor del catalogo, compatible con la red, '
          'con AC de al menos el 95 % del kWp. '
          'Aviso si la relacion sale de ${project.dcAcMin.toStringAsFixed(2)} a ${project.dcAcMax.toStringAsFixed(2)}. '
          'Ese rango es del proyecto, no de una norma.',
          style: const TextStyle(fontSize: 11, color: T.ink70),
        ),
        if (check.outside)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'La relacion DC/AC quedo fuera del rango.',
              style: TextStyle(fontSize: 12, color: T.clay),
            ),
          ),
      ],
    );
  }

  Widget _inverterPicker(Project project, VoidCallback onChanged) {
    final choice = SystemQuote.inverterChoice(project);
    final grid = project.gridType;
    final base = Inverter.catalog.where((i) => !i.isCustom);
    bool fits(Inverter i) => grid == null || (i.gridTypes?.contains(grid) ?? false);
    // Un id por opción: DropdownButton falla con valores repetidos.
    final byId = <String, Inverter>{
      for (final i in [
        ...base.where((i) => i.gridTypes != null && fits(i)),
        ...Inverter.catalog.where((i) => i.isCustom && fits(i)),
        ...Inverter.catalog.where((i) => i.gridTypes == null),
      ])
        i.id: i,
    };
    final options = byId.values.toList();
    if (choice.pinned && !options.any((i) => i.id == choice.inverter.id)) {
      options.add(choice.inverter);
    }
    String label(Inverter i) {
      final text = '${i.name} · ${i.acKw.toStringAsFixed(1)} kW';
      return i.gridTypes == null ? '$text · red sin confirmar' : text;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Expanded(child: Label('red del cliente')),
          DropdownButton<GridType?>(
            key: const Key('gridType'),
            value: grid,
            isDense: true,
            underline: const SizedBox(),
            items: [
              const DropdownMenuItem<GridType?>(
                  value: null,
                  child: Text('Sin definir', style: TextStyle(fontSize: 13))),
              for (final g in GridType.values)
                DropdownMenuItem<GridType?>(
                    value: g,
                    child: Text(g.label, style: const TextStyle(fontSize: 13))),
            ],
            onChanged: (g) {
              project.gridType = g;
              onChanged();
            },
          ),
        ]),
        Row(children: [
          const Expanded(child: Label('inversor')),
          Flexible(
            child: DropdownButton<String>(
              key: const Key('inverterPick'),
              value: choice.pinned ? choice.inverter.id : 'auto',
              isDense: true,
              isExpanded: true,
              underline: const SizedBox(),
              items: [
                DropdownMenuItem(
                    value: 'auto',
                    child: Text(
                        choice.pinned
                            ? 'Automatico'
                            : 'Automatico: ${choice.inverter.name}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13))),
                for (final i in options)
                  DropdownMenuItem(
                      value: i.id,
                      child: Text(label(i),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13))),
              ],
              onChanged: (id) {
                if (id == null) return;
                pinInverter(project,
                    id == 'auto' ? null : options.firstWhere((i) => i.id == id));
                onChanged();
              },
            ),
          ),
        ]),
        for (final w in choice.warnings)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(w, style: const TextStyle(fontSize: 12, color: T.clay)),
          ),
      ],
    );
  }

  Widget _stringsCard(Project project, VoidCallback onChanged) {
    final plan = StringPlan.of(project);
    final ambient = StringPlan.ambientRange(project.solarSite);
    final hint = ambient == null
        ? 'sin serie mensual'
        : 'serie ${ambient.minC.toStringAsFixed(0)} a ${ambient.maxC.toStringAsFixed(0)} C';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('strings'),
        const SizedBox(height: 6),
        Text(
          plan.summary,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        if (plan.temperatureNote.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            plan.temperatureNote,
            style: const TextStyle(fontSize: 11, color: T.ink70),
          ),
        ],
        const SizedBox(height: 8),
        ...plan.checks.map((check) {
          final color = switch (check.status) {
            StringCheckStatus.ok => T.go,
            StringCheckStatus.fails => T.clay,
            StringCheckStatus.missing => T.ink70,
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '${check.label}: ${check.detail}',
              style: TextStyle(fontSize: 12, color: color),
            ),
          );
        }),
        _tempField('T min °C', _tMin, hint, (value) {
          project.system.designMinC = value;
          onChanged();
        }),
        _tempField('T max °C', _tMax, hint, (value) {
          project.system.designMaxC = value;
          onChanged();
        }),
        const SizedBox(height: 4),
        Text(
          ElectricalRules.notice,
          style: const TextStyle(fontSize: 11, color: T.ink70, height: 1.3),
        ),
      ],
    );
  }

  Widget _tempField(
    String label,
    TextEditingController controller,
    String hint,
    ValueChanged<double?> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(
          child: Text(label,
              style: const TextStyle(fontSize: 12.5, color: T.ink45)),
        ),
        SizedBox(
          width: 120,
          child: TextField(
            controller: controller,
            textAlign: TextAlign.right,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            style: const TextStyle(
              fontFamily: T.mono,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: T.sun,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: hint,
              hintStyle: const TextStyle(fontSize: 10, color: T.ink45),
              contentPadding: const EdgeInsets.symmetric(vertical: 6),
              enabledBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: T.hair),
              ),
              focusedBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: T.sun),
              ),
            ),
            onChanged: (raw) {
              final text = raw.trim();
              if (text.isEmpty) {
                onChanged(null);
                return;
              }
              final value = double.tryParse(text.replaceAll(',', '.'));
              if (value != null) onChanged(value);
            },
          ),
        ),
      ]),
    );
  }

  Widget _numField(
      String label, TextEditingController c, ValueChanged<double> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(
            child:
                Text(label, style: const TextStyle(fontSize: 12.5, color: T.ink45))),
        SizedBox(
          width: 96,
          child: TextField(
            controller: c,
            textAlign: TextAlign.right,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
                fontFamily: T.mono,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: T.sun),
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 6),
              enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: T.hair)),
              focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: T.sun)),
            ),
            onChanged: (s) {
              final v = double.tryParse(s.replaceAll(',', '.'));
              if (v != null) onChanged(v);
            },
          ),
        ),
      ]),
    );
  }
}
