import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/data/http_climate.dart';

void main() {
  // Photon responde 403 al User-Agent por defecto de Dart.
  test('outside the browser the app identifies itself', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) {
      request.response
        ..write('${request.headers.value('user-agent')}'
            '|${request.headers.value('accept')}')
        ..close();
    });

    final response = await httpClimateGet(
      Uri.parse('http://127.0.0.1:${server.port}/'),
      headers: {'Accept': 'application/json'},
    );

    expect(response.body, startsWith('SolarScan/'));
    expect(response.body, endsWith('|application/json'));
  });
}
