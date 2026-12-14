import 'package:flutter/material.dart';

import '../account_scope.dart';
import '../core.dart';
import '../domain/load_sizing.dart';
import '../domain/locale_config.dart';
import '../domain/sizing.dart';
import '../domain/solar_site.dart';
import '../models.dart';
import '../painters.dart';
import '../widgets/load_table.dart';
import '../widgets/solar_profile_form.dart';
import 'account.dart';
import 'capture.dart';

// ---------------------------------------------------------------------------
// Apertura
// ---------------------------------------------------------------------------

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ProjectsScreen()));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Ambient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 150,
                height: 110,
                child: CustomPaint(painter: _LogoPainter()),
              ),
              const SizedBox(height: 26),
              const Text('SolarScan',
                  style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1)),
              const SizedBox(height: 8),
              const Label('medir · disenar · vender'),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 160;
    canvas.scale(s);
    final path = Path()
      ..moveTo(30, 18)
      ..lineTo(134, 34)
      ..lineTo(122, 88)
      ..lineTo(18, 72)
      ..close();
    canvas.drawPath(
        path,
        Paint()
          ..shader =
              T.module.createShader(const Rect.fromLTWH(18, 18, 116, 70)));
    final line = Paint()
      ..color = Colors.white.withOpacity(.5)
      ..strokeWidth = 1;
    canvas.drawLine(const Offset(56, 22), const Offset(44, 76), line);
    canvas.drawLine(const Offset(82, 26), const Offset(70, 80), line);
    canvas.drawLine(const Offset(108, 30), const Offset(96, 84), line);
    canvas.drawLine(const Offset(26, 40), const Offset(131, 56), line);
    canvas.drawLine(const Offset(22, 58), const Offset(126, 74), line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Cartera
// ---------------------------------------------------------------------------

class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({super.key});

  Color _statusColor(ProjectStatus s) => switch (s) {
        ProjectStatus.draft => T.ink25,
        ProjectStatus.sent => T.sun,
        ProjectStatus.approved => T.go,
        ProjectStatus.installed => T.volt,
      };

  @override
  Widget build(BuildContext context) {
    final state = Store.of(context);
    return Ambient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const H1('Proyectos'),
                        const SizedBox(height: 2),
                        Text('${state.projects.length} activos',
                            style:
                                const TextStyle(fontSize: 12, color: T.ink45)),
                      ],
                    ),
                    GestureDetector(
                      onTap: AccountScope.maybeOf(context) == null
                          ? null
                          : () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const AccountScreen(),
                                ),
                              ),
                      child: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            gradient: T.gradient, shape: BoxShape.circle),
                        child: const Text(
                          'C',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                  itemCount: state.projects.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final p = state.projects[i];
                    return Glass(
                      onTap: () {
                        state.current = p;
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const CaptureScreen()));
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(p.customer,
                                    style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -.3)),
                              ),
                              Text(p.statusLabel,
                                  style: TextStyle(
                                      fontFamily: T.mono,
                                      fontSize: 9,
                                      color: _statusColor(p.status))),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(p.address.isEmpty ? 'Sin direccion' : p.address,
                              style: const TextStyle(
                                  fontSize: 12, color: T.ink45)),
                          const SizedBox(height: 9),
                          Text(
                            p.facets.isEmpty
                                ? 'Sin medir'
                                : '${p.facets.length} agua(s) · ${p.panels.length} paneles · ${p.kwp.toStringAsFixed(2)} kWp',
                            style: const TextStyle(
                                fontFamily: T.mono,
                                fontSize: 11,
                                color: T.ink70),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                child: Primary(
                  label: '+  Nuevo proyecto',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const NewProjectScreen())),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Alta de proyecto
// ---------------------------------------------------------------------------

class NewProjectScreen extends StatefulWidget {
  const NewProjectScreen({super.key});
  @override
  State<NewProjectScreen> createState() => _NewProjectScreenState();
}

class _NewProjectScreenState extends State<NewProjectScreen> {
  final _customer = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _consumption = TextEditingController(text: '18576');
  final _tariff = TextEditingController();
  double? _latitude;
  double? _longitude;
  SolarSiteProfile? _solarSite;
  ConsumptionMode _mode = ConsumptionMode.bill;
  final List<LoadItem> _loads = [];
  double _simultaneity = 1;

  @override
  void dispose() {
    _customer.dispose();
    _address.dispose();
    _phone.dispose();
    _consumption.dispose();
    _tariff.dispose();
    super.dispose();
  }

  double _annualKwh() {
    if (_mode == ConsumptionMode.loads) {
      return LoadSizing.annualKwh(_loads);
    }
    return double.tryParse(_consumption.text) ?? 18576;
  }

  String _loadHint() {
    final hours = LoadSizing.peakSunHours(_solarSite);
    final daily = LoadSizing.dailyWh(_loads);
    if (hours == null) {
      return '${daily.round()} Wh/dia. Con el GHI del sitio se calcula cuantos paneles hacen falta.';
    }
    final kwp = LoadSizing.kwpForDailyWh(
      dailyWh: daily,
      peakSunHours: hours,
    );
    final panels =
        LoadSizing.panelCount(kwp: kwp, moduleWp: PanelModule.trina450.wp);
    return '${daily.round()} Wh/dia · ${hours.toStringAsFixed(2)} h sol · '
        'hacen falta $panels paneles de ${PanelModule.trina450.wp.round()} W '
        'para cubrir el 90 %.';
  }

  Widget _modeChip(String label, ConsumptionMode mode) {
    final on = _mode == mode;
    return GestureDetector(
      onTap: () => setState(() => _mode = mode),
      child: Container(
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? Colors.white : T.ink.withOpacity(.06),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(label,
            style: TextStyle(
                fontWeight: FontWeight.w700, color: on ? T.ink : T.ink45)),
      ),
    );
  }

  Widget _field(String label, TextEditingController c,
      {TextInputType? type, String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: T.edge),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Label(label),
            TextField(
              controller: c,
              keyboardType: type,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: hint,
                hintStyle: const TextStyle(color: T.ink25, fontSize: 14),
              ),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = Store.of(context);
    return Ambient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Nuevo proyecto')),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                  children: [
                    const H1('Para quien es?'),
                    const SizedBox(height: 16),
                    _field('NOMBRE *', _customer),
                    _field('DIRECCION', _address),
                    _field('WHATSAPP', _phone,
                        type: TextInputType.phone, hint: 'opcional'),
                    const SizedBox(height: 12),
                    const Label('consumo y tarifa'),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: _modeChip('Recibo', ConsumptionMode.bill),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _modeChip('Cargas', ConsumptionMode.loads),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    if (_mode == ConsumptionMode.bill)
                      _field('CONSUMO ANUAL (kWh)', _consumption,
                          type: TextInputType.number)
                    else ...[
                      Glass(
                        padding: const EdgeInsets.all(13),
                        child: LoadTable(
                          items: _loads,
                          simultaneity: _simultaneity,
                          onChanged: (items) => setState(() {}),
                          onSimultaneity: (value) =>
                              setState(() => _simultaneity = value),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(_loadHint(),
                          style:
                              const TextStyle(fontSize: 11.5, color: T.ink70)),
                    ],
                    _field('TARIFA COP (por kWh)', _tariff,
                        type: const TextInputType.numberWithOptions(
                            decimal: true),
                        hint: 'la escribe el proyecto'),
                    const SizedBox(height: 12),
                    Glass(
                      padding: const EdgeInsets.all(13),
                      child: SolarProfileForm(
                        address: _address.text,
                        addressController: _address,
                        onChanged: (lat, lon, profile) {
                          setState(() {
                            _latitude = lat;
                            _longitude = lon;
                            _solarSite = profile;
                          });
                        },
                      ),
                    ),
                    if (_mode == ConsumptionMode.bill) ...[
                      const SizedBox(height: 4),
                      Glass(
                        padding: const EdgeInsets.all(13),
                        child: Row(children: [
                          Container(
                              width: 5,
                              height: 30,
                              decoration: BoxDecoration(
                                  color: T.volt,
                                  borderRadius: BorderRadius.circular(9))),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              SizingHints.consumptionHint(Project(
                                id: 'hint',
                                customer: _customer.text,
                                annualConsumptionKwh:
                                    double.tryParse(_consumption.text) ?? 18576,
                                solarSite: _solarSite,
                              )),
                              style: const TextStyle(
                                  fontSize: 11.5, color: T.ink70),
                            ),
                          ),
                        ]),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                child: Primary(
                  label: 'Medir el techo',
                  onTap: () {
                    final p = Project(
                      id: DateTime.now().microsecondsSinceEpoch.toString(),
                      customer: _customer.text.trim().isEmpty
                          ? 'Cliente sin nombre'
                          : _customer.text.trim(),
                      address: _address.text.trim(),
                      phone: _phone.text.trim(),
                      latitude: _latitude,
                      longitude: _longitude,
                      annualConsumptionKwh: _annualKwh(),
                      consumptionMode: _mode,
                      loads: _mode == ConsumptionMode.loads
                          ? List<LoadItem>.from(_loads)
                          : const [],
                      simultaneity: _simultaneity,
                      solarSite: _solarSite,
                    );
                    p.finance.tariffPerKwh =
                        double.tryParse(_tariff.text.replaceAll(',', '.')) ??
                            LocaleConfig.current.defaultTariffPerKwh;
                    p.targetAreaM2 =
                        SizingHints.suggestedAreaForProject(p).roundToDouble();
                    state.create(p);
                    Navigator.of(context).pushReplacement(MaterialPageRoute(
                        builder: (_) => const CaptureScreen()));
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
