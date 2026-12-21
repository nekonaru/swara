import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:swara/services/db_helper.dart';

// Behavior tests for the per-song resume position: save, replace, read,
// clear one, clear all and the permanent-delete cascade.
void main() {
  const dbName = 'test_song_positions.db';
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late String dbPath;

  setUp(() async {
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

  test('positions round trip and the newest save wins', () async {
    final helper = DBHelper.instance;
    expect(await helper.getSongPosition(7), isNull);
    await helper.saveSongPosition(7, 42000);
    expect(await helper.getSongPosition(7), 42000);
    await helper.saveSongPosition(7, 90000);
    expect(await helper.getSongPosition(7), 90000);
    // One row per song, not one per save.
    final rows =
        await db.query('song_positions', where: 'songId = ?', whereArgs: [7]);
    expect(rows, hasLength(1));
  });

  test('non positive saves are ignored', () async {
    final helper = DBHelper.instance;
    await helper.saveSongPosition(0, 5000);
    await helper.saveSongPosition(-1, 5000);
    await helper.saveSongPosition(7, 0);
    await helper.saveSongPosition(7, -10);
    expect(await db.query('song_positions'), isEmpty);
    expect(await helper.getSongPosition(7), isNull);
  });

  test('clear removes one song or every song', () async {
    final helper = DBHelper.instance;
    await helper.saveSongPosition(1, 10000);
    await helper.saveSongPosition(2, 20000);
    await helper.clearSongPosition(1);
    expect(await helper.getSongPosition(1), isNull);
    expect(await helper.getSongPosition(2), 20000);
    await helper.clearAllSongPositions();
    expect(await helper.getSongPosition(2), isNull);
    expect(await db.query('song_positions'), isEmpty);
  });

  test('a permanent delete never leaves an orphan position', () async {
    final helper = DBHelper.instance;
    await helper.saveSongPosition(3, 30000);
    await helper.deleteSong(3);
    expect(await helper.getSongPosition(3), isNull);
  });
}
