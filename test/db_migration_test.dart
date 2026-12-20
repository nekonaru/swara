import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:swara/services/db_helper.dart';

// Migration guard: a database from the oldest practical schema must open at
// the current version and end up with every table and column the app uses.
// The v2 schema below is the real one shipped back then (v1 tables plus the
// playlist position column), not a hand-made approximation.
const _v2Schema = <String>[
  '''
  CREATE TABLE songs(
    id INTEGER PRIMARY KEY,
    filePath TEXT UNIQUE,
    title TEXT,
    artist TEXT,
    album TEXT,
    genre TEXT,
    region TEXT,
    albumArtPath TEXT,
    albumArtUrl TEXT,
    lyrics TEXT,
    durationMs INTEGER,
    isFavorite INTEGER DEFAULT 0,
    lastPlayedAt TEXT
  )
  ''',
  '''
  CREATE TABLE listening_entries(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    songId INTEGER,
    timestamp TEXT,
    listenedMs INTEGER
  )
  ''',
  '''
  CREATE TABLE playlists(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT UNIQUE,
    createdAt TEXT
  )
  ''',
  '''
  CREATE TABLE playlist_songs(
    playlistId INTEGER,
    songId INTEGER,
    addedAt TEXT,
    position INTEGER DEFAULT 0,
    PRIMARY KEY (playlistId, songId)
  )
  ''',
  '''
  CREATE TABLE folders(
    path TEXT PRIMARY KEY,
    includeInLibrary INTEGER DEFAULT 1
  )
  ''',
];

const _expectedTables = <String>[
  'songs',
  'song_notes',
  'queue_presets',
  'artist_profiles',
  'label_colors',
  'metadata_history',
  'listening_entries',
  'playlists',
  'playlist_songs',
  'folders',
  'metadata_cache',
  'synced_lyrics',
  'song_bookmarks',
  'song_path_aliases',
  'song_labels',
  'trash_songs',
  'song_playback_settings',
  'folder_playback_settings',
  'song_positions',
  'eq_profiles',
  'replay_gain',
  'smart_collections',
];

void main() {
  const dbName = 'test_migration.db';
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Own file: test files run in parallel and must never share one DB.
    DBHelper.databaseFileName = dbName;
  });

  Future<Set<String>> tableNames(Database db) async {
    final rows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'");
    return rows.map((r) => r['name'] as String).toSet();
  }

  Future<Set<String>> columnNames(Database db, String table) async {
    final rows = await db.rawQuery('PRAGMA table_info($table)');
    return rows.map((r) => r['name'] as String).toSet();
  }

  test('a v2 database migrates to the current schema', () async {
    final path = p.join(await getDatabasesPath(), dbName);
    await deleteDatabase(path);
    final legacy = await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        for (final sql in _v2Schema) {
          await db.execute(sql);
        }
      },
    );
    // A v2 install has real user data; the upgrade must keep it.
    await legacy.insert('songs', {'title': 'Old song', 'artist': 'A'});
    await legacy.close();

    final db = await DBHelper.instance.db;
    try {
      expect(await db.getVersion(), 20);
      final tables = await tableNames(db);
      for (final table in _expectedTables) {
        expect(tables, contains(table), reason: 'missing table $table');
      }
      expect(await columnNames(db, 'songs'),
          containsAll(['addedAt', 'metadataScanned', 'rating']));
      expect(await columnNames(db, 'playlists'),
          containsAll(['folder', 'isAuto', 'rule']));
      expect(await columnNames(db, 'playlist_songs'), contains('position'));
      expect(await columnNames(db, 'synced_lyrics'), contains('offsetMs'));
      // The pre-existing row survived the whole chain.
      final rows = await db.query('songs', where: 'title = ?', whereArgs: ['Old song']);
      expect(rows, hasLength(1));
    } finally {
      await db.close();
      DBHelper.instance.resetForTest();
      await deleteDatabase(path);
    }
  });

  test('onUpgrade blocks are in ascending version order', () {
    final source = File('lib/services/db_helper.dart').readAsStringSync();
    final from =
        source.indexOf('onUpgrade: (db, oldVersion, newVersion) async {');
    expect(from, greaterThanOrEqualTo(0));
    final to = source.indexOf(
        '// No automatic prune of listening_entries here', from);
    expect(to, greaterThan(from));
    final versions = RegExp(r'if \(oldVersion < (\d+)\)')
        .allMatches(source.substring(from, to))
        .map((m) => int.parse(m.group(1)!))
        .toList();
    expect(versions, isNotEmpty);
    for (var i = 1; i < versions.length; i++) {
      expect(versions[i], greaterThan(versions[i - 1]),
          reason: 'migration blocks must run in ascending order: $versions');
    }
  });

  test('a v19 database only runs the v20 block', () async {
    // Build the v19 shape from a current database: dropping the v20 tables
    // and setting the version back is exactly what a pre-v20 file looks like
    // for this block's purposes.
    final path = p.join(await getDatabasesPath(), dbName);
    await deleteDatabase(path);
    final current = await DBHelper.instance.db;
    await current.close();
    DBHelper.instance.resetForTest();

    final raw = await openDatabase(path);
    for (final table in [
      'song_positions',
      'eq_profiles',
      'replay_gain',
      'smart_collections',
    ]) {
      await raw.execute('DROP TABLE IF EXISTS $table');
    }
    await raw.setVersion(19);
    await raw.close();

    final db = await DBHelper.instance.db;
    try {
      expect(await db.getVersion(), 20);
      final tables = await tableNames(db);
      expect(
          tables,
          containsAll([
            'song_positions',
            'eq_profiles',
            'replay_gain',
            'smart_collections',
          ]));
    } finally {
      await db.close();
      DBHelper.instance.resetForTest();
      await deleteDatabase(path);
    }
  });
}
