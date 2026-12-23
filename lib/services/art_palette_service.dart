import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;

import '../models/song.dart';
import 'embedded_art_service.dart';

/// Derives one ambient colour per cover art, used to tint the player
/// background to the album being played.
///
/// Decoding runs in a background isolate (a full size cover is megabytes of
/// pixels) and results are cached by file path, so skipping back and forth
/// between songs never re-decodes. Any failure returns null and the caller
/// keeps its theme colour, so a missing or corrupt cover can never break the
/// player UI.
class ArtPaletteService {
  ArtPaletteService._();
  static final ArtPaletteService instance = ArtPaletteService._();

  // Small samples are enough for an average; decoding at 24px keeps the
  // isolate work in the millisecond range.
  static const int _sampleSide = 24;
  static const int _maxCache = 256;

  // Null is cached too: a cover with no usable colour must not be decoded
  // again on every visit.
  final Map<String, int?> _cache = <String, int?>{};
  final Map<String, Future<int?>> _inFlight = <String, Future<int?>>{};

  /// The most representative vivid colour of [song]'s cover, or null when
  /// the song has no local cover or it yields no usable colour.
  Future<Color?> colorFor(Song song) async {
    final path = _artPathFor(song);
    if (path == null) return null;
    if (_cache.containsKey(path)) return _toColor(_cache[path]);
    final pending = _inFlight[path];
    if (pending != null) return _toColor(await pending);
    final future = _extract(path);
    _inFlight[path] = future;
    try {
      final value = await future;
      if (_cache.length >= _maxCache) _cache.clear();
      _cache[path] = value;
      return _toColor(value);
    } finally {
      _inFlight.remove(path);
    }
  }

  // Local art first, then art already extracted from the audio file. Both
  // are sync lookups, so asking for a colour never starts a disk probe.
  static String? _artPathFor(Song song) {
    final local = (song.albumArtPath ?? '').trim();
    if (local.isNotEmpty) return local;
    return EmbeddedArtService.instance.peekSync(song.id);
  }

  static Color? _toColor(int? argb) => argb == null ? null : Color(argb);

  static Future<int?> _extract(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      return await Isolate.run(() => _dominantArgb(bytes));
    } catch (e) {
      debugPrint('Art palette failed: $e');
      return null;
    }
  }

  /// Test hook: the pure colour decision without file or isolate work.
  @visibleForTesting
  static int? debugDominantArgb(Uint8List bytes) => _dominantArgb(bytes);

  // Hue is circular, so it is averaged as a vector weighted by how vivid
  // each pixel is. A plain RGB average turns a cover with a black
  // background into grey mud and loses the colour the album is known for.
  static int? _dominantArgb(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final small = img.copyResize(
      decoded,
      width: _sampleSide,
      height: _sampleSide,
      interpolation: img.Interpolation.average,
    );
    var x = 0.0, y = 0.0, satSum = 0.0, valSum = 0.0, weightSum = 0.0;
    for (var px = 0; px < _sampleSide; px++) {
      for (var py = 0; py < _sampleSide; py++) {
        final pixel = small.getPixel(px, py);
        final r = pixel.r / 255;
        final g = pixel.g / 255;
        final b = pixel.b / 255;
        final max = math.max(r, math.max(g, b));
        final min = math.min(r, math.min(g, b));
        final delta = max - min;
        if (delta <= 0 || max <= 0) continue;
        final sat = delta / max;
        double hue;
        if (max == r) {
          hue = ((g - b) / delta) % 6;
        } else if (max == g) {
          hue = (b - r) / delta + 2;
        } else {
          hue = (r - g) / delta + 4;
        }
        hue *= 60;
        final rad = hue * math.pi / 180;
        final weight = sat * max + 0.0001;
        x += math.cos(rad) * weight;
        y += math.sin(rad) * weight;
        satSum += sat * weight;
        valSum += max * weight;
        weightSum += weight;
      }
    }
    if (weightSum <= 0) return null;
    final sat = satSum / weightSum;
    final val = valSum / weightSum;
    // Near-grey or near-black art has no colour worth tinting with; the
    // caller falls back to the theme accent.
    if (sat < 0.12 || val < 0.12) return null;
    final hue = (math.atan2(y, x) * 180 / math.pi + 360) % 360;
    // Clamp so the wash stays pleasant at low alpha: fully saturated neon
    // and near-white pastels both read badly as a background tint.
    final rgb = _hsvToRgb(
      hue,
      sat.clamp(0.45, 0.9),
      val.clamp(0.5, 0.95),
    );
    return 0xFF000000 | (rgb.$1 << 16) | (rgb.$2 << 8) | rgb.$3;
  }

  static (int, int, int) _hsvToRgb(double h, double s, double v) {
    final c = v * s;
    final hp = (h % 360) / 60;
    final x = c * (1 - ((hp % 2) - 1).abs());
    final (double r, double g, double b) = switch (hp) {
      < 1 => (c, x, 0),
      < 2 => (x, c, 0),
      < 3 => (0, c, x),
      < 4 => (0, x, c),
      < 5 => (x, 0, c),
      _ => (c, 0, x),
    };
    final m = v - c;
    int channel(double value) => ((value + m) * 255).round().clamp(0, 255);
    return (channel(r), channel(g), channel(b));
  }
}
