import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/data/http_account.dart';
import 'package:solarscan/data/http_climate.dart';
import 'package:solarscan/domain/climate_client.dart';
import 'package:solarscan/domain/drawing_account.dart';
import 'package:solarscan/domain/solar_site.dart';

const _channel = MethodChannel('plugins.flutter.io/path_provider');

const _site = SolarSiteProfile(
  latitude: 4.61,
  longitude: -74.08,
  regionLabel: 'Bogotá',
  ghi: [4.5, 4.6, 4.4, 4.2, 4.1, 4.3, 4.6, 4.7, 4.5, 4.2, 4.1, 4.3],
  temp: [14, 14, 15, 15, 15, 14, 14, 14, 14, 14, 14, 14],
  source: 'test',
);

final _session = AccountSession(
  accessToken: 'h.${base64Url.encode(utf8.encode('{"sub":"u"}'))}.s',
  refreshToken: 'r',
  userId: 'u',
  email: 'e@test.local',
  isAdmin: false,
  expiresAt: DateTime.utc(2030),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  group('without a path_provider implementation (web)', () {
    setUp(() => messenger.setMockMethodCallHandler(_channel, null));

    test('the irradiance cache loads and saves without throwing', () async {
      final store = FileClimateCacheStore();
      final cache = ClimateCache()..put(_site);
      await store.save(cache);
      await store.load(ClimateCache());
    });

    test('the account session reads and writes without throwing', () async {
      final store = FileAccountSessionStore();
      await store.write(_session);
      expect(await store.read(), anyOf(isNull, isA<AccountSession>()));
      await store.write(null);
    });
  });

  group('with a support directory (Android)', () {
    late Directory dir;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('solarscan_store');
      messenger.setMockMethodCallHandler(_channel, (call) async => dir.path);
    });
    tearDown(() async {
      messenger.setMockMethodCallHandler(_channel, null);
      await dir.delete(recursive: true);
    });

    test('the irradiance cache survives a round trip on disk', () async {
      await FileClimateCacheStore().save(ClimateCache()..put(_site));
      final restored = ClimateCache();
      await FileClimateCacheStore().load(restored);
      expect(restored.get(4.61, -74.08)?.ghi, _site.ghi);
      expect(File('${dir.path}/irradiance_cache.json').existsSync(), isTrue);
    });

    test('the account session survives a round trip and can be cleared',
        () async {
      final store = FileAccountSessionStore();
      await store.write(_session);
      expect((await store.read())?.email, 'e@test.local');
      await store.write(null);
      expect(await store.read(), isNull);
    });
  });
}
