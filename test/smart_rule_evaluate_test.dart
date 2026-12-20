import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:swara/models/smart_rule.dart';
import 'package:swara/services/db_helper.dart';
import 'package:swara/services/smart_playlist_service.dart';

// Behavior tests for smart rule evaluation: real rows in an in-memory style
// ffi database instead of reading the service source.
void main() {
  const dbName = 'test_smart_rule.db';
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
    await db.insert('songs', {
      'id': 1,
      'filePath': '/music/rock/alpha.mp3',
      'title': 'Alpha',
      'artist': 'Ace',
      'album': 'First',
      'genre': 'Rock',
      'isFavorite': 1,
      'lastPlayedAt': DateTime.now()
          .subtract(const Duration(days: 200))
          .toIso8601String(),
      'addedAt': DateTime.now()
          .subtract(const Duration(days: 2))
          .toIso8601String(),
      'durationMs': 200000,
    });
    await db.insert('songs', {
      'id': 2,
      'filePath': '/music/pop/beta.mp3',
      'title': 'Beta',
      'artist': 'Bex',
      'album': 'Second',
      'genre': 'Pop',
      'isFavorite': 0,
      'lastPlayedAt': null,
      'addedAt': DateTime.now()
          .subtract(const Duration(days: 400))
          .toIso8601String(),
      'durationMs': 90000,
    });
    await db.insert('songs', {
      'id': 3,
      'filePath': '/music/rock/gamma.mp3',
      'title': 'Gamma',
      'artist': 'Cid',
      'album': 'Third',
      'genre': 'Rock',
      'isFavorite': 1,
      'lastPlayedAt': DateTime.now().toIso8601String(),
      'addedAt': DateTime.now().toIso8601String(),
      'durationMs': 300000,
    });
  });

  tearDown(() async {
    await db.close();
    DBHelper.instance.resetForTest();
    await deleteDatabase(dbPath);
  });

  SmartRule rule(List<SmartCriterion> criteria,
          {String match = 'all',
          String order = 'title_asc',
          int? limit,
          int salt = 0}) =>
      SmartRule(
          criteria: criteria,
          match: match,
          order: order,
          limit: limit,
          salt: salt);

  test('text contains is case insensitive', () async {
    final ids = await SmartPlaylistService.instance
        .evaluate(rule([const SmartCriterion(field: SmartField.genre, op: SmartOp.contains, value: 'rock')]));
    expect(ids, [1, 3]);
  });

  test('all requires every criterion, any requires one', () async {
    final all = [
      const SmartCriterion(field: SmartField.genre, op: SmartOp.equals, value: 'Rock'),
      const SmartCriterion(field: SmartField.favorite, op: SmartOp.isTrue),
    ];
    expect(await SmartPlaylistService.instance.evaluate(rule(all)), [1, 3]);
    final any = [
      const SmartCriterion(field: SmartField.genre, op: SmartOp.equals, value: 'Rock'),
      const SmartCriterion(field: SmartField.artist, op: SmartOp.equals, value: 'Bex'),
    ];
    expect(await SmartPlaylistService.instance.evaluate(rule(any, match: 'any')),
        [1, 2, 3]);
    expect(await SmartPlaylistService.instance.evaluate(rule(any)), isEmpty);
  });

  test('beforeDays on lastPlayed keeps never played songs', () async {
    final ids = await SmartPlaylistService.instance.evaluate(rule([
      const SmartCriterion(
          field: SmartField.lastPlayed, op: SmartOp.beforeDays, value: 90),
    ]));
    // Song 2 was never played: it counts as forgotten, not as fresh.
    expect(ids, [1, 2]);
  });

  test('afterDays on addedAt only keeps recent additions', () async {
    final ids = await SmartPlaylistService.instance.evaluate(rule([
      const SmartCriterion(
          field: SmartField.addedAt, op: SmartOp.afterDays, value: 30),
    ]));
    expect(ids, [1, 3]);
  });

  test('numeric comparison and limit apply', () async {
    final ids = await SmartPlaylistService.instance.evaluate(rule([
      const SmartCriterion(
          field: SmartField.duration, op: SmartOp.gte, value: 200000),
    ], limit: 1));
    expect(ids, [1]);
  });

  test('a crafted non-finite value is unsupported, not a throw', () async {
    final infinite = jsonDecode('1e999') as num;
    expect(infinite.isFinite, isFalse);
    for (final field in [SmartField.lastPlayed, SmartField.duration]) {
      final ids = await SmartPlaylistService.instance.evaluate(rule([
        SmartCriterion(field: field, op: SmartOp.gte, value: infinite),
      ]));
      expect(ids, isNull,
          reason: '$field must refuse to evaluate an infinite value');
    }
  });

  test('an unsupported operator is unsupported, not an empty match',
      () async {
    final ids = await SmartPlaylistService.instance.evaluate(rule([
      const SmartCriterion(
          field: SmartField.favorite, op: SmartOp.contains, value: 'x'),
    ]));
    expect(ids, isNull,
        reason: 'callers must keep the playlist instead of wiping it');
  });

  test('random_daily is stable within a day and honors the limit', () async {
    final r = rule(const [], order: 'random_daily', limit: 2, salt: 7);
    final first = await SmartPlaylistService.instance.evaluate(r);
    final second = await SmartPlaylistService.instance.evaluate(r);
    expect(first, hasLength(2));
    expect(second, first);
  });
}
