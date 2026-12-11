import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guard for API 26/27: Context.mainExecutor was added in API 28 while the
// app supports API 26, so posting results must go through a main looper
// Handler instead.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('file rename posts results without the API 28 mainExecutor', () {
    final kt = read(
      'android/app/src/main/kotlin/com/nikodwidharma/offline_music_player/'
      'SwaraFileRename.kt',
    );
    expect(kt.contains('mainExecutor'), isFalse);
    expect(kt.contains('Looper.getMainLooper()'), isTrue);
    expect(kt.contains('postToMain'), isTrue);
    // The consent executors capture the context up front instead of a
    // force unwrap that races engine detach, and provider failures answer
    // the Dart future instead of stranding it.
    expect(kt.contains('context!!'), isFalse);
    expect(kt.contains('val tagsContext = context'), isTrue);
    expect(kt.contains('MediaStore lookup failed'), isTrue);
  });

  test('every media rescan is guarded so it cannot strand the result', () {
    final kt = read(
      'android/app/src/main/kotlin/com/nikodwidharma/offline_music_player/'
      'SwaraFileRename.kt',
    );
    final scans =
        RegExp('MediaScannerConnection\\.scanFile\\(').allMatches(kt).length;
    expect(scans, 4);
    expect(
      RegExp('rescan is best effort').allMatches(kt).length,
      scans,
      reason: 'an unguarded rescan failure must not fail a finished write',
    );
  });
}
