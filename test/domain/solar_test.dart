import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/solar.dart';

/// Casos de referencia del motor actual. Describen el comportamiento de hoy;
/// no ajustan las fórmulas.
///
/// Notas para quien revise el número:
/// - La declinación es la ecuación de Cooper. El máximo y el mínimo caen en
///   los días 172 y 355, en ±23,45°. No es el día astronómico del solsticio
///   de un año concreto.
/// - En el ecuador, el día 81 (declinación ~0) da H0 ≈ 10,50 kWh/m². Sale de
///   la constante solar 1,367 kW/m² que ya usa el código.
void main() {
  test('declination peaks at the solstice days of the Cooper equation', () {
    expect(Solar.declination(172), closeTo(23.4497828468, 1e-9));
    expect(Solar.declination(355), closeTo(-23.4497828468, 1e-9));
    expect(Solar.declination(172).abs(), greaterThan(Solar.declination(81).abs()));
  });

  test('extraterrestrial irradiation at the equator on the equinox day', () {
    expect(Solar.declination(81).abs(), lessThan(1e-9));
    expect(Solar.extraterrestrialDaily(0, 81), closeTo(10.5036028741, 1e-6));
  });

  test('a horizontal plane returns the GHI unchanged', () {
    const ghi = 4.8;
    for (var month = 0; month < 12; month++) {
      final tilted = Solar.tiltedDaily(
        ghi: ghi,
        lat: 4.711,
        month: month,
        tilt: 0,
        azimuth: 180,
      );
      expect(tilted, closeTo(ghi, 1e-9), reason: 'month $month');
    }
  });
}
