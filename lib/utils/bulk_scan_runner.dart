import '../models/song.dart';

/// Enriches one song. Returns true when the server rate limited the call.
typedef BulkEnrichFn = Future<bool> Function(Song song);

/// Waits for [duration]. Injectable so tests can pass instantly.
typedef BulkDelayFn = Future<void> Function(Duration duration);

/// Called after a song is finished (enriched, or given up on after the
/// retry budget) so the caller can persist its fields.
typedef BulkSongDoneFn = Future<void> Function(Song song);

/// Called with the finished count and whether the runner is currently
/// waiting out a server backoff, so the UI can show both states.
typedef BulkProgressFn = void Function(int done, bool waiting);

/// Sequential queue behind the bulk metadata scan.
///
/// Songs run one at a time instead of in parallel batches, so the caller
/// (plus the pacing inside MetadataService) never bursts the iTunes limit
/// the way five parallel calls did. A rate limited song is retried after
/// an escalating backoff (30s, then 60s, then 120s) and only given up on
/// after that budget, keeping metadataScanned false for a later scan.
/// Every wait runs in short slices and rechecks [run]'s cancel flag, so
/// stopping stays responsive even in the middle of a 120 second backoff.
/// Cache hits never reach the wait paths: the service answers those
/// without a network call, so they need no pacing either.
class BulkScanRunner {
  BulkScanRunner({
    required BulkEnrichFn enrich,
    required bool Function() isRateLimited,
    BulkDelayFn? delay,
    BulkSongDoneFn? onSongDone,
    BulkProgressFn? onProgress,
  })  : _enrich = enrich,
        _isRateLimited = isRateLimited,
        _delay = delay ?? Future<void>.delayed,
        _onSongDone = onSongDone,
        _onProgress = onProgress;

  final BulkEnrichFn _enrich;
  final bool Function() _isRateLimited;
  final BulkDelayFn _delay;
  final BulkSongDoneFn? _onSongDone;
  final BulkProgressFn? _onProgress;

  /// Backoff waited before retry 1, 2 and 3 of the same song.
  static const List<Duration> backoffs = [
    Duration(seconds: 30),
    Duration(seconds: 60),
    Duration(seconds: 120),
  ];

  /// Slice length for cancellable waits. Short enough that a stop tap
  /// lands almost at once, long enough that healthy scans do not spin.
  static const Duration _waitSlice = Duration(milliseconds: 250);

  int _done = 0;

  /// Runs [targets] in order and returns how many finished (enriched or
  /// given up on). A cancel during a backoff wait returns at once with
  /// the current song unfinished, mirroring the old batch boundary stop.
  Future<int> run(List<Song> targets,
      {required bool Function() shouldCancel}) async {
    _done = 0;
    for (final song in targets) {
      if (shouldCancel()) break;
      if (!await _waitOutRateLimit(shouldCancel)) break;
      var retries = 0;
      while (true) {
        final limited = await _enrich(song);
        if (!limited) break;
        if (retries >= backoffs.length) break;
        final waited = await _waitOrCancel(backoffs[retries], shouldCancel);
        retries++;
        if (!waited) return _done;
      }
      await _onSongDone?.call(song);
      _done++;
      _onProgress?.call(_done, false);
    }
    return _done;
  }

  /// Waits until any already active server backoff window has ended.
  /// Returns false when cancelled during the wait.
  Future<bool> _waitOutRateLimit(bool Function() shouldCancel) async {
    if (!_isRateLimited()) return true;
    _onProgress?.call(_done, true);
    while (_isRateLimited()) {
      if (shouldCancel()) return false;
      await _delay(_waitSlice);
    }
    _onProgress?.call(_done, false);
    return true;
  }

  /// Waits [duration] in slices, rechecking the cancel flag between
  /// slices. Returns false when cancelled before the wait completed.
  Future<bool> _waitOrCancel(
      Duration duration, bool Function() shouldCancel) async {
    _onProgress?.call(_done, true);
    var remaining = duration;
    while (remaining > Duration.zero) {
      if (shouldCancel()) return false;
      final step = remaining < _waitSlice ? remaining : _waitSlice;
      await _delay(step);
      remaining -= step;
    }
    _onProgress?.call(_done, false);
    return true;
  }
}
