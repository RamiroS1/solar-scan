import 'dart:convert';

import 'locale_config.dart';
import 'photon_geocoder.dart';
import 'solar_site.dart';

/// Fallo al leer geocodificación o irradiancia. El mensaje se puede mostrar.
class ClimateException implements Exception {
  final String message;
  const ClimateException(this.message);

  @override
  String toString() => message;
}

class ClimateResponse {
  final int status;
  final String body;
  const ClimateResponse(this.status, this.body);
}

typedef ClimateGet = Future<ClimateResponse> Function(
  Uri uri, {
  Map<String, String>? headers,
});

class GeocodeHit {
  final double latitude;
  final double longitude;
  final String label;
  final DateTime? fetchedAt;

  const GeocodeHit({
    required this.latitude,
    required this.longitude,
    required this.label,
    this.fetchedAt,
  });
}

/// Caché local por coordenada redondeada a 0,01°, la misma clave del backend.
class ClimateCache {
  final Map<String, SolarSiteProfile> _byKey = {};

  static String keyFor(double latitude, double longitude) =>
      '${_round(latitude)},${_round(longitude)}';

  static double _round(double value) => (value * 100).round() / 100;

  SolarSiteProfile? get(double latitude, double longitude) =>
      _byKey[keyFor(latitude, longitude)];

  void put(SolarSiteProfile site) {
    _byKey[keyFor(site.latitude, site.longitude)] = site;
  }

  Map<String, dynamic> toJson() => {
        'sites': [for (final site in _byKey.values) _siteToJson(site)],
      };

  void restore(Map<String, dynamic> json) {
    final sites = json['sites'];
    if (sites is! List) return;
    for (final item in sites) {
      if (item is! Map) continue;
      put(_siteFromJson(Map<String, dynamic>.from(item)));
    }
  }
}

/// Cliente del backend. [get] lo pone quien llama, para probar sin red.
class ClimateClient {
  ClimateClient({
    required this.baseUrl,
    required this.apiKey,
    required this.get,
    ClimateCache? cache,
  }) : cache = cache ?? ClimateCache();

  static const urlFromEnv = String.fromEnvironment('SUPABASE_URL');
  static const keyFromEnv = String.fromEnvironment('SUPABASE_ANON_KEY');

  final String baseUrl;
  final String apiKey;
  final ClimateGet get;
  final ClimateCache cache;

  bool get isConfigured => baseUrl.isNotEmpty && apiKey.isNotEmpty;

  /// Pregunta al backend, que guarda cada dirección. Si falla, consulta
  /// Photon desde el dispositivo.
  Future<GeocodeHit> geocode(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      throw const ClimateException('Escribe una dirección');
    }
    try {
      return geocodeFromJson(await _call('geocode', {'q': trimmed}));
    } catch (_) {
      return _geocodeFromDevice(trimmed);
    }
  }

  Future<GeocodeHit> _geocodeFromDevice(String address) async {
    final GeocodeHit? hit;
    try {
      // Sin la llave del backend. Solo `Accept`: otra cabecera haría que el
      // navegador pida permiso antes (CORS).
      final response = await get(PhotonGeocoder.uri(address),
          headers: const {'Accept': 'application/json'});
      if (response.status != 200) {
        throw ClimateException('Photon ${response.status}');
      }
      hit = PhotonGeocoder.firstHit(jsonDecode(response.body));
    } catch (_) {
      throw const ClimateException(
        'No se pudo buscar la dirección. Escribe la latitud y la longitud, '
        'o toca el mapa.',
      );
    }
    if (hit == null) {
      throw ClimateException(
          'Sin resultados en ${LocaleConfig.current.countryName}');
    }
    return hit;
  }

  /// Pide la serie. Si la red falla y hay caché de esa coordenada, la devuelve.
  Future<SolarSiteProfile> irradiance({
    required double latitude,
    required double longitude,
    String label = '',
  }) async {
    try {
      final json = await _call('irradiance', {
        'lat': '$latitude',
        'lon': '$longitude',
      });
      final profile = profileFromIrradiance(
        json,
        latitude: latitude,
        longitude: longitude,
        label: label,
      );
      cache.put(profile);
      return profile;
    } catch (error) {
      final saved = cache.get(latitude, longitude);
      if (saved != null) return saved;
      if (error is ClimateException) rethrow;
      throw ClimateException('$error');
    }
  }

  Future<Map<String, dynamic>> _call(
    String function,
    Map<String, String> query,
  ) async {
    if (!isConfigured) {
      throw const ClimateException(
        'Falta SUPABASE_URL o SUPABASE_ANON_KEY',
      );
    }
    final root = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final uri = Uri.parse('$root/functions/v1/$function')
        .replace(queryParameters: query);
    final ClimateResponse response;
    try {
      response = await get(uri, headers: {
        'apikey': apiKey,
        'Authorization': 'Bearer $apiKey',
        'Accept': 'application/json',
      });
    } catch (error) {
      throw ClimateException('$error');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const ClimateException('Respuesta ilegible');
    }
    final json = Map<String, dynamic>.from(decoded);
    if (response.status != 200 || json['error'] != null) {
      throw ClimateException(
        json['error']?.toString() ?? 'Error ${response.status}',
      );
    }
    return json;
  }
}

GeocodeHit geocodeFromJson(Map<String, dynamic> json) {
  final latitude = (json['latitude'] as num?)?.toDouble();
  final longitude = (json['longitude'] as num?)?.toDouble();
  final label = json['label'] as String? ?? '';
  if (latitude == null || longitude == null || label.isEmpty) {
    throw const ClimateException('La geocodificación no trae un punto');
  }
  final rawDate = json['fetched_at'] as String?;
  return GeocodeHit(
    latitude: latitude,
    longitude: longitude,
    label: label,
    fetchedAt: rawDate == null ? null : DateTime.parse(rawDate).toUtc(),
  );
}

SolarSiteProfile profileFromIrradiance(
  Map<String, dynamic> json, {
  required double latitude,
  required double longitude,
  String label = '',
}) {
  final source = json['source'] as String? ?? '';
  final rawDate = json['fetched_at'] as String?;
  if (source.isEmpty || rawDate == null) {
    throw const ClimateException('La irradiancia no trae fuente ni fecha');
  }
  return SolarSiteResolver.fromFetched(
    latitude: latitude,
    longitude: longitude,
    ghiMonthly: _doubles(json['ghi'], 'ghi'),
    tempMonthly: _doubles(json['temp'], 'temp'),
    source: source,
    fetchedAt: DateTime.parse(rawDate),
    address: label,
  );
}

List<double> _doubles(Object? raw, String name) {
  if (raw is! List || raw.length != 12) {
    throw ClimateException('La irradiancia no trae 12 valores de $name');
  }
  return [for (final value in raw) (value as num).toDouble()];
}

Map<String, dynamic> _siteToJson(SolarSiteProfile site) => {
      'latitude': site.latitude,
      'longitude': site.longitude,
      'regionLabel': site.regionLabel,
      'ghi': site.ghi,
      'temp': site.temp,
      'source': site.source,
      'outsideCountry': site.outsideCountry,
      'fetchedAt': site.fetchedAt?.toUtc().toIso8601String(),
    };

SolarSiteProfile _siteFromJson(Map<String, dynamic> json) {
  final fetched = json['fetchedAt'] as String?;
  return SolarSiteProfile(
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    regionLabel: json['regionLabel'] as String? ?? '',
    ghi: [
      for (final value in json['ghi'] as List<dynamic>)
        (value as num).toDouble(),
    ],
    temp: [
      for (final value in json['temp'] as List<dynamic>)
        (value as num).toDouble(),
    ],
    source: json['source'] as String? ?? '',
    outsideCountry: json['outsideCountry'] as bool? ?? false,
    fetchedAt: fetched == null ? null : DateTime.parse(fetched),
  );
}
