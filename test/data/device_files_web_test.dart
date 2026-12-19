import 'package:flutter_test/flutter_test.dart';
import 'package:solarscan/data/device_files_web.dart' as web;

void main() {
  test('on web the files live in memory and can be cleared', () async {
    expect(await web.readDeviceFile('x.json'), isNull);
    await web.writeDeviceFile('x.json', '{"a":1}');
    expect(await web.readDeviceFile('x.json'), '{"a":1}');
    await web.writeDeviceFile('x.json', null);
    expect(await web.readDeviceFile('x.json'), isNull);
  });
}
