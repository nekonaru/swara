import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the playback and database audit round. One test per finding.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('trash restore reads the list payload the trash writers store', () {
    final db = read('lib/services/db_helper.dart');
    final restore = db.substring(
        db.indexOf('Future<bool> restoreFromTrash('),
        db.indexOf('Future<void> deleteTrashEntry('));
    // Both writers store lyrics and playback as a list of rows, so the
    // restore must accept a list and not only a bare map.
    expect(restore.contains('raw is List'), isTrue);
    expect(restore.contains('for (final item in items)'), isTrue);
    final trash = db.substring(
        db.indexOf('Future<List<int>> moveSongsToTrash('),
        db.indexOf('Future<bool> restoreFromTrash('));
    expect(trash.contains('lyricsById[id] != null ? [lyricsById[id]!]'), isTrue);
    expect(trash.contains('playbackById[id] != null ? [playbackById[id]!]'),
        isTrue);
  });
}
