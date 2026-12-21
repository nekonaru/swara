part of 'db_helper.dart';

// Listening history and dashboard aggregates.
//
// A part of the DBHelper library on purpose: call sites keep using
// DBHelper.instance exactly as before, and private helpers stay shared.

extension DBHelperHistory on DBHelper {
  /// Years with listening history, newest first. Feeds the recap picker.
  Future<List<int>> getListeningYears() async {
    try {
      final database = await db;
      final rows = await database.rawQuery(
          'SELECT DISTINCT substr(timestamp, 1, 4) AS y '
          'FROM listening_entries WHERE timestamp IS NOT NULL ORDER BY y DESC');
      final years = <int>[];
      for (final row in rows) {
        final year = int.tryParse((row['y'] as String?) ?? '');
        if (year != null && year > 0) years.add(year);
      }
      return years;
    } catch (e) {
      debugPrint('DBHelper: reading listening years failed: $e');
      return const <int>[];
    }
  }

  /// Yearly recap for [year]: totals plus the top songs, artists and genres.
  /// Every value is bound; the only interpolated pieces are fixed column
  /// expressions defined below.
  Future<WrappedSummary> getWrappedSummary(int year) async {
    final start = '$year-01-01';
    final end = '${year + 1}-01-01';
    const range = 'le.timestamp >= ? AND le.timestamp < ?';
    try {
      final database = await db;
      final totals = await database.rawQuery(
          'SELECT COALESCE(SUM(le.listenedMs), 0) AS ms, COUNT(*) AS n, '
          'COUNT(DISTINCT le.songId) AS songs '
          'FROM listening_entries le WHERE $range',
          [start, end]);
      final totalRow =
          totals.isEmpty ? const <String, Object?>{} : totals.first;

      Future<List<({String label, int ms})>> top(String column) async {
        final rows = await database.rawQuery(
            'SELECT $column AS label, SUM(le.listenedMs) AS ms '
            'FROM listening_entries le JOIN songs s ON s.id = le.songId '
            'WHERE $range AND $column IS NOT NULL AND $column != \'\' '
            "AND $column != 'Unknown' "
            'GROUP BY $column ORDER BY ms DESC LIMIT 5',
            [start, end]);
        return [
          for (final row in rows)
            if (row['label'] is String)
              (
                label: row['label'] as String,
                ms: (row['ms'] as num?)?.toInt() ?? 0,
              ),
        ];
      }

      final dayRows = await database.rawQuery(
          'SELECT substr(timestamp, 1, 10) AS day, SUM(listenedMs) AS ms '
          'FROM listening_entries WHERE timestamp >= ? AND timestamp < ? '
          'GROUP BY day ORDER BY ms DESC LIMIT 1',
          [start, end]);
      final hourRows = await database.rawQuery(
          "SELECT CAST(strftime('%H', timestamp) AS INTEGER) AS h, "
          'SUM(listenedMs) AS ms '
          'FROM listening_entries WHERE timestamp >= ? AND timestamp < ? '
          'GROUP BY h ORDER BY ms DESC LIMIT 1',
          [start, end]);
      final dayRow =
          dayRows.isEmpty ? const <String, Object?>{} : dayRows.first;
      final hourRow =
          hourRows.isEmpty ? const <String, Object?>{} : hourRows.first;
      return WrappedSummary(
        year: year,
        totalMs: (totalRow['ms'] as num?)?.toInt() ?? 0,
        entries: (totalRow['n'] as num?)?.toInt() ?? 0,
        uniqueSongs: (totalRow['songs'] as num?)?.toInt() ?? 0,
        topSongs: await top(
            "COALESCE(s.title, '') || CASE WHEN COALESCE(s.artist, '') = '' "
            "THEN '' ELSE ' - ' || s.artist END"),
        topArtists: await top('s.artist'),
        topGenres: await top('s.genre'),
        busiestDay: dayRow['day'] as String?,
        busiestDayMs: (dayRow['ms'] as num?)?.toInt() ?? 0,
        topHour: (hourRow['h'] as num?)?.toInt(),
      );
    } catch (e) {
      debugPrint('DBHelper: building the yearly recap failed: $e');
      return WrappedSummary(year: year);
    }
  }

  Future<void> markPlayed(int songId) async {
    try {
      final database = await db;
      await database.update(
          'songs', {'lastPlayedAt': DateTime.now().toIso8601String()},
          where: 'id = ?', whereArgs: [songId]);
      // Invalidate only after the write it invalidates.
      await DBHelper.invalidateDashboardCache();
    } catch (e) {
      // A failed marker write must never abort a track change: playback
      // depends on this being best-effort.
      debugPrint('DBHelper: markPlayed failed for $songId: $e');
    }
  }

  /// Mark many songs played in one transaction and invalidate the dashboard
  /// cache once. The bulk selection path used to call markPlayed per row,
  /// which did a SharedPreferences round trip for every song.
  Future<int> markPlayedBulk(List<int> ids) async {
    if (ids.isEmpty) return 0;
    final database = await db;
    final stamp = DateTime.now().toIso8601String();
    var updated = 0;
    try {
      // The return value is assigned only after the transaction future
      // completes, so a rolled-back commit can never leave a partial count.
      updated = await database.transaction((txn) async {
        var committed = 0;
        for (final id in ids) {
          committed += await txn.update(
            'songs',
            {'lastPlayedAt': stamp},
            where: 'id = ?',
            whereArgs: [id],
          );
        }
        return committed;
      });
      await DBHelper.invalidateDashboardCache();
    } catch (e) {
      // A failed marker write must never abort the bulk action, but it is
      // logged like markPlayed so a silent database failure stays visible.
      debugPrint('DBHelper: markPlayedBulk failed: $e');
    }
    return updated;
  }

  /// Restore a backed-up last-played stamp only when this device has none.
  /// Falls back to the newest listening entry when the export has no stamp.
  Future<void> restoreLastPlayedAt(int songId, String? backedUp) async {
    try {
      final database = await db;
      if (backedUp != null && backedUp.isNotEmpty) {
        await database.rawUpdate(
          'UPDATE songs SET lastPlayedAt = ? '
          'WHERE id = ? AND lastPlayedAt IS NULL',
          [backedUp, songId],
        );
      } else {
        await database.rawUpdate(
          'UPDATE songs SET lastPlayedAt = '
          '(SELECT MAX(timestamp) FROM listening_entries '
          'WHERE songId = songs.id) '
          'WHERE id = ? AND lastPlayedAt IS NULL',
          [songId],
        );
      }
    } catch (_) {
      // Best effort: a history entry is enough to reconstruct recency.
    }
  }

  Future<List<Song>> getRecentlyPlayed({
    int limit = 50,
    int offset = 0,
    Set<String>? excludedFolders,
  }) async {
    final database = await db;
    final where = <String>['lastPlayedAt IS NOT NULL'];
    final args = <Object?>[];
    for (final folder in excludedFolders ?? const <String>{}) {
      final normalized = folder.replaceAll('\\', '/').replaceAll(RegExp(r'/$'), '');
      if (normalized.isEmpty) continue;
      where.add("filePath NOT LIKE ? ESCAPE '\\'");
      args.add('${_escapeLike(normalized)}/%');
    }
    args.addAll([limit, offset < 0 ? 0 : offset]);
    final rows = await database.rawQuery(
      'SELECT * FROM songs WHERE ${where.join(' AND ')} '
      'ORDER BY lastPlayedAt DESC LIMIT ? OFFSET ?',
      args,
    );
    return await DBHelper._songsFromRows(rows);
  }

  Future<void> addListeningEntry(ListeningEntry e) async {
    final database = await db;
    await database.insert('listening_entries', e.toMap());
  }

  /// Last heard moment per song, newest first, capped at [limit] songs.
  ///
  /// Smart shuffle needs the last play time of every song for its staleness
  /// weight. That used to live only in memory in PlayerService, so a restart
  /// left every song with a null stamp, every song scored 1.0 staleness, and
  /// 40 percent of the weight became a no-op. Reading it back here keeps the
  /// feature working on the very first shuffle after a launch.
  ///
  /// Details that matter for restored backups:
  /// - ordering goes through julianday(), never a string compare, because the
  ///   table can hold short forms (2024-01-02) and timezone offsets
  ///   (...+07:00) next to full local ISO8601 strings. This is the same
  ///   reasoning as the age pass of pruneListeningEntries.
  /// - the value is converted from the Julian day number in Dart with a
  ///   tryParse style guard on the numeric result, so a corrupt row is skipped
  ///   instead of failing the whole load.
  ///
  /// [limit] defaults to 500 to match the cap used for the play counts in
  /// PlayerService.refreshSmartShuffleStats: on a large library both maps are
  /// built from the same 500 songs, so the weighting stays consistent.
  /// Total times [songId] appears in the listening history.
  Future<int> getPlayCountForSong(int songId) async {
    final database = await db;
    final result = await database.rawQuery(
      'SELECT COUNT(*) FROM listening_entries WHERE songId = ?',
      [songId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<Map<int, DateTime>> getLastPlayedStamps({int limit = 500}) async {
    final safeLimit = limit < 1 ? 500 : limit;
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT songId, MAX(julianday(timestamp)) AS latest
      FROM listening_entries
      WHERE songId IS NOT NULL AND julianday(timestamp) IS NOT NULL
      GROUP BY songId
      ORDER BY latest DESC
      LIMIT ?
    ''', [safeLimit]);

    // 2440587.5 is the Julian day number of 1970-01-01T00:00:00Z, the Unix
    // epoch, so this is the standard day number to millisecond conversion.
    const epochJulianDay = 2440587.5;
    const msPerDay = 86400000.0;

    final result = <int, DateTime>{};
    for (final r in rows) {
      final songId = (r['songId'] as num?)?.toInt();
      if (songId == null) continue;
      final latest = (r['latest'] as num?)?.toDouble();
      if (latest == null) continue;
      if (latest.isNaN || latest.isInfinite) continue;
      final stamp = DateTime.fromMillisecondsSinceEpoch(
        ((latest - epochJulianDay) * msPerDay).round(),
        isUtc: true,
      ).toLocal();
      if (stamp.millisecondsSinceEpoch <= 0) continue;
      result[songId] = stamp;
    }
    return result;
  }

  /// Albums ranked by listening time in the last 30 days. Reads only the
  /// existing history and song tables, with no new schema or dependency.
  Future<List<Map<String, Object?>>> getTopAlbums({int limit = 5}) async {
    final database = await db;
    final since = DateTime.now()
        .subtract(const Duration(days: 29))
        .toIso8601String();
    return database.rawQuery(
      'SELECT COALESCE(NULLIF(s.album, \'\'), ?) AS album, '
      'SUM(l.listenedMs) AS totalMs, COUNT(*) AS plays '
      'FROM listening_entries l JOIN songs s ON s.id = l.songId '
      'WHERE julianday(l.timestamp) >= julianday(?) '
      'GROUP BY album ORDER BY totalMs DESC LIMIT ?',
      ['Unknown Album', since, limit],
    );
  }

  /// Total ms listened per day for the last 7 days (for the dashboard chart)
  Future<Map<DateTime, int>> getDailyListeningLast7Days() async {
    final database = await db;
    final since = DateTime.now().subtract(const Duration(days: 6));
    final sinceStr =
        DateTime(since.year, since.month, since.day).toIso8601String();
    // julianday() instead of a string compare: a restored backup can hold short
    // forms (2024-01-02) or timezone offsets (...+07:00) next to full local
    // ISO8601 strings, and those do not sort correctly as plain text. This is
    // the same comparison pruneListeningEntries uses, see pass 2 there.
    // The cost is that idx_listening_ts cannot serve this range scan; the
    // window is seven days, so the scan stays small. The schema is unchanged.
    final rows = await database.rawQuery(
      'SELECT timestamp, listenedMs FROM listening_entries '
      'WHERE julianday(timestamp) >= julianday(?)',
      [sinceStr],
    );

    final Map<DateTime, int> result = {};
    for (int i = 0; i < 7; i++) {
      final d = DateTime.now().subtract(Duration(days: 6 - i));
      result[DateTime(d.year, d.month, d.day)] = 0;
    }
    for (final r in rows) {
      // Skip corrupt rows instead of throwing, so one bad timestamp
      // never breaks the whole dashboard chart.
      final rawTs = r['timestamp'];
      if (rawTs is! String) continue;
      final ts = DateTime.tryParse(rawTs);
      if (ts == null) continue;
      // An offset-bearing timestamp parses as UTC, so its UTC fields can fall
      // on the previous day. Bucket by the local calendar day instead.
      final local = ts.toLocal();
      final key = DateTime(local.year, local.month, local.day);
      if (result.containsKey(key)) {
        result[key] = (result[key] ?? 0) + ((r['listenedMs'] as num?)?.toInt() ?? 0);
      }
    }
    return result;
  }

  /// Top songs by listening_entries count
  Future<List<MapEntry<int, int>>> getTopSongIds({int limit = 10}) async {
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT songId, COUNT(*) as playCount
      FROM listening_entries
      GROUP BY songId
      ORDER BY playCount DESC
      LIMIT ?
    ''', [limit]);
    return rows
        .map((r) => MapEntry(
            (r['songId'] as num?)?.toInt() ?? 0,
            (r['playCount'] as num?)?.toInt() ?? 0,
          ))
        .toList();
  }

  /// Top artists by total listening_entries joined against the songs table
  Future<List<MapEntry<String, int>>> getTopArtists({int limit = 10}) async {
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT s.artist as artist, COUNT(*) as playCount
      FROM listening_entries le
      JOIN songs s ON s.id = le.songId
      GROUP BY s.artist
      ORDER BY playCount DESC
      LIMIT ?
    ''', [limit]);
    return rows
        .map((r) => MapEntry(
            (r['artist'] as String?) ?? 'Unknown Artist',
            (r['playCount'] as num?)?.toInt() ?? 0,
          ))
        .toList();
  }

  /// Genre distribution (song count per genre)
  Future<Map<String, int>> getGenreDistribution() async {
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT COALESCE(genre, 'Unknown') as genre, COUNT(*) as cnt
      FROM songs GROUP BY genre ORDER BY cnt DESC
    ''');
    return {
      for (final r in rows)
        if (r['genre'] is String)
          r['genre'] as String: (r['cnt'] as num?)?.toInt() ?? 0,
    };
  }

  /// Song origin-region distribution
  Future<Map<String, int>> getRegionDistribution() async {
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT COALESCE(region, 'Unknown') as region, COUNT(*) as cnt
      FROM songs GROUP BY region ORDER BY cnt DESC
    ''');
    return {
      for (final r in rows)
        if (r['region'] is String)
          r['region'] as String: (r['cnt'] as num?)?.toInt() ?? 0,
    };
  }

  /// Total listening time (ms) per hour of day (0-23).
  /// No schema change: groups listening_entries by strftime hour.
  /// Missing hours are returned as 0.
  /// Listening milliseconds grouped by weekday (1 = Monday, 7 = Sunday).
  Future<Map<int, int>> getWeekdayDistribution() async {
    final database = await db;
    final rows = await database.rawQuery(
      'SELECT CAST(strftime("%w", timestamp) AS INTEGER) AS weekday, '
      'SUM(listenedMs) AS ms FROM listening_entries GROUP BY weekday',
    );
    final out = <int, int>{};
    for (final row in rows) {
      final day = (row['weekday'] as num?)?.toInt();
      final ms = (row['ms'] as num?)?.toInt();
      if (day == null || ms == null) continue;
      // strftime gives 0 for Sunday, map it to 7.
      out[day == 0 ? 7 : day] = ms;
    }
    return out;
  }

  /// One row per day for the last [days] days, including days with no play.
  Future<List<Map<String, Object?>>> getDailyListeningSeries(int days) async {
    final database = await db;
    final start = DateTime.now()
        .subtract(Duration(days: days > 0 ? days - 1 : 0))
        .toIso8601String()
        .substring(0, 10);
    final rows = await database.rawQuery(
      'SELECT substr(timestamp, 1, 10) AS day, SUM(listenedMs) AS ms '
      'FROM listening_entries WHERE substr(timestamp, 1, 10) >= ? '
      'GROUP BY day ORDER BY day ASC',
      [start],
    );
    return rows;
  }

  /// Milliseconds played per weekday (1..7) and hour (0..23).
  Future<Map<(int, int), int>> getHourWeekdayMatrix() async {
    final database = await db;
    final rows = await database.rawQuery(
      'SELECT CAST(strftime("%w", timestamp) AS INTEGER) AS weekday, '
      'CAST(strftime("%H", timestamp) AS INTEGER) AS hour, '
      'SUM(listenedMs) AS ms FROM listening_entries GROUP BY weekday, hour',
    );
    final out = <(int, int), int>{};
    for (final row in rows) {
      final day = (row['weekday'] as num?)?.toInt();
      final hour = (row['hour'] as num?)?.toInt();
      final ms = (row['ms'] as num?)?.toInt();
      if (day == null || hour == null || ms == null) continue;
      out[(day == 0 ? 7 : day, hour)] = ms;
    }
    return out;
  }

  Future<Map<int, int>> getHourlyDistribution() async {
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT CAST(strftime('%H', timestamp) AS INTEGER) as hour,
             COALESCE(SUM(listenedMs), 0) as total
      FROM listening_entries
      GROUP BY hour
    ''');
    final result = <int, int>{for (int h = 0; h < 24; h++) h: 0};
    for (final r in rows) {
      final hour = (r['hour'] as num?)?.toInt();
      if (hour == null || hour < 0 || hour > 23) continue;
      result[hour] = (r['total'] as num?)?.toInt() ?? 0;
    }
    return result;
  }

  /// Songs ordered by play count (most played first).
  /// A single JOIN query - no longer loads the whole songs table into memory.
  Future<List<Song>> getMostPlayedSongs({int limit = 50}) async {
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT s.*, COUNT(le.id) as playCount
      FROM songs s
      JOIN listening_entries le ON le.songId = s.id
      GROUP BY s.id
      ORDER BY playCount DESC
      LIMIT ?
    ''', [limit]);
    return await DBHelper._songsFromRows(rows);
  }

  /// Songs that were never played at all
  Future<List<Song>> getNeverPlayedSongs() async {
    final database = await db;
    final rows = await database.query(
      'songs',
      where: 'lastPlayedAt IS NULL',
      orderBy: 'title ASC',
    );
    return await DBHelper._songsFromRows(rows);
  }

  /// Favorite songs whose last play is older than [days] ago (or that were
  /// never played). Least recently played first, so the result starts with
  /// the songs most overdue for a replay.
  ///
  /// lastPlayedAt is stored as an ISO 8601 string, so a lexicographic
  /// comparison against the cutoff is chronological.
  Future<List<Song>> getForgottenFavorites({int days = 90}) async {
    final safeDays = days < 1 ? 90 : days;
    final cutoff = DateTime.now()
        .subtract(Duration(days: safeDays))
        .toIso8601String();
    final database = await db;
    final rows = await database.query(
      'songs',
      where: 'isFavorite = 1 AND (lastPlayedAt IS NULL OR lastPlayedAt < ?)',
      whereArgs: [cutoff],
      orderBy: "COALESCE(lastPlayedAt, '') ASC",
    );
    return await DBHelper._songsFromRows(rows);
  }

  /// Total all-time listening time (ms)
  Future<int> getTotalListeningMs() async {
    final database = await db;
    final result = await database.rawQuery(
        'SELECT COALESCE(SUM(listenedMs), 0) as total FROM listening_entries');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Total listening time this month (ms)
  Future<int> getThisMonthListeningMs() async {
    final database = await db;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1).toIso8601String();
    final result = await database.rawQuery(
        'SELECT COALESCE(SUM(listenedMs), 0) as total FROM listening_entries '
        'WHERE julianday(timestamp) >= julianday(?)',
        [start]);
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Top songs listened to at or after [isoStart].
  /// Same shape as [getTopSongIds], no schema change.
  /// The date filter compares with julianday(), never as text, for the same
  /// reason getDailyListeningLast7Days does.
  Future<List<MapEntry<int, int>>> getTopSongIdsSince(String isoStart,
      {int limit = 10}) async {
    final database = await db;
    final safeLimit = limit < 1 ? 10 : limit;
    final rows = await database.rawQuery('''
      SELECT songId, COUNT(*) as playCount
      FROM listening_entries
      WHERE julianday(timestamp) >= julianday(?)
        AND songId IS NOT NULL
      GROUP BY songId
      ORDER BY playCount DESC
      LIMIT ?
    ''', [isoStart, safeLimit]);
    return rows
        .map((r) => MapEntry(
            (r['songId'] as num?)?.toInt() ?? -1,
            (r['playCount'] as num?)?.toInt() ?? 0))
        .where((e) => e.key != -1)
        .toList();
  }

  /// Top artists listened to at or after [isoStart].
  /// Same shape as [getTopArtists], no schema change.
  /// The date filter compares with julianday(), never as text.
  Future<List<MapEntry<String, int>>> getTopArtistsSince(String isoStart,
      {int limit = 10}) async {
    final database = await db;
    final safeLimit = limit < 1 ? 10 : limit;
    final rows = await database.rawQuery('''
      SELECT s.artist as artist, COUNT(*) as playCount
      FROM listening_entries le
      JOIN songs s ON s.id = le.songId
      WHERE julianday(le.timestamp) >= julianday(?)
      GROUP BY s.artist
      ORDER BY playCount DESC
      LIMIT ?
    ''', [isoStart, safeLimit]);
    return rows
        .map((r) => MapEntry(
            (r['artist'] as String?) ?? 'Unknown Artist',
            (r['playCount'] as num).toInt()))
        .toList();
  }

  /// Total listening time (ms) from [isoStart] onwards.
  /// Same shape as [getTotalListeningMs], no schema change.
  /// The date filter compares with julianday(), never as text.
  Future<int> getListeningMsSince(String isoStart) async {
    final database = await db;
    final result = await database.rawQuery(
        'SELECT COALESCE(SUM(listenedMs), 0) as total FROM listening_entries '
        'WHERE julianday(timestamp) >= julianday(?)',
        [isoStart]);
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Consecutive days with at least one listening entry, ending today
  /// or yesterday. Returns 0 when there is no recent activity.
  /// No schema change: probes listening_entries day by day through the
  /// timestamp index, so the cost is the streak length, not the whole history.
  Future<int> getListeningStreak() async {
    final database = await db;
    String day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    Future<bool> hasDay(DateTime d) async {
      final rows = await database.rawQuery(
        'SELECT 1 FROM listening_entries WHERE timestamp >= ? '
        'AND timestamp < ? LIMIT 1',
        [day(d), day(DateTime(d.year, d.month, d.day + 1))],
      );
      return rows.isNotEmpty;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // The streak stays alive when the latest entry is from today or yesterday.
    var cursor = today;
    if (!await hasDay(cursor)) {
      cursor = DateTime(today.year, today.month, today.day - 1);
      if (!await hasDay(cursor)) return 0;
    }
    var streak = 0;
    while (await hasDay(cursor)) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  /// Most played genre this month, or null when there is no history yet.
  /// No schema change: joins listening_entries against songs.
  /// The date filter compares with julianday(), never as text.
  Future<String?> getTopGenreThisMonth() async {
    final database = await db;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1).toIso8601String();
    final rows = await database.rawQuery('''
      SELECT s.genre as genre, COUNT(*) as cnt
      FROM listening_entries le
      JOIN songs s ON s.id = le.songId
      WHERE julianday(le.timestamp) >= julianday(?) AND s.genre IS NOT NULL AND s.genre != ''
      GROUP BY s.genre
      ORDER BY cnt DESC
      LIMIT 1
    ''', [start]);
    if (rows.isEmpty) return null;
    return rows.first['genre'] as String?;
  }

  Future<List<Song>> getListeningHistoryPage({
    required int limit,
    required int offset,
    Set<String>? excludedFolders,
  }) async {
    final database = await db;
    final where = <String>[];
    final args = <Object?>[];
    for (final folder in _normalizedFolders(excludedFolders)) {
      where.add("s.filePath NOT LIKE ? ESCAPE '\\'");
      args.add('${_escapeLike(folder)}/%');
    }
    if (where.isEmpty) {
      // No folder filter, so the page can be picked from the grouped history
      // first and only those songs joined: the old shape grouped the whole
      // join before LIMIT.
      final rows = await database.rawQuery(
        'SELECT s.*, m.lastTs FROM ('
        'SELECT songId, MAX(timestamp) AS lastTs FROM listening_entries '
        'GROUP BY songId ORDER BY julianday(lastTs) DESC LIMIT ? OFFSET ?'
        ') m JOIN songs s ON s.id = m.songId '
        'ORDER BY julianday(m.lastTs) DESC',
        [limit, offset],
      );
      return DBHelper._songsFromRows(rows);
    }
    final clause = 'WHERE ${where.join(' AND ')} ';
    final rows = await database.rawQuery(
      'SELECT s.*, MAX(e.timestamp) AS lastTs '
      'FROM listening_entries e JOIN songs s ON s.id = e.songId '
      '$clause GROUP BY s.id ORDER BY julianday(lastTs) DESC '
      'LIMIT ? OFFSET ?',
      [...args, limit, offset],
    );
    return DBHelper._songsFromRows(rows);
  }
}
