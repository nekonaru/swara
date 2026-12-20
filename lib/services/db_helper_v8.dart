part of 'db_helper.dart';

// v8 local extras: notes, label colors, queue presets and artist profiles.
//
// A part of the DBHelper library on purpose: private helpers such as
// _escapeLike and the database getter stay reachable, and every call site
// keeps using DBHelper.instance exactly as before.

extension DBHelperV8Extras on DBHelper {
  Future<String> getNote(int songId) async {
    final database = await db;
    final rows = await database.query('song_notes',
        columns: ['note'], where: 'songId = ?', whereArgs: [songId], limit: 1);
    return rows.isEmpty ? '' : (rows.first['note'] as String?) ?? '';
  }

  Future<Map<String, int>> getLabelColors() async {
    final database = await db;
    final rows = await database.query('label_colors');
    return {
      for (final row in rows)
        (row['label'] as String? ?? ''): (row['color'] as num?)?.toInt() ?? 0,
    };
  }

  Future<void> setLabelColor(String label, int color) async {
    final database = await db;
    await database.insert('label_colors', {'label': label, 'color': color},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> setNote(int songId, String note) async {
    final database = await db;
    final value = note.trim();
    if (value.isEmpty) {
      await database.delete('song_notes',
          where: 'songId = ?', whereArgs: [songId]);
      return;
    }
    await database.insert('song_notes', {
      'songId': songId,
      'note': value,
      'updatedAt': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<(String, int)>> searchNotes(String query) async {
    final database = await db;
    final pattern = '%${_escapeLike(query)}%';
    final rows = await database.rawQuery(
      'SELECT n.songId, n.note FROM song_notes n WHERE n.note LIKE ? '
      "ESCAPE '\\' ORDER BY n.updatedAt DESC LIMIT 200",
      [pattern],
    );
    return [
      for (final row in rows)
        ((row['note'] as String?) ?? '', (row['songId'] as num?)?.toInt() ?? 0),
    ];
  }

  Future<List<(int, String)>> getQueuePresets() async {
    final database = await db;
    final rows = await database.query('queue_presets',
        columns: ['id', 'name'], orderBy: 'name COLLATE NOCASE ASC');
    return [
      for (final row in rows)
        ((row['id'] as num).toInt(), (row['name'] as String?) ?? ''),
    ];
  }

  Future<void> saveQueuePreset(String name, List<int> songIds) async {
    final database = await db;
    await database.insert('queue_presets', {
      'name': name.trim(),
      'songIds': songIds.join(','),
      'createdAt': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<int>> loadQueuePreset(int id) async {
    final database = await db;
    final rows = await database.query('queue_presets',
        columns: ['songIds'], where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return const <int>[];
    return [
      for (final token in ((rows.first['songIds'] as String?) ?? '').split(','))
        if (int.tryParse(token) != null) int.parse(token),
    ];
  }

  Future<void> deleteQueuePreset(int id) async {
    final database = await db;
    await database.delete('queue_presets',
        where: 'id = ?', whereArgs: [id]);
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
