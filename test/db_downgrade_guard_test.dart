import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swara/services/db_helper.dart';

// Guard: opening a database written by a newer build must refuse cleanly.
// Neither sqflite default is acceptable: no callback silently relabels the
// newer schema as older, and onDatabaseDowngradeDelete destroys the library.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  String region(String source, String start, String end) {
    final from = source.indexOf(start);
    expect(from, greaterThanOrEqualTo(0), reason: 'missing start: $start');
    final to = source.indexOf(end, from);
    expect(to, greaterThan(from), reason: 'missing end: $end');
    return source.substring(from, to);
  }

  test('openDatabase refuses a downgrade instead of deleting or relabeling',
      () {
    final db = read('lib/services/db_helper.dart');
    final open = region(db, 'return openDatabase(', 'onConfigure:');
    expect(open.contains('onDowngrade:'), isTrue,
        reason: 'without it sqflite rewrites user_version down silently');
    expect(open.contains('onDowngrade: onDatabaseDowngradeDelete'), isFalse,
        reason: 'deleting the database loses the whole library');
    final callback = region(db, 'onDowngrade:', 'onConfigure:');
    expect(callback.contains('throw DatabaseDowngradeException'), isTrue);
    expect(callback.contains('deleteDatabase'), isFalse);
  });

  test('the downgrade error carries a message the UI can show', () {
    const error = DatabaseDowngradeException(22, 20);
    expect(error.toString(), contains('v22'));
    expect(error.toString(), contains('v20'));
    expect(error.userMessage, contains('newer version'),
        reason: 'English is the default locale');
    expect(error.userMessage, contains('v22'));
    expect(error.userMessage, contains('v20'));
  });
}
