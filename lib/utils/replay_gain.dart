import 'dart:math' as math;

/// Gain range accepted from a tag, in dB. Anything outside is treated as a
/// corrupt tag, not as a real level.
const double replayGainMinDb = -12;
const double replayGainMaxDb = 12;

/// Parse a ReplayGain value such as "+3.21 dB", "-7.50 dB" or "3,2".
/// Returns null for blank or non numeric input, and clamps to a sane range.
double? parseReplayGainDb(String? raw) {
  if (raw == null) return null;
  var text = raw.trim();
  if (text.toLowerCase().endsWith('db')) {
    text = text.substring(0, text.length - 2).trim();
  }
  text = text.replaceAll(',', '.');
  final value = double.tryParse(text);
  if (value == null || !value.isFinite) return null;
  return value.clamp(replayGainMinDb, replayGainMaxDb).toDouble();
}

/// Linear volume factor for an attenuation only gain.
///
/// A positive gain returns 1.0: the player volume is capped at 1.0, so a
/// boost is the native loudness enhancer's job, never a fake multiplier.
double replayGainMultiplier(double gainDb) {
  if (!gainDb.isFinite || gainDb >= 0) return 1.0;
  return math.pow(10, gainDb / 20).toDouble().clamp(0.0, 1.0);
}

/// Scan raw tag bytes for a REPLAYGAIN_TRACK_GAIN value.
///
/// Format agnostic on purpose: the same marker appears in ID3 TXXX frames
/// (MP3) and in Vorbis comments (FLAC, OGG, OPUS), so a byte scan covers every
/// container without a per-format parser. NUL bytes are dropped first so a
/// UTF-16 encoded frame collapses to the same text a Latin-1 one has.
double? findReplayGainInBytes(List<int> bytes) {
  if (bytes.isEmpty) return null;
  final text = String.fromCharCodes(bytes.where((b) => b != 0)).toUpperCase();
  const marker = 'REPLAYGAIN_TRACK_GAIN';
  final pattern =
      RegExp(r'[\s:=]*([+-]?\d+(?:\.\d+)?)\s*DB', caseSensitive: false);
  var index = text.indexOf(marker);
  while (index >= 0) {
    final start = index + marker.length;
    final tail = text.substring(start, math.min(text.length, start + 32));
    final match = pattern.firstMatch(tail);
    if (match != null) {
      final parsed = parseReplayGainDb(match.group(1));
      if (parsed != null) return parsed;
    }
    index = text.indexOf(marker, start);
  }
  return null;
}

/// One cached ReplayGain scan result. [hasTag] false means the file was
/// scanned and carries no ReplayGain tag, so it is not re-read on every play.
class ReplayGainEntry {
  final bool hasTag;
  final double gainDb;

  const ReplayGainEntry({required this.hasTag, required this.gainDb});
}
