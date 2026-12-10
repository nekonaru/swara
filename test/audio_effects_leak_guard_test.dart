import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guard for native effect leaks: every attach helper must release a
// half-created effect when setup throws after construction.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('every attach helper releases a half created effect', () {
    final kt = read(
      'android/app/src/main/kotlin/com/nikodwidharma/offline_music_player/'
      'SwaraAudioEffects.kt',
    );
    expect('var created'.allMatches(kt).length, 5);
    expect('created?.release()'.allMatches(kt).length, 5);
  });
}
