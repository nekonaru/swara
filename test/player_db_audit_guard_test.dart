import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the playback and database audit round. One test per finding.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('trash restore reads the list payload the trash writers store', () {
    final db = read('lib/services/db_helper.dart');
    final restore = db.substring(
        db.indexOf('Future<bool> restoreFromTrash('),
        db.indexOf('Future<void> deleteTrashEntry('));
    // Both writers store lyrics and playback as a list of rows, so the
    // restore must accept a list and not only a bare map.
    expect(restore.contains('raw is List'), isTrue);
    expect(restore.contains('for (final item in items)'), isTrue);
    final trash = db.substring(
        db.indexOf('Future<List<int>> moveSongsToTrash('),
        db.indexOf('Future<bool> restoreFromTrash('));
    expect(trash.contains('lyricsById[id] != null ? [lyricsById[id]!]'), isTrue);
    expect(trash.contains('playbackById[id] != null ? [playbackById[id]!]'),
        isTrue);
  });

  test('every permanent bulk delete clears the per-song rows too', () {
    final db = read('lib/services/db_helper.dart');
    // The single delete clears both tables; the bulk paths must match or the
    // rows stay orphaned and a reused id inherits them.
    final single =
        db.substring(db.indexOf('Future<void> deleteSong('),
            db.indexOf('Future<List<EqProfile>> getAllEqProfiles('));
    expect(single.contains("delete('song_positions'"), isTrue);
    expect(single.contains("delete('replay_gain'"), isTrue);
    final bulk = db.substring(db.indexOf('Future<List<int>> deleteSongsBulk('),
        db.indexOf('Future<int> mergeSongs('));
    expect(bulk.contains("'song_positions'"), isTrue);
    expect(bulk.contains("'replay_gain'"), isTrue);
    final ghosts = db.substring(
        db.indexOf('deleteSongsMissingFromDevice('),
        db.indexOf('// ---------- Playback settings'));
    expect(ghosts.contains("delete('song_positions'"), isTrue);
    expect(ghosts.contains("delete('replay_gain'"), isTrue);
  });

  test('the resume watchdog checks the playback generation it captured', () {
    final player = read('lib/services/player_service.dart');
    expect(player.contains('final watchPlayGen = _playGeneration;'), isTrue);
    expect(player.contains('watchPlayGen != _playGeneration'), isTrue);
    // The pause generation must never be compared against the play one.
    expect(player.contains('watchGen != _playGeneration'), isFalse);
  });

  test('position listener changes are serialized on one chain', () {
    final player = read('lib/services/player_service.dart');
    final region = player.substring(
        player.indexOf('Future<void> _subscribePosition()'),
        player.indexOf('Future<void> _saveResumeState()'));
    expect('_positionSubChain.then'.allMatches(region).length, 2);
    expect('_positionSubChain = next.catchError'.allMatches(region).length, 2);
  });

  test('disabling crossfade aborts a running fade before releasing', () {
    final player = read('lib/services/player_service.dart');
    final setter = player.substring(
        player.indexOf('void setCrossfadeEnabled(bool value)'),
        player.indexOf('// Set the crossfade overlap'));
    final abort = setter.indexOf('_abortCrossfadeForQueueEdit()');
    final release = setter.indexOf('_releaseCrossfadePlayer()');
    // The abort restores the audible volume; a bare cancel would not.
    expect(abort >= 0 && abort < release, isTrue);
  });

  test('changing shuffle weights cancels an in-flight crossfade first', () {
    final player = read('lib/services/player_service.dart');
    final setter = player.substring(
        player.indexOf('Future<void> setShuffleWeights('),
        player.indexOf('/// Weighted random order'));
    final abort = setter.indexOf('_abortCrossfadeForQueueEdit()');
    final reorder = setter.indexOf('_shuffledTailAfter');
    expect(abort >= 0 && abort < reorder, isTrue);
  });

  test('the folder A-Z jump includes the header sliver extent', () {
    final screen = read('lib/screens/extra_screens.dart');
    final jump = screen.substring(
        screen.indexOf('void _jumpToLetter'),
        screen.indexOf('String _sortLabel(_SongSortOption'));
    expect(jump.contains('_headerKey'), isTrue);
    expect(jump.contains('headerExtent + index *'), isTrue);
    expect(screen.contains('key: _headerKey'), isTrue);
  });

  test('a failing folder scan batch does not wedge the scanning state', () {
    final screen = read('lib/screens/extra_screens.dart');
    final scan = screen.substring(
        screen.indexOf('Future<void> _scanThisFolder('),
        screen.indexOf('String _sortLabel(_SongSortOption'));
    expect(scan.contains('Folder scan failed'), isTrue);
    expect(scan.contains('Folder reload after scan failed'), isTrue);
  });

  test('daily listening buckets by the local day, not the parsed UTC day', () {
    final db = read('lib/services/db_helper_history.dart');
    final daily = db.substring(
        db.indexOf('Future<Map<DateTime, int>> getDailyListeningLast7Days('),
        db.indexOf('Future<List<MapEntry<int, int>>> getTopSongIds('));
    // A timestamp with an offset parses as UTC, so its UTC fields can land on
    // the previous day. The bucket key must come from the local time.
    expect(daily.contains('ts.toLocal()'), isTrue);
    expect(daily.contains('DateTime(local.year, local.month, local.day)'),
        isTrue);
    expect(daily.contains('DateTime(ts.year, ts.month, ts.day)'), isFalse);
    // The corrupt-row skip stays.
    expect(daily.contains('if (ts == null) continue;'), isTrue);
  });

  test('the library A-Z jump includes the header sliver extent', () {
    final screen = read('lib/screens/library_screen.dart');
    final jump = screen.substring(
        screen.indexOf('void _jumpToLetter'),
        screen.indexOf('// Single source of truth for the selection'));
    expect(jump.contains('_headerKey'), isTrue);
    expect(jump.contains('headerExtent + index *'), isTrue);
    expect(screen.contains('key: _headerKey'), isTrue);
  });

  test('the art cache touch handles the future error it cannot catch', () {
    final cache = read('lib/services/art_cache_service.dart');
    expect(cache.contains('setLastModified(now).catchError'), isTrue);
  });

  test('a snapshot export holds the restore lock, not just waits for it', () {
    final service = read('lib/services/snapshot_service.dart');
    final create = service.substring(
        service.indexOf('Future<SnapshotInfo?> createSnapshot('),
        service.indexOf('/// Snapshots beyond'));
    expect(create.contains('_exportExclusive()'), isTrue);
    // Waiting once let a restore start mid-export and interleave with it.
    expect(create.contains('await previousRestore.catchError'), isFalse);
    final helper = service.substring(
        service.indexOf('Future<String> _exportExclusive()'),
        service.indexOf('SnapshotInfo? _parse('));
    expect(helper.contains('_restoreLock = release.future'), isTrue);
    expect(helper.contains('release.complete()'), isTrue);
  });

  test('a failed auto playlist sync releases the guard', () {
    final screen = read('lib/screens/collections_screen.dart');
    final sync = screen.substring(
        screen.indexOf('Future<void> _ensureAutoPlaylists('),
        screen.indexOf('Future<void> _reshuffleDailyMix('));
    final caught = sync.indexOf('catch (e)');
    expect(caught, greaterThan(-1));
    // The flag is set before the await, so an uncaught error would wedge it
    // true for the rest of the session.
    final handler = sync.substring(caught);
    expect(handler.contains('_autoSyncing = false'), isTrue);
    expect(handler.contains('_autoSynced = true'), isTrue);
  });

  test('merging duplicates keeps the first restored label', () {
    final db = read('lib/services/db_helper.dart');
    final merge = db.substring(db.indexOf('Future<int> mergeSongs('),
        db.indexOf('Future<void> deleteSong('));
    expect(merge.contains('keeperHasLabel = true'), isTrue);
    // The stale list check let a later duplicate overwrite an earlier one.
    expect(merge.contains('if (keeperLabel.isEmpty'), isFalse);
  });
}
