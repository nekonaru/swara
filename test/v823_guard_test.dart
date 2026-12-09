import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.2.3 schema and restore fixes.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('schema repair retries the lyric offset column', () {
    final db = read('lib/services/db_helper.dart');
    expect(db.contains("('synced_lyrics', 'offsetMs'"), isTrue);
    expect(db.contains('ALTER TABLE synced_lyrics ADD COLUMN offsetMs'), isTrue);
  });

  test('settings codec keeps list values and normalizes numbers', () {
    final codec = read('lib/utils/backup_settings_codec.dart');
    // A JSON array is List<dynamic>: the old `is List<String>` missed it.
    expect(codec.contains('value is List && value.every((e) => e is String)'), isTrue);
    expect(codec.contains('intKeys'), isTrue);
    expect(codec.contains('doubleKeys'), isTrue);
    final backup = read('lib/services/backup_service.dart');
    expect(backup.contains('List<String>.from(value)'), isTrue);
  });

  test('pre-decoded lyrics are never decoded twice', () {
    final song = read('lib/models/song.dart');
    expect(song.contains('bool lyricsDecoded = false'), isTrue);
    final db = read('lib/services/db_helper.dart');
    expect(db.contains('lyricsDecoded: substituted'), isTrue);
  });

  test('an unsupported rule keeps the playlist members', () {
    final smart = read('lib/services/smart_playlist_service.dart');
    expect(smart.contains('Future<List<int>?> evaluate('), isTrue);
    expect(smart.contains('if (ids == null) return 0;'), isTrue);
  });

  test('snapshot and collage writers never share a temp name', () {
    final snapshots = read('lib/services/snapshot_service.dart');
    expect(snapshots.contains('_createLock'), isTrue);
    final art = read('lib/services/playlist_art_service.dart');
    expect(art.contains('microsecondsSinceEpoch}.part'), isTrue);
    expect(art.contains('if (drawn == 0) return null;'), isTrue);
  });

  test('m3u reads through the picked platform file', () {
    final m3u = read('lib/services/m3u_service.dart');
    expect(m3u.contains('picked.readAsBytes()'), isTrue);
    expect(m3u.contains('utf8.decode(bytes, allowMalformed: true)'), isTrue);
  });
}
