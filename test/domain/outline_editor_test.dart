import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/outline_editor.dart';

void main() {
  final lShape = <Offset>[
    const Offset(0, 0),
    const Offset(6, 0),
    const Offset(6, 2),
    const Offset(2, 2),
    const Offset(2, 4),
    const Offset(0, 4),
  ];

  test('rotating 90 degrees keeps the area', () {
    final editor = OutlineEditor(lShape);
    final before = editor.area;
    editor.rotateBy(90);
    expect(editor.area, closeTo(before, 1e-6));
    expect(editor.vertices.length, 6);
  });

  test('translating keeps area and perimeter', () {
    final editor = OutlineEditor(lShape);
    final area = editor.area;
    final perimeter = editor.perimeter;
    editor.beginDrag();
    editor.translateLive(const Offset(5, -3));
    editor.endDrag();
    expect(editor.area, closeTo(area, 1e-6));
    expect(editor.perimeter, closeTo(perimeter, 1e-6));
    expect(editor.vertices.first.dx, closeTo(5, 1e-6));
    expect(editor.vertices.first.dy, closeTo(-3, 1e-6));
  });

  test('delete never goes below 3 vertices', () {
    final editor = OutlineEditor(const [
      Offset(0, 0),
      Offset(4, 0),
      Offset(0, 3),
    ]);
    expect(editor.deleteVertex(0), isFalse);
    expect(editor.vertices.length, 3);

    editor.addVertex(const Offset(1, 1));
    expect(editor.vertices.length, 4);
    expect(editor.deleteVertex(3), isTrue);
    expect(editor.vertices.length, 3);
    expect(editor.deleteVertex(0), isFalse);
  });

  test('a bowtie is detected and a plain L is not', () {
    final crossed = OutlineEditor(const [
      Offset(0, 0),
      Offset(1, 1),
      Offset(0, 1),
      Offset(1, 0),
    ]);
    expect(crossed.selfIntersects, isTrue);
    expect(OutlineEditor(lShape).selfIntersects, isFalse);
  });

  test('inserts the midpoint of an edge and can set its length', () {
    final editor = OutlineEditor(const [
      Offset(0, 0),
      Offset(4, 0),
      Offset(4, 2),
      Offset(0, 2),
    ]);
    expect(editor.insertMidpoint(0), isTrue);
    expect(editor.vertices.length, 5);
    expect(editor.vertices[1].dx, closeTo(2, 1e-9));
    expect(editor.vertices[1].dy, closeTo(0, 1e-9));

    expect(editor.setEdgeLength(0, 10), isTrue);
    expect((editor.vertices[1] - editor.vertices[0]).distance, closeTo(10, 1e-6));
  });

  test('nudge moves 0.1 m and undo restores it', () {
    final editor = OutlineEditor(lShape);
    editor.nudge(0, const Offset(0.1, 0));
    expect(editor.vertices.first.dx, closeTo(0.1, 1e-9));
    editor.undo();
    expect(editor.vertices.first.dx, closeTo(0, 1e-9));
    editor.redo();
    expect(editor.vertices.first.dx, closeTo(0.1, 1e-9));
  });

  test('history keeps at least the last 20 steps', () {
    final editor = OutlineEditor(const [
      Offset(0, 0),
      Offset(2, 0),
      Offset(0, 2),
    ]);
    for (var i = 0; i < 25; i++) {
      editor.nudge(0, const Offset(0.1, 0));
    }
    var steps = 0;
    while (editor.canUndo) {
      editor.undo();
      steps++;
    }
    expect(steps, OutlineEditor.historyLimit);
  });

  test('hit testing prefers a vertex over the interior', () {
    const square = [
      Offset(0, 0),
      Offset(10, 0),
      Offset(10, 10),
      Offset(0, 10),
    ];
    final vertex = OutlineGeometry.hitTest(
      point: const Offset(0.2, 0),
      vertices: square,
      radius: 0.5,
    );
    expect(vertex.kind, OutlineHitKind.vertex);
    expect(vertex.index, 0);

    final mid = OutlineGeometry.hitTest(
      point: const Offset(5, 0),
      vertices: square,
      radius: 0.4,
    );
    expect(mid.kind, OutlineHitKind.midpoint);
    expect(mid.index, 0);

    final inside = OutlineGeometry.hitTest(
      point: const Offset(5, 5),
      vertices: square,
      radius: 0.4,
    );
    expect(inside.kind, OutlineHitKind.interior);
  });

  test('screen-to-meters conversion is injected, not hardcoded', () {
    final pointer = OutlinePointer(
      toMeters: (screen) => screen * 0.1,
      radiusMeters: () => 0.5,
    );
    final hit = pointer.hit(
      const Offset(100, 0),
      const [
        Offset(0, 0),
        Offset(10, 0),
        Offset(10, 10),
        Offset(0, 10),
      ],
    );
    expect(hit.kind, OutlineHitKind.vertex);
    expect(hit.index, 1);
  });

  test('a known side scales the whole figure and keeps the anchor', () {
    final editor = OutlineEditor(const [
      Offset(0, 0),
      Offset(10, 0),
      Offset(10, 10),
      Offset(0, 10),
    ]);
    expect(editor.calibrateToKnownSide(0, 20), isTrue);
    expect(editor.vertices[0], const Offset(0, 0));
    expect(editor.vertices[1], const Offset(20, 0));
    expect(editor.vertices[2], const Offset(20, 20));
    expect(editor.vertices[3], const Offset(0, 20));
    expect(editor.area, closeTo(400, 1e-6));
    expect(editor.edgeLengths[2], closeTo(20, 1e-6));
  });
}
