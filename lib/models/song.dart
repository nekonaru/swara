import 'dart:convert';
import 'dart:io';

/// Prefix marking a lyrics DB value as gzip + base64 compressed.
const String _lyricsGzipPrefix = 'gz:';

/// Encodes lyrics for DB storage using gzip + base64 with a 'gz:' marker.
///
/// Null stays null and empty stays empty so those cheap cases
/// never pay the compression cost.
String? encodeLyricsForDb(String? lyrics) {
  // Keep null and empty untouched for cheap storage and simple checks.
  if (lyrics == null || lyrics.isEmpty) {
    return lyrics;
  }
  final List<int> gzipped = gzip.encode(utf8.encode(lyrics));
  return '$_lyricsGzipPrefix${base64Encode(gzipped)}';
}

/// Decodes a lyrics DB value, accepting both new and legacy formats.
///
/// Plaintext rows written before compression pass through unchanged.
/// Values with the 'gz:' marker are decoded, and a corrupt payload resolves
/// to null so the UI never renders raw base64 as lyrics.
/// Non-string values return null so callers never hit a cast error.
String? decodeLyricsFromDb(dynamic value) {
  // Legacy plaintext (or null) passes through unchanged.
  if (value == null) {
    return null;
  }
  // Guard against corrupt column types (for example an int left by a bad
  // write). Null is safer than echoing a non-string back to a String field.
  if (value is! String) {
    return null;
  }
  if (!value.startsWith(_lyricsGzipPrefix)) {
    return value;
  }
  try {
    final String payload = value.substring(_lyricsGzipPrefix.length);
    final List<int> gzipped = base64Decode(payload);
    final List<int> raw = gzip.decode(gzipped);
    return utf8.decode(raw);
  } catch (_) {
    // Corrupt compressed data is not lyrics. Returning the raw base64 blob
    // would render it to the user, so treat it as absent instead.
    return null;
  }
}

/// Reads a nullable string column without throwing on a corrupt row type.
String? _readString(Map<String, dynamic> map, String key) {
  final value = map[key];
  return value is String ? value : null;
}

class Song {
  final int id;
  final String filePath;
  String title;
  String artist;
  String album;
  String? genre;
  String? region; // song origin country/area, detected from artist/metadata
  String? albumArtPath; // local path to the cached cover
  String? albumArtUrl; // remote URL from the API when not cached yet
  String? lyrics;
  int durationMs;
  bool isFavorite;
  DateTime? addedAt;
  bool metadataScanned;
  int rating;

  Song({
    required this.id,
    required this.filePath,
    required this.title,
    required this.artist,
    required this.album,
    this.genre,
    this.region,
    this.albumArtPath,
    this.albumArtUrl,
    this.lyrics,
    this.durationMs = 0,
    this.isFavorite = false,
    this.addedAt,
    this.metadataScanned = false,
    this.rating = 0,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'filePath': filePath,
        'title': title,
        'artist': artist,
        'album': album,
        'genre': genre,
        'region': region,
        'albumArtPath': albumArtPath,
        'albumArtUrl': albumArtUrl,
        'lyrics': encodeLyricsForDb(lyrics),
        'durationMs': durationMs,
        'isFavorite': isFavorite ? 1 : 0,
        'addedAt': addedAt?.toIso8601String(),
        'metadataScanned': metadataScanned ? 1 : 0,
        'rating': rating,
      };

  /// [lyricsDecoded] is set by callers that already decoded the lyrics
  /// column off the UI isolate: decoding again would mangle plaintext that
  /// itself starts with the 'gz:' marker.
  factory Song.fromMap(Map<String, dynamic> map, {bool lyricsDecoded = false}) {
    final rawId = map['id'];
    final rawPath = map['filePath'];
    if (rawId is! int || rawPath is! String || rawPath.isEmpty) {
      throw const FormatException('Corrupt songs row: id/filePath is not valid');
    }
    DateTime? parsedAddedAt;
    final rawAdded = map['addedAt'];
    if (rawAdded is String && rawAdded.isNotEmpty) {
      parsedAddedAt = DateTime.tryParse(rawAdded);
    }
    // One column read each: the fallback used to look the same key up twice.
    final title = _readString(map, 'title');
    final artist = _readString(map, 'artist');
    final album = _readString(map, 'album');
    return Song(
      id: rawId,
      filePath: rawPath,
      title: title?.isNotEmpty == true ? title! : 'Unknown Title',
      artist: artist?.isNotEmpty == true ? artist! : 'Unknown Artist',
      album: album?.isNotEmpty == true ? album! : 'Unknown Album',
        genre: _readString(map, 'genre'),
        region: _readString(map, 'region'),
        albumArtPath: _readString(map, 'albumArtPath'),
        albumArtUrl: _readString(map, 'albumArtUrl'),
        lyrics: lyricsDecoded
            ? _readString(map, 'lyrics')
            : decodeLyricsFromDb(map['lyrics']),
        durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
        isFavorite: (map['isFavorite'] ?? 0) == 1,
        addedAt: parsedAddedAt,
        metadataScanned: (map['metadataScanned'] ?? 0) == 1,
        rating: (map['rating'] as num?)?.toInt() ?? 0,
      );
  }
}

/// One listening-history row, recorded each time a song play session ends/stops.
class ListeningEntry {
  final int? id;
  final int songId;
  final DateTime timestamp;
  final int listenedMs; // how long was actually listened

  ListeningEntry({
    this.id,
    required this.songId,
    required this.timestamp,
    required this.listenedMs,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'songId': songId,
        'timestamp': timestamp.toIso8601String(),
        'listenedMs': listenedMs,
      };

  factory ListeningEntry.fromMap(Map<String, dynamic> map) {
    final rawTs = map['timestamp'];
    final parsedTs = rawTs is String ? DateTime.tryParse(rawTs) : null;
    return ListeningEntry(
      id: map['id'] as int?,
      songId: (map['songId'] as num?)?.toInt() ?? 0,
      timestamp: parsedTs ?? DateTime.fromMillisecondsSinceEpoch(0),
      listenedMs: (map['listenedMs'] as num?)?.toInt() ?? 0,
    );
  }
}
