import 'package:flutter/material.dart';

import '../core.dart';
import '../models.dart';
import '../scene3d/scene_model.dart';
import '../scene3d/scene_view.dart';

/// Posiciones fijas de las etiquetas alrededor de la casa: dos arriba y dos
/// abajo, para que a 360 px no se pisen.
const _spots = [
  Alignment(-0.92, -0.35),
  Alignment(0.92, -0.55),
  Alignment(-0.85, 0.62),
  Alignment(0.88, 0.45),
];

/// Tarjeta con la casa 3D del proyecto y sus cifras flotando alrededor. No
/// calcula nada: recibe las etiquetas ya hechas.
class ProjectHero extends StatelessWidget {
  final Project project;
  final List<String> labels;
  final Widget? overlay;
  final double aspectRatio;

  const ProjectHero({
    super.key,
    required this.project,
    required this.labels,
    this.overlay,
    this.aspectRatio = 1.3,
  });

  @override
  Widget build(BuildContext context) {
    final archetype = Archetype
        .values[project.archetypeIndex.clamp(0, Archetype.values.length - 1)];
    final shown = labels.take(_spots.length).toList();
    return Glass(
      padding: const EdgeInsets.all(8),
      child: AspectRatio(
        aspectRatio: aspectRatio,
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
                  panels: project.panels.length.clamp(0, archetype.maxPanels),
                  interactive: false,
                ),
              ),
            ),
            for (var i = 0; i < shown.length; i++)
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Align(
                    alignment: _spots[i],
                    child: _FloatingLabel(shown[i], key: Key('hero-label-$i')),
                  ),
                ),
              ),
            if (overlay != null)
              Positioned(left: 14, top: 12, right: 14, child: overlay!),
          ]),
        ),
      ),
    );
  }
}

class _FloatingLabel extends StatelessWidget {
  final String text;
  const _FloatingLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
        decoration: BoxDecoration(
          color: T.paper,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: T.edge),
          boxShadow: const [
            BoxShadow(
                color: Color(0x142B2410), blurRadius: 12, offset: Offset(0, 4)),
          ],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 6,
            height: 6,
            decoration:
                const BoxDecoration(color: T.sun, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(text,
              style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: T.ink,
                  fontFeatures: [FontFeature.tabularFigures()])),
        ]),
      );
}
