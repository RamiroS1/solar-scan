import 'climate_client.dart';
import 'locale_config.dart';

/// Photon (komoot, datos de OpenStreetMap, sin llave), consultado desde el
/// dispositivo. Rechaza con 403 lo que sale de las Edge Functions de
/// Supabase, así que el respaldo no puede vivir en el backend.
class PhotonGeocoder {
  static Uri uri(String address, {LocaleConfig locale = LocaleConfig.current}) {
    final box = locale.bounds;
    return Uri.https('photon.komoot.io', '/api/', {
      'q': address,
      'limit': '5',
      'bbox': '${box.minLon},${box.minLat},${box.maxLon},${box.maxLat}',
    });
  }

  /// Primer resultado dentro del país, o null. La misma regla que
  /// `parsePhoton` en `supabase/functions/_shared/geocode.ts`.
  static GeocodeHit? firstHit(Object? body,
      {LocaleConfig locale = LocaleConfig.current}) {
    final features = body is Map ? body['features'] : null;
    if (features is! List) return null;
    for (final feature in features) {
      if (feature is! Map) continue;
      final props = feature['properties'];
      final geometry = feature['geometry'];
      if (props is! Map || geometry is! Map) continue;
      if ('${props['countrycode']}'.toUpperCase() != locale.countryCode) {
        continue;
      }
      final point = geometry['coordinates'];
      if (point is! List || point.length < 2) continue;
      final lon = point[0], lat = point[1];
      if (lon is! num || lat is! num) continue;
      final street = [props['street'], props['housenumber']]
          .whereType<String>()
          .join(' ');
      final label = {
        for (final part in [
          props['name'],
          street,
          props['city'],
          props['state'],
          props['country'],
        ])
          if (part is String && part.isNotEmpty) part,
      }.join(', ');
      return GeocodeHit(
        latitude: lat.toDouble(),
        longitude: lon.toDouble(),
        label: label,
      );
    }
    return null;
  }
}
