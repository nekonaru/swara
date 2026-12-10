// Pure LRC (synced lyrics) parser, no Flutter or DB dependencies.
//
// Supported line shape: one or more `[mm:ss.xx]text` timestamps followed
// by the lyric text. Fractions may use `.` or `:` and carry 1 to 3 digits
// (decisecond, centisecond, or millisecond). Metadata tags such as
// `[ar:]`, `[ti:]`, `[al:]`, or `[length:]` carry no timing info and are
// skipped, as are lines without any timestamp or without lyric text.
// An `[offset:N]` tag shifts every timestamp by N milliseconds.

/// One synced lyric line: display [text] starting at [timeMs].
class LrcLine {
  final int timeMs;
  final String text;

  const LrcLine({required this.timeMs, required this.text});
}

/// Timestamps like `[mm:ss.xx]`; the fraction part is optional.
final RegExp _lrcTimestamp =
    RegExp(r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]');

/// Metadata tags such as `[ar:artist]` or `[length: 03:45]`.
final RegExp _lrcMetaTag = RegExp(
  r'^\s*\[(ar|ti|al|au|by|length|offset|re|ve)\s*:',
  caseSensitive: false,
);

/// Timing offset tag such as `[offset:+500]` or `[offset: -300]`.
/// Optional spaces and an optional sign are accepted.
final RegExp _lrcOffsetTag = RegExp(
  r'^\s*\[offset\s*:\s*([+-]?\d+)\s*\]',
  caseSensitive: false,
);

/// Read the global timing shift declared by an `[offset:N]` tag.
///
/// Returns the shift in milliseconds, or null when no such tag exists.
/// Per the LRC convention a positive value means the lyrics should appear
/// later than the raw timestamps, so it is added to every timestamp.
/// When several tags are present the first one wins.
int? parseLrcOffsetMs(List<String> lines) {
  for (final rawLine in lines) {
    final m = _lrcOffsetTag.firstMatch(rawLine.trim());
    if (m != null) {
      final value = int.tryParse(m.group(1)!);
      if (value != null) return value;
    }
  }
  return null;
}

/// Parse raw LRC text into time ordered [LrcLine] entries.
///
/// A line with several timestamps yields one entry per timestamp sharing
/// the same text. Tag lines, timestamp-free lines, and lines with empty
/// text are skipped. An `[offset:N]` tag (see [parseLrcOffsetMs]) is applied
/// to every timestamp; files without that tag are unaffected.
/// The result is sorted by [LrcLine.timeMs].
List<LrcLine> parseLrc(String raw) {
  final rawLines = raw.split('\n');
  final offsetMs = parseLrcOffsetMs(rawLines) ?? 0;
  final lines = <LrcLine>[];
  for (final rawLine in rawLines) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (_lrcMetaTag.hasMatch(line)) continue;
    final matches = _lrcTimestamp.allMatches(line).toList();
    if (matches.isEmpty) continue;
    final text = line.replaceAll(_lrcTimestamp, '').trim();
    if (text.isEmpty) continue;
    for (final m in matches) {
      final minutes = int.parse(m.group(1)!);
      final seconds = int.parse(m.group(2)!);
      var millis = 0;
      final frac = m.group(3);
      if (frac != null) {
        // Normalize 1-3 digit fractions to milliseconds.
        millis = int.parse('${frac}000'.substring(0, 3));
      }
      lines.add(LrcLine(
        // A large negative file offset can push the first line before 0;
        // downstream binary search assumes non-negative timestamps.
        timeMs: (minutes * 60000 + seconds * 1000 + millis + offsetMs)
            .clamp(0, 1 << 30),
        text: text,
      ));
    }
  }
  lines.sort((a, b) => a.timeMs.compareTo(b.timeMs));
  return lines;
}

/// Serialize [lines] back to LRC text (`[mm:ss.cc]text`), one entry per line.
/// The inverse of [parseLrc] for the timestamp and text fields.
String buildLrc(List<LrcLine> lines) {
  String two(int n) => n.toString().padLeft(2, '0');
  final buffer = StringBuffer();
  for (final line in lines) {
    final minutes = line.timeMs ~/ 60000;
    final seconds = (line.timeMs ~/ 1000) % 60;
    final centis = (line.timeMs % 1000) ~/ 10;
    buffer.writeln(
        '[${two(minutes)}:${two(seconds)}.${two(centis)}]${line.text}');
  }
  return buffer.toString();
}

/// Parse a bare `mm:ss.xx` (or `m:ss`, or `mm:ss:xx`) timestamp to
/// milliseconds. Used by the editor when a time is typed by hand.
int? parseLrcTimestamp(String raw) {
  final match = RegExp(r'^\s*(\d{1,3}):(\d{1,2})(?:[.,:](\d{1,3}))?\s*$')
      .firstMatch(raw);
  if (match == null) return null;
  final minutes = int.parse(match.group(1)!);
  final seconds = int.parse(match.group(2)!);
  if (seconds > 59) return null;
  final frac = match.group(3);
  final millis = frac == null ? 0 : int.parse('${frac}000'.substring(0, 3));
  return minutes * 60000 + seconds * 1000 + millis;
}

/// Shift every timestamp by [deltaMs], clamped at zero. Order is kept even
/// when a clamp makes two lines share a timestamp, which is legal LRC.
List<LrcLine> shiftLrc(List<LrcLine> lines, int deltaMs) => [
      for (final line in lines)
        LrcLine(
          timeMs: (line.timeMs + deltaMs).clamp(0, 1 << 30),
          text: line.text,
        ),
    ];

/// Index of the line active at [positionMs]: the last line at or before it,
/// or -1 before the first timestamp. [lines] must be sorted by time.
int activeLrcIndex(List<LrcLine> lines, int positionMs) {
  var low = 0;
  var high = lines.length - 1;
  var result = -1;
  while (low <= high) {
    final mid = (low + high) >> 1;
    if (lines[mid].timeMs <= positionMs) {
      result = mid;
      low = mid + 1;
    } else {
      high = mid - 1;
    }
  }
  return result;
}

/// Replace one line's timestamp (and optionally its text), returning a new
/// list. Out of range indices return the list unchanged.
List<LrcLine> replaceLrcLine(
  List<LrcLine> lines,
  int index, {
  int? timeMs,
  String? text,
}) {
  if (index < 0 || index >= lines.length) return lines;
  final out = List<LrcLine>.of(lines);
  out[index] = LrcLine(
    timeMs: (timeMs ?? out[index].timeMs).clamp(0, 1 << 30),
    text: text ?? out[index].text,
  );
  return out;
}
