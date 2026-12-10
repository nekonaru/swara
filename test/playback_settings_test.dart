import 'package:flutter_test/flutter_test.dart';
import 'package:swara/utils/playback_settings.dart';

void main() {
  group('EffectivePlaybackSettings.resolve', () {
    test('per-field fallback song > folder > global', () {
      final s = EffectivePlaybackSettings.resolve(
        songOverride: {'gainDb': -3, 'skipStartMs': 5000},
        folderOverride: {'gainDb': -2, 'skipStartMs': 1000, 'skipEndMs': 2000},
        globalDefault: {'gainDb': -1, 'skipStartMs': 100, 'skipEndMs': 100},
        durationMs: 60000,
      );
      expect(s.gainDb, -3);
      expect(s.skipStartMs, 5000);
      expect(s.skipEndMs, 2000);
    });

    test('clamps range and keeps a one second tail', () {
      final s = EffectivePlaybackSettings.resolve(
        songOverride: {'gainDb': 99, 'skipStartMs': 90000, 'skipEndMs': 90000},
        durationMs: 100000,
      );
      // Trim only: the volume multiplier can never exceed unity, so a
      // positive gain is clamped to neutral instead of pretending to boost.
      expect(s.gainDb, 0);
      expect(s.skipStartMs, 50000);
      expect(s.skipEndMs, 49000);
      expect(s.skipStartMs + s.skipEndMs, lessThanOrEqualTo(99000));
    });

    test('corrupt values are ignored', () {
      final s = EffectivePlaybackSettings.resolve(
        songOverride: {'gainDb': double.nan, 'skipStartMs': -100},
        durationMs: 10000,
      );
      expect(s.gainDb, 0);
      expect(s.skipStartMs, 0);
    });

    test('non finite skip values are ignored instead of throwing', () {
      final s = EffectivePlaybackSettings.resolve(
        songOverride: {
          'gainDb': double.infinity,
          'skipStartMs': double.nan,
          'skipEndMs': double.infinity,
        },
        durationMs: 10000,
      );
      expect(s.gainDb, 0);
      expect(s.skipStartMs, 0);
      expect(s.skipEndMs, 0);
      final huge = EffectivePlaybackSettings.resolve(
        songOverride: {'skipStartMs': 1e30},
        durationMs: 10000,
      );
      expect(huge.skipStartMs, 5000);
    });

    test('dB to linear multiplier is bounded', () {
      expect(const EffectivePlaybackSettings(gainDb: 0).volumeMultiplier, closeTo(1, 0.001));
      expect(const EffectivePlaybackSettings(gainDb: -12).volumeMultiplier, lessThan(0.3));
      expect(const EffectivePlaybackSettings(gainDb: 6).volumeMultiplier, closeTo(1, 0.001));
    });

    test('folder path helper handles both separators', () {
      expect(EffectivePlaybackSettings.folderOf('/storage/Music/A.mp3'), '/storage/Music');
      expect(EffectivePlaybackSettings.folderOf('C:\\Music\\A.mp3'), 'C:/Music');
    });
  });

  group('resumePositionMs', () {
    test('small saves and near-end saves start from zero', () {
      expect(resumePositionMs(savedMs: 1000, durationMs: 200000), 0);
      expect(resumePositionMs(savedMs: 195000, durationMs: 200000), 0);
      // Unknown duration is still trusted beyond the tail guard.
      expect(resumePositionMs(savedMs: 195000, durationMs: 0), 195000);
    });

    test('a mid-track save resumes and must beat the intro skip', () {
      expect(resumePositionMs(savedMs: 60000, durationMs: 200000), 60000);
      expect(
          resumePositionMs(savedMs: 4000, durationMs: 200000, introSkipMs: 5000),
          0);
    });
  });
}
