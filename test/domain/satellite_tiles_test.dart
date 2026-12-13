import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/domain/satellite_tiles.dart';

void main() {
  test('an empty url leaves the blank canvas', () {
    expect(SatelliteTiles.template(url: '  ', token: 'abc'), isNull);
  });

  test('a url without a token placeholder is used as written', () {
    const url = 'https://tiles.example/{z}/{x}/{y}.png';
    expect(SatelliteTiles.template(url: url, token: ''), url);
  });

  test('the token is substituted and never left in the template', () {
    expect(
      SatelliteTiles.template(
        url: 'https://tiles.example/{token}/{z}/{x}/{y}.png',
        token: 'secreto',
      ),
      'https://tiles.example/secreto/{z}/{x}/{y}.png',
    );
  });

  test('a token placeholder without a token does not build a url', () {
    expect(
      SatelliteTiles.template(
        url: 'https://tiles.example/{token}/{z}/{x}/{y}.png',
        token: ' ',
      ),
      isNull,
    );
  });
}
