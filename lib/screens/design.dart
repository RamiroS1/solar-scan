import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core.dart';
import '../domain/load_sizing.dart';
import '../models.dart';
import '../painters.dart';
import '../domain/area_capture.dart';
import '../services.dart';
import '../widgets/proposal_sections.dart';
import '../widgets/pill_nav.dart';
import 'capture.dart';
import 'numbers.dart';
import 'shell_scope.dart';

class DesignScreen extends StatefulWidget {
  const DesignScreen({super.key});
  @override
  State<DesignScreen> createState() => _DesignScreenState();
}

class _DesignScreenState extends State<DesignScreen> {
  double _margin = 0.4;
  PanelOrientation? _orientation;
  int _shown = 0;
  final _capCtrl = TextEditingController();
  final _kwpCtrl = TextEditingController();

  @override
  void dispose() {
    _capCtrl.dispose();
    _kwpCtrl.dispose();
    super.dispose();
  }

  LayoutOptions get _opts =>
      LayoutOptions(edgeMargin: _margin, orientation: _orientation);

  void _layout(AppState state, Project project) {
    state.repack(_opts);
    final cap = project.panelCap;
    if (cap != null && project.panels.length > cap) {
      project.panels.removeRange(cap, project.panels.length);
      state.touch();
    }
  }

  int? _needed(Project project) {
    if (project.consumptionMode == ConsumptionMode.loads) {
      return LoadSizing.panelsForLoads(project);
    }
    if (project.annualConsumptionKwh <= 0) return null;
    final yieldKwh = SizingHints.specificYieldFor(project);
    if (yieldKwh <= 0) return null;
    final kwp = SizingHints.suggestedKwp(
      project.annualConsumptionKwh,
      specificYield: yieldKwh,
    );
    return LoadSizing.panelCount(kwp: kwp, moduleWp: project.module.wp);
  }

  @override
  Widget build(BuildContext context) {
    final state = Store.of(context);
    final p = state.current;
    if (p == null || p.facets.isEmpty) {
      return const Scaffold(body: Center(child: Text('Sin faldon medido')));
    }
    final shown = _shown.clamp(0, p.facets.length - 1);
    final facet = p.facets[shown];
    final fit = p.facets.fold<int>(
      0,
      (sum, item) => sum + PanelLayout.pack(item, p.module, _opts).length,
    );
    final needed = _needed(p);
    final gross = p.facets.fold<double>(
      0,
      (sum, item) => sum + Geo.facetArea(item),
    );
    final usable = p.facets.fold<double>(
      0,
      (sum, item) => sum + Geo.usableArea(item),
    );
    final used = p.panels.length * p.module.areaM2;
    final shell = ShellScope.maybeOf(context);

    return Ambient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Distribucion')),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              if (p.facets.length > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < p.facets.length; i++)
                        GestureDetector(
                          onTap: () => setState(() => _shown = i),
                          child: Chip2(
                            p.facets[i].name,
                            color: i == shown ? T.volt : T.ink45,
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Container(
                      color: Colors.white.withOpacity(.45),
                      child: LayoutBuilder(builder: (context, c) {
                        // encuadra el faldon en el lienzo
                        final (minB, maxB) = Geo.bounds(facet.outline);
                        final w = (maxB.dx - minB.dx).abs();
                        final h = (maxB.dy - minB.dy).abs();
                        // encaja el faldon en el lienzo con 18% de aire
                        final scale = (w > 0.1 && h > 0.1)
                            ? (math.min(c.maxWidth / w, c.maxHeight / h) * 0.82)
                                .clamp(4.0, 60.0)
                            : 11.0;
                        final center = Geo.centroid(facet.outline);
                        return CustomPaint(
                          size: Size.infinite,
                          painter: RoofPainter(
                            facet: facet,
                            panels: [
                              for (final panel in p.panels)
                                if (panel.facetId == facet.id) panel,
                            ],
                            module: p.module,
                            pxPerM: scale,
                            origin: Offset(
                              c.maxWidth / 2 - center.dx * scale,
                              c.maxHeight / 2 + center.dy * scale,
                            ),
                            showGrid: false,
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(children: [
                  _tile('${p.panels.length}', 'paneles'),
                  const SizedBox(width: 7),
                  _tile(p.kwp.toStringAsFixed(2), 'kWp'),
                  const SizedBox(width: 7),
                  _tile(
                      usable > 0
                          ? '${(used / usable * 100).round()}%'
                          : '0%',
                      'del area util'),
                ]),
              ),
              const SizedBox(height: 10),
              // Con la barra de pestañas arriba, a 360 px el panel no cabe
              // entero: se desplaza y el lienzo conserva su mitad.
              Flexible(
                child: SingleChildScrollView(
                  child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                child: Glass(
                  child: Column(
                    children: [
                      Row(children: [
                        const Expanded(child: Label('modulo')),
                        DropdownButton<PanelModule>(
                          value: PanelModule.catalog
                                  .where((m) => m.id == p.module.id)
                                  .firstOrNull ??
                              p.module,
                          underline: const SizedBox(),
                          isDense: true,
                          items: PanelModule.catalog
                              .map((m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(m.name,
                                        style: const TextStyle(fontSize: 13)),
                                  ))
                              .toList(),
                          onChanged: (m) {
                            if (m == null) return;
                            p.module = m;
                            _layout(state, p);
                          },
                        ),
                      ]),
                      const SizedBox(height: 8),
                      _needLine(needed, fit),
                      if (needed != null && fit < needed)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Con los que caben se cubre el ${(fit / needed * 100).round()} % del consumo.',
                            style: const TextStyle(fontSize: 11.5, color: T.clay),
                          ),
                        ),
                      if (needed != null && fit > needed)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Ghost(
                            label: 'Dejar solo $needed',
                            onTap: () {
                              p.panelCap = needed;
                              _layout(state, p);
                            },
                          ),
                        ),
                      _capField(state, p),
                      const Divider(color: T.hair, height: 14),
                      Row(children: [
                        SizedBox(
                            width: 78,
                            child: Text('Retiro',
                                style: const TextStyle(
                                    fontSize: 11.5, color: T.ink45))),
                        Expanded(
                          child: SliderTheme(
                            data: SliderThemeData(
                              trackHeight: 3,
                              activeTrackColor: T.volt,
                              inactiveTrackColor: T.ink.withOpacity(.12),
                              thumbColor: Colors.white,
                              overlayShape: SliderComponentShape.noOverlay,
                            ),
                            child: Slider(
                              value: _margin,
                              min: 0,
                              max: 1.2,
                              onChanged: (v) => setState(() => _margin = v),
                              onChangeEnd: (v) => _layout(state, p),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 52,
                          child: Text('${(_margin * 100).round()} cm',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                  fontFamily: T.mono,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(
                          child: _segment('Auto', _orientation == null, () {
                            setState(() => _orientation = null);
                            _layout(state, p);
                          }),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: _segment('Retrato',
                              _orientation == PanelOrientation.portrait, () {
                            setState(
                                () => _orientation = PanelOrientation.portrait);
                            _layout(state, p);
                          }),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: _segment('Paisaje',
                              _orientation == PanelOrientation.landscape, () {
                            setState(() =>
                                _orientation = PanelOrientation.landscape);
                            _layout(state, p);
                          }),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      if (p.facets.length > 1)
                        KV(facet.name,
                            '${Geo.facetArea(facet).toStringAsFixed(1)} m\u00B2'),
                      KV('Area bruta', '${gross.toStringAsFixed(1)} m\u00B2'),
                      KV('Area util', '${usable.toStringAsFixed(1)} m\u00B2',
                          color: T.volt),
                      if (p.targetAreaM2 != null) ...[
                        const SizedBox(height: 8),
                        AreaTargetBanner(
                          feedback: AreaCapture.evaluate(
                            currentSlopedM2: gross,
                            targetSlopedM2: p.targetAreaM2,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (shell != null) ...[
                        Ghost(
                          label: 'Volver a medir',
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const CaptureScreen())),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Primary(
                        label: 'Ver produccion',
                        onTap: p.panels.isEmpty
                            ? null
                            : shell != null
                                ? () => shell.go(ShellTab.numbers)
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) => const NumbersScreen())),
                      ),
                    ],
                  ),
                ),
              ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _needLine(int? needed, int fit) {
    final text = needed == null
        ? 'En el techo caben $fit paneles. Falta el GHI del sitio para calcular cuantos necesitas.'
        : 'Necesitas $needed paneles; en el techo caben $fit.';
    return Text(text,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700));
  }

  Widget _capField(AppState state, Project project) {
    return Column(
      children: [
        _miniField('Paneles', _capCtrl, (raw) {
          final count = int.tryParse(raw);
          project.panelCap = count;
          _layout(state, project);
        }),
        _miniField('kWp objetivo', _kwpCtrl, (raw) {
          final kwp = double.tryParse(raw.replaceAll(',', '.'));
          if (kwp == null || kwp <= 0) {
            project.panelCap = null;
          } else {
            project.panelCap = LoadSizing.panelCount(
              kwp: kwp,
              moduleWp: project.module.wp,
            );
          }
          _layout(state, project);
        }),
      ],
    );
  }

  Widget _miniField(
      String label, TextEditingController controller, ValueChanged<String> onApply) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        Expanded(
          child: Text(label,
              style: const TextStyle(fontSize: 11.5, color: T.ink45)),
        ),
        SizedBox(
          width: 72,
          child: TextField(
            controller: controller,
            textAlign: TextAlign.right,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontFamily: T.mono, fontSize: 13),
            decoration: const InputDecoration(isDense: true, hintText: 'auto'),
            onSubmitted: onApply,
          ),
        ),
      ]),
    );
  }

  Widget _tile(String v, String k) => Expanded(
        child: Glass(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Column(children: [
            Text(v,
                style: const TextStyle(
                    fontFamily: T.mono,
                    fontSize: 17,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(k, style: const TextStyle(fontSize: 9.5, color: T.ink45)),
          ]),
        ),
      );

  Widget _segment(String label, bool on, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Colors.white : T.ink.withOpacity(.06),
            borderRadius: BorderRadius.circular(11),
            boxShadow: on
                ? [
                    BoxShadow(
                        color: T.ink.withOpacity(.10),
                        blurRadius: 8,
                        offset: const Offset(0, 2))
                  ]
                : null,
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: on ? T.ink : T.ink45)),
        ),
      );
}
