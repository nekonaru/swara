import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swara/services/db_helper.dart';

// Guards for the v2.9.7 performance work. Each check pins the structural
// change that made the app lighter, because the slow version looks
// reasonable and is easy to reintroduce during a refactor.

void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('single row actions patch in memory instead of reloading', () {
    final provider = read('lib/providers/library_provider.dart');
    expect(provider.contains('bool _patchSongInMemory('), isTrue,
        reason: 'metadata edits must patch one row, not reload the table');
    expect(provider.contains('bool _setFavoriteInMemory('), isTrue,
        reason: 'a favorite toggle must not reload the whole library');
    expect(provider.contains('Song? songById(int id)'), isTrue,
        reason: 'per rebuild lookups must use an index, not a scan');
    // The lowercased sort key used to be computed for both sides on every
    // comparison, which allocated hundreds of thousands of strings per load.
    expect(provider.contains('a.artist.toLowerCase().compareTo'), isFalse,
        reason: 'sort keys must be precomputed once per song');
    expect(provider.contains('void _sortByTitle('), isTrue);
    expect(provider.contains('void _sortByKey('), isTrue);
  });

  test('search matching runs in an isolate, not on the UI thread', () {
    final search = read('lib/screens/search_screen.dart');
    expect(search.contains('_searchIsolate.search('), isTrue,
        reason: 'the fuzzy pass must stay off the UI thread');
    expect(search.contains('_searchIsolate.prepare('), isTrue);
    final support = read('lib/services/search_isolate.dart');
    expect(support.contains('Isolate.spawn(searchIsolateEntry'), isTrue);
    expect(support.contains('filterSongsIsolate('), isTrue);
    // Direct in method calls would put the normalization regexes and the
    // edit distance pass back on the frame that the user is typing on.
    expect(search.contains('fuzzyMatch('), isFalse,
        reason: 'matching belongs in utils/search_filter.dart');
    expect(search.contains('suggestFor('), isFalse);

    final util = read('lib/utils/search_filter.dart');
    expect(util.contains('Map<String, dynamic> filterSongsIsolate('), isTrue);
  });

  test('the player screen resolves the playing song by index', () {
    final player = read('lib/screens/player_screen.dart');
    expect(player.contains('lib.songs.where((s) => s.id == song.id)'), isFalse,
        reason: 'scanning the library on every rebuild is the jank source');
    expect(player.contains('lib.songById(song.id)'), isTrue);
  });

  // Guards for the v2.9.8 round: hoisted regexes, cached derived views and a
  // throttled art cache touch. Same reasoning as above, the slow version
  // looks reasonable and is easy to bring back.
  group('v2.9.8 light paths', () {
    test('fuzzy normalization compiles its regexes once, not per call', () {
      final fuzzy = read('lib/utils/fuzzy.dart');
      expect(fuzzy.contains("RegExp(r'[^\\p{L}\\p{N}]+', unicode: true)"), isTrue);
      // The two patterns must live at file scope, so no RegExp literal may
      // remain inside the normalize() body.
      final normalizeBody = fuzzy.split('String normalize(String text) {')[1];
      expect(normalizeBody.split('\n}').first.contains('RegExp('), isFalse,
          reason: 'normalize runs per row per query, regexes must be hoisted');
    });

    test('the search isolate normalizes once per row and per run', () {
      final isolate = read('lib/utils/search_filter.dart');
      expect(isolate.contains('normalize(query)'), isTrue,
          reason: 'the query must be normalized once per run');
      expect(isolate.contains('fuzzyMatchNormalized('), isTrue);
      expect(isolate.contains('fuzzyMatchLooseNormalized('), isTrue);
      // One normalize per row, none inside the matchers.
      expect(isolate.contains('fuzzyMatch(haystack'), isFalse,
          reason: 'the raw wrappers re-normalize both sides per row');
      expect(isolate.contains('fuzzyMatchLoose(haystack'), isFalse);
    });

    test('the playlist detail view is cached per source, sort and query', () {
      final playlist = read('lib/screens/playlist_detail_screen.dart');
      expect(playlist.contains('List<Song>? _displayedCache;'), isTrue,
          reason: 'the sorted view must not be rebuilt on every build');
      // Exactly one occurrence: the hoisted _leadingLetterReg. Any second one
      // means the pattern is being compiled per row or per build again.
      final matches = RegExp(r"RegExp\(r'\^\[a-zA-Z\]'\)")
          .allMatches(playlist)
          .length;
      expect(matches, 1,
          reason: 'the A-Z letter regex must be compiled once, not per row');
    });

    test('sort rank checks ASCII ranges instead of running regexes', () {
      final format = read('lib/utils/format.dart');
      expect(format.contains('_latinReg'), isFalse,
          reason: 'a regex per comparison is the old sort hot path');
      expect(format.contains('c >= 0x41 && c <= 0x5A'), isTrue);
    });

    test('the favorites list is cached per library version', () {
      final provider = read('lib/providers/library_provider.dart');
      expect(provider.contains('List<Song> _favoritesCache'), isTrue,
          reason: 'favorites is read on every collections build');
      expect(provider.contains('songs.where((s) => s.isFavorite).toList();'),
          isTrue);
      // Dead code that only allocated: nothing reads either getter.
      expect(provider.contains('get sortedByArtist'), isFalse);
      expect(provider.contains('get groupedByRegion'), isFalse);
    });

    test('the art cache touch is throttled per file', () {
      final art = read('lib/services/art_cache_service.dart');
      expect(art.contains('Map<String, DateTime> _lastTouchedAt'), isTrue,
          reason: 'one setLastModified syscall per tile init is too many');
      expect(art.contains('_touchInterval'), isTrue);
    });

    test('missing art and lyrics filters are cached per version', () {
      final art = read('lib/screens/missing_art_screen.dart');
      expect(art.contains('int _missingVersion'), isTrue);
      final lyrics = read('lib/screens/missing_lyrics_screen.dart');
      expect(lyrics.contains('int _missingVersion'), isTrue);
    });
  });

  // Guards for the v8.7.1 optimization round: no new features, only less
  // duplicate work in paths that already existed.
  group('v8.7.1 lighter paths', () {
    test('the extras screen starts its independent loads together', () {
      final extras = read('lib/screens/v5_extras_screen.dart');
      final start = extras.indexOf('Future<void> _load() async {');
      final load = extras.substring(start, extras.indexOf('@override', start));
      expect(load.contains('await Future.wait<Object?>(['), isTrue,
          reason: 'a dozen independent DB, prefs and platform reads were '
              'awaited one after another');
      expect(load.contains('final prefsF = SharedPreferences.getInstance();'),
          isTrue);
      expect(load.contains('final raws = await Future.wait('), isTrue,
          reason: 'the per-widget config calls do not depend on each other');
      // The sequential versions must not come back.
      expect(
          load.contains('_trash = await DBHelper.instance.getTrashEntries();'),
          isFalse);
      expect(load.contains('for (final id in _widgetIds) {'), isFalse);
    });

    test('synced lyrics and offset are read once per song', () {
      // The pure row mapping is the part of the read that runs without a db.
      expect(DBHelper.syncedLyricsFromRow({'lrc': 'a', 'offsetMs': 120}),
          (lrc: 'a', offsetMs: 120));
      expect(DBHelper.syncedLyricsFromRow({'lrc': '', 'offsetMs': 5}).lrc,
          isNull);
      expect(DBHelper.syncedLyricsFromRow({'lrc': null}).offsetMs, 0);
      // A corrupt offset column must not throw on a song change.
      expect(
          DBHelper.syncedLyricsFromRow({'lrc': 'x', 'offsetMs': 'bad'})
              .offsetMs,
          0);

      final db = read('lib/services/db_helper.dart');
      final method = db.substring(db
          .indexOf('Future<({String? lrc, int offsetMs})> getSyncedLyricsWithOffset('));
      expect(method.contains("columns: ['lrc', 'offsetMs']"), isTrue,
          reason: 'one row read must return both values');

      final player = read('lib/screens/player_screen.dart');
      final load = player.substring(
          player.indexOf('Future<void> _maybeLoadSyncedLyrics('),
          player.indexOf('void _startLrcFollow('));
      expect(load.contains('getSyncedLyricsWithOffset'), isTrue);
      expect(load.contains('getSyncedLyricOffset'), isFalse);
      expect(load.contains('getSyncedLyrics('), isFalse,
          reason: 'two queries against the same row are two round trips');
    });

    test('the scanner keeps no dead folder helpers', () {
      final scanner = read('lib/services/library_scanner.dart');
      // Nothing calls them: the folder screen uses one paged query instead.
      expect(scanner.contains('listMusicFolders()'), isFalse);
      expect(scanner.contains('getSongsInFolder('), isFalse);
    });

    test('the sleep countdown label skips rebuilds with no timer', () {
      final player = read('lib/screens/player_screen.dart');
      final start = player.indexOf('class _SleepCountdownLabelState');
      final state = player.substring(
          start, player.indexOf('Widget build(BuildContext context)', start));
      expect(state.contains('if (!has && !_showing) return;'), isTrue,
          reason: 'the player notifies constantly, the label must not '
              'rebuild for every notification while no timer runs');
      expect(state.contains('if (mounted) setState(() {});'), isFalse);
    });

    test('collection tile art revisions are scoped per playlist', () {
      final collections = read('lib/screens/collections_screen.dart');
      expect(collections.contains('Map<int, int> _artRevisions'), isTrue,
          reason: 'one shared art revision forced every tile to '
              're-resolve art from disk whenever any single build '
              'finished');
      expect(collections.contains('_artRevisions[playlistId]'), isTrue);
      expect(collections.contains('revision: _artRevisions['), isTrue,
          reason: 'each tile must read only its own playlist revision');
      expect(collections.contains('_artRevision++'), isFalse);
      expect(collections.contains('int _artRevision = 0'), isFalse);
    });

    test('no explicit touch target on main screens stays under 48dp', () {
      // The library select-all button sat at 40dp while every sibling in
      // the same bulk bar was 48dp, the search clear-history target was
      // 48 wide but only 40 high, and the group play/shuffle pair was
      // 44dp. A target sized by hand must meet the 48dp minimum.
      for (final path in [
        'lib/screens/library_screen.dart',
        'lib/screens/search_screen.dart',
        'lib/screens/extra_screens.dart',
      ]) {
        final source = read(path);
        expect(source.contains('minWidth: 40'), isFalse, reason: path);
        expect(source.contains('minWidth: 44'), isFalse, reason: path);
        expect(source.contains('minHeight: 40'), isFalse, reason: path);
        expect(source.contains('minHeight: 44'), isFalse, reason: path);
      }
    });

    test('library sort headers let the count wrap at large text', () {
      // Chip + count + scan button in one Row overflowed at 2x text on
      // a 320dp phone while the albums header already used Expanded for
      // its count. The count takes the leftover space and wraps.
      final library = read('lib/screens/library_screen.dart');
      final header = library.substring(
          library.indexOf('Widget _buildSortHeader('),
          library.indexOf('// Play buttons'));
      expect(header.contains('Expanded('), isTrue);
      expect(header.contains('textAlign: TextAlign.end'), isTrue);
      final extra = read('lib/screens/extra_screens.dart');
      final favHeader = extra.substring(
          extra.indexOf('// Sort + total row'),
          extra.indexOf('// Sort + total row') + 1200);
      expect(favHeader.contains('textAlign: TextAlign.end'), isTrue);
    });

    test('collections header and sort bar survive 2x text at 320dp', () {
      final collections = read('lib/screens/collections_screen.dart');
      // The quick cards fixed their cell height from the width alone,
      // so a 2x title and subtitle clipped. The ratio must shrink with
      // the text scale.
      expect(collections.contains('childAspectRatio: 2.6 /'), isTrue,
          reason: 'quick card cells must grow taller as text grows');
      // The sort bar held chip, import pill and count in one Row with a
      // Spacer: at 2x text on a narrow phone that overflowed. Large
      // scales flow the same three pieces in a Wrap instead.
      expect(
          collections.contains(
              'MediaQuery.textScalerOf(context).scale(1.0) >'),
          isTrue);
      expect(collections.contains('Wrap('), isTrue);
      // The smart collections header title must be able to ellipsize
      // rather than push its add button off the row.
      final header = collections.substring(
          collections.indexOf('// -- Smart collections'),
          collections.indexOf('// -- Sort bar'));
      expect(header.contains('Expanded('), isTrue);
      expect(header.contains('TextOverflow.ellipsis'), isTrue);
    });

    test('a single row patch keeps the id index valid', () {
      final provider = read('lib/providers/library_provider.dart');
      final helper = provider.substring(
          provider.indexOf('void _bumpVersionKeepingIdIndex()'));
      expect(helper.contains('_byIdCacheVersion = _songsVersion;'), isTrue,
          reason: 'the index maps ids to the same live row objects, a patch '
              'or a reorder does not invalidate it');

      final update = provider.substring(
          provider.indexOf('Future<void> updateMetadata('),
          provider.indexOf('/// Rename the real file'));
      expect(update.contains('_bumpVersionKeepingIdIndex()'), isTrue);
      expect(update.contains('_songsVersion++'), isFalse);

      final sort = provider.substring(provider.indexOf('void setSortOption('),
          provider.indexOf('/// Cheap change token'));
      expect(sort.contains('_bumpVersionKeepingIdIndex()'), isTrue);

      // A real removal or a replaced row object must still invalidate it.
      final remove = provider.substring(
          provider.indexOf('void _removeSongsFromMemory('),
          provider.indexOf('Future<void> updateMetadata('));
      expect(remove.contains('_songsVersion++'), isTrue);
      final rename = provider.substring(
          provider.indexOf('Future<FileRenameResult> renameSongFile('),
          provider.indexOf('Future<TagWriteResult> writeTagsAndUpdate('));
      expect(rename.contains('_songsVersion++'), isTrue);
      expect(rename.contains('_bumpVersionKeepingIdIndex()'), isFalse);
    });
  });
}
