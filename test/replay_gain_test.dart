import 'package:flutter_test/flutter_test.dart';
import 'package:swara/utils/replay_gain.dart';

void main() {
  group('parseReplayGainDb', () {
    test('parses the usual tag formats', () {
      expect(parseReplayGainDb('-7.50 dB'), -7.5);
      expect(parseReplayGainDb('+3.21 dB'), 3.21);
      expect(parseReplayGainDb('3,2'), 3.2);
      expect(parseReplayGainDb(' 1.5 dB '), 1.5);
    });

    test('rejects garbage and clamps the range', () {
      expect(parseReplayGainDb(null), isNull);
      expect(parseReplayGainDb(''), isNull);
      expect(parseReplayGainDb('loud'), isNull);
      expect(parseReplayGainDb('NaN'), isNull);
      expect(parseReplayGainDb('99 dB'), replayGainMaxDb);
      expect(parseReplayGainDb('-99 dB'), replayGainMinDb);
    });
  });

  group('replayGainMultiplier', () {
    test('attenuates only, never boosts past unity', () {
      expect(replayGainMultiplier(0), 1.0);
      expect(replayGainMultiplier(6), 1.0);
      // -6 dB is roughly half amplitude.
      expect(replayGainMultiplier(-6), closeTo(0.501, 0.01));
      expect(replayGainMultiplier(-12), closeTo(0.251, 0.01));
      expect(replayGainMultiplier(double.nan), 1.0);
    });
  });

  group('findReplayGainInBytes', () {
    List<int> ascii(String text) => text.codeUnits;

    test('finds a Vorbis comment value', () {
      final bytes = ascii('TITLE=Song\nREPLAYGAIN_TRACK_GAIN=-4.20 dB\n'
          'REPLAYGAIN_TRACK_PEAK=0.98');
      expect(findReplayGainInBytes(bytes), -4.2);
    });

    test('finds a UTF-16 encoded ID3 frame', () {
      // "REPLAYGAIN_TRACK_GAIN=+2.5 dB" as UTF-16LE with a BOM-ish prefix.
      const text = 'TXXX\u0000REPLAYGAIN_TRACK_GAIN=+2.5 dB';
      final bytes = <int>[];
      for (final unit in text.codeUnits) {
        bytes
          ..add(unit & 0xff)
          ..add((unit >> 8) & 0xff);
      }
      expect(findReplayGainInBytes(bytes), 2.5);
    });

    test('ignores the peak marker and absent tags', () {
      expect(
          findReplayGainInBytes(
              ascii('REPLAYGAIN_TRACK_PEAK=0.99 dB')),
          isNull);
      expect(findReplayGainInBytes(ascii('no tags here')), isNull);
      expect(findReplayGainInBytes(const []), isNull);
    });
  });
}
