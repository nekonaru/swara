import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.7.0 update round. One test per feature.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('per-song position is stored, restored and cleared', () {
    final db = read('lib/services/db_helper.dart');
    expect(db.contains('song_positions'), isTrue);
    // A permanent delete must not leave an orphan position row.
    final delete = db.substring(
        db.indexOf('Future<void> deleteSong('),
        db.indexOf('Future<void> saveSongPosition('));
    expect(delete.contains("delete('song_positions'"), isTrue);
    final player = read('lib/services/player_service.dart');
    expect(player.contains('getSongPosition'), isTrue);
    expect(player.contains('saveSongPosition'), isTrue);
    expect(player.contains('clearSongPosition'), isTrue);
    expect(player.contains('resumePositionMs('), isTrue);
    final settings = read('lib/screens/settings_screen.dart');
    expect(settings.contains('setRememberPosition'), isTrue);
  });
}
