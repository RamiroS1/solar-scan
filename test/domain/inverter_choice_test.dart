import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/catalog/equipment.dart';
import 'package:solarscan/domain/grid.dart';
import 'package:solarscan/domain/inverter_choice.dart';
import 'package:solarscan/models.dart';

const _a5 = Inverter(
    id: 'a5',
    brand: 'Alfa',
    model: '5',
    acKw: 5,
    gridTypes: [GridType.split120_240, GridType.tri208_120]);
const _a8 = Inverter(
    id: 'a8',
    brand: 'Alfa',
    model: '8',
    acKw: 8.2,
    gridTypes: [GridType.split120_240]);
const _t10 =
    Inverter(id: 't10', brand: 'Tri', model: '10', acKw: 10, gridTypes: []);
const _u6 = Inverter(id: 'u6', brand: 'Uno', model: '6', acKw: 6);
const _c9 = Inverter(
    id: 'custom-9',
    brand: 'Propio',
    model: '9',
    acKw: 9,
    gridTypes: [GridType.split120_240]);
const _catalog = [_a5, _a8, _t10, _u6, _c9];

InverterChoice _choose(double kwp,
        {GridType? grid, String? pinnedId, Inverter? snapshot}) =>
    chooseInverter(
        catalog: _catalog,
        kwp: kwp,
        grid: grid,
        pinnedId: pinnedId,
        snapshot: snapshot);

void main() {
  test('no grid behaves like today', () {
    final c = _choose(7);
    expect(c.inverter.id, 'a8');
    expect(c.pinned, isFalse);
    expect(c.warnings, ['Falta la red del cliente.']);
  });

  test('grid filters base inverters only', () {
    final c = _choose(9, grid: GridType.split120_240);
    expect(c.inverter.id, 'a8');
    expect(c.warnings, isEmpty);
  });

  test('kwp zero picks the smallest compatible', () {
    final c = _choose(0, grid: GridType.tri208_120);
    expect(c.inverter.id, 'a5');
    expect(c.warnings, isEmpty);
  });

  test('none compatible prefers unconfirmed over known unfit', () {
    final c = _choose(9, grid: GridType.mono120);
    expect(c.inverter.id, 'u6');
    expect(c.warnings,
        ['Ningún inversor del catálogo sirve para red Monofásica 120 V.']);
  });

  test('all base known unfit still returns an inverter and warns', () {
    final c = chooseInverter(
        catalog: const [_t10], kwp: 9, grid: GridType.split120_240);
    expect(c.inverter.id, 't10');
    expect(c.warnings,
        ['Ningún inversor del catálogo sirve para red Bifásica 120/240 V.']);
  });

  test('unconfirmed never auto', () {
    final c = _choose(5.8, grid: GridType.tri208_120);
    expect(c.inverter.id, 'a5');
  });

  test('pinned snapshot wins over catalog', () {
    const old = Inverter(
        id: 'a8',
        brand: 'Alfa',
        model: '8',
        acKw: 7.0,
        gridTypes: [GridType.split120_240]);
    final c = _choose(7,
        grid: GridType.split120_240, pinnedId: 'a8', snapshot: old);
    expect(c.inverter.acKw, 7.0);
    expect(c.pinned, isTrue);
    expect(c.warnings, isEmpty);
  });

  test('pinned without snapshot is read from the catalog', () {
    final c = _choose(3, grid: GridType.split120_240, pinnedId: 'a8');
    expect(c.inverter.id, 'a8');
    expect(c.pinned, isTrue);
  });

  test('pinned missing without snapshot falls back to automatic', () {
    final c = _choose(7, grid: GridType.split120_240, pinnedId: 'gone');
    expect(c.inverter.id, 'a8');
    expect(c.pinned, isFalse);
    expect(c.warnings, ['El inversor elegido ya no está en el catálogo.']);
  });

  test('pinned incompatible warns', () {
    final c = _choose(9, grid: GridType.split120_240, pinnedId: 't10');
    expect(c.inverter.id, 't10');
    expect(c.warnings, ['Tri 10 no sirve para red Bifásica 120/240 V.']);
  });

  test('pinned unconfirmed warns', () {
    final c = _choose(6, grid: GridType.split120_240, pinnedId: 'u6');
    expect(c.warnings, ['Red del inversor sin confirmar.']);
  });

  test('pinned custom allowed', () {
    final c = _choose(9, grid: GridType.split120_240, pinnedId: 'custom-9');
    expect(c.inverter.id, 'custom-9');
    expect(c.warnings, isEmpty);
  });

  test('pinInverter back to automatic', () {
    final p = Project(id: 'p', customer: 'Casa');
    pinInverter(p, _a8);
    expect(p.system.inverterId, 'a8');
    expect(p.system.inverterSnapshot?.id, 'a8');
    pinInverter(p, null);
    expect(p.system.inverterId, isNull);
    expect(p.system.inverterSnapshot, isNull);
  });
}
