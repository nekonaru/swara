import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.2.5 performance pass.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('the scanner sends ids, not every stored song row', () {
    final scanner = read('lib/services/library_scanner.dart');
    expect(scanner.contains("'existingIds': dbIdsAtScanStart.toList()"), isTrue);
    expect(scanner.contains('existingById'), isFalse);
  });

  test('trash moves preload and batch instead of nine queries per song', () {
    final db = read('lib/services/db_helper.dart');
    final trash = db.substring(
        db.indexOf('Future<List<int>> moveSongsToTrash('),
        db.indexOf('Future<bool> restoreFromTrash('));
    expect(trash.contains('txn.batch()'), isTrue);
    expect(trash.contains('await txn.query'), isTrue);
    // The per-song helper is still used by the single-song path only.
    expect(trash.contains('_moveSongToTrashInTxn'), isFalse);
  });

  test('the v3 restore preloads reads and batches writes', () {
    final backup = read('lib/services/backup_service.dart');
    expect(backup.contains('final batch = database.batch();'), isTrue);
    expect(backup.contains('batch.commit(continueOnError: true'), isTrue);
    // No per-song helper round trips inside the v3 loop anymore.
    final loopStart = backup.indexOf('for (final (localId, raw) in resolvedV3Songs)');
    final loopEnd = backup.indexOf('await batch.commit(');
    final loop = backup.substring(loopStart, loopEnd);
    expect(loop.contains('await DBHelper.instance.'), isFalse);
  });

  test('the v9 album index is dropped but the used artist index is not', () {
    final db = read('lib/services/db_helper.dart');
    expect(db.contains("DROP INDEX IF EXISTS idx_songs_album'"), isTrue);
    expect(db.contains("DROP INDEX IF EXISTS idx_songs_artist'"), isFalse);
  });
}
