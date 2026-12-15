import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/account_client.dart';
import 'package:solarscan/domain/drawing_account.dart';
import 'package:solarscan/domain/proposal_share.dart';
import 'package:solarscan/domain/proposal_signature.dart';

void main() {
  // PNG 1x1 transparente.
  final tinyPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  );

  test('acepta nombre y png, y guarda la hora', () {
    final signedAt = DateTime.utc(2026, 12, 15, 16, 30);
    final signature = ProposalSignature.parse(
      signerName: '  Ana Lopez  ',
      pngBase64: base64Encode(tinyPng),
      signedAt: signedAt,
    );

    expect(signature.signerName, 'Ana Lopez');
    expect(signature.signedAt, signedAt);
    expect(signature.pngBytes, tinyPng);
    expect(signature.isApproved, isTrue);
  });

  test('rechaza nombre vacio o firma vacia', () {
    expect(
      () => ProposalSignature.parse(
        signerName: '  ',
        pngBase64: base64Encode(tinyPng),
        signedAt: DateTime.utc(2026, 12, 15),
      ),
      throwsA(isA<AccountException>()),
    );
    expect(
      () => ProposalSignature.parse(
        signerName: 'Ana',
        pngBase64: '',
        signedAt: DateTime.utc(2026, 12, 15),
      ),
      throwsA(isA<AccountException>()),
    );
  });

  test('rechaza un png demasiado grande', () {
    final huge = Uint8List(ProposalSignature.maxPngBytes + 1);
    expect(
      () => ProposalSignature.parse(
        signerName: 'Ana',
        pngBase64: base64Encode(huge),
        signedAt: DateTime.utc(2026, 12, 15),
      ),
      throwsA(isA<AccountException>()),
    );
  });

  test('fromJson redondea el estado aprobado', () {
    final signature = ProposalSignature.fromJson({
      'status': 'approved',
      'signerName': 'Ana',
      'signedAt': '2026-12-15T16:30:00.000Z',
      'signaturePng': base64Encode(tinyPng),
    });
    expect(signature?.isApproved, isTrue);
    expect(signature?.signerName, 'Ana');
    expect(ProposalSignature.fromJson({'status': 'sent'}), isNull);
  });

  test('submitFirma manda el POST y fetchStatus lee el aprobado', () async {
    final calls = <String>[];
    final client = ProposalShareClient(
      baseUrl: 'https://example.supabase.co',
      apiKey: 'anon',
      send: (method, uri, {headers, body}) async {
        calls.add('$method ${uri.path} ${uri.query}');
        if (method == 'POST') {
          expect(body, contains('"signerName":"Ana Lopez"'));
          expect(body, contains('"signaturePng"'));
          return const AccountResponse(200, '{"status":"approved"}');
        }
        return AccountResponse(
          200,
          jsonEncode({
            'status': 'approved',
            'signerName': 'Ana Lopez',
            'signedAt': '2026-12-15T16:30:00.000Z',
            'signaturePng': base64Encode(tinyPng),
          }),
        );
      },
    );

    await client.submitSignature(
      token: 'tok-1',
      signerName: 'Ana Lopez',
      pngBytes: tinyPng,
    );
    final status = await client.fetchSignature(token: 'tok-1');
    expect(status?.isApproved, isTrue);
    expect(calls, [
      'POST /functions/v1/proposal-share t=tok-1',
      'GET /functions/v1/proposal-share t=tok-1&format=json',
    ]);
  });
}
