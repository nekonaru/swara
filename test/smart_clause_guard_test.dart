import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for crafted smart rule values: a non finite JSON number must be
// an unsupported criterion, not a throw out of evaluate.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('numeric criterion values are finite checked before toInt', () {
    final svc = read('lib/services/smart_playlist_service.dart');
    expect('rawDays is num && rawDays.isFinite'.allMatches(svc).length, 1);
    expect(
        'rawValue is num && rawValue.isFinite'.allMatches(svc).length, 1);
  });
}
