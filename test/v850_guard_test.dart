import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.5.0 per-song statistics.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('the stats query uses the indexed columns', () {
    final db = read('lib/services/db_helper.dart');
    final stats = db.substring(
        db.indexOf('getSongListeningStats('),
        db.indexOf('// ---------- Labels (v17) ----------'));
    expect(stats.contains('FROM listening_entries WHERE songId = ?'), isTrue);
    expect(stats.contains('timestamp >='), isTrue);
    expect(stats.contains('GROUP BY day'), isTrue);
  });

  test('the song sheet opens stats without blocking', () {
    final options = read('lib/utils/song_options.dart');
    expect(options.contains('getSongListeningStats(song.id)'), isTrue);
    expect(options.contains('songStatsDaily'), isTrue);
    // Rows are drawn as a plain bar row, no chart dependency.
    expect(options.contains('crossAxisAlignment: CrossAxisAlignment.end'),
        isTrue);
  });
}
