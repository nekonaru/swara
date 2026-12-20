import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the per-song rows that used to be left behind by trash and
// permanent deletes: notes, resume positions and cached ReplayGain.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('every permanent delete clears song_notes too', () {
    final db = read('lib/services/db_helper.dart');
    final single = db.substring(db.indexOf('Future<void> deleteSong('),
        db.indexOf('Future<List<EqProfile>> getAllEqProfiles('));
    expect(single.contains("delete('song_notes'"), isTrue);
    final bulk = db.substring(db.indexOf('Future<List<int>> deleteSongsBulk('),
        db.indexOf('Future<int> mergeSongs('));
    expect(bulk.contains("'song_notes'"), isTrue);
    final ghosts = db.substring(
        db.indexOf('deleteSongsMissingFromDevice('),
        db.indexOf('// ---------- Playback settings'));
    expect(ghosts.contains("delete('song_notes'"), isTrue);
  });

  test('trash writers capture positions replay gain and notes', () {
    final db = read('lib/services/db_helper.dart');
    final single = db.substring(
        db.indexOf('Future<bool> _moveSongToTrashInTxn('),
        db.indexOf('Future<bool> moveSongToTrash('));
    expect(single.contains("'positions':"), isTrue);
    expect(single.contains("'replayGain':"), isTrue);
    expect(single.contains("'notes':"), isTrue);
    expect(single.contains("delete('song_notes'"), isTrue);

    final bulk = db.substring(db.indexOf('Future<List<int>> moveSongsToTrash('),
        db.indexOf('Future<bool> restoreFromTrash('));
    expect(bulk.contains("loadOne('song_positions', positionsById)"), isTrue);
    expect(bulk.contains("loadOne('replay_gain', replayGainById)"), isTrue);
    expect(bulk.contains("loadOne('song_notes', notesById)"), isTrue);
    expect(bulk.contains("'song_notes',"), isTrue);
  });

  test('restore remaps the new tables and rebinds legacy rows', () {
    final db = read('lib/services/db_helper.dart');
    final restore = db.substring(db.indexOf('Future<bool> restoreFromTrash('),
        db.indexOf('Future<void> deleteTrashEntry('));
    expect(restore.contains("('song_positions', 'positions')"), isTrue);
    expect(restore.contains("('replay_gain', 'replayGain')"), isTrue);
    expect(restore.contains("('song_notes', 'notes')"), isTrue);
    expect(restore.contains(r'payload.containsKey(entry.$2)'), isTrue);
  });

  test('merge copies the new tables to a keeper that lacks them', () {
    final db = read('lib/services/db_helper.dart');
    final merge = db.substring(db.indexOf('Future<int> mergeSongs('),
        db.indexOf('Future<void> deleteSong('));
    expect(merge.contains("'song_positions'"), isTrue);
    expect(merge.contains("'replay_gain'"), isTrue);
    expect(merge.contains("'song_notes'"), isTrue);
  });
}
