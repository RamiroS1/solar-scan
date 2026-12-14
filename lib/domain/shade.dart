import 'dart:math' as math;
import 'dart:ui';

import '../models.dart';
import 'geo.dart';
import 'solar.dart';

/// Fracción del plano que queda a la sombra de los obstáculos.
///
/// El contorno está en metros sobre el plano horizontal: x al este, y al norte.
/// Un punto del techo está sombreado cuando el rayo hacia el sol cruza el
/// obstáculo antes de superar su altura. El sol bajo el horizonte no sombrea.
/// La huella del obstáculo no cuenta como techo. El paso de muestreo es 0,5 m.
class Shade {
  static const sampleStepM = 0.5;

  static bool pointShaded({
    required Offset point,
    required List<Offset> obstacle,
    required double heightM,
    required double altitudeDeg,
    required double azimuthDeg,
  }) {
    if (heightM <= 0 || altitudeDeg <= 0 || obstacle.length < 3) return false;
    if (Geo.pointInPolygon(point, obstacle)) return false;
    final reach = heightM / math.tan(rad(altitudeDeg));
    if (reach <= 0) return false;
    final az = rad(azimuthDeg);
    final end = point + Offset(math.sin(az), math.cos(az)) * reach;
    return _segmentHitsPolygon(point, end, obstacle);
  }

  static double planFraction({
    required List<Offset> roof,
    required List<Obstacle> obstacles,
    required double altitudeDeg,
    required double azimuthDeg,
    double sampleStepM = sampleStepM,
  }) {
    final hit = _sample(
      roof: roof,
      obstacles: obstacles,
      altitudeDeg: altitudeDeg,
      azimuthDeg: azimuthDeg,
      sampleStepM: sampleStepM,
    );
    return hit.combined;
  }

  /// Doce fracciones del plano, una por mes, ponderadas con el seno de la
  /// altura solar en cada hora del día representativo. [each] sigue el mismo
  /// orden que [labels] y mide cada obstáculo por separado.
  static ShadeSeries months({
    required double latitude,
    required List<Offset> roof,
    required List<Obstacle> obstacles,
    double sampleStepM = sampleStepM,
  }) {
    final active = [
      for (final obstacle in obstacles)
        if (obstacle.heightM > 0 && obstacle.outline.length >= 3) obstacle,
    ];
    final labels = [
      for (var i = 0; i < active.length; i++)
        active[i].label.trim().isEmpty ? 'Obstaculo ${i + 1}' : active[i].label,
    ];
    if (active.isEmpty || roof.length < 3) {
      return ShadeSeries(
        combined: List<double>.filled(12, 0),
        labels: const [],
        each: const [],
      );
    }
    final combined = List<double>.filled(12, 0);
    final each = [for (var i = 0; i < active.length; i++) List<double>.filled(12, 0)];
    for (var month = 0; month < 12; month++) {
      var weight = 0.0;
      var covered = 0.0;
      final coveredEach = List<double>.filled(active.length, 0);
      final day = Solar.repDay[month];
      for (var hour = 0; hour < 24; hour++) {
        final (alt, az) = Solar.sunPosition(latitude, day, hour.toDouble());
        if (alt <= 0) continue;
        final w = math.sin(rad(alt));
        final hit = _sample(
          roof: roof,
          obstacles: active,
          altitudeDeg: alt,
          azimuthDeg: az,
          sampleStepM: sampleStepM,
        );
        weight += w;
        covered += hit.combined * w;
        for (var i = 0; i < active.length; i++) {
          coveredEach[i] += hit.each[i] * w;
        }
      }
      if (weight <= 0) continue;
      combined[month] = covered / weight;
      for (var i = 0; i < active.length; i++) {
        each[i][month] = coveredEach[i] / weight;
      }
    }
    return ShadeSeries(combined: combined, labels: labels, each: each);
  }

  static _Sample _sample({
    required List<Offset> roof,
    required List<Obstacle> obstacles,
    required double altitudeDeg,
    required double azimuthDeg,
    required double sampleStepM,
  }) {
    if (roof.length < 3 || obstacles.isEmpty || sampleStepM <= 0) {
      return _Sample(0, List<double>.filled(obstacles.length, 0));
    }
    final (minB, maxB) = Geo.bounds(roof);
    var eligible = 0;
    var shaded = 0;
    final eachCount = List<int>.filled(obstacles.length, 0);
    for (var x = minB.dx + sampleStepM / 2; x < maxB.dx; x += sampleStepM) {
      for (var y = minB.dy + sampleStepM / 2; y < maxB.dy; y += sampleStepM) {
        final point = Offset(x, y);
        if (!Geo.pointInPolygon(point, roof)) continue;
        if (obstacles.any((o) => Geo.pointInPolygon(point, o.outline))) {
          continue;
        }
        eligible++;
        var hit = false;
        for (var i = 0; i < obstacles.length; i++) {
          final obstacle = obstacles[i];
          if (!pointShaded(
            point: point,
            obstacle: obstacle.outline,
            heightM: obstacle.heightM,
            altitudeDeg: altitudeDeg,
            azimuthDeg: azimuthDeg,
          )) {
            continue;
          }
          eachCount[i]++;
          hit = true;
        }
        if (hit) shaded++;
      }
    }
    if (eligible == 0) {
      return _Sample(0, List<double>.filled(obstacles.length, 0));
    }
    return _Sample(
      shaded / eligible,
      [for (final count in eachCount) count / eligible],
    );
  }

  static bool _segmentHitsPolygon(Offset a, Offset b, List<Offset> poly) {
    if (Geo.pointInPolygon(b, poly)) return true;
    for (var i = 0; i < poly.length; i++) {
      if (_segmentsCross(a, b, poly[i], poly[(i + 1) % poly.length])) {
        return true;
      }
    }
    return false;
  }

  static bool _segmentsCross(Offset p1, Offset p2, Offset q1, Offset q2) {
    double cross(Offset o, Offset a, Offset b) =>
        (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
    final d1 = cross(q1, q2, p1);
    final d2 = cross(q1, q2, p2);
    final d3 = cross(p1, p2, q1);
    final d4 = cross(p1, p2, q2);
    return ((d1 > 0) != (d2 > 0)) && ((d3 > 0) != (d4 > 0));
  }
}

class ShadeSeries {
  final List<double> combined;
  final List<String> labels;
  final List<List<double>> each;

  const ShadeSeries({
    required this.combined,
    required this.labels,
    required this.each,
  });
}

class _Sample {
  final double combined;
  final List<double> each;
  const _Sample(this.combined, this.each);
}
