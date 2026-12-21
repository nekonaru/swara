import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:swara/services/db_helper.dart';

// Behavior tests for the stored EQ profiles: upsert per scope and key,
// delete one, and the defensive skips for blank values.
void main() {
  const dbName = 'test_eq_profiles.db';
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

  test('profiles round trip and upsert on the same scope and key', () async {
    final helper = DBHelper.instance;
    expect(await helper.getAllEqProfiles(), isEmpty);
    await helper.setEqProfile('folder', '/music/live', 'Bass Boost');
    await helper.setEqProfile('genre', 'Rock', 'Rock');
    var profiles = await helper.getAllEqProfiles();
    expect(profiles, hasLength(2));
    expect(profiles.where((p) => p.scope == 'folder').single.preset,
        'Bass Boost');

    // Same scope and key replaces instead of adding a second row.
    await helper.setEqProfile('folder', '/music/live', 'Vocal');
    profiles = await helper.getAllEqProfiles();
    expect(profiles, hasLength(2));
    expect(profiles.where((p) => p.scope == 'folder').single.preset, 'Vocal');
  });

  test('blank keys or presets are ignored', () async {
    final helper = DBHelper.instance;
    await helper.setEqProfile('folder', '', 'Rock');
    await helper.setEqProfile('folder', '/music', '');
    expect(await helper.getAllEqProfiles(), isEmpty);
  });

  test('delete removes only the matching scope and key', () async {
    final helper = DBHelper.instance;
    await helper.setEqProfile('folder', '/music', 'Rock');
    await helper.setEqProfile('genre', 'Rock', 'Pop');
    await helper.deleteEqProfile('folder', '/music');
    final profiles = await helper.getAllEqProfiles();
    expect(profiles, hasLength(1));
    expect(profiles.single.scope, 'genre');
    expect(profiles.single.preset, 'Pop');
  });
}
