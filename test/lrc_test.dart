import 'package:flutter_test/flutter_test.dart';
import 'package:swara/utils/lrc.dart';

// Unit tests for the pure LRC parser in lib/utils/lrc.dart.
// parseLrc touches no platform channels, DB, or network, so these run
// on any host without extra setup.
void main() {
  group('parseLrc', () {
    test('parses simple timestamped lines', () {
      final lines = parseLrc('[00:12.00]Hello\n[00:15.30]World');
      expect(lines.length, 2);
      expect(lines[0].timeMs, 12000);
      expect(lines[0].text, 'Hello');
      expect(lines[1].timeMs, 15300);
      expect(lines[1].text, 'World');
    });

    test('supports multiple timestamps on one line', () {
      final lines = parseLrc('[00:10.00][00:20.00]Chorus');
      expect(lines.length, 2);
      expect(lines[0].timeMs, 10000);
      expect(lines[1].timeMs, 20000);
      expect(lines[0].text, 'Chorus');
      expect(lines[1].text, 'Chorus');
    });

    test('clamps negative timestamps to zero', () {
      final lines = parseLrc('[offset:-5000]\n[00:00.50]Too early');
      expect(lines.length, 1);
      expect(lines[0].timeMs, 0);
      expect(lines[0].text, 'Too early');
    });

    test('supports centisecond fractions', () {
      final lines = parseLrc('[01:02.05]Centisecond');
      expect(lines.length, 1);
      expect(lines[0].timeMs, 1 * 60000 + 2 * 1000 + 50);
    });

    test('supports millisecond fractions', () {
      final lines = parseLrc('[01:02.123]Millisecond');
      expect(lines.length, 1);
      expect(lines[0].timeMs, 1 * 60000 + 2 * 1000 + 123);
    });

    test('supports single digit fractions and missing fractions', () {
      final lines = parseLrc('[01:02.5]Decisecond\n[01:05]No fraction');
      expect(lines.length, 2);
      expect(lines[0].timeMs, 1 * 60000 + 2 * 1000 + 500);
      expect(lines[1].timeMs, 1 * 60000 + 5 * 1000);
    });

    test('skips metadata tags', () {
      final lines = parseLrc(
        '[ar:Some Artist]\n'
        '[ti:Some Title]\n'
        '[al:Some Album]\n'
        '[length: 03:00]\n'
        '[00:10.00]Hi',
      );
      expect(lines.length, 1);
      expect(lines[0].text, 'Hi');
    });

    test('returns lines sorted by time', () {
      final lines = parseLrc('[00:30.00]Late\n[00:10.00]Early\n[00:20.00]Middle');
      expect(lines.map((l) => l.text).toList(), ['Early', 'Middle', 'Late']);
    });

    test('skips lines without timestamps and other odd lines', () {
      final lines = parseLrc(
        '\n'
        'just a comment with no timestamp\n'
        '[badtimestamp]junk\n'
        '[00:10.00]\n'
        '[00:12.00]   \n'
        '[00:15.00]Valid',
      );
      expect(lines.length, 1);
      expect(lines[0].timeMs, 15000);
      expect(lines[0].text, 'Valid');
    });
  });

  group('LRC editor helpers', () {
    test('buildLrc round trips through parseLrc', () {
      const lines = [
        LrcLine(timeMs: 12000, text: 'Hello'),
        LrcLine(timeMs: 61500, text: 'World'),
      ];
      final parsed = parseLrc(buildLrc(lines));
      expect(parsed.length, 2);
      expect(parsed[0].timeMs, 12000);
      expect(parsed[0].text, 'Hello');
      expect(parsed[1].timeMs, 61500);
      expect(parsed[1].text, 'World');
    });

    test('parseLrcTimestamp accepts the editor formats', () {
      expect(parseLrcTimestamp('00:12.34'), 12340);
      expect(parseLrcTimestamp('1:02'), 62000);
      expect(parseLrcTimestamp('01:02:5'), 62500);
      expect(parseLrcTimestamp(' 01:02.05 '), 62050);
      expect(parseLrcTimestamp('00:99.00'), isNull);
      expect(parseLrcTimestamp('abc'), isNull);
      expect(parseLrcTimestamp(''), isNull);
    });

    test('shiftLrc clamps at zero and keeps order', () {
      const lines = [
        LrcLine(timeMs: 500, text: 'a'),
        LrcLine(timeMs: 2000, text: 'b'),
      ];
      final shifted = shiftLrc(lines, -1000);
      expect(shifted[0].timeMs, 0);
      expect(shifted[1].timeMs, 1000);
      expect(shiftLrc(lines, 100)[1].timeMs, 2100);
    });

    test('activeLrcIndex finds the line at the playhead', () {
      const lines = [
        LrcLine(timeMs: 1000, text: 'a'),
        LrcLine(timeMs: 2000, text: 'b'),
        LrcLine(timeMs: 3000, text: 'c'),
      ];
      expect(activeLrcIndex(lines, 0), -1);
      expect(activeLrcIndex(lines, 999), -1);
      expect(activeLrcIndex(lines, 1000), 0);
      expect(activeLrcIndex(lines, 2500), 1);
      expect(activeLrcIndex(lines, 999999), 2);
      expect(activeLrcIndex(const [], 5000), -1);
    });

    test('replaceLrcLine updates time and text and clamps', () {
      const lines = [LrcLine(timeMs: 1000, text: 'a')];
      final updated = replaceLrcLine(lines, 0, timeMs: -50, text: 'b');
      expect(updated[0].timeMs, 0);
      expect(updated[0].text, 'b');
      // Unchanged fields stay.
      expect(replaceLrcLine(lines, 0, timeMs: 2000)[0].text, 'a');
      expect(identical(replaceLrcLine(lines, 5, timeMs: 1), lines), isTrue);
    });
  });
}
