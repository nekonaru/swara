import 'package:flutter_test/flutter_test.dart';
import 'package:swara/models/song.dart';
import 'package:swara/utils/bulk_scan_runner.dart';

// Behavior tests for the bulk metadata scan queue (BUG-03): a 429 must
// back off and retry the same song instead of stopping the scan, no song
// may be silently skipped, and a cancel must land during long waits.
void main() {
  Song song(int id) => Song(
        id: id,
        filePath: '/music/track$id.mp3',
        title: 'Track $id',
        artist: 'Artist',
        album: 'Album',
      );

  test('a 429 backs off and retries the same song; nothing is skipped',
      () async {
    final attempts = <int, int>{};
    final persisted = <int>[];
    var waited = Duration.zero;
    final runner = BulkScanRunner(
      enrich: (s) async {
        attempts[s.id] = (attempts[s.id] ?? 0) + 1;
        // Song 1 is limited twice then succeeds. Song 2 is always
        // limited and must be given up on, not stop the scan. Song 3 is
        // unaffected.
        if (s.id == 1) return attempts[s.id]! <= 2;
        if (s.id == 2) return true;
        return false;
      },
      isRateLimited: () => false,
      delay: (d) async => waited += d,
      onSongDone: (s) async => persisted.add(s.id),
    );

    final done = await runner.run(
      [song(1), song(2), song(3)],
      shouldCancel: () => false,
    );

    expect(done, 3,
        reason: 'every song finishes enriched or given up, none skipped');
    expect(persisted, [1, 2, 3]);
    expect(attempts[1], 3, reason: 'song 1: two 429s, then success');
    expect(attempts[2], 4,
        reason: 'song 2: initial try plus the three budgeted retries');
    expect(attempts[3], 1);
    expect(waited, const Duration(seconds: 300),
        reason: 'backoffs waited: 30+60 for song 1, 30+60+120 for song 2');
  });

  test('cancel during a backoff wait stops and starts no further song',
      () async {
    var cancel = false;
    var delayCalls = 0;
    final attempted = <int>[];
    final runner = BulkScanRunner(
      enrich: (s) async {
        attempted.add(s.id);
        return true; // always limited, so the first song enters backoff
      },
      isRateLimited: () => false,
      delay: (d) async {
        delayCalls++;
        if (delayCalls >= 3) cancel = true;
      },
    );

    final done = await runner.run(
      [song(1), song(2)],
      shouldCancel: () => cancel,
    );

    expect(done, 0, reason: 'the interrupted song never finished');
    expect(attempted, [1], reason: 'song 2 must not start after a cancel');
  });

  test('an active rate limit window is waited out before the first song',
      () async {
    var windowChecks = 0;
    var enriched = 0;
    final waitingStates = <bool>[];
    final runner = BulkScanRunner(
      enrich: (s) async {
        enriched++;
        return false;
      },
      isRateLimited: () {
        windowChecks++;
        return windowChecks <= 3;
      },
      delay: (_) async {},
      onProgress: (_, waiting) => waitingStates.add(waiting),
    );

    final done = await runner.run(
      [song(1)],
      shouldCancel: () => false,
    );

    expect(done, 1);
    expect(enriched, 1);
    expect(waitingStates.first, isTrue,
        reason: 'the UI is told the scan is waiting, not stuck');
    expect(waitingStates.last, isFalse);
  });
}
