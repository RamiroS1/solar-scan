import 'dart:convert';

/// Cuenta del plano. El saldo lo escribe un administrador.
/// Esta etapa no lo descuenta y no tiene precio.
class DrawingAccount {
  final String userId;
  final String email;
  final int balance;

  const DrawingAccount({
    required this.userId,
    required this.email,
    required this.balance,
  });

  bool get hasBalance => balance > 0;

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'email': email,
        'balance': balance,
      };
}

class AccountSession {
  final String accessToken;
  final String refreshToken;
  final String userId;
  final String email;
  final bool isAdmin;
  final DateTime expiresAt;

  const AccountSession({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.email,
    required this.isAdmin,
    required this.expiresAt,
  });

  bool expiresWithin(Duration margin, DateTime now) =>
      !expiresAt.isAfter(now.add(margin));

  Map<String, dynamic> toJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'userId': userId,
        'email': email,
        'isAdmin': isAdmin,
        'expiresAt': expiresAt.toUtc().toIso8601String(),
      };

  static AccountSession fromJson(Map<String, dynamic> json) {
    final expires = DateTime.tryParse(json['expiresAt'] as String? ?? '');
    final token = json['accessToken'] as String? ?? '';
    if (expires == null || token.isEmpty) {
      throw const AccountException('La sesion guardada no tiene vencimiento.');
    }
    return AccountSession(
      accessToken: token,
      refreshToken: json['refreshToken'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      email: json['email'] as String? ?? '',
      isAdmin: isDrawingAdmin(jwtPayload(token)),
      expiresAt: expires.toUtc(),
    );
  }
}

class AccountException implements Exception {
  final String message;
  const AccountException(this.message);

  @override
  String toString() => message;
}

/// El rol sale de app_metadata. user_metadata lo puede editar la persona.
bool isDrawingAdmin(Map<String, dynamic> claims) {
  final app = claims['app_metadata'];
  if (app is! Map) return false;
  return app['role'] == 'admin';
}

Map<String, dynamic> jwtPayload(String token) {
  final parts = token.split('.');
  if (parts.length < 2 || parts[1].isEmpty) {
    throw const AccountException('El token no trae datos.');
  }
  var payload = parts[1];
  final remainder = payload.length % 4;
  if (remainder > 0) payload += '=' * (4 - remainder);
  try {
    final decoded = jsonDecode(utf8.decode(base64Url.decode(payload)));
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  } on FormatException {
    throw const AccountException('El token no se puede leer.');
  }
  throw const AccountException('El token no se puede leer.');
}

DrawingAccount drawingAccountFromRow(Map<String, dynamic> row) {
  final balance = _wholeNumber(row['balance']);
  if (balance == null || balance < 0) {
    throw const AccountException('El saldo de la cuenta no es valido.');
  }
  final userId = row['user_id'] as String? ?? '';
  final email = row['email'] as String? ?? '';
  if (userId.isEmpty || email.isEmpty) {
    throw const AccountException('La cuenta no trae usuario o correo.');
  }
  return DrawingAccount(userId: userId, email: email, balance: balance);
}

int? _wholeNumber(Object? value) {
  if (value is int) return value;
  if (value is num && value == value.roundToDouble()) return value.toInt();
  return null;
}

int requireDrawingBalance(int balance) {
  if (balance < 0) {
    throw const AccountException('El saldo no puede ser negativo.');
  }
  return balance;
}

AccountSession sessionFromAuth(
  Map<String, dynamic> json, {
  required DateTime now,
}) {
  final token = json['access_token'] as String? ?? '';
  final refresh = json['refresh_token'] as String? ?? '';
  if (token.isEmpty || refresh.isEmpty) {
    throw const AccountException('La sesion no trae token.');
  }
  final claims = jwtPayload(token);
  final user = json['user'];
  final userMap = user is Map ? Map<String, dynamic>.from(user) : const {};
  final userId = (claims['sub'] as String?) ?? (userMap['id'] as String?) ?? '';
  final email =
      (userMap['email'] as String?) ?? (claims['email'] as String?) ?? '';
  if (userId.isEmpty || email.isEmpty) {
    throw const AccountException('La sesion no trae usuario.');
  }
  final expiresIn = json['expires_in'];
  final seconds = expiresIn is int ? expiresIn : 3600;
  return AccountSession(
    accessToken: token,
    refreshToken: refresh,
    userId: userId,
    email: email,
    isAdmin: isDrawingAdmin(claims),
    expiresAt: now.toUtc().add(Duration(seconds: seconds)),
  );
}
