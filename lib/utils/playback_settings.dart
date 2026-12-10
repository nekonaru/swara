import 'dart:math' as math;

/// A resolved playback setting for one song. Every field falls back from the
/// song override to the folder default and finally to a neutral global value.
class EffectivePlaybackSettings {
  final double gainDb;
  final int skipStartMs;
  final int skipEndMs;

  const EffectivePlaybackSettings({
    this.gainDb = 0,
    this.skipStartMs = 0,
    this.skipEndMs = 0,
  });

  /// Linear volume multiplier for [gainDb] (dB -> amplitude).
  double get volumeMultiplier => math.pow(10, gainDb / 20).toDouble().clamp(0.0, 1.0);

  static double _gain(dynamic raw) {
    final v = raw is num ? raw.toDouble() : 0.0;
    if (!v.isFinite) return 0;
    // Trim only: the player volume is capped at 1.0, so a positive gain
    // could never be applied. Lifting quiet tracks is the loudness effect's
    // job; this range only pulls loud ones down.
    return v.clamp(-12.0, 0.0);
  }

  static int _ms(dynamic raw) {
    if (raw is! num) return 0;
    final v = raw.toDouble();
    // NaN and infinity throw on toInt, so guard them like _gain does.
    if (!v.isFinite || v <= 0) return 0;
    return v > 2147483647 ? 2147483647 : v.toInt();
  }

  /// Resolve per-field with song > folder > global, then clamp the skip
  /// points to at most half the track and keep a 1s playable tail.
  static EffectivePlaybackSettings resolve({
    Map<String, num>? songOverride,
    Map<String, num>? folderOverride,
    Map<String, num>? artistOverride,
    Map<String, num>? globalDefault,
    int durationMs = 0,
  }) {
    num? pick(String key) => songOverride?[key] ??
        folderOverride?[key] ??
        artistOverride?[key] ??
        globalDefault?[key];
    var gain = _gain(pick('gainDb'));
    var start = _ms(pick('skipStartMs'));
    var end = _ms(pick('skipEndMs'));
    if (durationMs > 0) {
      final half = durationMs ~/ 2;
      start = math.min(start, half);
      end = math.min(end, half);
      final tail = durationMs - 1000;
      if (tail > 0 && start + end > tail) {
        // Prefer the intro skip; trim the outro to keep playback finite.
        end = math.max(0, tail - start);
      }
    }
    return EffectivePlaybackSettings(
        gainDb: gain, skipStartMs: start, skipEndMs: end);
  }

  /// Folder path of a song, used to look up folder defaults.
  static String folderOf(String filePath) {
    final normalized = filePath.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx < 0 ? '' : normalized.substring(0, idx);
  }
}

/// Position (ms) to resume a song at, or 0 for "start from the beginning".
///
/// A save too close to the start is not worth resuming, a save inside the
/// last [tailGuardMs] would drop the listener at the end (or on a finished
/// track), and a position before the intro skip is pointless because the
/// intro is skipped anyway.
int resumePositionMs({
  required int savedMs,
  required int durationMs,
  int introSkipMs = 0,
  int minSavedMs = 3000,
  int tailGuardMs = 10000,
}) {
  if (savedMs < minSavedMs) return 0;
  if (durationMs > 0 && savedMs > durationMs - tailGuardMs) return 0;
  if (savedMs <= introSkipMs) return 0;
  return savedMs;
}
