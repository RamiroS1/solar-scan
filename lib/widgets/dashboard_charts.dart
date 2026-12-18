import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core.dart';
import '../domain/dashboard_summary.dart';

const _enter = Duration(milliseconds: 750);
const _curve = Curves.easeOutCubic;

bool _still(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// Progreso de entrada 0→1; queda en 1 si las animaciones están apagadas.
Widget _entering(BuildContext context, Widget Function(double t) build) {
  final still = _still(context);
  return TweenAnimationBuilder<double>(
    tween: Tween(begin: still ? 1 : 0, end: 1),
    duration: still ? Duration.zero : _enter,
    curve: _curve,
    builder: (_, t, __) => build(t),
  );
}

/// Cifra grande que sube hasta su valor y, si cambia, pasa del anterior al
/// nuevo.
class CountUp extends StatelessWidget {
  final double value;
  final String Function(double) format;
  final String? unit;
  final double size;
  final Color? color;

  const CountUp(
    this.value, {
    super.key,
    required this.format,
    this.unit,
    this.size = 30,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final still = _still(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? value : 0, end: value),
      duration: still ? Duration.zero : _enter,
      curve: _curve,
      builder: (_, v, __) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Readout(format(v), unit: unit, size: size, color: color),
      ),
    );
  }
}

const _initials = ['E', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];

/// Producción de los doce meses en barras ámbar, con la línea del consumo.
class MonthlyBars extends StatelessWidget {
  final List<double> monthly;
  final double reference;
  const MonthlyBars({super.key, required this.monthly, this.reference = 0});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: _entering(
            context,
            (t) => CustomPaint(
              size: Size.infinite,
              painter: _BarsPainter(monthly, reference, t),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final m in _initials)
              Expanded(
                child: Text(m,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, color: T.ink45)),
              ),
          ],
        ),
      ],
    );
  }
}

class _BarsPainter extends CustomPainter {
  final List<double> monthly;
  final double reference;
  final double t;
  _BarsPainter(this.monthly, this.reference, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    if (monthly.isEmpty) return;
    final top = niceAxisMax(math.max(monthly.reduce(math.max), reference));
    final slot = size.width / monthly.length;
    final w = slot * .56;
    final bar = Paint()..color = T.sun;
    for (var i = 0; i < monthly.length; i++) {
      final h = (monthly[i] / top).clamp(0.0, 1.0) * size.height * t;
      final x = slot * i + (slot - w) / 2;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, size.height - h, w, h),
          topLeft: Radius.circular(w / 2),
          topRight: Radius.circular(w / 2),
        ),
        bar,
      );
    }
    if (reference > 0) {
      final y = size.height - reference / top * size.height;
      final line = Paint()
        ..color = T.ink70
        ..strokeWidth = 1.2;
      for (var x = 0.0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), line);
      }
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.t != t || old.reference != reference || old.monthly != monthly;
}

/// Flujo acumulado año a año sobre fondo oscuro; marca el cruce por cero en
/// [payback] cuando existe.
class FlowCurve extends StatelessWidget {
  final List<double> cumulative;
  final double? payback;
  const FlowCurve({super.key, required this.cumulative, this.payback});

  @override
  Widget build(BuildContext context) => _entering(
        context,
        (t) => CustomPaint(
          size: Size.infinite,
          painter: _FlowPainter(cumulative, payback, t),
        ),
      );
}

class _FlowPainter extends CustomPainter {
  final List<double> cum;
  final double? payback;
  final double t;
  _FlowPainter(this.cum, this.payback, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    if (cum.length < 2) return;
    final lo = math.min(0.0, cum.reduce(math.min));
    final hi = math.max(0.0, cum.reduce(math.max));
    final span = (hi - lo) == 0 ? 1.0 : hi - lo;
    Offset at(double year, double v) => Offset(
          year / (cum.length - 1) * size.width,
          size.height - (v - lo) / span * size.height,
        );

    final zeroY = at(0, 0).dy;
    canvas.drawLine(Offset(0, zeroY), Offset(size.width, zeroY),
        Paint()
          ..color = Colors.white24
          ..strokeWidth = 1);

    final shown = ((cum.length - 1) * t).clamp(0.0, cum.length - 1.0);
    final line = Path()..moveTo(at(0, cum[0]).dx, at(0, cum[0]).dy);
    for (var i = 1; i <= shown.floor(); i++) {
      line.lineTo(at(i.toDouble(), cum[i]).dx, at(i.toDouble(), cum[i]).dy);
    }
    final i0 = shown.floor();
    if (shown > i0 && i0 + 1 < cum.length) {
      final f = shown - i0;
      final v = cum[i0] + (cum[i0 + 1] - cum[i0]) * f;
      line.lineTo(at(shown, v).dx, at(shown, v).dy);
    }
    final end = line.getBounds().right;
    final area = Path.from(line)
      ..lineTo(end, zeroY)
      ..lineTo(0, zeroY)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [T.sun.withValues(alpha: .38), T.sun.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = T.sun
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round,
    );

    final pb = payback;
    if (pb != null && pb <= shown) {
      final c = at(pb, 0);
      canvas.drawCircle(c, 5, Paint()..color = Colors.white);
      canvas.drawCircle(c, 2.5, Paint()..color = T.night);
    }
  }

  @override
  bool shouldRepaint(_FlowPainter old) =>
      old.t != t || old.payback != payback || old.cum != cum;
}

/// Parte del anillo que se llena: la cobertura con tope en 1.
double ringFill(double? coverage) =>
    coverage == null ? 0 : coverage.clamp(0.0, 1.0).toDouble();

/// Anillo ámbar con el porcentaje del consumo que cubre el sistema. El texto
/// no tiene tope (puede decir 130 %); el anillo sí.
class CoverageRing extends StatelessWidget {
  final double? coverage;
  const CoverageRing({super.key, required this.coverage});

  @override
  Widget build(BuildContext context) {
    final c = coverage;
    return AspectRatio(
      aspectRatio: 1,
      child: _entering(
        context,
        (t) => CustomPaint(
          painter: _RingPainter(ringFill(c) * t),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: c == null
                    ? const Text('sin consumo',
                        style: TextStyle(fontSize: 12, color: T.ink45))
                    : Text('${(c * 100).round()} %',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                        )),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fill;
  _RingPainter(this.fill);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final r = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
    canvas.drawArc(rect, 0, math.pi * 2, false,
        Paint()
          ..color = T.hair
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke);
    if (fill <= 0) return;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * fill, false,
        Paint()
          ..color = T.sun
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fill != fill;
}
