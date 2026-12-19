final _files = <String, String>{};

/// En web los archivos duran lo que dura la pestaña.
Future<String?> readDeviceFile(String name) async => _files[name];

/// `contents` null borra el archivo.
Future<void> writeDeviceFile(String name, String? contents) async {
  if (contents == null) {
    _files.remove(name);
  } else {
    _files[name] = contents;
  }
}
