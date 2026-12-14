import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/account_client.dart';
import 'package:solarscan/domain/drawing_account.dart';

const _user = '11111111-1111-1111-1111-111111111111';
final _now = DateTime.utc(2026, 12, 13, 12);

String _jwt(Map<String, dynamic> claims) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'none'})}.${part(claims)}.x';
}

String _token({bool admin = false, bool userMetaAdmin = false}) => _jwt({
      'sub': _user,
      'email': 'ana@example.com',
      'app_metadata': admin ? {'role': 'admin'} : <String, dynamic>{},
      'user_metadata': userMetaAdmin ? {'role': 'admin'} : <String, dynamic>{},
    });

Map<String, dynamic> _authBody({bool admin = false}) => {
      'access_token': _token(admin: admin),
      'refresh_token': 'refresh',
      'expires_in': 3600,
      'user': {'id': _user, 'email': 'ana@example.com'},
    };

void main() {
  test('el rol de administrador no sale de user_metadata', () {
    final claims = jwtPayload(_token(userMetaAdmin: true));
    expect(isDrawingAdmin(claims), isFalse);
    expect(isDrawingAdmin(jwtPayload(_token(admin: true))), isTrue);
  });

  test('la sesion guardada no se convierte en administrador', () {
    final session = sessionFromAuth(_authBody(), now: _now);
    final tampered = session.toJson()..['isAdmin'] = true;
    final restored = AccountSession.fromJson(tampered);

    expect(session.isAdmin, isFalse);
    expect(restored.isAdmin, isFalse);
    expect(restored.expiresAt, session.expiresAt);
  });

  test('saldo cero no abre el plano y un saldo positivo si', () {
    const empty = DrawingAccount(userId: _user, email: 'a@b.c', balance: 0);
    const paid = DrawingAccount(userId: _user, email: 'a@b.c', balance: 2);

    expect(empty.hasBalance, isFalse);
    expect(paid.hasBalance, isTrue);
    expect(
      () => requireDrawingBalance(-1),
      throwsA(isA<AccountException>()),
    );
  });

  test('entrar devuelve la sesion y confirmar correo no', () async {
    final fake = _Fake([
      AccountResponse(200, jsonEncode(_authBody())),
      const AccountResponse(200, '{"id":"$_user","email":"ana@example.com"}'),
    ]);
    final client = _client(fake);

    final session = await client.signIn('ana@example.com', 'secreta');
    final pending = await client.signUp('ana@example.com', 'secreta');

    expect(session?.email, 'ana@example.com');
    expect(session?.isAdmin, isFalse);
    expect(pending, isNull);
  });

  test('la cuenta nueva queda en saldo cero', () async {
    final fake = _Fake([
      const AccountResponse(200, '[]'),
      const AccountResponse(201, ''),
      AccountResponse(
        200,
        jsonEncode([
          {'user_id': _user, 'email': 'ana@example.com', 'balance': 0},
        ]),
      ),
    ]);
    final client = _client(fake);
    final session = sessionFromAuth(_authBody(), now: _now);

    final account = await client.openAccount(session);

    expect(account.hasBalance, isFalse);
    expect(fake.calls[1], contains('POST'));
    expect(fake.bodies[1], contains('"balance":0'));
  });

  test('quien no es administrador no llama a cambiar el saldo', () async {
    final fake = _Fake([]);
    final client = _client(fake);
    final session = sessionFromAuth(_authBody(), now: _now);

    expect(
      () => client.setBalance(session, _user, 3),
      throwsA(isA<AccountException>()),
    );
    expect(fake.calls, isEmpty);
  });

  test('el administrador actualiza el saldo sin un precio', () async {
    final fake = _Fake([
      AccountResponse(
        200,
        jsonEncode([
          {'user_id': _user, 'email': 'ana@example.com', 'balance': 4},
        ]),
      ),
    ]);
    final client = _client(fake);
    final session = sessionFromAuth(_authBody(admin: true), now: _now);

    final updated = await client.setBalance(session, _user, 4);

    expect(updated.balance, 4);
    expect(fake.bodies.single, '{"balance":4}');
    expect(fake.bodies.single, isNot(contains('precio')));
  });
}

AccountClient _client(_Fake fake) => AccountClient(
      baseUrl: 'https://example.supabase.co',
      apiKey: 'anon',
      send: fake.send,
      now: () => _now,
    );

class _Fake {
  _Fake(this._script);

  final List<AccountResponse> _script;
  final calls = <String>[];
  final bodies = <String?>[];

  Future<AccountResponse> send(
    String method,
    Uri uri, {
    Map<String, String>? headers,
    String? body,
  }) async {
    calls.add('$method ${uri.path}');
    bodies.add(body);
    return _script.removeAt(0);
  }
}
