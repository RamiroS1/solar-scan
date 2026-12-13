import 'dart:math' as math;
import 'dart:ui';

import 'geo.dart';

enum OutlineHitKind { none, vertex, midpoint, interior }

class OutlineHit {
  final OutlineHitKind kind;
  final int index;
  const OutlineHit(this.kind, this.index);

  static const none = OutlineHit(OutlineHitKind.none, -1);

  bool get isVertex => kind == OutlineHitKind.vertex;
  bool get isMidpoint => kind == OutlineHitKind.midpoint;
  bool get isInterior => kind == OutlineHitKind.interior;
}

/// Operaciones puras sobre un contorno en metros. No conoce widgets: la
/// pantalla (o, más adelante, el mapa) convierte el toque a metros y llama
/// aquí.
class OutlineEditor {
  List<Offset> vertices;
  int? selectedVertex;
  int? selectedEdge;

  /// null = sin ajuste. 0,1 o 0,5 son los pasos en metros.
  double? snapStep;

  final List<List<Offset>> _undo = [];
  final List<List<Offset>> _redo = [];
  bool _dragOpen = false;

  static const historyLimit = 20;

  OutlineEditor([List<Offset>? seed])
      : vertices = List<Offset>.from(seed ?? const []);

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  bool get selfIntersects => OutlineGeometry.selfIntersects(vertices);

  double get area => Geo.polygonArea(vertices);
  double get perimeter => Geo.perimeter(vertices);

  List<double> get edgeLengths {
    if (vertices.length < 2) return const [];
    final closed = vertices.length >= 3;
    final n = closed ? vertices.length : vertices.length - 1;
    return [
      for (var i = 0; i < n; i++)
        (vertices[(i + 1) % vertices.length] - vertices[i]).distance,
    ];
  }

  Offset snap(Offset point) {
    final step = snapStep;
    if (step == null || step <= 0) return point;
    return Geo.snap(point, step: step);
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(List<Offset>.from(vertices));
    vertices = _undo.removeLast();
    selectedVertex = null;
    _dragOpen = false;
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(List<Offset>.from(vertices));
    vertices = _redo.removeLast();
    selectedVertex = null;
    _dragOpen = false;
  }

  void beginDrag() {
    if (_dragOpen) return;
    _remember();
    _dragOpen = true;
  }

  void endDrag() {
    if (!_dragOpen) return;
    _dragOpen = false;
    if (_undo.isNotEmpty && _same(_undo.last, vertices)) {
      _undo.removeLast();
    }
  }

  void replace(List<Offset> next) {
    endDrag();
    _remember();
    vertices = List<Offset>.from(next);
    selectedVertex = null;
    selectedEdge = null;
  }

  void addVertex(Offset point) {
    endDrag();
    _remember();
    vertices.add(snap(point));
    selectedVertex = vertices.length - 1;
  }

  void moveVertexLive(int index, Offset point) {
    if (index < 0 || index >= vertices.length) return;
    beginDrag();
    vertices[index] = snap(point);
    selectedVertex = index;
    selectedEdge = null;
  }

  void translateLive(Offset delta) {
    if (vertices.isEmpty || delta.distance == 0) return;
    beginDrag();
    vertices = [for (final v in vertices) v + delta];
  }

  void rotateLive(double degrees) {
    if (vertices.length < 2 || degrees == 0) return;
    beginDrag();
    vertices = OutlineGeometry.rotate(vertices, degrees);
  }

  /// Gira [degrees] como un paso propio de deshacer.
  void rotateBy(double degrees) {
    if (vertices.length < 2 || degrees == 0) return;
    endDrag();
    _remember();
    vertices = OutlineGeometry.rotate(vertices, degrees);
  }

  bool deleteVertex(int index) {
    if (vertices.length <= 3) return false;
    if (index < 0 || index >= vertices.length) return false;
    endDrag();
    _remember();
    vertices.removeAt(index);
    selectedVertex = null;
    return true;
  }

  bool insertMidpoint(int edge) {
    if (vertices.length < 2) return false;
    if (edge < 0 || edge >= vertices.length) return false;
    final a = vertices[edge];
    final b = vertices[(edge + 1) % vertices.length];
    endDrag();
    _remember();
    vertices.insert(edge + 1, Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2));
    selectedVertex = edge + 1;
    selectedEdge = null;
    return true;
  }

  /// Escala toda la figura para que [edge] mida [lengthM]. El vértice inicial
  /// de ese lado no se mueve. Sirve para calibrar un trazado con un lado real.
  bool calibrateToKnownSide(int edge, double lengthM) {
    if (lengthM <= 0 || vertices.length < 2) return false;
    if (edge < 0 || edge >= vertices.length) return false;
    final anchor = vertices[edge];
    final next = vertices[(edge + 1) % vertices.length];
    final len = (next - anchor).distance;
    if (len < 1e-9) return false;
    final scale = lengthM / len;
    endDrag();
    _remember();
    vertices = [for (final point in vertices) anchor + (point - anchor) * scale];
    selectedEdge = edge;
    return true;
  }

  /// Mueve el extremo del lado para que mida [lengthM], sin cambiar el origen.
  bool setEdgeLength(int edge, double lengthM) {
    if (lengthM <= 0 || vertices.length < 2) return false;
    if (edge < 0 || edge >= vertices.length) return false;
    final a = vertices[edge];
    final j = (edge + 1) % vertices.length;
    final delta = vertices[j] - a;
    final len = delta.distance;
    if (len < 1e-9) return false;
    endDrag();
    _remember();
    vertices[j] = a + delta * (lengthM / len);
    selectedEdge = edge;
    return true;
  }

  /// Desplaza un vértice 0,1 m (u otro delta) sin pasar por la cuadrícula.
  void nudge(int index, Offset delta) {
    if (index < 0 || index >= vertices.length) return;
    if (delta.distance == 0) return;
    endDrag();
    _remember();
    vertices[index] = vertices[index] + delta;
    selectedVertex = index;
  }

  void _remember() {
    _undo.add(List<Offset>.from(vertices));
    if (_undo.length > historyLimit) _undo.removeAt(0);
    _redo.clear();
  }

  bool _same(List<Offset> a, List<Offset> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).distance > 1e-9) return false;
    }
    return true;
  }
}

class OutlineGeometry {
  static List<Offset> rotate(List<Offset> points, double degrees) {
    if (points.isEmpty) return points;
    final c = Geo.centroid(points);
    final r = rad(degrees);
    final cosR = math.cos(r);
    final sinR = math.sin(r);
    return [
      for (final p in points)
        Offset(
          c.dx + (p.dx - c.dx) * cosR - (p.dy - c.dy) * sinR,
          c.dy + (p.dx - c.dx) * sinR + (p.dy - c.dy) * cosR,
        ),
    ];
  }

  static bool selfIntersects(List<Offset> points) {
    final n = points.length;
    if (n < 4) return false;
    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        if (_adjacentEdges(i, j, n)) continue;
        if (_properCross(
          points[i],
          points[(i + 1) % n],
          points[j],
          points[(j + 1) % n],
        )) {
          return true;
        }
      }
    }
    return false;
  }

  static OutlineHit hitTest({
    required Offset point,
    required List<Offset> vertices,
    required double radius,
  }) {
    var best = double.infinity;
    var vertex = -1;
    for (var i = 0; i < vertices.length; i++) {
      final d = (vertices[i] - point).distance;
      if (d <= radius && d < best) {
        best = d;
        vertex = i;
      }
    }
    if (vertex >= 0) return OutlineHit(OutlineHitKind.vertex, vertex);

    if (vertices.length >= 3) {
      best = double.infinity;
      var edge = -1;
      for (var i = 0; i < vertices.length; i++) {
        final a = vertices[i];
        final b = vertices[(i + 1) % vertices.length];
        final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
        final d = (mid - point).distance;
        if (d <= radius && d < best) {
          best = d;
          edge = i;
        }
      }
      if (edge >= 0) return OutlineHit(OutlineHitKind.midpoint, edge);
      if (Geo.pointInPolygon(point, vertices)) {
        return const OutlineHit(OutlineHitKind.interior, 0);
      }
    }
    return OutlineHit.none;
  }

  static bool _adjacentEdges(int i, int j, int n) =>
      (i + 1) % n == j || (j + 1) % n == i;

  static bool _properCross(Offset a, Offset b, Offset c, Offset d) {
    double side(Offset p, Offset q, Offset r) =>
        (q.dx - p.dx) * (r.dy - p.dy) - (q.dy - p.dy) * (r.dx - p.dx);
    final d1 = side(c, d, a);
    final d2 = side(c, d, b);
    final d3 = side(a, b, c);
    final d4 = side(a, b, d);
    const eps = 1e-9;
    if (d1.abs() < eps || d2.abs() < eps || d3.abs() < eps || d4.abs() < eps) {
      return false;
    }
    return (d1 > 0) != (d2 > 0) && (d3 > 0) != (d4 > 0);
  }
}

/// Puente entre un toque en pantalla y el editor en metros. El paso del mapa
/// cambia [toMeters]; las operaciones no.
class OutlinePointer {
  final Offset Function(Offset screen) toMeters;
  final double Function() radiusMeters;

  const OutlinePointer({
    required this.toMeters,
    required this.radiusMeters,
  });

  OutlineHit hit(Offset screen, List<Offset> vertices) =>
      OutlineGeometry.hitTest(
        point: toMeters(screen),
        vertices: vertices,
        radius: radiusMeters(),
      );
}
