import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the round 7 audit. Each test pins one confirmed divergence
// from its twin elsewhere in the app, in the source guard style the repo
// already uses.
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

  test('folder scan persists enriched fields and reports early stops', () {
    final extras = read('lib/screens/extra_screens.dart');
    final scan = region(extras, 'Future<void> _scanThisFolder(',
        'String _sortLabel(_SongSortOption');
    // enrichSong upserts only file facts for an existing row, so without
    // this write the reload at the end of the scan replaces every enriched
    // field with the stored one and the scan changes nothing. The library
    // bulk scan and the missing art fetch both persist this way.
    final persist = scan.indexOf('applyEnrichedMetadata(s)');
    final progress = scan.indexOf('_scanProgress += batch.length');
    expect(persist, greaterThanOrEqualTo(0));
    expect(persist, lessThan(progress),
        reason: 'each batch must be persisted before progress advances');
    expect(scan.contains('results.any((limited) => limited)'), isTrue,
        reason: 'a rate limited batch must stop the scan, not run on');
    expect(scan.contains('editMetadataRescanRateLimited'), isTrue,
        reason: 'a rate limited stop must not report as done');
    expect(scan.contains('failed = true'), isTrue,
        reason: 'a failed batch must not fall through to the done message');
    final failedAt = scan.indexOf('dataFailedGeneric');
    final doneAt = scan.indexOf('foldersScanDone');
    expect(failedAt, greaterThanOrEqualTo(0));
    expect(doneAt, greaterThan(failedAt),
        reason: 'the done message is only for a scan that ran to the end');
  });

  test('every extra screen shuffle guards its play call like play does', () {
    final extras = read('lib/screens/extra_screens.dart');
    // The play buttons beside each shuffle catch failures and show them.
    // The shuffle twins awaited the same call bare, so a throw became an
    // unhandled async error and shuffle never got enabled.
    for (final call in const <String>[
      'setQueueAndPlay(songs, r)',
      'setQueueAndPlay(queue, r)',
      'setQueueAndPlay(favs, r)',
    ]) {
      final at = extras.indexOf(call);
      expect(at, greaterThanOrEqualTo(0), reason: 'missing shuffle: $call');
      final before = extras.substring(at - 300, at);
      expect(before.contains('try {'), isTrue,
          reason: 'shuffle call must sit inside the try: $call');
      final after = extras.substring(at, at + 700);
      expect(after.contains('libraryPlayFailed'), isTrue,
          reason: 'shuffle failure must reach the user: $call');
    }
  });

  test('folder hide failures are reported instead of dropped', () {
    final extras = read('lib/screens/extra_screens.dart');
    final toggle = region(extras, 'Future<void> _toggleHideFolder(',
        'List<String> _computeVisible(');
    expect(toggle.contains('catch (e)'), isTrue);
    expect(toggle.contains('dataFailedGeneric'), isTrue,
        reason: 'a failed hide toggle must not look like an ignored tap');
    expect(toggle.contains('foldersHidden'), isTrue,
        reason: 'the success message stays for the success path');
  });

  test('favorites selection is pruned when a song leaves favorites', () {
    final extras = read('lib/screens/extra_screens.dart');
    final sync =
        region(extras, 'void _syncFavorites(', 'bool _playlistsRequested');
    final prune = sync.indexOf('_selectedIds.removeWhere');
    expect(prune, greaterThanOrEqualTo(0));
    final after = sync.substring(prune);
    expect(after.contains('_multiSelectMode = false'), isTrue,
        reason: 'zero surviving selections must exit multi-select');
  });

  test('refresh keeps loaded lists mounted instead of flashing skeleton',
      () {
    final extras = read('lib/screens/extra_screens.dart');
    // Both full-list screens: the reload must only enter the loading
    // state when there is nothing loaded to show yet. Setting it
    // unconditionally swapped the RefreshIndicator subtree for the
    // skeleton on the first frame of every pull-to-refresh.
    for (final regionText in <String>[
      region(extras, 'class _RecentlyAddedScreenState',
          'class MostPlayedScreen'),
      region(extras, 'class _MostPlayedScreenState', 'Widget build'),
    ]) {
      expect(regionText.contains('if (_songs.isEmpty) setState'), isTrue,
          reason: 'first load only may show the skeleton');
    }

    final dashboard = read('lib/screens/dashboard_screen.dart');
    final load = region(dashboard,
        'Future<void> _load({bool forceRefresh = false})', 'bool _isSameDay(');
    expect(load.contains('_loading = !_loadedOnce'), isTrue,
        reason: 'a reload must keep the loaded dashboard mounted');
    // Both success paths (cache and fresh) mark the first load done.
    expect('_loadedOnce = true'.allMatches(dashboard).length, 2);
  });

  test('dashboard genre legend grows with text instead of overflowing', () {
    final dashboard = read('lib/screens/dashboard_screen.dart');
    final genre = region(dashboard, 'Widget _buildGenreList()',
        'Widget _buildWeekActivity()');
    // Six legend rows inside a fixed 128 dp box overflow as soon as the
    // text scale passes about 1.3x. The box must be a minimum height so
    // the row grows with its legend.
    expect(genre.contains('minHeight: 128'), isTrue);
    expect(genre.contains('height: 128,'), isFalse,
        reason: 'a fixed height clips the legend at large text scales');
  });

  test('yearly recap capture releases its image', () {
    final dashboard = read('lib/screens/dashboard_screen.dart');
    final share = region(dashboard, 'Future<void> _shareRecapAsImage()',
        'bool get _hasAnyData');
    final encode = share.indexOf('toByteData');
    final dispose = share.indexOf('image.dispose()');
    expect(encode, greaterThanOrEqualTo(0));
    expect(dispose, greaterThan(encode),
        reason: 'the GPU image must be freed once the PNG bytes exist');
  });

  test('boot loads the three audio preferences in parallel', () {
    final main = read('lib/main.dart');
    final boot = region(main, 'Load the saved loudness preference',
        'Folder and genre EQ profiles');
    // The three loads are independent preference reads (each already
    // swallows its own failure), so awaiting them one after another
    // only serialized work the boot Future.wait was meant to overlap.
    final wait = boot.indexOf('Future.wait<void>');
    expect(wait, greaterThanOrEqualTo(0));
    for (final load in const <String>[
      'LoudnessService.instance.load()',
      'AudioEnhancementsService.instance.load()',
      'ReplayGainService.instance.load()',
    ]) {
      expect(boot.indexOf(load), greaterThan(wait), reason: load);
    }
  });

  test('mini player row grows with large text instead of overflowing', () {
    final mini = read('lib/widgets/mini_player.dart');
    // At the largest combined text scale the title and artist lines
    // need more than the fixed 62 dp box, which overflowed the column.
    // A minimum height keeps the normal size and lets the row grow.
    expect(mini.contains('minHeight: 62'), isTrue);
    expect(mini.contains('height: 62,'), isFalse,
        reason: 'a fixed height clips the two text lines at large scales');
  });

  test('queue row shows the resting badge while paused and guards taps',
      () {
    final queue = read('lib/screens/queue_screen.dart');
    final leading =
        region(queue, 'leading: isPlaying', 'title: Text(song.title');
    // The static equalizer icon looked live even after pausing. The
    // list rows use PlayingIndicator driven by the play state, whose
    // bars rest when paused.
    expect(leading.contains('PlayingIndicator('), isTrue);
    expect(leading.contains('ps.player.playing'), isTrue);
    expect(leading.contains('Icons.equalizer'), isFalse);
    final tapAt = queue.indexOf('onTap: () async {');
    expect(tapAt, greaterThanOrEqualTo(0));
    final tap = queue.substring(tapAt, tapAt + 1100);
    expect(tap.contains('playAtQueueIndex(i)'), isTrue);
    expect(tap.contains('libraryPlayFailed'), isTrue,
        reason: 'a failed queue tap must say so like every other play tap');
  });
}
