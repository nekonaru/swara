part of 'db_helper.dart';

// Metadata history: what an organize or rename changed, trimmed per song.
//
// A part of the DBHelper library on purpose: call sites keep using
// DBHelper.instance exactly as before, and the database getter stays shared.

extension DBHelperMetadataHistory on DBHelper {
  // Per-song cap for the metadata history. Every batch organize or rename
  // adds rows that nothing ever removed, and the backup only exports 500.
  static const int maxMetadataHistoryPerSong = 100;

  Future<void> recordMetadataChange(
    int songId,
    String field,
    String? oldValue,
    String? newValue,
  ) async {
    final database = await db;
    await database.insert('metadata_history', {
      'songId': songId,
      'field': field,
      'oldValue': oldValue ?? '',
      'newValue': newValue ?? '',
      'changedAt': DateTime.now().toIso8601String(),
    });
    // Trim the oldest rows of this song, served by idx_metadata_history_song.
    await database.rawDelete(
      'DELETE FROM metadata_history WHERE songId = ? AND id NOT IN ('
      'SELECT id FROM metadata_history WHERE songId = ? '
      'ORDER BY changedAt DESC, id DESC LIMIT ?)',
      [songId, songId, maxMetadataHistoryPerSong],
    );
  }

  Future<List<Map<String, Object?>>> getMetadataHistory(int songId) async {
    final database = await db;
    return database.query('metadata_history',
        where: 'songId = ?', whereArgs: [songId],
        orderBy: 'changedAt DESC', limit: 50);
  }
}
