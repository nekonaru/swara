import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:swara/services/db_helper.dart';

// Behavior tests for the v8 local extras split out of db_helper.dart:
// notes, label colors, queue presets and artist profiles.
void main() {
  const dbName = 'test_db_v8_extras.db';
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

  test('notes are trimmed, empty deletes and search escapes wildcards',
      () async {
    final helper = DBHelper.instance;
    expect(await helper.getNote(1), '');
    await helper.setNote(1, '  hello world  ');
    expect(await helper.getNote(1), 'hello world');
    await helper.setNote(1, '   ');
    expect(await helper.getNote(1), '');
    await helper.setNote(2, '100% chorus');
    // A literal % must match itself, not act as a LIKE wildcard.
    final hits = await helper.searchNotes('100%');
    expect(hits.single.$1, '100% chorus');
    expect(hits.single.$2, 2);
    expect(await helper.searchNotes('100X'), isEmpty);
  });

  test('label colors upsert per label', () async {
    final helper = DBHelper.instance;
    expect(await helper.getLabelColors(), isEmpty);
    await helper.setLabelColor('Rock', 0xFFAA0000);
    await helper.setLabelColor('Rock', 0xFF00AA00);
    await helper.setLabelColor('Pop', 0xFF0000AA);
    final colors = await helper.getLabelColors();
    expect(colors['Rock'], 0xFF00AA00);
    expect(colors['Pop'], 0xFF0000AA);
  });

  test('queue presets round trip and delete', () async {
    final helper = DBHelper.instance;
    await helper.saveQueuePreset(' Morning ', [3, 1, 2]);
    final presets = await helper.getQueuePresets();
    expect(presets.single.$2, 'Morning');
    expect(await helper.loadQueuePreset(presets.single.$1), [3, 1, 2]);
    await helper.deleteQueuePreset(presets.single.$1);
    expect(await helper.getQueuePresets(), isEmpty);
    expect(await helper.loadQueuePreset(999), isEmpty);
  });

  test('artist profiles round trip', () async {
    final helper = DBHelper.instance;
    expect(await helper.getArtistProfile('Ace'), isEmpty);
    await helper.setArtistProfile('Ace',
        gainDb: -2.5, skipStartMs: 1000, skipEndMs: 2000, speed: 1.1);
    final one = await helper.getArtistProfile('Ace');
    expect(one['gainDb'], -2.5);
    expect(one['skipStartMs'], 1000);
    final all = await helper.getAllArtistProfiles();
    expect(all['Ace']!['skipEndMs'], 2000);
  });
}
