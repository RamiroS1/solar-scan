import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/catalog/equipment.dart';
import 'package:solarscan/data/project_codec.dart';
import 'package:solarscan/domain/grid.dart';
import 'package:solarscan/domain/proposal_variant.dart';
import 'package:solarscan/models.dart';

const _snapshot = Inverter(
  id: 'x',
  brand: 'B',
  model: 'M',
  acKw: 7.6,
  gridTypes: [GridType.split120_240],
);

Project _pinned() => Project(id: 'p', customer: 'Casa')
  ..gridType = GridType.tri208_120
  ..system.inverterId = 'x'
  ..system.inverterSnapshot = _snapshot;

void main() {
  test('round trip keeps grid and snapshot', () {
    final restored = decodeProject(encodeProject(_pinned()));
    expect(restored.gridType, GridType.tri208_120);
    expect(restored.system.inverterId, 'x');
    expect(restored.system.inverterSnapshot?.acKw, 7.6);
    expect(restored.system.inverterSnapshot?.gridTypes,
        [GridType.split120_240]);
  });

  test('legacy json without grid opens', () {
    final json = projectToMap(Project(id: 'p', customer: 'Casa'))
      ..remove('gridType');
    (json['system'] as Map<String, dynamic>).remove('inverterSnapshot');
    final restored = projectFromMap(json);
    expect(restored.gridType, isNull);
    expect(restored.system.inverterSnapshot, isNull);
  });

  test('variant inherits grid and snapshot', () {
    final base = _pinned();
    final variant = ProposalVariant(id: 'v', name: 'Premium', panelCount: 0);
    final applied = ProposalVariants.apply(base, variant);
    expect(applied.gridType, GridType.tri208_120);
    expect(applied.system.inverterSnapshot?.id, 'x');
  });
}
