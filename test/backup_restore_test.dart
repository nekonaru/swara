import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:swara/models/song.dart';
import 'package:swara/services/backup_service.dart';
import 'package:swara/services/db_helper.dart';
import 'package:swara/utils/backup_crypto.dart';

// Behavior tests for backup export and restore against a real ffi database.
// They replace source-text guards for identity matching and restore counters.
void main() {
  const dbName = 'test_backup_restore.db';
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late String dbPath;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dbPath = p.join(await getDatabasesPath(), dbName);
    DBHelper.databaseFileName = dbName;
    await deleteDatabase(dbPath);
    db = await DBHelper.instance.db;
  });

  tearDown(() async {
    await db.close();
    DBHelper.instance.resetForTest();
    await deleteDatabase(dbPath);
  });

  Future<void> seed() async {
    await db.insert('songs', {
      'id': 1,
      'filePath': '/music/alpha.mp3',
      'title': 'Alpha',
      'artist': 'Ace',
      'album': 'First',
      'lyrics': encodeLyricsForDb('stored words'),
      'durationMs': 120000,
      'isFavorite': 1,
      'lastPlayedAt': '2026-01-02T03:04:05.000',
    });
    await db.insert('playlists', {
      'id': 10,
      'name': 'Mix',
      'createdAt': '2026-01-01T00:00:00.000',
    });
    await db.insert('playlist_songs', {
      'playlistId': 10,
      'songId': 1,
      'addedAt': '2026-01-01T00:00:00.000',
      'position': 0,
    });
    await db.insert('synced_lyrics', {
      'songId': 1,
      'lrc': '[00:01.00]line',
      'fetchedAt': '2026-01-02T00:00:00.000',
      'offsetMs': 250,
    });
    await db.insert('listening_entries', {
      'songId': 1,
      'timestamp': '2026-01-02T03:00:00.000',
      'listenedMs': 60000,
    });
  }

  test('restore brings back lyrics, title, favorite, synced lyrics, '
      'playlist and history', () async {
    await seed();
    final raw = await BackupService.exportLibrary();
    expect(raw.contains('stored words'), isTrue,
        reason: 'export must include lyrics');
    final counts = await BackupService.verifyBackupBytes(utf8.encode(raw));
    expect(counts.songs, 1);
    expect(counts.playlists, 1);
    expect(counts.lyrics, 1);

    // Damage the local state the way a reinstall plus rescan would.
    await db.update(
        'songs',
        {
          'title': 'Unknown Title',
          'lyrics': '',
          'isFavorite': 0,
          'lastPlayedAt': null,
        },
        where: 'id = 1');
    await db.delete('synced_lyrics');
    await db.delete('playlist_songs');
    await db.delete('playlists');
    await db.delete('listening_entries');

    final result = await BackupService.importLibrary(raw);
    expect(result.songsMatched, 1);
    expect(result.lyricsRestored, 1);
    expect(result.syncedLyricsRestored, 1);
    expect(result.lyricOffsetsRestored, 1);
    expect(result.playlistsCreated, 1);
    expect(result.playlistMembersAdded, 1);
    expect(result.favoritesRestored, 1);
    expect(result.listeningEntriesRestored, 1);

    final row = (await db.query('songs', where: 'id = 1')).single;
    expect(row['title'], 'Alpha');
    expect(row['isFavorite'], 1);
    expect(decodeLyricsFromDb(row['lyrics']), 'stored words');
    final playlist =
        (await db.query('playlists', where: "name = 'Mix'")).single;
    expect(playlist['name'], 'Mix');
    expect(
        await db.query('playlist_songs',
            where: 'playlistId = ?', whereArgs: [playlist['id']]),
        hasLength(1));
    expect(await db.query('synced_lyrics'), hasLength(1));
    expect(await db.query('listening_entries'), hasLength(1));
  });

  test('preferences and excluded folders survive export and restore',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('skipSilence', true);
    await prefs.setBool('rememberSongPosition', false);
    await prefs.setInt('listening_goal_minutes_v5', 45);
    await prefs.setStringList('library_tab_config_v2', ['songs:1', 'albums:0']);
    await db.insert(
        'folders', {'path': '/music/private', 'includeInLibrary': 0});

    final raw = await BackupService.exportLibrary();

    // Wipe the way a fresh install would start.
    for (final key in [
      'skipSilence',
      'rememberSongPosition',
      'listening_goal_minutes_v5',
      'library_tab_config_v2',
    ]) {
      await prefs.remove(key);
    }
    await db.delete('folders');

    await BackupService.importLibrary(raw);

    final restored = await SharedPreferences.getInstance();
    expect(restored.getBool('skipSilence'), isTrue);
    expect(restored.getBool('rememberSongPosition'), isFalse);
    expect(restored.getInt('listening_goal_minutes_v5'), 45);
    expect(restored.getStringList('library_tab_config_v2'),
        ['songs:1', 'albums:0']);
    expect(await DBHelper.instance.getExcludedFolders(),
        contains('/music/private'));
  });

  test('identity falls back to a case-folded path, in preview and import',
      () async {
    await db.insert('songs', {
      'id': 1,
      'filePath': '/Music/Alpha.mp3',
      'title': 'Alpha',
      'artist': 'Ace',
      'album': 'First',
      'durationMs': 120000,
    });
    final raw = await BackupService.exportLibrary();
    // Older builds lowercased every identity; the file is still the same.
    await db.update('songs', {'filePath': '/music/alpha.mp3'},
        where: 'id = 1');

    final preview = await BackupService.previewBackup(raw);
    expect(preview.matched, 1,
        reason: 'preview must use the same normalization as the importer');
    expect(preview.unmatched, 0);

    final result = await BackupService.importLibrary(raw);
    expect(result.songsMatched, 1);
    expect(result.songsUnmatched, 0);
  });

  test('an encrypted envelope verifies and imports with the password',
      () async {
    await seed();
    final raw = await BackupService.exportLibrary();
    // A low iteration count keeps the test fast; the envelope carries it.
    final envelope = encryptBackup(raw, 'pw', iterations: 1000);

    final counts =
        await BackupService.verifyEncryptedBackup(envelope, 'pw');
    expect(counts.songs, 1);
    await expectLater(BackupService.verifyEncryptedBackup(envelope, ''),
        throwsA(isA<BackupPasswordRequired>()));
    await expectLater(BackupService.verifyEncryptedBackup(envelope, 'bad'),
        throwsA(isA<BackupPasswordWrong>()));

    // The import path unwraps the same envelope and keeps the typed errors.
    await expectLater(BackupService.importLibrary(envelope),
        throwsA(isA<BackupPasswordRequired>()));
    await expectLater(BackupService.importLibrary(envelope, password: 'bad'),
        throwsA(isA<BackupPasswordWrong>()));
    final result =
        await BackupService.importLibrary(envelope, password: 'pw');
    expect(result.songsMatched, 1);
  });
}
