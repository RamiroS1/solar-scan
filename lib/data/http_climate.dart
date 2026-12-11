import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../domain/climate_client.dart';

Future<ClimateResponse> httpClimateGet(
  Uri uri, {
  Map<String, String>? headers,
}) async {
  final response = await http.get(uri, headers: headers);
  return ClimateResponse(response.statusCode, response.body);
}

/// La serie queda en disco para cuando el teléfono no tiene red.
class FileClimateCacheStore {
  Future<void> load(ClimateCache cache) async {
    final file = await _file();
    if (!await file.exists()) return;
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is Map<String, dynamic>) {
      cache.restore(decoded);
    } else if (decoded is Map) {
      cache.restore(Map<String, dynamic>.from(decoded));
    }
  }

  Future<void> save(ClimateCache cache) async {
    final file = await _file();
    await file.writeAsString(jsonEncode(cache.toJson()));
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/irradiance_cache.json');
  }
}
