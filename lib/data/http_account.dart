import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../domain/account_client.dart';
import '../domain/drawing_account.dart';

Future<AccountResponse> httpAccountSend(
  String method,
  Uri uri, {
  Map<String, String>? headers,
  String? body,
}) async {
  final request = http.Request(method, uri);
  if (headers != null) request.headers.addAll(headers);
  if (body != null) request.body = body;
  final streamed = await request.send();
  final text = await streamed.stream.bytesToString();
  return AccountResponse(streamed.statusCode, text);
}

/// La sesion queda en el telefono. No guarda la llave del proyecto.
class FileAccountSessionStore {
  Future<AccountSession?> read() async {
    final file = await _file();
    if (!await file.exists()) return null;
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map) return null;
    return AccountSession.fromJson(Map<String, dynamic>.from(decoded));
  }

  Future<void> write(AccountSession? session) async {
    final file = await _file();
    if (session == null) {
      if (await file.exists()) await file.delete();
      return;
    }
    await file.writeAsString(jsonEncode(session.toJson()));
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/account_session.json');
  }
}
