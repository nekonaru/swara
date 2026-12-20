import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:swara/models/song.dart';
import 'package:swara/services/db_helper.dart';

// Lazy lyrics: list paths load songs without the lyrics column, so a Song can
// carry null lyrics even though the row has some stored. Null must mean "not
// loaded" everywhere: it is never written back over stored lyrics.
void main() {
  const dbName = 'test_lazy_lyrics.db';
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

  Future<void> insertSong({int id = 1, String? lyrics}) async {
    await db.insert('songs', {
      'id': id,
      'filePath': '/music/song$id.mp3',
      'title': 'Song $id',
      'artist': 'Artist',
      'album': 'Album',
      'lyrics': encodeLyricsForDb(lyrics),
    });
  }

  test('getAllSongs leaves lyrics out by default and includes them on request',
      () async {
    await insertSong(lyrics: 'stored words');
    final lazy = await DBHelper.instance.getAllSongs();
    expect(lazy.single.lyrics, isNull);
    final full = await DBHelper.instance.getAllSongs(includeLyrics: true);
    expect(full.single.lyrics, 'stored words');
  });

  test('getLyrics returns one song, decoding compressed rows', () async {
    await insertSong(lyrics: 'compressed words');
    // Sanity: the row really is stored compressed.
    final raw = await db.query('songs', columns: ['lyrics']);
    expect(raw.single['lyrics'] as String, startsWith('gz:'));
    expect(await DBHelper.instance.getLyrics(1), 'compressed words');
    expect(await DBHelper.instance.getLyrics(2), isNull);
  });

  test('getAllLyrics returns every song keyed by id', () async {
    await insertSong(id: 1, lyrics: 'one');
    await insertSong(id: 2);
    final all = await DBHelper.instance.getAllLyrics();
    expect(all[1], 'one');
    expect(all[2], isNull);
  });

  test('countSongsWithoutLyrics ignores songs that have any lyrics', () async {
    await insertSong(id: 1, lyrics: 'one');
    await insertSong(id: 2);
    await insertSong(id: 3, lyrics: '');
    expect(await DBHelper.instance.countSongsWithoutLyrics(), 2);
  });

  test('updateSongMetadata never erases stored lyrics with a null field',
      () async {
    await insertSong(lyrics: 'keep me');
    final lazy = (await DBHelper.instance.getAllSongs()).single;
    expect(lazy.lyrics, isNull);
    lazy.title = 'Renamed';
    await DBHelper.instance.updateSongMetadata(lazy);
    expect(await DBHelper.instance.getLyrics(1), 'keep me');
    final row = await db.query('songs', columns: ['title']);
    expect(row.single['title'], 'Renamed');
  });

  test('updateSongMetadata writes an explicit empty string to clear lyrics',
      () async {
    await insertSong(lyrics: 'clear me');
    final lazy = (await DBHelper.instance.getAllSongs()).single;
    lazy.lyrics = '';
    await DBHelper.instance.updateSongMetadata(lazy);
    expect(await DBHelper.instance.getLyrics(1), '');
  });

  test('updateSongMetadataBulk never erases stored lyrics with a null field',
      () async {
    await insertSong(id: 1, lyrics: 'keep one');
    await insertSong(id: 2, lyrics: 'keep two');
    final lazy = await DBHelper.instance.getAllSongs();
    expect(lazy.every((s) => s.lyrics == null), isTrue);
    for (final song in lazy) {
      song.title = 'Bulk ${song.id}';
    }
    await DBHelper.instance.updateSongMetadataBulk(lazy);
    expect(await DBHelper.instance.getLyrics(1), 'keep one');
    expect(await DBHelper.instance.getLyrics(2), 'keep two');
  });

  test('applyEnrichedMetadata never erases stored lyrics with a null field',
      () async {
    await insertSong(lyrics: 'keep me');
    final lazy = (await DBHelper.instance.getAllSongs()).single;
    lazy.albumArtUrl = 'https://example.com/art.jpg';
    await DBHelper.instance.applyEnrichedMetadata(lazy);
    expect(await DBHelper.instance.getLyrics(1), 'keep me');
    final row = await db.query('songs', columns: ['albumArtUrl']);
    expect(row.single['albumArtUrl'], 'https://example.com/art.jpg');
  });
}
