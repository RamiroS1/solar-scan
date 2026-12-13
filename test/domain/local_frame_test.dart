import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/local_frame.dart';

void main() {
  const bogota = LocalFrame(4.711, -74.072);

  test('the origin is zero meters', () {
    expect(bogota.toMeters(4.711, -74.072), const Offset(0, 0));
  });

  test('a thousandth of a degree north is about 111 m', () {
    final meters = bogota.toMeters(4.712, -74.072);
    const metersPerDegree = LocalFrame.earthRadiusM * math.pi / 180;
    expect(meters.dx, closeTo(0, 1e-6));
    expect(meters.dy, closeTo(0.001 * metersPerDegree, 1e-6));
    expect(meters.dy, closeTo(111.319, 0.001));
  });

  test('a thousandth of a degree east shrinks by the cosine of latitude', () {
    final meters = bogota.toMeters(4.711, -74.071);
    const metersPerDegree = LocalFrame.earthRadiusM * math.pi / 180;
    final expected = 0.001 * metersPerDegree * math.cos(4.711 * math.pi / 180);
    expect(meters.dx, closeTo(expected, 1e-6));
    expect(meters.dy, closeTo(0, 1e-6));
  });

  test('meters convert back to the same coordinate', () {
    const lat = 4.715;
    const lon = -74.068;
    final meters = bogota.toMeters(lat, lon);
    final back = bogota.toLatLon(meters);
    expect(back.$1, closeTo(lat, 1e-9));
    expect(back.$2, closeTo(lon, 1e-9));
  });
}
