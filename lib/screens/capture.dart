import 'dart:async';

import 'package:flutter/material.dart';

import '../core.dart';
import '../models.dart';
import '../painters.dart';
import '../services.dart';
import '../widgets/proposal_sections.dart';
import '../widgets/satellite_roof_map.dart';
import 'design.dart';
import 'shell_scope.dart';

/// Captura del faldón. El contorno se dibuja y después se edita: vértices,
/// figura completa y obstáculos usan [OutlineEditor].
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key});
  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _Drag {
  final OutlineEditor editor;
  final OutlineHit hit;
  Offset lastMeters;
  bool moved = false;
  _Drag(this.editor, this.hit, this.lastMeters);
}

class _CaptureScreenState extends State<CaptureScreen> {
  final _roof = OutlineEditor();
  final List<OutlineEditor> _obstacles = [];
  final _draft = OutlineEditor();
  OutlineEditor? _active;

  bool _editingRoof = false;
  bool _placingObstacle = false;
  bool _hadPanels = false;

  final List<_StoredFacet> _facets = [
    _StoredFacet(
      id: 'f1',
      name: 'Faldon 1',
      outline: [],
      obstacles: [],
      tilt: 20,
      azimuth: 180,
    ),
  ];
  int _facetIndex = 0;
  bool _satellite = false;

  double _tilt = 20;
  double _azimuth = 180;
  double _pxPerM = 11;
  double _spin = 0;
  RoofDrawMode _drawMode = RoofDrawMode.rectangle;

  final _widthCtrl = TextEditingController(text: '15');
  final _heightCtrl = TextEditingController(text: '12');
  final _targetCtrl = TextEditingController();
  final _rotateCtrl = TextEditingController();
  final _edgeCtrl = TextEditingController();
  final _obsHeightCtrl = TextEditingController(text: '1');

  Size _canvasSize = Size.zero;
  Offset get _origin => Offset(_canvasSize.width / 2, _canvasSize.height / 2);

  _Drag? _drag;
  Timer? _hold;
  bool _holdFired = false;

  OutlineEditor get _focus => _active ?? _roof;

  Offset? get _selectedPoint {
    final editor = _focus;
    final index = editor.selectedVertex;
    if (index == null || index < 0 || index >= editor.vertices.length) {
      return null;
    }
    return editor.vertices[index];
  }

  @override
  void initState() {
    super.initState();
    _roof.snapStep = 0.5;
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapFromProject());
  }

  void _bootstrapFromProject() {
    final p = Store.of(context).current;
    if (p == null) return;

    _drawMode = p.drawMode;
    _hadPanels = p.panels.isNotEmpty;
    if (p.targetAreaM2 != null) {
      _targetCtrl.text = p.targetAreaM2!.round().toString();
    } else {
      final suggested = SizingHints.suggestedAreaForProject(p);
      if (suggested > 0) {
        _targetCtrl.text = suggested.round().toString();
        p.targetAreaM2 = suggested.roundToDouble();
      }
    }

    _facets.clear();
    if (p.facets.isEmpty) {
      _facets.add(_StoredFacet(
        id: 'f1',
        name: 'Faldon 1',
        outline: [],
        obstacles: [],
        tilt: 20,
        azimuth: 180,
      ));
      _facetIndex = 0;
      _tilt = 20;
      _azimuth = 180;
      _roof.vertices.clear();
      _obstacles.clear();
      if (_drawMode == RoofDrawMode.rectangle) {
        _applyRectangleFromFields(record: false);
      } else {
        _editingRoof = false;
      }
    } else {
      _facets.addAll(p.facets.map(_storedFrom));
      _facetIndex = 0;
      _loadStored(_facets.first);
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _hold?.cancel();
    _widthCtrl.dispose();
    _heightCtrl.dispose();
    _targetCtrl.dispose();
    _rotateCtrl.dispose();
    _edgeCtrl.dispose();
    _obsHeightCtrl.dispose();
    super.dispose();
  }

  Offset _toMeters(Offset local) => Offset(
        (local.dx - _origin.dx) / _pxPerM,
        (_origin.dy - local.dy) / _pxPerM,
      );

  Offset _toScreen(Offset meters) =>
      _origin + Offset(meters.dx * _pxPerM, -meters.dy * _pxPerM);

  OutlinePointer get _pointer => OutlinePointer(
        toMeters: _toMeters,
        radiusMeters: () => 44 / _pxPerM,
      );

  bool get _placingRoof => !_editingRoof && !_placingObstacle;

  double get _planArea => _roof.area;
  double get _realArea => Geo.slopedArea(_planArea, _tilt);
  double get _usableArea {
    final facet = _facet();
    return Geo.usableArea(facet);
  }

  double? get _targetArea {
    final v = double.tryParse(_targetCtrl.text.replaceAll(',', '.'));
    return v != null && v > 0 ? v : null;
  }

  AreaTargetFeedback get _areaFeedback => AreaCapture.evaluate(
        currentSlopedM2: _realArea,
        targetSlopedM2: _targetArea,
      );

  RoofFacet _facet() => RoofFacet(
        id: 'preview',
        name: 'Faldon',
        outline: List.of(_roof.vertices),
        tiltDeg: _tilt,
        azimuthDeg: _azimuth,
        obstacles: [
          for (final o in _obstacles)
            Obstacle(
              id: 'o${_obstacles.indexOf(o)}',
              label: 'Obstaculo',
              outline: List.of(o.vertices),
            ),
          if (_draft.vertices.length >= 3)
            Obstacle(id: 'tmp', label: 'tmp', outline: List.of(_draft.vertices)),
        ],
      );

  void _setSnap(double? step) {
    setState(() {
      _roof.snapStep = step;
      for (final o in _obstacles) {
        o.snapStep = step;
      }
      _draft.snapStep = step;
    });
  }

  void _syncRectangleFieldsFromOutline() {
    if (_roof.vertices.length != 4) return;
    final (minB, maxB) = Geo.bounds(_roof.vertices);
    _widthCtrl.text = (maxB.dx - minB.dx).abs().toStringAsFixed(1);
    _heightCtrl.text = (maxB.dy - minB.dy).abs().toStringAsFixed(1);
  }

  void _applyRectangleFromFields({bool record = true}) {
    final w = double.tryParse(_widthCtrl.text.replaceAll(',', '.'));
    final h = double.tryParse(_heightCtrl.text.replaceAll(',', '.'));
    if (w == null || h == null || w <= 0 || h <= 0) return;
    final next = AreaCapture.rectangleOutline(widthM: w, heightM: h);
    setState(() {
      if (record && _roof.vertices.isNotEmpty) {
        _roof.replace(next);
      } else {
        _roof.vertices
          ..clear()
          ..addAll(next);
      }
      _editingRoof = true;
      _active = _roof;
    });
  }

  void _applyTargetArea() {
    final target = _targetArea;
    if (target == null) return;
    final dims = AreaCapture.dimensionsForSlopedArea(
      targetSlopedM2: target,
      tiltDeg: _tilt,
    );
    _widthCtrl.text = dims.widthM.toStringAsFixed(1);
    _heightCtrl.text = dims.heightM.toStringAsFixed(1);
    _applyRectangleFromFields();
    final p = Store.of(context).current;
    if (p != null) p.targetAreaM2 = target;
  }

  _Drag? _pick(Offset local) {
    final ranked = <_Drag>[];
    void add(OutlineEditor editor) {
      if (editor.vertices.isEmpty) return;
      final hit = _pointer.hit(local, editor.vertices);
      if (hit.kind == OutlineHitKind.none) return;
      ranked.add(_Drag(editor, hit, _toMeters(local)));
    }

    if (_placingObstacle) add(_draft);
    for (final obstacle in _obstacles) {
      add(obstacle);
    }
    if (!_placingRoof) add(_roof);
    if (ranked.isEmpty) return null;

    int rank(OutlineHitKind kind) => switch (kind) {
          OutlineHitKind.vertex => 0,
          OutlineHitKind.midpoint => 1,
          OutlineHitKind.interior => 2,
          OutlineHitKind.none => 3,
        };

    ranked.sort((a, b) {
      final byKind = rank(a.hit.kind).compareTo(rank(b.hit.kind));
      if (byKind != 0) return byKind;
      if (a.hit.isInterior && b.hit.isInterior) {
        return a.editor.area.compareTo(b.editor.area);
      }
      final da = _distanceToHit(a.editor, a.hit, a.lastMeters);
      final db = _distanceToHit(b.editor, b.hit, b.lastMeters);
      return da.compareTo(db);
    });
    return ranked.first;
  }

  double _distanceToHit(OutlineEditor editor, OutlineHit hit, Offset point) {
    if (hit.isVertex) return (editor.vertices[hit.index] - point).distance;
    if (hit.isMidpoint) {
      final a = editor.vertices[hit.index];
      final b = editor.vertices[(hit.index + 1) % editor.vertices.length];
      final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      return (mid - point).distance;
    }
    return double.infinity;
  }

  void _pointerDown(Offset local) {
    _hold?.cancel();
    _holdFired = false;
    final hit = _pick(local);
    _drag = hit ?? _Drag(_placingObstacle ? _draft : _roof, OutlineHit.none, _toMeters(local));
    _hold = Timer(const Duration(milliseconds: 450), () {
      final drag = _drag;
      if (drag == null || drag.moved || !drag.hit.isVertex) return;
      if (drag.editor.deleteVertex(drag.hit.index)) {
        _holdFired = true;
        _active = drag.editor;
        setState(() {});
      }
    });
  }

  void _pointerMove(Offset local) {
    final drag = _drag;
    if (drag == null) return;
    final meters = _toMeters(local);
    if (!drag.moved && (local - _toScreen(drag.lastMeters)).distance < 8) return;
    if (!drag.moved) {
      drag.moved = true;
      _hold?.cancel();
    }
    if (_placingRoof || (_placingObstacle && drag.editor == _draft && drag.hit.kind == OutlineHitKind.none)) {
      return;
    }
    if (drag.hit.isVertex) {
      drag.editor.moveVertexLive(drag.hit.index, meters);
    } else if (drag.hit.isInterior) {
      drag.editor.translateLive(meters - drag.lastMeters);
    } else {
      return;
    }
    drag.lastMeters = meters;
    _active = drag.editor;
    setState(() {});
  }

  void _pointerUp(Offset local) {
    _hold?.cancel();
    final drag = _drag;
    _drag = null;
    if (drag == null || _holdFired) {
      drag?.editor.endDrag();
      return;
    }
    if (drag.moved) {
      drag.editor.endDrag();
      setState(() {});
      return;
    }

    final meters = _toMeters(local);
    if (drag.hit.isMidpoint) {
      drag.editor.insertMidpoint(drag.hit.index);
      _active = drag.editor;
    } else if (drag.hit.isVertex) {
      drag.editor.selectedVertex = drag.hit.index;
      _active = drag.editor;
    } else if (_placingRoof) {
      _roof.addVertex(meters);
      _active = _roof;
    } else if (_placingObstacle) {
      _draft.addVertex(meters);
      _active = _draft;
    }
    setState(() {});
  }

  void _closeRoof() {
    if (_roof.vertices.length < 3) return;
    setState(() => _editingRoof = true);
  }

  void _restartRoof() {
    setState(() {
      _roof.vertices.clear();
      _editingRoof = _drawMode == RoofDrawMode.rectangle;
      if (_editingRoof) _applyRectangleFromFields(record: false);
      _active = _roof;
    });
  }

  void _closeObstacle() {
    if (_draft.vertices.length < 3) {
      setState(() {
        _draft.vertices.clear();
        _placingObstacle = false;
      });
      return;
    }
    final closed = OutlineEditor(_draft.vertices)..snapStep = _roof.snapStep;
    setState(() {
      _obstacles.add(closed);
      _draft.vertices.clear();
      _placingObstacle = false;
      _active = closed;
    });
  }

  void _undo() {
    final editor = _focus;
    if (!editor.canUndo) return;
    setState(() => editor.undo());
  }

  void _redo() {
    final editor = _focus;
    if (!editor.canRedo) return;
    setState(() => editor.redo());
  }

  String _compass(double az) {
    const names = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
    return names[(((az + 22.5) % 360) ~/ 45) % 8];
  }

  @override
  Widget build(BuildContext context) {
    final state = Store.of(context);
    final project = state.current;
    final facet = _facet();
    final lengths = _focus.edgeLengths;
    final blocked = _roof.vertices.length < 3 || _roof.selfIntersects;
    final consumptionHint =
        project != null ? SizingHints.consumptionHint(project) : '';

    return Ambient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(project?.customer ?? 'Medicion'),
          actions: [
            IconButton(
              onPressed: _focus.canUndo ? _undo : null,
              icon: const Icon(Icons.undo, size: 20),
            ),
            IconButton(
              onPressed: _focus.canRedo ? _redo : null,
              icon: const Icon(Icons.redo, size: 20),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: Glass(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Readout(_realArea.toStringAsFixed(1),
                          unit: 'm² reales', size: 32),
                      const SizedBox(height: 4),
                      Text(
                        'planta ${_planArea.toStringAsFixed(1)} m² · '
                        'util ${_usableArea.toStringAsFixed(1)} m² · '
                        '${_roof.vertices.length} vertices',
                        style: const TextStyle(
                            fontFamily: T.mono, fontSize: 10.5, color: T.ink45),
                      ),
                      if (lengths.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'lados ${lengths.map((l) => l.toStringAsFixed(1)).join(' · ')} m',
                          style: const TextStyle(
                              fontFamily: T.mono, fontSize: 10.5, color: T.ink70),
                        ),
                      ],
                      if (_roof.selfIntersects) ...[
                        const SizedBox(height: 6),
                        const Text(
                          'El contorno se cruza. Corrigelo para pasar a Diseño.',
                          style: TextStyle(fontSize: 11.5, color: T.clay),
                        ),
                      ],
                      if (_targetArea != null) ...[
                        const SizedBox(height: 8),
                        AreaTargetBanner(feedback: _areaFeedback),
                      ],
                      if (_hadPanels)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'Si cambias el contorno, los paneles se vuelven a acomodar.',
                            style: TextStyle(fontSize: 10.5, color: T.ink70),
                          ),
                        ),
                      if (consumptionHint.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(consumptionHint,
                            style: const TextStyle(
                                fontSize: 10.5, color: T.ink70)),
                      ],
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: ColoredBox(
                      color: Colors.white.withOpacity(.45),
                      child: _showSatellite(project)
                          ? SatelliteRoofMap(
                              urlTemplate: SatelliteTiles.configured!,
                              originLat: project!.latitude!,
                              originLon: project.longitude!,
                              vertices: _placingObstacle
                                  ? _draft.vertices
                                  : _roof.vertices,
                              onTapMeters: (_placingRoof || _placingObstacle)
                                  ? (meters) {
                                      setState(() {
                                        if (_placingRoof) {
                                          _roof.addVertex(meters);
                                          _active = _roof;
                                        } else {
                                          _draft.addVertex(meters);
                                          _active = _draft;
                                        }
                                      });
                                    }
                                  : null,
                            )
                          : LayoutBuilder(builder: (context, c) {
                        _canvasSize = Size(c.maxWidth, c.maxHeight);
                        return Listener(
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: (e) => _pointerDown(e.localPosition),
                          onPointerMove: (e) => _pointerMove(e.localPosition),
                          onPointerUp: (e) => _pointerUp(e.localPosition),
                          onPointerCancel: (_) {
                            _hold?.cancel();
                            _drag?.editor.endDrag();
                            _drag = null;
                          },
                          child: CustomPaint(
                            size: Size.infinite,
                            foregroundPainter: _HandlePainter(
                              roof: _roof.vertices,
                              obstacles: [for (final o in _obstacles) o.vertices],
                              draft: _draft.vertices,
                              selected: _selectedPoint,
                              showMidpoints: _editingRoof,
                              toScreen: _toScreen,
                            ),
                            painter: RoofPainter(
                              facet: facet,
                              panels: const [],
                              module: project?.module ?? PanelModule.catalog.first,
                              pxPerM: _pxPerM,
                              origin: _origin,
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < _facets.length; i++)
                      GestureDetector(
                        onTap: () => _showFacet(i),
                        child: Chip2(
                          _facets[i].name,
                          color: i == _facetIndex ? T.volt : T.ink45,
                        ),
                      ),
                    GestureDetector(
                      onTap: _roof.vertices.length >= 3 ? _addFacet : null,
                      child: Chip2(
                        'Otro faldon',
                        color: _roof.vertices.length >= 3 ? T.ink70 : T.ink45,
                      ),
                    ),
                    if (_facets.length > 1)
                      GestureDetector(
                        onTap: _removeFacet,
                        child: const Chip2('Quitar', color: T.clay),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(children: [
                  if (_canUseSatellite(project)) ...[
                    GestureDetector(
                      onTap: () => setState(() => _satellite = !_satellite),
                      child: Chip2(
                        _satellite ? 'Lienzo' : 'Satelite',
                        color: T.sun,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Chip2(
                    _placingObstacle
                        ? 'Marcando obstaculo'
                        : (_placingRoof ? 'Marcando faldon' : 'Editando'),
                    color: _placingObstacle
                        ? T.clay
                        : (_placingRoof ? T.sun : T.volt),
                  ),
                  const Spacer(),
                  Text('${_obstacles.length} obstaculos',
                      style: const TextStyle(
                          fontFamily: T.mono, fontSize: 10, color: T.ink45)),
                ]),
              ),
              SizedBox(
                height: 196,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                  children: [
                    Glass(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          _modeSelector(),
                          const SizedBox(height: 8),
                          _snapSelector(),
                          if (_drawMode == RoofDrawMode.rectangle) ...[
                            const SizedBox(height: 8),
                            _dimField('Ancho (m)', _widthCtrl,
                                () => _applyRectangleFromFields()),
                            _dimField('Largo (m)', _heightCtrl,
                                () => _applyRectangleFromFields()),
                            _dimField('Area objetivo (m²)', _targetCtrl, () {
                              final v = _targetArea;
                              if (project != null) project.targetAreaM2 = v;
                              if (v != null) _applyTargetArea();
                              setState(() {});
                            }),
                          ],
                          const SizedBox(height: 4),
                          _slider('Inclinacion', '${_tilt.round()}°', _tilt, 0,
                              60, (v) {
                            setState(() => _tilt = v);
                            if (_drawMode == RoofDrawMode.rectangle &&
                                _targetArea != null) {
                              _applyTargetArea();
                            }
                          }),
                          _slider('Orientacion', _compass(_azimuth), _azimuth, 0,
                              359, (v) => setState(() => _azimuth = v)),
                          _slider('Zoom', '${_pxPerM.round()} px/m', _pxPerM, 5,
                              26, (v) => setState(() => _pxPerM = v)),
                          _slider('Girar', '${_spin.round()}°', _spin, -180, 180,
                              (v) {
                            final delta = v - _spin;
                            _spin = v;
                            if (delta != 0) _focus.rotateLive(delta);
                            setState(() {});
                          }, onEnd: (_) {
                            _focus.endDrag();
                            setState(() => _spin = 0);
                          }),
                          _rotateField(),
                          if (_obstacles.isNotEmpty)
                            _dimField(
                              'Altura obstaculos (m)',
                              _obsHeightCtrl,
                              () => setState(() {}),
                            ),
                          if (_focus.selectedVertex != null) _nudgeRow(),
                          if (lengths.isNotEmpty) _edgeRow(lengths),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                child: Row(children: [
                  Expanded(child: _secondaryActions()),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: Primary(
                      label: 'Disenar paneles',
                      onTap: (blocked || project == null)
                          ? null
                          : () => _goDesign(state, project),
                    ),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _canUseSatellite(Project? project) {
    final latitude = project?.latitude;
    final longitude = project?.longitude;
    return SatelliteTiles.configured != null &&
        latitude != null &&
        longitude != null;
  }

  bool _showSatellite(Project? project) =>
      _satellite && _canUseSatellite(project);

  void _loadStored(_StoredFacet facet) {
    _roof.vertices
      ..clear()
      ..addAll(facet.outline);
    _obstacles
      ..clear()
      ..addAll(facet.obstacles.map(
        (obstacle) => OutlineEditor(obstacle.outline)..snapStep = _roof.snapStep,
      ));
    _tilt = facet.tilt;
    _azimuth = facet.azimuth;
    _editingRoof = facet.outline.length >= 3;
    _active = _roof;
    final height = facet.obstacles.isEmpty ? 1.0 : facet.obstacles.first.heightM;
    _obsHeightCtrl.text = height.toStringAsFixed(1);
    _syncRectangleFieldsFromOutline();
  }

  double _obstacleHeightM() {
    final value = double.tryParse(_obsHeightCtrl.text.replaceAll(',', '.'));
    if (value == null || value <= 0) return 1;
    return value;
  }

  void _commitActive() {
    if (_facets.isEmpty) return;
    final current = _facets[_facetIndex];
    current.outline = List.of(_roof.vertices);
    current.tilt = _tilt;
    current.azimuth = _azimuth;
    current.obstacles = [
      for (var i = 0; i < _obstacles.length; i++)
        Obstacle(
          id: 'obs$i',
          label: 'Obstaculo ${i + 1}',
          outline: List.of(_obstacles[i].vertices),
          heightM: _obstacleHeightM(),
        ),
    ];
  }

  _StoredFacet _storedFrom(RoofFacet facet) => _StoredFacet(
        id: facet.id,
        name: facet.name,
        outline: List.of(facet.outline),
        obstacles: [
          for (final obstacle in facet.obstacles)
            Obstacle(
              id: obstacle.id,
              label: obstacle.label,
              outline: List.of(obstacle.outline),
              heightM: obstacle.heightM,
              clearanceM: obstacle.clearanceM,
            ),
        ],
        tilt: facet.tiltDeg,
        azimuth: facet.azimuthDeg,
      );

  void _showFacet(int index) {
    if (index == _facetIndex || index < 0 || index >= _facets.length) return;
    _commitActive();
    setState(() {
      _facetIndex = index;
      _loadStored(_facets[index]);
      _draft.vertices.clear();
      _placingObstacle = false;
    });
  }

  void _addFacet() {
    if (_roof.vertices.length < 3) return;
    _commitActive();
    var n = 1;
    while (_facets.any((facet) => facet.id == 'f$n')) {
      n++;
    }
    _facets.add(_StoredFacet(
      id: 'f$n',
      name: 'Faldon ${_facets.length + 1}',
      outline: [],
      obstacles: [],
      tilt: _tilt,
      azimuth: _azimuth,
    ));
    _facetIndex = _facets.length - 1;
    _roof.vertices.clear();
    _obstacles.clear();
    _draft.vertices.clear();
    _placingObstacle = false;
    _active = _roof;
    _editingRoof = false;
    if (_drawMode == RoofDrawMode.rectangle) {
      _applyRectangleFromFields(record: false);
    } else {
      setState(() {});
    }
  }

  void _removeFacet() {
    if (_facets.length < 2) return;
    setState(() {
      _facets.removeAt(_facetIndex);
      if (_facetIndex >= _facets.length) _facetIndex = _facets.length - 1;
      _loadStored(_facets[_facetIndex]);
      _draft.vertices.clear();
      _placingObstacle = false;
    });
  }

  void _goDesign(AppState state, Project project) {
    final hadPanels = project.panels.isNotEmpty;
    project.drawMode = _drawMode;
    project.targetAreaM2 = _targetArea;
    _commitActive();
    project.facets
      ..clear()
      ..addAll(_facets.map((stored) => RoofFacet(
            id: stored.id,
            name: stored.name,
            outline: List.of(stored.outline),
            tiltDeg: stored.tilt,
            azimuthDeg: stored.azimuth,
            obstacles: stored.obstacles,
          )));
    state.repack(const LayoutOptions());
    if (hadPanels) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('El acomodo de paneles se recalculó.'),
      ));
    }
    if (ShellScope.maybeOf(context) != null) {
      // En la pestaña Diseño la raíz pasa sola a Distribución; si se llegó
      // desde «Volver a medir», se cierra Captura.
      final nav = Navigator.of(context);
      if (nav.canPop()) nav.pop();
      return;
    }
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const DesignScreen()));
  }

  Widget _secondaryActions() {
    if (_placingObstacle) {
      return Ghost(
        label: _draft.vertices.length >= 3 ? 'Cerrar obstaculo' : 'Cancelar',
        onTap: _closeObstacle,
      );
    }
    if (_placingRoof) {
      return Ghost(
        label: _roof.vertices.length >= 3 ? 'Cerrar figura' : 'Obstaculo',
        onTap: _roof.vertices.length >= 3
            ? _closeRoof
            : () => setState(() => _placingObstacle = true),
      );
    }
    return Ghost(
      label: 'Obstaculo',
      onTap: () => setState(() {
        _draft.vertices.clear();
        _placingObstacle = true;
      }),
    );
  }

  Widget _nudgeRow() {
    Widget arrow(IconData icon, Offset delta) {
      return SizedBox(
        width: 44,
        height: 44,
        child: IconButton(
          onPressed: () {
            final i = _focus.selectedVertex;
            if (i == null) return;
            setState(() => _focus.nudge(i, delta));
          },
          icon: Icon(icon, size: 18),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          arrow(Icons.arrow_back, const Offset(-0.1, 0)),
          arrow(Icons.arrow_forward, const Offset(0.1, 0)),
          arrow(Icons.arrow_upward, const Offset(0, 0.1)),
          arrow(Icons.arrow_downward, const Offset(0, -0.1)),
          const SizedBox(width: 8),
          const Text('0,1 m',
              style: TextStyle(fontFamily: T.mono, fontSize: 10, color: T.ink45)),
        ],
      ),
    );
  }

  Widget _rotateField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        const Expanded(
          child: Text('Grados',
              style: TextStyle(fontSize: 11.5, color: T.ink45)),
        ),
        SizedBox(
          width: 72,
          child: TextField(
            controller: _rotateCtrl,
            textAlign: TextAlign.right,
            keyboardType: const TextInputType.numberWithOptions(
                decimal: true, signed: true),
            style: const TextStyle(
                fontFamily: T.mono, fontSize: 13, fontWeight: FontWeight.w600),
            decoration: const InputDecoration(
              isDense: true,
              hintText: '90',
              contentPadding: EdgeInsets.symmetric(vertical: 4),
            ),
            onSubmitted: (value) {
              final degrees = double.tryParse(value.replaceAll(',', '.'));
              if (degrees == null || degrees == 0) return;
              setState(() => _focus.rotateBy(degrees));
              _rotateCtrl.clear();
            },
          ),
        ),
      ]),
    );
  }

  Widget _edgeRow(List<double> lengths) {
    final edge = _focus.selectedEdge;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < lengths.length; i++)
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _focus.selectedEdge = i;
                      _edgeCtrl.text = lengths[i].toStringAsFixed(2);
                    });
                  },
                  child: Chip2(
                    '${i + 1}: ${lengths[i].toStringAsFixed(1)} m',
                    color: edge == i ? T.volt : T.ink45,
                  ),
                ),
            ],
          ),
          if (edge != null) ...[
            _dimField('Largo del lado ${edge + 1} (m)', _edgeCtrl, () {
              final value = double.tryParse(_edgeCtrl.text.replaceAll(',', '.'));
              if (value == null) return;
              setState(() => _focus.setEdgeLength(edge, value));
            }),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () {
                  final value =
                      double.tryParse(_edgeCtrl.text.replaceAll(',', '.'));
                  if (value == null) return;
                  setState(() {
                    _focus.calibrateToKnownSide(edge, value);
                    _syncRectangleFieldsFromOutline();
                  });
                },
                child: const Text('Calibrar figura'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _snapSelector() {
    Widget seg(String label, double? step) {
      final on = _roof.snapStep == step;
      return Expanded(
        child: GestureDetector(
          onTap: () => _setSnap(step),
          child: Container(
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? Colors.white : T.ink.withOpacity(.06),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: on ? T.ink : T.ink45)),
          ),
        ),
      );
    }

    return Row(children: [
      seg('0,1 m', 0.1),
      const SizedBox(width: 4),
      seg('0,5 m', 0.5),
      const SizedBox(width: 4),
      seg('Libre', null),
    ]);
  }

  Widget _modeSelector() {
    Widget seg(String label, RoofDrawMode mode) {
      final on = _drawMode == mode;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            setState(() {
              _drawMode = mode;
              if (mode == RoofDrawMode.rectangle) {
                _editingRoof = true;
                if (_roof.vertices.length < 3) {
                  _applyRectangleFromFields(record: false);
                }
              }
            });
            Store.of(context).current?.drawMode = mode;
          },
          child: Container(
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? Colors.white : T.ink.withOpacity(.06),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: on ? T.ink : T.ink45)),
          ),
        ),
      );
    }

    return Row(children: [
      seg('Rectangulo', RoofDrawMode.rectangle),
      const SizedBox(width: 5),
      seg('Libre', RoofDrawMode.freehand),
      const SizedBox(width: 5),
      Expanded(
        child: GestureDetector(
          onTap: _restartRoof,
          child: Container(
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: T.ink.withOpacity(.06),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Text('De nuevo',
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: T.ink45)),
          ),
        ),
      ),
    ]);
  }

  Widget _dimField(String label, TextEditingController c, VoidCallback onApply) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Expanded(
            child: Text(label,
                style: const TextStyle(fontSize: 11.5, color: T.ink45))),
        SizedBox(
          width: 88,
          child: TextField(
            controller: c,
            textAlign: TextAlign.right,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
                fontFamily: T.mono, fontSize: 13, fontWeight: FontWeight.w600),
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 4),
              enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: T.hair)),
            ),
            onSubmitted: (_) => onApply(),
            onEditingComplete: onApply,
          ),
        ),
      ]),
    );
  }

  Widget _slider(String label, String value, double v, double min, double max,
      ValueChanged<double> onChanged,
      {ValueChanged<double>? onEnd}) {
    return Row(children: [
      SizedBox(
          width: 78,
          child: Text(label,
              style: const TextStyle(fontSize: 11.5, color: T.ink45))),
      Expanded(
        child: SliderTheme(
          data: SliderThemeData(
            trackHeight: 3,
            activeTrackColor: T.volt,
            inactiveTrackColor: T.ink.withOpacity(.12),
            thumbColor: Colors.white,
            overlayShape: SliderComponentShape.noOverlay,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
          ),
          child: Slider(
            value: v.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
            onChangeEnd: onEnd,
          ),
        ),
      ),
      SizedBox(
        width: 52,
        child: Text(value,
            textAlign: TextAlign.right,
            style: const TextStyle(
                fontFamily: T.mono, fontSize: 12, fontWeight: FontWeight.w600)),
      ),
    ]);
  }
}

class _HandlePainter extends CustomPainter {
  final List<Offset> roof;
  final List<List<Offset>> obstacles;
  final List<Offset> draft;
  final Offset? selected;
  final bool showMidpoints;
  final Offset Function(Offset meters) toScreen;

  _HandlePainter({
    required this.roof,
    required this.obstacles,
    required this.draft,
    required this.selected,
    required this.showMidpoints,
    required this.toScreen,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (showMidpoints && roof.length >= 3) {
      final mid = Paint()..color = T.sun;
      for (var i = 0; i < roof.length; i++) {
        final a = toScreen(roof[i]);
        final b = toScreen(roof[(i + 1) % roof.length]);
        canvas.drawCircle(Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2), 5, mid);
      }
    }
    for (final ring in [...obstacles, draft]) {
      for (final v in ring) {
        canvas.drawCircle(toScreen(v), 6, Paint()..color = T.clay);
      }
    }
    if (selected != null) {
      canvas.drawCircle(
        toScreen(selected!),
        12,
        Paint()
          ..color = T.volt
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HandlePainter old) => true;
}

class _StoredFacet {
  final String id;
  String name;
  List<Offset> outline;
  List<Obstacle> obstacles;
  double tilt;
  double azimuth;

  _StoredFacet({
    required this.id,
    required this.name,
    required this.outline,
    required this.obstacles,
    required this.tilt,
    required this.azimuth,
  });
}
