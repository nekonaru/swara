import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards the playlist detail swipe-to-remove flow.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('a cancelled or failed dismissal rebuilds the row with a new key', () {
    final screen = read('lib/screens/playlist_detail_screen.dart');
    // The Dismissible key must change on restore, otherwise the completed
    // dismiss state survives: the row stays gone and a debug build trips
    // "A dismissed Dismissible widget is still part of the tree".
    expect(
      screen.contains("key: ValueKey('pls_\${song.id}_\$_dismissEpoch')"),
      isTrue,
    );
    final remove = screen.substring(
        screen.indexOf('Future<void> _removeSong('),
        screen.indexOf('Future<void> _exportM3u('));
    // One bump for the cancel path, one for the DB failure path.
    expect('_dismissEpoch++'.allMatches(remove).length, 2);
  });
}
