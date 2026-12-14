import 'dart:convert';

import 'drawing_account.dart';

class AccountResponse {
  final int status;
  final String body;
  const AccountResponse(this.status, this.body);
}

typedef AccountSend = Future<AccountResponse> Function(
  String method,
  Uri uri, {
  Map<String, String>? headers,
  String? body,
});

/// Auth y saldo por HTTP. La fila la protege la base; aqui no hay precio.
class AccountClient {
  AccountClient({
    required this.baseUrl,
    required this.apiKey,
    required this.send,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  /// Se llama si el token se renueva a mitad de una consulta.
  void Function(AccountSession session)? onSession;

  static const urlFromEnv = String.fromEnvironment('SUPABASE_URL');
  static const keyFromEnv = String.fromEnvironment('SUPABASE_ANON_KEY');

  final String baseUrl;
  final String apiKey;
  final AccountSend send;
  final DateTime Function() now;

  bool get isConfigured => baseUrl.isNotEmpty && apiKey.isNotEmpty;

  Future<AccountSession?> signIn(String email, String password) =>
      _password('token?grant_type=password', email, password);

  /// Null si el proyecto pide confirmar el correo antes de entrar.
  Future<AccountSession?> signUp(String email, String password) =>
      _password('signup', email, password);

  Future<AccountSession> refresh(AccountSession session) async {
    final json = await _auth('token?grant_type=refresh_token', {
      'refresh_token': session.refreshToken,
    });
    if (json['access_token'] == null) {
      throw const AccountException('La sesion vencio.');
    }
    return sessionFromAuth(json, now: now());
  }

  Future<DrawingAccount> openAccount(AccountSession session) async {
    final current = await _ready(session);
    final existing = await _rows(current);
    final own = existing.where((row) => row.userId == current.userId).toList();
    if (own.isNotEmpty) return own.single;
    await _send(
      'POST',
      _rest('drawing_accounts'),
      current,
      body: {
        'user_id': current.userId,
        'email': current.email,
        'balance': 0,
      },
      prefer: 'return=minimal',
    );
    final created = await _rows(current);
    final mine = created.where((row) => row.userId == current.userId).toList();
    if (mine.isEmpty) {
      throw const AccountException('No se pudo abrir la cuenta.');
    }
    return mine.single;
  }

  Future<List<DrawingAccount>> listAccounts(AccountSession session) async {
    if (!session.isAdmin) {
      throw const AccountException('Solo un administrador ve las cuentas.');
    }
    return _rows(await _ready(session));
  }

  Future<DrawingAccount> setBalance(
    AccountSession session,
    String userId,
    int balance,
  ) async {
    if (!session.isAdmin) {
      throw const AccountException('Solo un administrador activa el saldo.');
    }
    requireDrawingBalance(balance);
    final current = await _ready(session);
    final json = await _send(
      'PATCH',
      _rest('drawing_accounts').replace(
        queryParameters: {'user_id': 'eq.$userId', 'select': '*'},
      ),
      current,
      body: {'balance': balance},
      prefer: 'return=representation',
    );
    if (json is! List || json.isEmpty || json.first is! Map) {
      throw const AccountException('No se actualizo el saldo.');
    }
    return drawingAccountFromRow(Map<String, dynamic>.from(json.first as Map));
  }

  Future<AccountSession?> _password(
      String path, String email, String password) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty || password.isEmpty) {
      throw const AccountException('Escribe el correo y la clave.');
    }
    final json = await _auth(path, {
      'email': trimmed,
      'password': password,
    });
    if (json['access_token'] == null) return null;
    return sessionFromAuth(json, now: now());
  }

  Future<Map<String, dynamic>> _auth(
    String path,
    Map<String, dynamic> body,
  ) async {
    _configured();
    final response = await send(
      'POST',
      _url('auth/v1/$path'),
      headers: {
        'apikey': apiKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    );
    final decoded = _decode(response);
    if (response.status >= 400) {
      throw AccountException(_message(decoded, response.status));
    }
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    throw const AccountException('Respuesta ilegible');
  }

  Future<AccountSession> _ready(AccountSession session) async {
    if (!session.expiresWithin(const Duration(seconds: 30), now())) {
      return session;
    }
    final next = await refresh(session);
    onSession?.call(next);
    return next;
  }

  Future<List<DrawingAccount>> _rows(AccountSession session) async {
    final json = await _send(
      'GET',
      _rest('drawing_accounts').replace(queryParameters: {
        'select': 'user_id,email,balance',
        'order': 'email.asc',
      }),
      session,
    );
    if (json is! List) throw const AccountException('Respuesta ilegible');
    return [
      for (final row in json)
        if (row is Map) drawingAccountFromRow(Map<String, dynamic>.from(row)),
    ];
  }

  Future<Object?> _send(
    String method,
    Uri uri,
    AccountSession session, {
    Map<String, dynamic>? body,
    String? prefer,
  }) async {
    _configured();
    final response = await send(
      method,
      uri,
      headers: {
        'apikey': apiKey,
        'Authorization': 'Bearer ${session.accessToken}',
        'Accept': 'application/json',
        if (prefer != null) 'Prefer': prefer,
        if (body != null) 'Content-Type': 'application/json',
      },
      body: body == null ? null : jsonEncode(body),
    );
    if (response.status >= 400) {
      throw AccountException(_message(_decode(response), response.status));
    }
    if (response.body.isEmpty) return null;
    return _decode(response);
  }

  void _configured() {
    if (!isConfigured) {
      throw const AccountException(
        'Falta SUPABASE_URL o SUPABASE_ANON_KEY',
      );
    }
  }

  Uri _url(String path) {
    final root = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$root/$path');
  }

  Uri _rest(String table) => _url('rest/v1/$table');

  Object? _decode(AccountResponse response) {
    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw const AccountException('Respuesta ilegible');
    }
  }

  String _message(Object? decoded, int status) {
    if (decoded is Map) {
      final text = decoded['error_description'] ??
          decoded['msg'] ??
          decoded['message'] ??
          decoded['error'];
      if (text != null && text.toString().isNotEmpty) return text.toString();
    }
    return 'Error $status';
  }
}
