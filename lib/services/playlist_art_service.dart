import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/song.dart';

// Automatic playlist cover art built as a small collage.
//
// Picks up to 4 songs that have a local cover file in [Song.albumArtPath],
// composes a 400x400 grid, and stores it under the app documents directory
// as playlist_art_<id>.jpg. All failures return null and never throw, so
// callers can always fall back to their own placeholder art.
//
// The decode and resize run in a background isolate. A 2000x2000 cover
// decodes to roughly 16 MB of pixels, and doing that for four images on the
// UI isolate froze the app for seconds whenever a playlist changed.
class PlaylistArtService {
  PlaylistArtService._();

  static const int artSize = 400;
  static const int cellSize = 200;
  static const int maxSources = 4;

  // Content fingerprint per playlist: which songs and which covers went into
  // the stored collage. The old guard compared the song COUNT only, so
  // removing one song and adding another kept the stale collage forever.
  static final Map<int, String> _builtFingerprints = <int, String>{};

  static String? _docsPath;

  /// Test hook: point art storage at [path] and drop every cached
  /// resolution, so a test can seed a real collage file on disk.
  @visibleForTesting
  static void debugSetDocsPath(String? path) {
    _docsPath = path;
    _builtFingerprints.clear();
    _existingArtCache.clear();
    _inFlightBuilds.clear();
    _inFlightByPlaylist.clear();
    debugComposeCount = 0;
  }

  /// Test hook: how many collages actually reached the compose isolate
  /// since the last [debugSetDocsPath] reset. Two concurrent builds for
  /// the same playlist and songs must compose once, not twice.
  @visibleForTesting
  static int debugComposeCount = 0;

  // Builds currently running, by playlist and content fingerprint, and
  // the latest build per playlist. The collections screen schedules a
  // rebuild for every smart playlist on a library change while the
  // detail screen schedules the same playlist again when it opens, and
  // without this both compose the same collage in two isolates and
  // rename over each other.
  static final Map<String, Future<File?>> _inFlightBuilds =
      <String, Future<File?>>{};
  static final Map<int, Future<File?>> _inFlightByPlaylist =
      <int, Future<File?>>{};

  /// Stable fingerprint of the songs and the covers they contribute.
  static String fingerprintOf(List<Song> songs) {
    final parts = <String>[];
    for (final s in songs) {
      final art = s.albumArtPath;
      if (art == null || art.isEmpty) continue;
      parts.add('${s.id}@$art');
      if (parts.length >= maxSources) break;
    }
    if (parts.isEmpty) return 'empty';
    parts.sort();
    return parts.join(',');
  }

  static String _fileName(int playlistId) => 'playlist_art_$playlistId.jpg';

  // A user-chosen cover lives beside the collage and always wins over it.
  static String _manualFileName(int playlistId) =>
      'playlist_art_${playlistId}_manual.jpg';

  static Future<Directory?> _artDir() async {
    try {
      var base = _docsPath;
      if (base == null) {
        final docs = await getApplicationDocumentsDirectory();
        base = docs.path;
        _docsPath = base;
      }
      final dir = Directory(p.join(base, 'playlist_art'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  // File location for a playlist cover, or null when none is cached.
  // Read only, never builds. Used by UI tiles and headers.
  // The resolution is memoized per playlist id so a list rebuilt on every
  // notification does not stat the disk on every frame; buildPlaylistArt and
  // clearPlaylistArt keep this cache in sync with the file system.
  static final Map<int, File?> _existingArtCache = <int, File?>{};

  static Future<File?> existingArt(int playlistId,
      {bool forceRefresh = false}) async {
    if (!forceRefresh && _existingArtCache.containsKey(playlistId)) {
      return _existingArtCache[playlistId];
    }
    try {
      // A forced re-resolve is usually the caller reacting to a finished
      // build. If that build is still running (the user backed out of the
      // detail screen before its collage compose finished), wait for it
      // instead of caching the stale pre-build answer: nothing would
      // bump the caller again when the build lands.
      if (forceRefresh) {
        final running = _inFlightByPlaylist[playlistId];
        if (running != null) {
          try {
            await running;
          } catch (_) {
            // Builds never throw; resolve from disk either way.
          }
        }
      }
      final dir = await _artDir();
      if (dir == null) return null;
      // A chosen cover always wins over the generated collage.
      final manual = File(p.join(dir.path, _manualFileName(playlistId)));
      if (await manual.exists() && await manual.length() > 0) {
        _existingArtCache[playlistId] = manual;
        return manual;
      }
      final file = File(p.join(dir.path, _fileName(playlistId)));
      final resolved =
          await file.exists() && await file.length() > 0 ? file : null;
      _existingArtCache[playlistId] = resolved;
      return resolved;
    } catch (_) {
      return null;
    }
  }

  // Build (or reuse) the collage for [playlistId] from [songs].
  // Returns the art file, or null when there is nothing to show
  // or any step fails. Never throws.
  //
  // Concurrent calls for the same playlist and the same songs share one
  // build: the collections auto-sync and an opened detail screen used
  // to compose the identical collage twice in parallel isolates.
  static Future<File?> buildPlaylistArt(
      int playlistId, List<Song> songs) {
    final key = '$playlistId:${fingerprintOf(songs)}';
    final running = _inFlightBuilds[key];
    if (running != null) return running;
    late final Future<File?> future;
    future = _buildPlaylistArt(playlistId, songs).whenComplete(() {
      _inFlightBuilds.remove(key);
      if (identical(_inFlightByPlaylist[playlistId], future)) {
        _inFlightByPlaylist.remove(playlistId);
      }
    });
    _inFlightBuilds[key] = future;
    _inFlightByPlaylist[playlistId] = future;
    return future;
  }

  static Future<File?> _buildPlaylistArt(
      int playlistId, List<Song> songs) async {
    try {
      final dir = await _artDir();
      if (dir == null) return null;
      final outFile = File(p.join(dir.path, _fileName(playlistId)));
      // A chosen cover is never replaced by a rebuild.
      final manualFile = File(p.join(dir.path, _manualFileName(playlistId)));
      if (await manualFile.exists() && await manualFile.length() > 0) {
        _existingArtCache[playlistId] = manualFile;
        return manualFile;
      }

      // Collect up to 4 songs with a readable local cover file.
      final sources = <Song>[];
      final sourceFiles = <String>[];
      for (final song in songs) {
        if (sources.length >= maxSources) break;
        final artPath = song.albumArtPath;
        if (artPath == null || artPath.isEmpty) continue;
        try {
          final f = File(artPath);
          if (f.existsSync() && f.lengthSync() > 0) {
            sources.add(song);
            sourceFiles.add(f.path);
          }
        } catch (_) {
          // Skip unreadable entries, keep scanning the rest.
        }
      }

      // No local covers: drop any stale collage so the UI shows fallback.
      if (sources.isEmpty) {
        try {
          if (await outFile.exists()) {
            await outFile.delete();
            // Same path as any collage the image cache may hold; drop it so
            // the UI falls back to its placeholder art.
            try {
              FileImage(outFile).evict();
            } catch (_) {
              // Best effort.
            }
          }
        } catch (_) {
          // Best effort only.
        }
        _existingArtCache[playlistId] = null;
        _builtFingerprints.remove(playlistId);
        return null;
      }

      // Reuse the stored collage only when the same songs contributed the
      // same covers. Comparing the song count alone kept a stale collage
      // whenever one song was swapped for another of equal length.
      final fingerprint = fingerprintOf(sources);
      try {
        if (_builtFingerprints[playlistId] == fingerprint &&
            await outFile.exists() &&
            await outFile.length() > 0) {
          _existingArtCache[playlistId] = outFile;
          return outFile;
        }
      } catch (_) {
        // Fall through to rebuild on any stat failure.
      }

      // Compose off the UI isolate: decoding a full resolution cover is the
      // expensive part and it must never block a frame.
      final sourcePaths = sourceFiles.take(maxSources).toList();
      debugComposeCount++;
      final Uint8List? jpg = await Isolate.run(() => _compose(sourcePaths));
      if (jpg == null || jpg.isEmpty) return null;
      // Write through a temp file and rename, so a kill in the middle of the
      // write cannot leave a half written collage that then looks valid.
      // The suffix is unique per build: two concurrent builds for the same
      // playlist must not interleave writes into one temp file.
      final tempFile = File(
          '${outFile.path}.${DateTime.now().microsecondsSinceEpoch}.part');
      try {
        await tempFile.writeAsBytes(jpg, flush: true);
        await tempFile.rename(outFile.path);
      } catch (_) {
        try {
          if (await tempFile.exists()) await tempFile.delete();
        } catch (_) {
          // Best effort cleanup only.
        }
        return null;
      }
      _builtFingerprints[playlistId] = fingerprint;
      _existingArtCache[playlistId] = outFile;
      // The file path is unchanged, so the image cache would keep serving
      // the old collage bytes; evict them so the next build picks up the
      // fresh one.
      try {
        FileImage(outFile).evict();
      } catch (_) {
        // Eviction is best effort, the image just stays stale for a frame.
      }
      return outFile;
    } catch (_) {
      return null;
    }
  }

  /// Build the collage bytes. Runs in a background isolate, so it may only
  /// use top level functions and plain data.
  static Uint8List? _compose(List<String> paths) {
    final canvas = img.Image(width: artSize, height: artSize);
    img.fill(canvas, color: img.ColorRgb8(158, 158, 158));
    var drawn = 0;
    if (paths.length == 1) {
      final full = _decodeSized(File(paths.first), artSize, artSize);
      if (full != null) {
        img.compositeImage(canvas, full, dstX: 0, dstY: 0);
        drawn++;
      }
    } else {
      for (var i = 0; i < paths.length && i < maxSources; i++) {
        final cell = _decodeSized(File(paths[i]), cellSize, cellSize);
        if (cell == null) continue;
        img.compositeImage(canvas, cell,
            dstX: (i % 2) * cellSize, dstY: (i ~/ 2) * cellSize);
        drawn++;
      }
    }
    // Nothing decoded: return null so the caller falls back to its
    // placeholder art instead of caching (and permanently showing) a
    // gray square.
    if (drawn == 0) return null;
    return img.encodeJpg(canvas, quality: 85);
  }

  // Delete the cached collage for [playlistId]. Never throws.
  static Future<void> clearPlaylistArt(int playlistId) async {
    _builtFingerprints.remove(playlistId);
    _existingArtCache.remove(playlistId);
    try {
      final dir = await _artDir();
      if (dir == null) return;
      final file = File(p.join(dir.path, _fileName(playlistId)));
      if (await file.exists()) {
        await file.delete();
        try {
          FileImage(file).evict();
        } catch (_) {
          // Best effort.
        }
      }
    } catch (_) {
      // Best effort only.
    }
  }

  // Decode [file] and scale it to exactly [width]x[height] for the grid.
  // Returns null when decoding or resizing fails.
  static img.Image? _decodeSized(File file, int width, int height) {
    try {
      final bytes = file.readAsBytesSync();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;
      return img.copyResize(decoded, width: width, height: height);
    } catch (_) {
      return null;
    }
  }

  /// Use [sourceArtPath] as the playlist cover instead of the collage.
  /// Returns the stored file, or null on failure. Never throws.
  static Future<File?> setManualCover(
      int playlistId, String sourceArtPath) async {
    try {
      final dir = await _artDir();
      if (dir == null) return null;
      final jpg = await Isolate.run(() => _renderManual(sourceArtPath));
      if (jpg == null || jpg.isEmpty) return null;
      final out = File(p.join(dir.path, _manualFileName(playlistId)));
      final temp = File(
          '${out.path}.${DateTime.now().microsecondsSinceEpoch}.part');
      try {
        await temp.writeAsBytes(jpg, flush: true);
        await temp.rename(out.path);
      } catch (_) {
        try {
          if (await temp.exists()) await temp.delete();
        } catch (_) {
          // Best effort.
        }
        return null;
      }
      _existingArtCache[playlistId] = out;
      try {
        FileImage(out).evict();
      } catch (_) {
        // Best effort.
      }
      return out;
    } catch (_) {
      return null;
    }
  }

  static Uint8List? _renderManual(String path) {
    final source = _decodeSized(File(path), artSize, artSize);
    if (source == null) return null;
    return img.encodeJpg(source, quality: 88);
  }

  /// Drop the chosen cover so the collage is used (and rebuilt) again.
  static Future<void> clearManualCover(int playlistId) async {
    _existingArtCache.remove(playlistId);
    try {
      final dir = await _artDir();
      if (dir == null) return;
      final file = File(p.join(dir.path, _manualFileName(playlistId)));
      if (await file.exists()) {
        await file.delete();
        try {
          FileImage(file).evict();
        } catch (_) {
          // Best effort.
        }
      }
    } catch (_) {
      // Best effort only.
    }
  }
}
