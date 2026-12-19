import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/climate_client.dart';
import 'device_files.dart';

Future<ClimateResponse> httpClimateGet(
  Uri uri, {
  Map<String, String>? headers,
}) async {
  final response = await http.get(uri, headers: headers);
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
