part of 'db_helper.dart';

// Playback settings and per-song positions.
//
// A part of the DBHelper library on purpose: call sites keep using
// DBHelper.instance exactly as before, and private helpers stay shared.

extension DBHelperPlayback on DBHelper {
  Future<Map<int, Map<String, num>>> getAllSongPlaybackSettings() async {
    final database = await db;
    final rows = await database.query('song_playback_settings');
    return {
      for (final r in rows)
        (r['songId'] as num).toInt(): {
          'gainDb': (r['gainDb'] as num?) ?? 0,
          'skipStartMs': (r['skipStartMs'] as num?) ?? 0,
          'skipEndMs': (r['skipEndMs'] as num?) ?? 0,
        },
    };
  }

  Future<Map<String, Map<String, num>>> getAllFolderPlaybackSettings() async {
    final database = await db;
    final rows = await database.query('folder_playback_settings');
    return {
      for (final r in rows)
        r['folderPath'] as String: {
          'gainDb': (r['gainDb'] as num?) ?? 0,
          'skipStartMs': (r['skipStartMs'] as num?) ?? 0,
          'skipEndMs': (r['skipEndMs'] as num?) ?? 0,
        },
    };
  }

  Future<void> setSongPlaybackSettings(
    int songId, {
    required double gainDb,
    required int skipStartMs,
    required int skipEndMs,
  }) async {
    final database = await db;
    await database.insert(
      'song_playback_settings',
      {
        'songId': songId,
        'gainDb': gainDb,
        'skipStartMs': skipStartMs,
        'skipEndMs': skipEndMs,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> setFolderPlaybackSettings(
    String folderPath, {
    required double gainDb,
    required int skipStartMs,
    required int skipEndMs,
  }) async {
    final database = await db;
    await database.insert(
      'folder_playback_settings',
      {
        'folderPath': folderPath,
        'gainDb': gainDb,
        'skipStartMs': skipStartMs,
        'skipEndMs': skipEndMs,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearSongPlaybackSettings(int songId) async {
    final database = await db;
    await database.delete('song_playback_settings',
        where: 'songId = ?', whereArgs: [songId]);
  }

  Future<void> clearFolderPlaybackSettings(String folderPath) async {
    final database = await db;
    await database.delete('folder_playback_settings',
        where: 'folderPath = ?', whereArgs: [folderPath]);
  }

  /// Store the last playback position of [songId]. One small upsert, safe to
  /// call from the periodic resume save.
  Future<void> saveSongPosition(int songId, int positionMs) async {
    if (songId <= 0 || positionMs <= 0) return;
    try {
      final database = await db;
      await database.insert(
        'song_positions',
        {
          'songId': songId,
          'positionMs': positionMs,
          'updatedAt': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('DBHelper: saving song position failed: $e');
    }
  }

  /// Stored position for [songId] in milliseconds, or null when none exists.
  Future<int?> getSongPosition(int songId) async {
    try {
      final database = await db;
      final rows = await database.query(
        'song_positions',
        columns: ['positionMs'],
        where: 'songId = ?',
        whereArgs: [songId],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return (rows.first['positionMs'] as num?)?.toInt();
    } catch (e) {
      debugPrint('DBHelper: reading song position failed: $e');
      return null;
    }
  }

  Future<void> clearSongPosition(int songId) async {
    try {
      final database = await db;
      await database.delete('song_positions',
          where: 'songId = ?', whereArgs: [songId]);
    } catch (e) {
      debugPrint('DBHelper: clearing song position failed: $e');
    }
  }

  Future<void> clearAllSongPositions() async {
    try {
      final database = await db;
      await database.delete('song_positions');
    } catch (e) {
      debugPrint('DBHelper: clearing song positions failed: $e');
    }
  }

  Future<Map<String, Object?>> getArtistProfile(String artist) async {
    final database = await db;
    final rows = await database.query('artist_profiles',
        where: 'artist = ?', whereArgs: [artist], limit: 1);
    return rows.isEmpty ? const <String, Object?>{} : rows.first;
  }

  Future<Map<String, Map<String, num>>> getAllArtistProfiles() async {
    final database = await db;
    final rows = await database.query('artist_profiles');
    return {
      for (final row in rows)
        (row['artist'] as String? ?? ''): {
          'gainDb': (row['gainDb'] as num?) ?? 0,
          'skipStartMs': (row['skipStartMs'] as num?) ?? 0,
          'skipEndMs': (row['skipEndMs'] as num?) ?? 0,
        },
    };
  }

  Future<void> setArtistProfile(
    String artist, {
    required double gainDb,
    required int skipStartMs,
    required int skipEndMs,
    required double speed,
  }) async {
    final database = await db;
    await database.insert('artist_profiles', {
      'artist': artist,
      'gainDb': gainDb,
      'skipStartMs': skipStartMs,
      'skipEndMs': skipEndMs,
      'speed': speed,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
