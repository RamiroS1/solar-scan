import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Devuelve null si el archivo no existe o no se puede leer.
Future<String?> readDeviceFile(String name) async {
  try {
    final file = await _file(name);
    if (!await file.exists()) return null;
    return await file.readAsString();
  } catch (_) {
    return null;
  }
}

/// `contents` null borra el archivo. Si no se puede escribir, no hace nada.
Future<void> writeDeviceFile(String name, String? contents) async {
  try {
    final file = await _file(name);
    if (contents == null) {
      if (await file.exists()) await file.delete();
      return;
    }
    await file.writeAsString(contents);
  } catch (_) {}
}

Future<File> _file(String name) async {
  final dir = await getApplicationSupportDirectory();
  return File('${dir.path}/$name');
}
