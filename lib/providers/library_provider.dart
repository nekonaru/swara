import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:swara/providers/language_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart' as p;
import '../models/song.dart';
import '../services/db_helper.dart';
import '../services/extra_features_service.dart';
import '../services/file_rename_service.dart';
import '../services/tag_write_service.dart';
import '../services/library_scanner.dart';
import '../services/metadata_service.dart';
import '../services/player_service.dart';
import '../utils/bulk_scan_runner.dart';
import '../utils/format.dart';

enum SortOption {
  titleAZ,
  titleZA,
  artistAZ,
  artistZA,
  albumAZ,
  albumZA,
  dateAddedNewest,
  dateAddedOldest,
  genre,
}

class LibraryProvider extends ChangeNotifier {
  List<Song> songs = [];
  bool isScanning = false;
  bool isBulkScanningMetadata = false;
  // Private mutex for bulkScanMetadata so overlapping calls return early.
  bool _bulkScanning = false;
  int bulkScanProgress = 0;
  int bulkScanTotal = 0;
  // True while the running scan waits out a server rate limit backoff, so
  // the UI can say why the counter stopped moving instead of looking stuck.
  bool bulkScanWaiting = false;
  // Rough minutes left at the current pace, null until the first song
  // finishes. The UI appends it to the progress text while scanning.
  int? bulkScanEtaMinutes;
  DateTime? _bulkScanStartedAt;
  String? scanError;

  // Set by cancelBulkScan while a bulk metadata scan runs. The scan runner
  // checks it between songs and between backoff wait slices, so a stop
  // takes effect at once instead of waiting for the whole library.
  bool _bulkScanCancelRequested = false;

  // The running bulk scan job, kept so cancelBulkScan can await the same
  // future the UI started and only report back once the scan really ended.
  Future<void>? _bulkScanJob;

  // True when the last failed scan was caused by a denied music access
  // permission. The in-app dialog cannot grant a permanently denied
  // permission, so the UI uses this to offer a shortcut to app settings.
  bool permissionDenied = false;
  SortOption sortOption = SortOption.titleAZ;
  // User labels, loaded once with the library. Keys are MediaStore song ids.
  Map<int, String> labels = const <int, String>{};
  // Null = all volumes, 'internal' or 'sd'. Pure path based, no new permission.
  String? volumeFilter;

  // Monotonic counter bumped every time the song list is replaced, reordered
  // or has a row removed. Consumers use it to invalidate derived caches (A-Z
  // map, id to row index, groupings) with a cheap int compare instead of
  // deep comparing thousands of songs.
  int _songsVersion = 0;

  // True while scanDevice is running, so a second call is ignored.
  bool _scanning = false;
  bool _rescanPending = false;

  // Cached sum of every duration, recomputed once per load instead of on
  // every read.
  int _totalDurationMs = 0;

  // Cached favorite rows, rebuilt only when songsVersion changes. The
  // collections screen reads favorites.length on every build, and scanning
  // notifications fire often, so an uncached getter allocated a fresh list
  // thousands of rows long per notification.
  List<Song> _favoritesCache = const <Song>[];
  int _favoritesVersion = -1;

  // Lazily built id to song index, invalidated whenever the list content or
  // order changes. Screens that look up one row per rebuild (the player
  // screen resolves the playing song on every notification) used to scan the
  // whole library for that.
  Map<int, Song>? _byIdCache;
  int _byIdCacheVersion = -1;

  static const _kVolumeFilter = 'lib_volume_filter_v5';
  static const _kSortOption = 'lib_sort_option';
  static const _kLastDeviceScan = 'last_device_scan_ms';
  // Auto scan only when more than 30 minutes have passed
  static const _scanIntervalMs = 1800000;

  // Guard so notifyListeners never runs after dispose.
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  // One instance shared by the app and OS callbacks (shared-file import).
  // MultiProvider registers this same object, so scans notify the UI.
  static final LibraryProvider instance = LibraryProvider();

  LibraryProvider() {
    // Await it in loadFromDb so the saved sort order is applied to the very
    // first list, not just on the next restart or sort tap.
    _prefsFuture = _loadPrefs();
  }

  late final Future<void> _prefsFuture;

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final idx = prefs.getInt(_kSortOption) ?? 0;
      sortOption = SortOption.values[idx.clamp(0, SortOption.values.length - 1)];
      volumeFilter = prefs.getString(_kVolumeFilter);
    } catch (e) {
      // A prefs failure must never abort the whole library load.
      debugPrint('LibraryProvider prefs read failed: $e');
    }
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kSortOption, sortOption.index);
  }

  /// Load from DB (instant, no device scan) - called when the app opens
  Future<void> loadFromDb() async {
    // The stored sort option must be in place before the first sort.
    await _prefsFuture;
    // Lyrics are not part of the startup load: they are gzipped and decoded
    // in an isolate, and list paths never display them. Screens that need
    // them load one song (player, editor) or the whole set (lyrics search,
    // missing lyrics) on demand.
    final all = await DBHelper.instance.getAllSongs();
    labels = await DBHelper.instance.getSongLabels();
    final excluded = await DBHelper.instance.getExcludedFolders();
    songs = excluded.isEmpty
        ? all
        : all.where((s) => !isHiddenPath(s.filePath, excluded)).toList();
    if (volumeFilter == 'internal') {
      songs = songs
          .where((s) => !s.filePath.startsWith('/storage/') ||
              s.filePath.startsWith('/storage/emulated/'))
          .toList();
    } else if (volumeFilter == 'sd') {
      songs = songs
          .where((s) => s.filePath.startsWith('/storage/') &&
              !s.filePath.startsWith('/storage/emulated/'))
          .toList();
    }
    _applySort();
    // Sum the durations once here instead of folding the whole library on
    // every rebuild. The header reads this value on every notification and
    // a metadata scan notifies once per batch, so folding 20k rows there
    // would be tens of millions of iterations per scan.
    var durationMs = 0;
    for (final s in songs) {
      durationMs += s.durationMs;
    }
    _totalDurationMs = durationMs;
    // Content may have changed while the length stayed the same (metadata
    // edits, one file removed and one added), so bump the version.
    _songsVersion++;
    notifyListeners();
  }

  /// Load from DB then scan the device in the background only if needed.
  /// Songs appear instantly from the DB, the scan only runs when the last
  /// scan is old enough.
  Future<void> autoLoadAndScanIfNeeded({bool skipInitialLoad = false}) async {
    // Step 1: load the DB first - music shows up right away. The home screen
    // already loaded it before offering recovery, so skip the second read.
    if (!skipInitialLoad) await loadFromDb();

    // Step 2: check whether a device scan is needed
    int lastMs = 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      lastMs = prefs.getInt(_kLastDeviceScan) ?? 0;
    } catch (e) {
      debugPrint('LibraryProvider autoLoadAndScanIfNeeded prefs read failed: $e');
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final elapsed = nowMs - lastMs;

    // Skip the scan when songs already exist and the last scan is recent
    if (songs.isNotEmpty && elapsed < _scanIntervalMs) return;

    // Scan the device (no internet) in the background
    final ran = await scanDevice();
    // A failed or skipped scan must not buy a 30 minute reprieve. Once the
    // user grants permission the next cold start should try again.
    if (!ran || scanError != null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kLastDeviceScan, nowMs);
    } catch (e) {
      debugPrint('LibraryProvider autoLoadAndScanIfNeeded prefs write failed: $e');
    }
  }

  /// Scan files from the phone (detect new/removed songs).
  /// Fast path: device read + DB write only, no internet fetch, so the
  /// song list appears instantly at startup.
  ///
  /// Returns true only when this call ran the scan itself and it finished
  /// without error. A call that joined an already running scan returns
  /// false: it queued a follow-up instead, so callers must not record it as
  /// done.
  Future<bool> scanDevice() async {
    // Reentrancy guard. Two overlapping scans compared the songs table against
    // their own device snapshot, so the slower one deleted the songs the
    // faster one had just inserted, together with their playlist entries and
    // listening history.
    if (_scanning) {
      // A share import may finish while the startup scan is running. Queue a
      // follow-up so newly copied files are not hidden by the 30-minute gate.
      _rescanPending = true;
      return false;
    }
    _scanning = true;
    isScanning = true;
    scanError = null;
    permissionDenied = false;
    notifyListeners();
    final scanner = LibraryScanner();
    try {
      await scanner.scanAndSync();
      await loadFromDb();
      unawaited(DBHelper.invalidateDashboardCache());
    } catch (e) {
      scanError = '${lookupAppLocalizations(LanguageProvider.instance.locale).coreScanFailed}: $e';
      // Distinguish a denied permission from any other scan failure so the
      // empty state can offer the app settings shortcut.
      try {
        permissionDenied = await scanner.isPermanentlyDenied();
      } catch (_) {
        permissionDenied = false;
      }
      debugPrint('LibraryProvider scanDevice failed: $e');
      DiagnosticsService.instance.add('scan', e.toString());
    }
    _scanning = false;
    isScanning = false;
    notifyListeners();
    if (_rescanPending) {
      _rescanPending = false;
      unawaited(scanDevice());
    }
    return scanError == null;
  }

  /// Force a device scan and refresh the timestamp
  Future<void> forceScanDevice() async {
    final ran = await scanDevice();
    if (!ran || scanError != null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kLastDeviceScan, DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      debugPrint('LibraryProvider forceScanDevice prefs write failed: $e');
    }
  }

  /// Fetch metadata for many songs from the internet, started only by an
  /// explicit user action. Nothing in the app calls this on its own: the
  /// scan runs when the user asks for it from the library menu, Settings,
  /// or the folder screen, and it stops early when [cancelBulkScan] is
  /// called.
  Future<void> bulkScanMetadata({bool onlyMissing = false}) async {
    // Skip when a bulk scan is already running.
    if (_bulkScanning) return;
    final targets = onlyMissing ? songs.where((s) => !s.metadataScanned).toList() : songs;
    if (targets.isEmpty) return;

    _bulkScanning = true;
    _bulkScanCancelRequested = false;
    isBulkScanningMetadata = true;
    bulkScanTotal = targets.length;
    bulkScanProgress = 0;
    bulkScanWaiting = false;
    bulkScanEtaMinutes = null;
    _bulkScanStartedAt = DateTime.now();
    notifyListeners();

    final job = _runBulkScan(targets);
    _bulkScanJob = job;
    try {
      await job;
    } finally {
      _bulkScanJob = null;
    }
  }

  /// Stop a running bulk metadata scan and wait until it has really stopped.
  ///
  /// Nothing fetched so far is thrown away: enrichSong writes every song it
  /// completes, so a cancel only decides how many songs are still missing
  /// when the scan ends. The returned future resolves after the batch that
  /// was in flight has finished, which lets the caller show the outcome
  /// exactly once instead of while the scan is still winding down.
  Future<void> cancelBulkScan() async {
    if (!_bulkScanning) return;
    _bulkScanCancelRequested = true;
    notifyListeners();
    final job = _bulkScanJob;
    if (job != null) {
      try {
        await job;
      } catch (_) {
        // The scan reports its own failures through scanError; a cancel only
        // needs the job to end, whatever it ended with.
      }
    }
  }

  /// True while a stop has been requested but the last batch is still
  /// finishing. The UI uses it to swap the stop button for a spinner so a
  /// second tap cannot race the shutdown.
  bool get bulkScanCancelRequested => _bulkScanCancelRequested;

  /// The scan loop of [bulkScanMetadata], split out so [cancelBulkScan]
  /// can await the very same job instead of polling for completion.
  /// [BulkScanRunner] owns the queue: songs run one at a time, a rate
  /// limited song is retried after an escalating backoff instead of
  /// stopping the whole scan, and every wait stays responsive to a stop.
  Future<void> _runBulkScan(List<Song> targets) async {
    try {
      DateTime? lastNotify;
      // Throttle notifyListeners: only update at most every 10 songs or
      // every 2 seconds, whichever comes first. The UI only needs coarse
      // progress, not a rebuild per song. Waiting state changes are the
      // exception: they must reach the UI at once or the counter looks
      // stuck during a long backoff.
      void maybeNotify(int done) {
        final now = DateTime.now();
        final byCount = done % 10 == 0;
        final byTime = lastNotify == null ||
            now.difference(lastNotify!).inMilliseconds >= 2000;
        if (byCount || byTime) {
          lastNotify = now;
          notifyListeners();
        }
      }
      final runner = BulkScanRunner(
        enrich: MetadataService.instance.enrichSong,
        isRateLimited: () => MetadataService.instance.isRateLimited,
        onSongDone: (song) async {
          // enrichSong fills the in-memory row but only upserts file facts
          // to the DB. Persist the enriched fields too, otherwise the scan
          // report "done" with everything reverting on the next loadFromDb.
          try {
            await DBHelper.instance.applyEnrichedMetadata(song);
          } catch (e) {
            debugPrint('Bulk metadata persist failed for ${song.id}: $e');
          }
        },
        onProgress: (done, waiting) {
          bulkScanProgress = done;
          _updateBulkScanEta(done);
          if (waiting != bulkScanWaiting) {
            bulkScanWaiting = waiting;
            notifyListeners();
          } else {
            maybeNotify(done);
          }
        },
      );
      await runner.run(targets,
          shouldCancel: () => _bulkScanCancelRequested);

      await loadFromDb();
      unawaited(DBHelper.invalidateDashboardCache());
    } finally {
      _bulkScanning = false;
      _bulkScanCancelRequested = false;
      isBulkScanningMetadata = false;
      bulkScanWaiting = false;
      bulkScanEtaMinutes = null;
      _bulkScanStartedAt = null;
      notifyListeners();
    }
  }

  /// Estimates the remaining scan time from the pace so far. Kept null
  /// until the first song finishes, when no pace exists yet.
  void _updateBulkScanEta(int done) {
    final started = _bulkScanStartedAt;
    if (started == null || done <= 0 || done >= bulkScanTotal) {
      bulkScanEtaMinutes = null;
      return;
    }
    final elapsedSeconds = DateTime.now().difference(started).inSeconds;
    if (elapsedSeconds <= 0) {
      bulkScanEtaMinutes = null;
      return;
    }
    final remaining = bulkScanTotal - done;
    final etaMinutes = (elapsedSeconds * remaining / done / 60).ceil();
    bulkScanEtaMinutes = etaMinutes < 1 ? 1 : etaMinutes;
  }

  /// Fetch metadata for one song from the internet on purpose.
  ///
  /// Returns true when the fetch was skipped because iTunes is rate limiting
  /// us, so the UI can say so instead of claiming success.
  Future<bool> rescanSingleMetadata(Song song) async {
    final limited =
        await MetadataService.instance.enrichSong(song, bypassCache: true);
    // enrichSong fills the in-memory object but upsertSong keeps the stored
    // rich columns for an existing row, so the new values have to be written
    // explicitly. Without this the button appeared to work and then changed
    // nothing.
    if (!limited) {
      await DBHelper.instance.applyEnrichedMetadata(song);
    }
    unawaited(DBHelper.invalidateDashboardCache());
    // The enrich can rewrite title/artist/album, so re-sort after patching.
    // One row changed: no full table reload for it.
    if (_patchSongInMemory(song)) {
      _applySort();
      _bumpVersionKeepingIdIndex();
      notifyListeners();
    } else {
      await loadFromDb();
    }
    return limited;
  }

  void setSortOption(SortOption option) {
    // Wait for the initial prefs read so a late stored value can never
    // overwrite the user's fresh tap.
    _prefsFuture.then((_) {
      sortOption = option;
      _applySort();
      // Same rows, different order: derived caches must be rebuilt, but the
      // id index still points at the same objects.
      _bumpVersionKeepingIdIndex();
      _savePrefs().catchError((Object _) {});
      notifyListeners();
    });
  }

  /// Cheap change token for the current [songs] list, content and order.
  int get songsVersion => _songsVersion;

  /// Bump the content version for a change that keeps every row object in
  /// place: an in-place field patch or a reorder. Derived caches gated on the
  /// version still refresh, but the by-id index maps ids to those same
  /// objects and must not be thrown away and rebuilt on the next lookup.
  void _bumpVersionKeepingIdIndex() {
    _songsVersion++;
    if (_byIdCache != null) _byIdCacheVersion = _songsVersion;
  }

  /// Song stored at [id] in the current library, or null when it is gone.
  ///
  /// Replaces an O(n) scan per lookup. The index is rebuilt only when the
  /// version changed, and dropped by [_patchSongInMemory] when a row object
  /// was swapped in place.
  Song? songById(int id) {
    final cache = _byIdCache;
    if (cache == null ||
        _byIdCacheVersion != _songsVersion ||
        cache.length != songs.length) {
      final rebuilt = <int, Song>{for (final s in songs) s.id: s};
      _byIdCache = rebuilt;
      _byIdCacheVersion = _songsVersion;
      return rebuilt[id];
    }
    return cache[id];
  }

  /// Swap the stored row for [id] with the fresh field values of [source].
  ///
  /// Returns false when the id is not in the current library, so the caller
  /// can fall back to a full reload. Single row actions (rename, one metadata
  /// refresh) used to reload the whole table, re-sort the full list and
  /// rebuild every consumer for one changed row.
  ///
  /// The existing row OBJECT is kept and only its mutable fields are copied
  /// over, so any widget already holding that row sees the update and the id
  /// index stays valid without a rebuild.
  bool _patchSongInMemory(Song source) {
    final list = songs;
    for (var i = 0; i < list.length; i++) {
      final row = list[i];
      if (row.id != source.id) continue;
      if (identical(row, source)) {
        // Keep the queue in sync too (some seats hold their own copies).
        PlayerService.instance.syncQueueSong(source);
        return true;
      }
      row.title = source.title;
      row.artist = source.artist;
      row.album = source.album;
      row.genre = source.genre;
      row.region = source.region;
      row.albumArtPath = source.albumArtPath;
      row.albumArtUrl = source.albumArtUrl;
      // Null lyrics mean the source was loaded lazily. Copying them would
      // erase lyrics already in memory, so only a loaded value wins.
      if (source.lyrics != null) row.lyrics = source.lyrics;
      row.durationMs = source.durationMs;
      row.isFavorite = source.isFavorite;
      row.addedAt = source.addedAt;
      row.metadataScanned = source.metadataScanned;
      PlayerService.instance.syncQueueSong(row);
      return true;
    }
    return false;
  }

  /// Flip the favorite flag on one stored row without touching anything else.
  ///
  /// The passed in object may be a copy loaded by another screen, so only the
  /// flag is written and the library row keeps its own field values.
  bool _setFavoriteInMemory(int id, bool value) {
    final list = songs;
    for (var i = 0; i < list.length; i++) {
      final row = list[i];
      if (row.id == id) {
        row.isFavorite = value;
        PlayerService.instance.syncQueueSong(row);
        return true;
      }
    }
    return false;
  }

  /// ORDER BY key matching DBHelper.querySongsPage whitelist for [opt].
  /// Keeps DB paging order consistent with the in memory [_applySort].
  String orderByForSort(SortOption opt) {
    switch (opt) {
      case SortOption.titleAZ:
        return 'title ASC';
      case SortOption.titleZA:
        return 'title DESC';
      case SortOption.artistAZ:
        return 'artist ASC';
      case SortOption.artistZA:
        return 'artist DESC';
      case SortOption.albumAZ:
        return 'album ASC';
      case SortOption.albumZA:
        return 'album DESC';
      case SortOption.dateAddedNewest:
        return 'addedAt DESC';
      case SortOption.dateAddedOldest:
        return 'addedAt ASC';
      case SortOption.genre:
        return 'genre ASC';
    }
  }

  /// Single DB page using querySongsPage with the current sort and the
  /// stored excluded folders. Returns null when the paged query fails so
  /// the caller can fall back to the full in memory list.
  ///
  /// Always page from the DB. The in-memory title sort uses a symbol/digit/
  /// letter tier order while the DB uses COLLATE NOCASE, so a time-limited
  /// in-memory fast path made the list silently reorder after 60 seconds.
  /// A DB failure still returns null for the caller to fall back to the
  /// full in memory list.
  Future<List<Song>?> fetchSongsPage({
    required int limit,
    required int offset,
    String query = '',
  }) async {
    try {
      final excluded = await DBHelper.instance.getExcludedFolders();
      final page = await DBHelper.instance.querySongsPage(
        limit: limit,
        offset: offset,
        query: query,
        orderBy: orderByForSort(sortOption),
        excludedFolders: excluded,
      );
      return page;
    } catch (_) {
      return null;
    }
  }

  void _applySort() {
    // Comparison keys are computed ONCE per song. The old comparators
    // lowercased both sides inside every comparison, which for a large
    // library meant hundreds of thousands of string allocations on every
    // load and every sort change.
    switch (sortOption) {
      case SortOption.titleAZ:
        _sortByTitle(descending: false);
        break;
      case SortOption.titleZA:
        _sortByTitle(descending: true);
        break;
      case SortOption.artistAZ:
        _sortByKey((s) => s.artist.toLowerCase(), descending: false);
        break;
      case SortOption.artistZA:
        _sortByKey((s) => s.artist.toLowerCase(), descending: true);
        break;
      case SortOption.albumAZ:
        _sortByKey((s) => s.album.toLowerCase(), descending: false);
        break;
      case SortOption.albumZA:
        _sortByKey((s) => s.album.toLowerCase(), descending: true);
        break;
      case SortOption.dateAddedNewest:
        songs.sort((a, b) {
          final da = a.addedAt;
          final db = b.addedAt;
          if (da == null && db == null) return 0;
          if (da == null) return 1;
          if (db == null) return -1;
          return db.compareTo(da);
        });
        break;
      case SortOption.dateAddedOldest:
        songs.sort((a, b) {
          final da = a.addedAt;
          final db = b.addedAt;
          if (da == null && db == null) return 0;
          if (da == null) return 1;
          if (db == null) return -1;
          return da.compareTo(db);
        });
        break;
      case SortOption.genre:
        songs.sort((a, b) => (a.genre ?? '').compareTo(b.genre ?? ''));
        break;
    }
  }

  /// Sort titles in tier order (symbols < digits < letters < other scripts),
  /// same result as calling compareTitles per comparison but with the lower
  /// case form and the tier computed once per song.
  void _sortByTitle({required bool descending}) {
    final decorated = <(int, String, Song)>[
      for (final s in songs) (titleSortRank(s.title), s.title.toLowerCase(), s),
    ];
    decorated.sort((a, b) {
      if (a.$1 != b.$1) {
        final cmp = a.$1.compareTo(b.$1);
        return descending ? -cmp : cmp;
      }
      final cmp = a.$2.compareTo(b.$2);
      return descending ? -cmp : cmp;
    });
    songs.setAll(0, [for (final d in decorated) d.$3]);
  }

  /// Sort by a precomputed key string, in place so callers keep the same
  /// list object they already hold.
  void _sortByKey(String Function(Song) keyOf, {required bool descending}) {
    final decorated = <(String, Song)>[for (final s in songs) (keyOf(s), s)];
    decorated.sort((a, b) {
      final cmp = a.$1.compareTo(b.$1);
      return descending ? -cmp : cmp;
    });
    songs.setAll(0, [for (final d in decorated) d.$2]);
  }

  List<Song> filteredSongs(String query) {
    if (query.trim().isEmpty) return songs;
    final q = query.toLowerCase();
    return songs.where((s) =>
        s.title.toLowerCase().contains(q) ||
        s.artist.toLowerCase().contains(q) ||
        s.album.toLowerCase().contains(q)).toList();
  }

  int get totalCount => songs.length;
  int get totalDurationMs => _totalDurationMs;

  List<Song> get favorites {
    if (_favoritesVersion != _songsVersion) {
      _favoritesVersion = _songsVersion;
      _favoritesCache = songs.where((s) => s.isFavorite).toList();
    }
    return _favoritesCache;
  }

  Future<void> toggleFavorite(Song song, bool value) async {
    await DBHelper.instance.setFavorite(song.id, value);
    // Keep the caller's object in sync (it may be a copy held by the player
    // or a playlist screen), then patch the library row in place. A favorite
    // is never a sort key, so no re-sort and no version bump are needed.
    song.isFavorite = value;
    if (!_setFavoriteInMemory(song.id, value)) {
      // Not in the current list (deleted meanwhile): fall back to a reload.
      await loadFromDb();
      return;
    }
    // Version gates every derived cache, including the favorites screen
    // list, so a favorite change must bump it even though the sort keys and
    // the row order stay the same. The row object itself was patched, so the
    // id index stays valid.
    _bumpVersionKeepingIdIndex();
    notifyListeners();
  }

  /// Apply a favorite flip that was persisted outside this provider (the
  /// notification action or the home widget, through PlayerService) to
  /// the in-memory library. No DB write here: the flip already landed.
  /// Patching the row and bumping the version is what moves the
  /// version-gated caches (favorites list, counts) and notifies the
  /// library surfaces, matching [toggleFavorite].
  void applyFavoriteChange(int songId, bool value) {
    if (!_setFavoriteInMemory(songId, value)) return;
    _bumpVersionKeepingIdIndex();
    notifyListeners();
  }

  /// Set favorites for many songs at once: a single batch write to the DB,
  /// then one in memory patch and a single notification. On failure -> scanError.
  Future<void> setFavoritesBulk(List<Song> songs, bool value) async {
    if (songs.isEmpty) return;
    try {
      await DBHelper.instance
          .setFavoritesBulk(songs.map((s) => s.id).toList(), value);
      var patched = 0;
      for (final s in songs) {
        s.isFavorite = value;
        if (_setFavoriteInMemory(s.id, value)) patched++;
      }
      if (patched == songs.length) {
        // Same reason as toggleFavorite: the favorites screen is version
        // gated and must see the new state.
        _bumpVersionKeepingIdIndex();
        notifyListeners();
      } else {
        // Something the list never saw (deleted rows): reload to resync.
        await loadFromDb();
      }
    } catch (e) {
      scanError = '${lookupAppLocalizations(LanguageProvider.instance.locale).coreUpdateFavoritesFailed}: $e';
      notifyListeners();
    }
  }

  Future<void> deleteSong(Song song) async {
    await DBHelper.instance.deleteSong(song.id);
    _removeSongsFromMemory([song]);
    unawaited(PlayerService.instance
        .onLibrarySongsRemoved({song.id})
        .catchError((Object e) => debugPrint('Queue reconcile after delete failed: $e')));
  }

  /// Delete many songs with one in memory update. Returns the number of
  /// rows actually removed, so callers never report a locked row as deleted.
  ///
  /// [deleteSong] in a loop re-notifies for every row, and each notification
  /// invalidates the row index map and the A-Z map, so removing a few hundred
  /// duplicates rebuilt those maps hundreds of times. This removes them all
  /// at once and bumps the version a single time.
  Future<int> deleteSongs(List<Song> toDelete) async {
    if (toDelete.isEmpty) return 0;
    final removedIds = (await DBHelper.instance
            .deleteSongsBulk([for (final song in toDelete) song.id]))
        .toSet();
    final deleted = toDelete.where((s) => removedIds.contains(s.id)).toList();
    _removeSongsFromMemory(deleted);
    if (deleted.isNotEmpty) {
      unawaited(PlayerService.instance
          .onLibrarySongsRemoved(deleted.map((s) => s.id).toSet())
          .catchError((Object e) => debugPrint('Queue reconcile after bulk delete failed: $e')));
    }
    return deleted.length;
  }

  /// Move many songs into the trash with one commit and one rebuild.
  Future<int> moveToTrashBulk(List<Song> songs) async {
    if (songs.isEmpty) return 0;
    final movedIds = (await DBHelper.instance
            .moveSongsToTrash([for (final song in songs) song.id]))
        .toSet();
    if (movedIds.isEmpty) return 0;
    _removeSongsFromMemory(songs.where((s) => movedIds.contains(s.id)).toList());
    unawaited(PlayerService.instance
        .onLibrarySongsRemoved(movedIds)
        .catchError((Object e) => debugPrint('Bulk trash reconcile failed: $e')));
    return movedIds.length;
  }

  /// Move a song into the local trash instead of dropping it permanently.
  Future<bool> moveToTrash(Song song) async {
    final ok = await DBHelper.instance.moveSongToTrash(song.id);
    if (!ok) return false;
    _removeSongsFromMemory([song]);
    unawaited(PlayerService.instance
        .onLibrarySongsRemoved({song.id})
        .catchError((Object e) => debugPrint('Queue reconcile after trash failed: $e')));
    return true;
  }

  Future<void> setVolumeFilter(String? value) async {
    volumeFilter = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value == null) {
        await prefs.remove(_kVolumeFilter);
      } else {
        await prefs.setString(_kVolumeFilter, value);
      }
    } catch (_) {
      // Best effort: the filter still applies for this session.
    }
    await loadFromDb();
  }

  /// Apply many labels with one notification. The bulk action used to call
  /// setLabel in a loop, which rebuilt the row index once per song.
  Future<void> setLabels(Map<int, String> values) async {
    if (values.isEmpty) return;
    await DBHelper.instance.setSongLabelsBulk(values);
    final next = Map<int, String>.of(labels);
    for (final entry in values.entries) {
      if (entry.value.trim().isEmpty) {
        next.remove(entry.key);
      } else {
        next[entry.key] = entry.value.trim();
      }
    }
    labels = next;
    _bumpVersionKeepingIdIndex();
    notifyListeners();
  }

  Future<void> setRating(int songId, int rating) async {
    await DBHelper.instance.setRating(songId, rating);
    // The by-id index returns the live object, so no full-list scan is
    // needed to patch one rating.
    songById(songId)?.rating = rating;
    _bumpVersionKeepingIdIndex();
    notifyListeners();
  }

  Future<void> setLabel(int songId, String label) async {
    await DBHelper.instance.setSongLabel(songId, label);
    final next = Map<int, String>.of(labels);
    if (label.trim().isEmpty) {
      next.remove(songId);
    } else {
      next[songId] = label.trim();
    }
    labels = next;
    _bumpVersionKeepingIdIndex();
    notifyListeners();
  }

  Future<bool> restoreFromTrash(int songId) async {
    final ok = await DBHelper.instance.restoreFromTrash(songId);
    if (ok) await loadFromDb();
    return ok;
  }

  Future<void> deleteTrashEntry(int songId) =>
      DBHelper.instance.deleteTrashEntry(songId);

  Future<void> clearTrash() => DBHelper.instance.clearTrash();

  /// Drop deleted songs from the cached lists and bump the version once.
  void _removeSongsFromMemory(List<Song> toRemove) {
    if (toRemove.isEmpty) return;
    final ids = toRemove.map((s) => s.id).toSet();
    var removedDurationMs = 0;
    final kept = <Song>[];
    for (final s in songs) {
      if (ids.contains(s.id)) {
        removedDurationMs += s.durationMs;
      } else {
        kept.add(s);
      }
    }
    songs = kept;
    unawaited(DBHelper.invalidateDashboardCache());
    // The cached total must follow the deletion, otherwise the library header
    // would keep reporting the duration of songs that no longer exist.
    _totalDurationMs =
        _totalDurationMs > removedDurationMs
            ? _totalDurationMs - removedDurationMs
            : 0;
    _songsVersion++;
    notifyListeners();
  }

  Future<void> updateMetadata(Song song) async {
    await DBHelper.instance.updateSongMetadata(song);
    unawaited(DBHelper.invalidateDashboardCache());
    // A rename can change the sort keys, so the stored rows are patched and
    // the list is re-sorted in memory. Reloading the whole table here cost a
    // full query plus a full rebuild for one edited row.
    if (!_patchSongInMemory(song)) {
      await loadFromDb();
      return;
    }
    _applySort();
    _bumpVersionKeepingIdIndex();
    notifyListeners();
  }

  /// Rename the real file first, then update the database path in the same
  /// operation. A failed OS call falls back to a title-only edit in the caller.
  Future<FileRenameResult> renameSongFile(Song song, String newDisplayName) async {
    final result = await FileRenameService.instance.rename(
      id: song.id,
      oldPath: song.filePath,
      newDisplayName: newDisplayName,
    );
    if (result.status != FileRenameStatus.renamed || result.path == null) {
      return result;
    }
    // The native side returns a display name with the extension. The library
    // title should stay human readable, without ".mp3".
    final title = p.withoutExtension(
        result.displayName?.isNotEmpty == true ? result.displayName! : newDisplayName);
    final applied = await DBHelper.instance.updateSongFilePath(
      song.id,
      oldPath: song.filePath,
      newPath: result.path!,
      newTitle: title,
    );
    if (!applied) {
      // The file is already renamed. Never let the caller report a harmless
      // title-only edit while the database still points at the old path.
      return FileRenameResult(
        status: FileRenameStatus.failed,
        path: result.path,
        displayName: result.displayName,
        fileRenamed: true,
        error: 'Database path update failed',
      );
    }
    final rebuilt = Song(
      id: song.id,
      filePath: result.path!,
      title: title,
      artist: song.artist,
      album: song.album,
      genre: song.genre,
      region: song.region,
      albumArtPath: song.albumArtPath,
      albumArtUrl: song.albumArtUrl,
      lyrics: song.lyrics,
      durationMs: song.durationMs,
      isFavorite: song.isFavorite,
      addedAt: song.addedAt,
      metadataScanned: song.metadataScanned,
      rating: song.rating,
    );
    final index = songs.indexWhere((s) => s.id == song.id);
    if (index < 0) {
      await loadFromDb();
      return result;
    }
    songs[index] = rebuilt;
    unawaited(DBHelper.invalidateDashboardCache());
    PlayerService.instance.replaceQueueSong(rebuilt);
    _applySort();
    _songsVersion++;
    notifyListeners();
    return result;
  }

  /// Write tags to the OS media database when possible, then always update
  /// our own library. A refusal is reported but never blocks the edit.
  Future<TagWriteResult> writeTagsAndUpdate(Song updated,
      {bool writeToFile = true}) async {
    TagWriteResult result = const TagWriteResult(status: TagWriteStatus.dbOnly);
    if (writeToFile) {
      result = await TagWriteService.instance.writeTags(
        id: updated.id,
        filePath: updated.filePath,
        title: updated.title,
        artist: updated.artist,
        album: updated.album,
      );
    }
    await updateMetadata(updated);
    // The queue copies song fields, so refresh it for a DB-only edit too.
    PlayerService.instance.replaceQueueSong(updated);
    return result;
  }

  Map<String, List<Song>> get groupedByArtist {
    final Map<String, List<Song>> map = {};
    for (final s in songs) {
      map.putIfAbsent(s.artist, () => []).add(s);
    }
    return map;
  }

  Map<String, List<Song>> get groupedByGenre {
    final unknown =
        lookupAppLocalizations(LanguageProvider.instance.locale).unknown;
    final Map<String, List<Song>> map = {};
    for (final s in songs) {
      final key = s.genre ?? unknown;
      map.putIfAbsent(key, () => []).add(s);
    }
    return map;
  }

  Future<List<Song>> getRecentlyAdded({int limit = 50}) async {
    // Over fetch because hidden folders are filtered on the Dart side.
    final safeLimit = limit < 1 ? 50 : limit;
    final all =
        await DBHelper.instance.getAllSongsByDateAdded(limit: safeLimit * 4);
    final excluded = await DBHelper.instance.getExcludedFolders();
    final filtered = excluded.isEmpty
        ? all
        : all.where((s) => !isHiddenPath(s.filePath, excluded)).toList();
    return filtered.take(limit).toList();
  }

  Future<List<Song>> getMostPlayed({int limit = 50}) async {
    // Hidden folders must not show up here either. The DB query cannot know
    // about them, so filter afterwards and over fetch to still fill the list.
    final all = await DBHelper.instance.getMostPlayedSongs(limit: limit * 4);
    final excluded = await DBHelper.instance.getExcludedFolders();
    if (excluded.isEmpty) return all.take(limit).toList();
    return all
        .where((s) => !isHiddenPath(s.filePath, excluded))
        .take(limit)
        .toList();
  }
}
