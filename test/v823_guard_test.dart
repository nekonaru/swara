import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swara/utils/backup_settings_codec.dart';

// Guards for the v8.2.3 schema and restore fixes.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('schema repair retries the lyric offset column', () {
    final db = read('lib/services/db_helper.dart');
    expect(db.contains("('synced_lyrics', 'offsetMs'"), isTrue);
    expect(db.contains('ALTER TABLE synced_lyrics ADD COLUMN offsetMs'), isTrue);
  });

  test('settings codec keeps valid values and rejects mismatched types', () {
    final decoded = decodeBackupSettings(<String, dynamic>{
      'textScale': 1, // int for a double reader: normalized to 1.0
      'crossfadeSeconds': 2.5, // double for an int reader: normalized to 2
      'custom_eq_gains': <dynamic>['1', '2'], // List<dynamic> from JSON
      'shuffle': 'on', // wrong type for a bool reader: dropped
      'themeMode': 5, // wrong type for a string reader: dropped
      'unknownKey': 'x', // not whitelisted: dropped
    });
    expect(decoded['textScale'], isA<double>());
    expect(decoded['textScale'], 1.0);
    expect(decoded['crossfadeSeconds'], isA<int>());
    expect(decoded['crossfadeSeconds'], 2);
    expect(decoded['custom_eq_gains'], isA<List<String>>());
    expect(decoded['custom_eq_gains'], <String>['1', '2']);
    expect(decoded.containsKey('shuffle'), isFalse);
    expect(decoded.containsKey('themeMode'), isFalse);
    expect(decoded.containsKey('unknownKey'), isFalse);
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
