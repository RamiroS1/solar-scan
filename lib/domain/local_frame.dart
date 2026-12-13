import 'dart:math' as math;
import 'dart:ui';

import 'geo.dart';

/// Metros locales este/norte a partir de una latitud y longitud.
///
/// El radio es el ecuatorial de WGS84, 6.378.137 m. El origen es el del
/// proyecto. x crece al este, y al norte.
class LocalFrame {
  static const earthRadiusM = 6378137.0;

  final double originLat;
  final double originLon;

  const LocalFrame(this.originLat, this.originLon);

  Offset toMeters(double latitude, double longitude) {
    final north = rad(latitude - originLat) * earthRadiusM;
    final east = rad(longitude - originLon) *
        earthRadiusM *
        math.cos(rad(originLat));
    return Offset(east, north);
  }

  (double latitude, double longitude) toLatLon(Offset meters) {
    final latitude = originLat + (meters.dy / earthRadiusM) * (180 / math.pi);
    final cosine = math.cos(rad(originLat));
    final longitude =
        originLon + (meters.dx / (earthRadiusM * cosine)) * (180 / math.pi);
    return (latitude, longitude);
  }
}
