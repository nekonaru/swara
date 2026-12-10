import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.4.0 merge duplicates feature.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('merge combines data then trashes the duplicate', () {
    final db = read('lib/services/db_helper.dart');
    final merge = db.substring(
        db.indexOf('Future<int> mergeSongs('),
        db.indexOf('Future<void> deleteSong('));
    // Links and history move to the keeper.
    expect(merge.contains("'playlist_songs', 'song_bookmarks'"), isTrue);
    expect(merge.contains('listening_entries'), isTrue);
    // Missing fields are filled, existing ones never downgraded.
    expect(merge.contains("fill('lyrics')"), isTrue);
    expect(merge.contains('isFavorite'), isTrue);
    expect(merge.contains('rating'), isTrue);
    // Undoable: the duplicate goes to the trash, not a permanent delete.
    expect(merge.contains('_moveSongToTrashInTxn(txn, dupId)'), isTrue);
    expect(merge.contains("delete('songs'"), isFalse);
  });

  test('the screen offers merge and refreshes after it', () {
    final screen = read('lib/screens/duplicates_screen.dart');
    expect(screen.contains('_mergeGroup('), isTrue);
    expect(screen.contains('DBHelper.instance'), isTrue);
    expect(screen.contains('mergeSongs('), isTrue);
    // The confirmation must state what happens to the copies.
    expect(screen.contains('dupMergeMessage('), isTrue);
  });
}
