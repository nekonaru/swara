import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:swara/services/backup_service.dart';
import 'package:swara/utils/backup_settings_codec.dart';

// Edge cases for crafted backups: jsonDecode reads 1e999 as infinity, and
// one non-finite setting must not abort the whole settings section.
void main() {
  group('decodeBackupSettings with non-finite numbers', () {
    test('a non-finite int setting is skipped, the rest survive', () {
      final raw = jsonDecode(
          '{"crossfadeSeconds": 1e999, "repeatMode": 2, "textScale": 1.25}');
      final decoded = decodeBackupSettings(raw);
      expect(decoded.containsKey('crossfadeSeconds'), isFalse,
          reason: 'toInt on infinity throws and used to abort the section');
      expect(decoded['repeatMode'], 2);
      expect(decoded['textScale'], 1.25);
    });

    test('a non-finite double setting is skipped, not stored', () {
      final raw = jsonDecode('{"playbackSpeed": 1e999, "smartShuffle": true}');
      final decoded = decodeBackupSettings(raw);
      expect(decoded.containsKey('playbackSpeed'), isFalse,
          reason: 'an infinite speed in prefs would poison playback');
      expect(decoded['smartShuffle'], isTrue);
    });

    test('finite numbers still convert to the reader types', () {
      final decoded = decodeBackupSettings({
        'crossfadeSeconds': 2.9,
        'playbackSpeed': 1,
        'notAKey': 5,
      });
      expect(decoded['crossfadeSeconds'], 2);
      expect(decoded['playbackSpeed'], 1.0);
      expect(decoded.containsKey('notAKey'), isFalse);
    });
  });

  group('verifyBackupBytes with a non-finite version', () {
    test('an infinite version counts as too new, not a throw', () async {
      final result = await BackupService.verifyBackupBytes(
          utf8.encode('{"version": 1e999, "songs": []}'));
      expect(result.songs, -1);
      expect(result.playlists, -1);
      expect(result.lyrics, -1);
    });
  });
}
