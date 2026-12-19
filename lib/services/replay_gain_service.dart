import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/song.dart';
import '../utils/replay_gain.dart';
import 'db_helper.dart';

/// Reads ReplayGain track gain from a song's tags, once, and caches the
/// result (memory and database) so every later play is a map lookup.
///
/// The scan reads only the head of the file, where ID3 and Vorbis comments
/// live, so it stays cheap even for long tracks.
class ReplayGainService {
  ReplayGainService._();
  static final ReplayGainService instance = ReplayGainService._();

  static const String prefsEnabledKey = 'replayGainEnabled';

  /// How much of the file head is scanned for tags. Embedded cover art can
  /// sit before the gain frame, so this is generous on purpose.
  static const int tagScanBytes = 256 * 1024;

  bool _enabled = false;
  bool get enabled => _enabled;

  // songId -> (filePath, scan result). The path rides along because a
  // MediaStore id can be reused by a different file in the same session:
  // keying on the id alone would hand the old song's gain to the new one.
  // A null-valued entry is never stored: "scanned, no tag" is an entry
  // with hasTag false.
  final Map<int, (String, ReplayGainEntry)> _cache =
      <int, (String, ReplayGainEntry)>{};
  Future<void>? _loadFuture;

  Future<void> _ensureLoaded() => _loadFuture ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(prefsEnabledKey) ?? false;
    } catch (e) {
      debugPrint('ReplayGain preference load failed: $e');
    }
  }

  Future<void> load() => _ensureLoaded();

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsEnabledKey, value);
    } catch (e) {
      debugPrint('ReplayGain preference save failed: $e');
    }
  }

  /// Gain in dB for [song], or null when its file has no ReplayGain tag.
  /// Never throws: a failed scan just means no gain this time.
  Future<double?> gainFor(Song song) async {
    if (song.id <= 0 || song.filePath.isEmpty) return null;
    final cached = _cache[song.id];
    if (cached != null && cached.$1 == song.filePath) {
      return cached.$2.hasTag ? cached.$2.gainDb : null;
    }
    await _ensureLoaded();
    try {
      final stored = await DBHelper.instance.getReplayGain(song.id, song.filePath);
      if (stored != null) {
        _cache[song.id] = (song.filePath, stored);
        return stored.hasTag ? stored.gainDb : null;
      }
      // Disk read, string conversion and regex over 256 KB: off the UI
      // thread, because this runs on the first play of every song and
      // during crossfade setup.
      final scan = await compute(_scanReplayGain, song.filePath);
      if (!scan.ok) return null; // transient: never cache it
      final gain = scan.gain;
      final entry =
          ReplayGainEntry(hasTag: gain != null, gainDb: gain ?? 0);
      await DBHelper.instance.saveReplayGain(song.id, song.filePath, gain);
      _cache[song.id] = (song.filePath, entry);
      return gain;
    } catch (e) {
      // Unreadable file or corrupt tag: do not cache, a later play retries.
      debugPrint('ReplayGain scan failed: $e');
      return null;
    }
  }
}

/// Top-level entry for compute(): read the head of [filePath] and find the
/// ReplayGain track gain. `ok` is false on a read error, so the caller does
/// not cache "no tag" for an unreadable file.
({bool ok, double? gain}) _scanReplayGain(String filePath) {
  try {
    final bytes = <int>[];
    final handle = File(filePath).openSync();
    try {
      bytes.addAll(handle.readSync(ReplayGainService.tagScanBytes));
    } finally {
      handle.closeSync();
    }
    return (ok: true, gain: findReplayGainInBytes(bytes));
  } catch (_) {
    return (ok: false, gain: null);
  }
}
