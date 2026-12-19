import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/account_client.dart';
import '../domain/drawing_account.dart';
import 'device_files.dart';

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
/// En web queda en memoria.
class FileAccountSessionStore {
  static const _name = 'account_session.json';

  Future<AccountSession?> read() async {
    final text = await readDeviceFile(_name);
    if (text == null) return null;
    final decoded = jsonDecode(text);
    if (decoded is! Map) return null;
    return AccountSession.fromJson(Map<String, dynamic>.from(decoded));
  }

  Future<void> write(AccountSession? session) => writeDeviceFile(
      _name, session == null ? null : jsonEncode(session.toJson()));
}
