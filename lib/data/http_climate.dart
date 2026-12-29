import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../domain/climate_client.dart';
import 'device_files.dart';

/// Igual a `APP_USER_AGENT` en `supabase/functions/_shared/http.ts`.
const _userAgent = 'SolarScan/1.0 (https://github.com/RamiroS1/solar-scan)';

/// En web el navegador ya se identifica. En el teléfono hay que hacerlo:
/// Photon responde 403 al nombre por defecto de Dart.
Future<ClimateResponse> httpClimateGet(
  Uri uri, {
  Map<String, String>? headers,
}) async {
  final response = await http.get(uri, headers: {
    ...?headers,
    if (!kIsWeb) 'User-Agent': _userAgent,
  });
  return ClimateResponse(response.statusCode, response.body);
}

/// La serie queda en el teléfono para cuando no hay red. En web, en memoria.
class FileClimateCacheStore {
  static const _name = 'irradiance_cache.json';

  Future<void> load(ClimateCache cache) async {
    final text = await readDeviceFile(_name);
    if (text == null) return;
    final decoded = jsonDecode(text);
    if (decoded is Map<String, dynamic>) {
      cache.restore(decoded);
    } else if (decoded is Map) {
      cache.restore(Map<String, dynamic>.from(decoded));
    }
  }

  Future<void> save(ClimateCache cache) =>
      writeDeviceFile(_name, jsonEncode(cache.toJson()));
}
