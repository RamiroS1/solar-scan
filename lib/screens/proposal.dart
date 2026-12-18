import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../account_scope.dart';
import '../core.dart';
import '../data/http_account.dart';
import '../domain/account_client.dart';
import '../domain/catalog_validation.dart';
import '../domain/drawing_account.dart';
import '../domain/load_sizing.dart';
import '../domain/proposal_readiness.dart';
import '../domain/sizing.dart';
import '../domain/system_quote.dart';
import '../models.dart';
import '../painters.dart';
import '../proposal_pdf.dart';
import '../scene3d/scene_model.dart';
import '../scene3d/scene_view.dart';
import '../services.dart';
import '../widgets/proposal_sections.dart';
import 'account.dart';

class ProposalScreen extends StatefulWidget {
  const ProposalScreen({super.key});
  @override
  State<ProposalScreen> createState() => _ProposalScreenState();
}

class _ProposalScreenState extends State<ProposalScreen> {
  bool _busy = false;
  bool _linkBusy = false;
  double _sunHour = 13;
  bool _showEnv = true;
  String? _lastShareUrl;
  ProposalSignature? _signature;
  String? _syncedToken;

  ProposalShareClient? get _shareClient {
    if (ProposalShareClient.urlFromEnv.isEmpty ||
        ProposalShareClient.keyFromEnv.isEmpty) {
      return null;
    }
    return ProposalShareClient(
      baseUrl: ProposalShareClient.urlFromEnv,
      apiKey: ProposalShareClient.keyFromEnv,
      send: httpAccountSend,
    );
  }

  Future<void> _share(
    Project base,
    Project quoted,
    ProductionResult prod,
    FinancialResult fin,
  ) async {
    setState(() => _busy = true);
    try {
      await _syncSignature(base);
      final hasBalance =
          AccountScope.maybeOf(context)?.account?.hasBalance ?? false;
      final bytes = await buildProposalPdf(
        project: quoted,
        production: prod,
        financial: fin,
        accountHasBalance: hasBalance,
        signature: _signature,
      );
      await Printing.sharePdf(
          bytes: bytes,
          filename:
              'propuesta_${base.customer.replaceAll(RegExp(r'\W+'), '_')}.pdf');
      if (base.status != ProjectStatus.approved) {
        base.status = ProjectStatus.sent;
      }
      Store.of(context).touch();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo compartir: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publishLink(
    Project base,
    Project quoted,
    ProductionResult prod,
    FinancialResult fin,
  ) async {
    final gate = AccountScope.maybeOf(context);
    final session = gate?.session;
    if (gate == null || !gate.configured) {
      _toast('Falta SUPABASE_URL o SUPABASE_ANON_KEY.');
      return;
    }
    if (session == null) {
      _toast('Entra en Cuenta para publicar el link.');
      return;
    }
    final client = _shareClient;
    if (client == null) {
      _toast('Falta SUPABASE_URL o SUPABASE_ANON_KEY.');
      return;
    }
    setState(() => _linkBusy = true);
    try {
      final url = await client.publish(
        accessToken: session.accessToken,
        snapshot: ProposalShareSnapshot.of(
          project: base,
          quoted: quoted,
          production: prod,
          financial: fin,
        ),
      );
      await Clipboard.setData(ClipboardData(text: url.toString()));
      if (!mounted) return;
      base.shareToken = url.queryParameters['t'];
      setState(() {
        _lastShareUrl = url.toString();
        _signature = null;
        _syncedToken = base.shareToken;
      });
      if (base.status != ProjectStatus.approved) {
        base.status = ProjectStatus.sent;
      }
      Store.of(context).touch();
      _toast('Link copiado. El cliente firma en el navegador.');
    } on AccountException catch (error) {
      _toast(error.message);
    } catch (error) {
      _toast('No se pudo publicar: $error');
    } finally {
      if (mounted) setState(() => _linkBusy = false);
    }
  }

  Future<void> _syncSignature(Project base) async {
    final token = base.shareToken;
    final client = _shareClient;
    if (token == null || token.isEmpty || client == null) return;
    try {
      final signature = await client.fetchSignature(token: token);
      if (!mounted) return;
      setState(() {
        _signature = signature;
        _syncedToken = token;
      });
      if (signature != null && base.status != ProjectStatus.approved) {
        base.status = ProjectStatus.approved;
        Store.of(context).touch();
      }
    } catch (_) {
      // El PDF sigue sin firma si el link no responde.
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final state = Store.of(context);
    final p = state.current;
    if (p == null) return const Scaffold(body: SizedBox());

    if (ProposalVariants.ensureDefaults(p)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) state.touch();
      });
    }
    if (p.shareToken != null &&
        p.shareToken!.isNotEmpty &&
        p.shareToken != _syncedToken) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncSignature(p);
      });
    }

    final quoted = ProposalVariants.selectedProject(p);
    final prod = Production.estimate(quoted);
    final fin = Finance.analyze(
        annualKwh: prod.annual,
        kwp: quoted.kwp,
        i: quoted.finance,
        project: quoted);
    final cur = quoted.finance.currency;
    final missing = ProposalReadiness.missing(quoted, annualKwh: prod.annual);
    final ready = missing.isEmpty;
    final breakdown = fin.breakdown ?? SystemQuote.buildBreakdown(quoted);
    final inv = SystemQuote.resolveInverter(quoted);
    final inverterWarnings = SystemQuote.inverterChoice(quoted).warnings;
    final instant = InstantPowerSimulation.forKwp(quoted.kwp);
    final loan = LoanQuote.of(
      principal: fin.capex,
      termMonths: quoted.finance.loanTermMonths,
      annualRate: quoted.finance.loanAnnualRate,
    );

    final archetype = Archetype
        .values[p.archetypeIndex.clamp(0, Archetype.values.length - 1)];
    final shownPanels = quoted.panels.length.clamp(0, archetype.maxPanels);

    return Ambient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Propuesta')),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                  children: [
                    Text(p.customer,
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.6)),
                    Text(
                        '${quoted.kwp.toStringAsFixed(2)} kWp instalados · '
                        '${prod.annual.round()} kWh/ano estimados · '
                        '${quoted.panels.length} paneles',
                        style: const TextStyle(fontSize: 12, color: T.ink45)),
                    if (p.variants.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _variantCompare(p, cur),
                    ],
                    const SizedBox(height: 12),
                    SystemBomSection(project: quoted),
                    const SizedBox(height: 10),
                    BatteryOptionsSection(
                      project: quoted,
                      onChanged: () {
                        final variant = ProposalVariants.selectedOf(p);
                        if (variant != null) {
                          variant.includeBattery = quoted.system.includeBattery;
                          p.system.batteryId = quoted.system.batteryId;
                        } else {
                          p.system.includeBattery =
                              quoted.system.includeBattery;
                          p.system.batteryId = quoted.system.batteryId;
                        }
                        state.touch();
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 10),
                    InvestmentBreakdownSection(
                      breakdown: breakdown,
                      currency: cur,
                    ),
                    const SizedBox(height: 10),
                    CalculationAssumptionsSection(project: quoted),
                    const SizedBox(height: 10),
                    Glass(
                      padding: const EdgeInsets.all(8),
                      radius: 24,
                      child: Column(
                        children: [
                          AspectRatio(
                            aspectRatio: 1.15,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFFF7F9FB),
                                      Color(0xFFE3E8EF)
                                    ],
                                  ),
                                ),
                                child: SceneView(
                                  archetype: archetype,
                                  panels: shownPanels,
                                  sunHour: _sunHour,
                                  showEnv: _showEnv,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: Archetype.values.map((a) {
                              final on = a == archetype;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    p.archetypeIndex = a.index;
                                    state.touch();
                                  },
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                        horizontal: 2),
                                    height: 32,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: on
                                          ? Colors.white
                                          : T.ink.withOpacity(.05),
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: on
                                          ? [
                                              BoxShadow(
                                                  color: T.ink.withOpacity(.10),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2))
                                            ]
                                          : null,
                                    ),
                                    child: Text(a.label,
                                        style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: on ? T.ink : T.ink45)),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 6),
                          Row(children: [
                            const Icon(Icons.wb_sunny_outlined,
                                size: 15, color: T.sun),
                            Expanded(
                              child: SliderTheme(
                                data: SliderThemeData(
                                  trackHeight: 3,
                                  activeTrackColor: T.sun,
                                  inactiveTrackColor: T.ink.withOpacity(.12),
                                  thumbColor: Colors.white,
                                  overlayShape: SliderComponentShape.noOverlay,
                                  thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 7),
                                ),
                                child: Slider(
                                  value: _sunHour,
                                  min: 6,
                                  max: 18,
                                  onChanged: (v) =>
                                      setState(() => _sunHour = v),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 42,
                              child: Text(
                                  '${_sunHour.floor()}:${_sunHour % 1 == 0 ? '00' : '30'}',
                                  style: const TextStyle(
                                      fontFamily: T.mono,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600)),
                            ),
                            GestureDetector(
                              onTap: () => setState(() => _showEnv = !_showEnv),
                              child: Icon(
                                  _showEnv ? Icons.park_outlined : Icons.park,
                                  size: 17,
                                  color: _showEnv ? T.go : T.ink25),
                            ),
                          ]),
                          if (quoted.panels.length > archetype.maxPanels)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                'El modelo muestra ${archetype.maxPanels} de '
                                '${quoted.panels.length} modulos disenados.',
                                style: const TextStyle(
                                    fontSize: 10.5, color: T.clay),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Glass(
                      padding: const EdgeInsets.all(13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Label('ilustracion · no contractual'),
                          const SizedBox(height: 8),
                          Row(children: [
                            _tile(instant.peakKw.toStringAsFixed(1),
                                'kW pico simulado', T.sun),
                            const SizedBox(width: 7),
                            _tile(instant.toHomeKw.toStringAsFixed(1),
                                'a la casa', T.iris),
                            const SizedBox(width: 7),
                            _tile(instant.toGridKw.toStringAsFixed(1),
                                'a la red', T.volt),
                          ]),
                          const SizedBox(height: 8),
                          Text(
                            'Flujo instantaneo ilustrativo (~${(InstantPowerSimulation.peakFactor * 100).round()} % del kWp). '
                            'Inversor propuesto: ${inv.name} (${inv.acKw.toStringAsFixed(1)} kW AC).',
                            style: const TextStyle(
                                fontSize: 10.5, color: T.ink45, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                    if (p.consumptionMode == ConsumptionMode.loads &&
                        p.loads.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Glass(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Label('cuadro de cargas'),
                            const SizedBox(height: 8),
                            for (final item in p.loads)
                              KV(
                                item.name,
                                '${item.quantity} x ${item.watts.round()} W',
                              ),
                            KV('Energia diaria',
                                '${LoadSizing.dailyWh(p.loads).round()} Wh'),
                            KV('Carga instalada',
                                '${LoadSizing.installedKw(p.loads).toStringAsFixed(2)} kW'),
                            KV(
                              'Demanda maxima',
                              '${LoadSizing.demandKw(p.loads, simultaneity: p.simultaneity).toStringAsFixed(2)} kW',
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Glass(
                      child: Column(children: [
                        if (!quoted.module.isVerified ||
                            !checkPanel(quoted.module).passes)
                          const KV('Panel', 'sin verificar'),
                        KV('Potencia instalada (kWp STC)',
                            quoted.kwp.toStringAsFixed(2)),
                        KV('Potencia AC del inversor (kW)',
                            inv.acKwForDisplay.toStringAsFixed(1)),
                        KV('Energia estimada (kWh/ano)',
                            '${money(prod.annual)} kWh'),
                        KV('Inversion total', '$cur${money(fin.capex)}'),
                        KV(
                            'Retorno',
                            fin.payback >= 0
                                ? '${fin.payback.toStringAsFixed(1)} anos'
                                : 'no retorna',
                            color: T.volt),
                        KV('Ahorro a 25 anos', '$cur${money(fin.cumulative)}',
                            color: T.go),
                      ]),
                    ),
                    if (loan != null) ...[
                      const SizedBox(height: 10),
                      Glass(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Label('contado vs credito'),
                            const SizedBox(height: 8),
                            KV('Contado', '$cur${money(fin.capex)}'),
                            KV('Cuota mensual',
                                '$cur${money(loan.monthlyPayment)}'),
                            KV(
                              'Plazo / tasa',
                              '${loan.termMonths} meses · '
                                  '${(loan.annualRate * 100).toStringAsFixed(1)} % anual',
                            ),
                            KV('Total financiado',
                                '$cur${money(loan.totalPaid)}'),
                            if (loan.interestTotal > 0)
                              KV(
                                'Intereses vs contado',
                                '$cur${money(loan.interestTotal)}',
                                color: T.clay,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _drawingNote(context),
                      style: const TextStyle(fontSize: 11, color: T.ink70),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AccountScreen(),
                          ),
                        ),
                        child: const Text('Cuenta'),
                      ),
                    ),
                    if (_lastShareUrl != null) ...[
                      Text(
                        _lastShareUrl!,
                        style: const TextStyle(
                            fontSize: 11, color: T.ink45, fontFamily: T.mono),
                      ),
                      const SizedBox(height: 6),
                    ],
                    if (_signature != null)
                      Text(
                        'Firmado por ${_signature!.signerName}. Estado APROBADO.',
                        style: const TextStyle(fontSize: 11, color: T.go),
                      )
                    else if (p.shareToken != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => _syncSignature(p),
                          child: const Text('Buscar firma'),
                        ),
                      ),
                    for (final line in missing)
                      Text(
                        line,
                        style: const TextStyle(fontSize: 12, color: T.clay),
                      ),
                    for (final w in inverterWarnings)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(w,
                            style: const TextStyle(
                                fontSize: 12, color: T.clay)),
                      ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: Ghost(
                          label: _linkBusy ? 'Publicando...' : 'Link web',
                          onTap: _linkBusy || !ready
                              ? null
                              : () => _publishLink(p, quoted, prod, fin),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Ghost(
                          label: 'Vista previa',
                          onTap: !ready
                              ? null
                              : () async {
                                  await _syncSignature(p);
                                  if (!mounted) return;
                                  await Printing.layoutPdf(
                                    onLayout: (_) => buildProposalPdf(
                                      project: quoted,
                                      production: prod,
                                      financial: fin,
                                      accountHasBalance:
                                          AccountScope.maybeOf(context)
                                                  ?.account
                                                  ?.hasBalance ??
                                              false,
                                      signature: _signature,
                                    ),
                                  );
                                },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: Primary(
                          label: _busy ? 'Generando...' : 'Enviar PDF',
                          onTap: _busy || !ready
                              ? null
                              : () => _share(p, quoted, prod, fin),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _variantCompare(Project base, String currency) {
    final selectedId =
        ProposalVariants.selectedOf(base)?.id ?? base.selectedVariantId;
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Label('opciones'),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < base.variants.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _variantCard(
                    base: base,
                    variant: base.variants[i],
                    currency: currency,
                    selected: base.variants[i].id == selectedId,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _variantCard({
    required Project base,
    required ProposalVariant variant,
    required String currency,
    required bool selected,
  }) {
    final quoted = ProposalVariants.apply(base, variant);
    final prod = Production.estimate(quoted);
    final fin = Finance.analyze(
      annualKwh: prod.annual,
      kwp: quoted.kwp,
      i: quoted.finance,
      project: quoted,
    );
    return GestureDetector(
      onTap: () {
        base.selectedVariantId = variant.id;
        Store.of(context).touch();
        setState(() {});
      },
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? Colors.white : T.ink.withOpacity(.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? T.volt : T.ink.withOpacity(.08),
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(variant.name,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? T.ink : T.ink70)),
            const SizedBox(height: 4),
            Text('${quoted.kwp.toStringAsFixed(2)} kWp',
                style: const TextStyle(fontFamily: T.mono, fontSize: 11)),
            Text('${prod.annual.round()} kWh/ano',
                style: const TextStyle(fontSize: 10, color: T.ink45)),
            Text('$currency${money(fin.capex)}',
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
            if (variant.includeBattery)
              const Text('con bateria',
                  style: TextStyle(fontSize: 10, color: T.volt)),
          ],
        ),
      ),
    );
  }

  String _drawingNote(BuildContext context) {
    final gate = AccountScope.maybeOf(context);
    if (gate?.account?.hasBalance == true) {
      return 'El PDF incluye el unifilar sin marca de agua. Sigue siendo un borrador.';
    }
    if (gate?.session != null) {
      return 'El plano lleva marca de agua. El saldo lo activa un administrador.';
    }
    return 'El PDF incluye el unifilar en borrador, con marca de agua.';
  }

  Widget _tile(String v, String k, Color c) => Expanded(
        child: Column(children: [
          Text(v,
              style: TextStyle(
                  fontFamily: T.mono,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: c)),
          const SizedBox(height: 2),
          Text(k, style: const TextStyle(fontSize: 9, color: T.ink45)),
        ]),
      );
}
