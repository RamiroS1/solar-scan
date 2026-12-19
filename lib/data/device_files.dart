// Archivos pequeños de la app: en disco en el teléfono, en memoria en web,
// donde path_provider y dart:io no existen.
export 'device_files_io.dart'
    if (dart.library.js_interop) 'device_files_web.dart';
