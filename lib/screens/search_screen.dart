import 'dart:async';
import '../utils/motion.dart';
import '../utils/row_layout.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import '../models/song.dart';
import '../providers/library_provider.dart';
import '../providers/playlist_provider.dart';
import '../services/db_helper.dart';
import '../services/player_service.dart';
import '../services/search_isolate.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/song_options.dart';
import '../widgets/playing_indicator.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_art_image.dart';

enum _SearchFilter { lagu, album, artis, folder, genre, lyrics }

// Compiled once: lyric haystacks strip LRC timestamps for thousands of songs.
final RegExp _lrcStampPattern = RegExp(r'\[\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?\]');

const int _kLyricsHaystackLimit = 4000;

// Result rows grow with the effective text scale.

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  // True while the isolate search is in flight; shown as a thin bar in the
  // app bar so a large library does not appear to freeze while typing.
  bool _searching = false;
  final _controller = TextEditingController();
  String _query = '';
  _SearchFilter _filter = _SearchFilter.lagu;
  Timer? _debounce;
  final SearchIsolateClient _searchIsolate = SearchIsolateClient();

  // Search runs without any manual paging: the whole filtered result set is
  // rendered, but every row is still built lazily by ListView.builder.
  // Upper bound for one query run. Purely a safety net against a pathological
  // library, it is never reached in normal use.
  static const int _resultsLimit = 500;

  // Monotonic query token. Bumped for every query text or filter change so a
  // slow lookup started for an older query can never publish over a newer one.
  int _queryGen = 0;

  // Filtered songs for the active query, published from the async search only
  // after the generation check above passes.
  List<Song> _results = const <Song>[];
  // Spelling hint shown when nothing matched at all, for example "fadde".
  String? _suggestion;

  // LibraryProvider.songsVersion used for the last published search. The
  // version changes on content edits too (a metadata scan that renames rows
  // without changing the count), so the results cannot go stale silently.
  int _resultsLibVersion = -1;

  // True while a post frame re-search is already queued, avoids queueing
  // several redundant searches when build runs again first.
  bool _searchScheduled = false;

  // Latest raw text field content. The committed _query lags behind by the
  // debounce delay, filter changes re-filter this pending text so switching
  // tabs never drops what the user typed.
  String _pendingQuery = '';

  // Haystacks for the active library version and filter tab. Rebuilt only
  // when one of those changes, so a keystroke ships cached strings to the
  // isolate instead of rebuilding a string per song on the UI thread.
  List<String> _haystacks = const <String>[];
  List<String> _suggestHaystacks = const <String>[];
  int _haystackLibVersion = -1;
  _SearchFilter? _haystackFilter;
  int _haystackLength = -1;
  // Token for the chunked haystack build: a newer build (or filter switch)
  // invalidates the one still running across awaits.
  int _haystackBuildToken = 0;

  // Dropdown option lists for the advanced filters. Rebuilt only when the
  // library changes, not on every keystroke or search publish.
  int _filterOptionsVersion = -1;
  List<String> _genreOptions = const <String>[];
  List<int> _yearOptions = const <int>[];
  List<String> _labelOptions = const <String>[];

  void _ensureFilterOptions(LibraryProvider lib) {
    if (_filterOptionsVersion == lib.songsVersion) return;
    _filterOptionsVersion = lib.songsVersion;
    _genreOptions = <String>{
      for (final song in lib.songs)
        if ((song.genre ?? '').isNotEmpty) song.genre!,
    }.toList()
      ..sort();
    _yearOptions = <int>{
      for (final song in lib.songs)
        if (song.addedAt != null) song.addedAt!.year,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    _labelOptions = lib.labels.values.toSet().toList()..sort();
    // A saved filter can outlive its option: a rescan renames genres, songs
    // are deleted, or a backup restore replaces labels. DropdownButton
    // asserts when its value is not exactly one of the items, so reset the
    // filter here. Runs before the post frame re-search, so results and
    // dropdowns stay in step.
    if (_genreFilter != null && !_genreOptions.contains(_genreFilter)) {
      _genreFilter = null;
    }
    if (_yearFilter != null && !_yearOptions.contains(_yearFilter)) {
      _yearFilter = null;
    }
    if (_labelFilter != null && !_labelOptions.contains(_labelFilter)) {
      _labelFilter = null;
    }
  }

  // Multi-select state for song results, mirrors library_screen pattern.
  // Session only, cleared when the query or filter changes.
  bool _multiSelectMode = false;
  final Set<int> _selectedIds = {};

  // Last 10 non-empty queries, newest first, persisted in SharedPreferences.
  static const _historyKey = 'search_history_v5';
  static const _historyMax = 10;
  List<String> _history = [];
  // Advanced offline filters applied after the isolate returns its matches.
  String? _genreFilter;
  int? _yearFilter;
  String? _labelFilter;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    unawaited(_searchIsolate.start());
  }

  // Read the stored history once. Guarded by mounted.
  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_historyKey) ?? const <String>[];
      if (!mounted) return;
      setState(() {
        _history = stored
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .take(_historyMax)
            .toList();
      });
    } catch (_) {
      // History is optional, ignore load failures.
    }
  }

  // Persist the current history list. Best effort only.
  Future<void> _persistHistory(List<String> value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_historyKey, value);
    } catch (_) {
      // Ignore write failures, the in memory list still renders.
    }
  }

  // Add a query to the top of the history (dedup, newest first, max 10).
  void _addToHistory(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final lowered = trimmed.toLowerCase();
    final updated = <String>[
      trimmed,
      for (final h in _history) if (h.toLowerCase() != lowered) h,
    ];
    if (updated.length > _historyMax) {
      updated.removeRange(_historyMax, updated.length);
    }
    if (!mounted) return;
    setState(() => _history = updated);
    _persistHistory(updated);
  }

  // Remove one history entry by value.
  void _removeHistoryItem(String item) {
    final updated = _history.where((h) => h != item).toList();
    if (!mounted) return;
    setState(() => _history = updated);
    _persistHistory(updated);
  }

  // Clear all stored history entries.
  void _clearHistory() {
    if (!mounted) return;
    setState(() => _history = []);
    _persistHistory([]);
  }

  // Submit a query: fill the field, run the search, remember the history.
  void _submitQuery(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    _debounce?.cancel();
    _controller.text = trimmed;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: _controller.text.length),
    );
    if (!mounted) return;
    setState(() {
      _query = trimmed;
      _pendingQuery = trimmed;
      _multiSelectMode = false;
      _selectedIds.clear();
    });
    _addToHistory(trimmed);
    _startSearch();
  }

  // Fill the field from a history chip and run the search.
  void _useHistoryItem(String item) => _submitQuery(item);

  // Playlists are loaded lazily on first bulk action to keep startup cheap.
  bool _playlistsRequested = false;

  // Debounce the search itself, the text field stays instant.
  void _onQueryChanged(String v) {
    _debounce?.cancel();
    // Invalidate any in flight search for the previous text right away.
    _pendingQuery = v;
    ++_queryGen;
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() {
        _query = v;
        // New query invalidates the old selection.
        _multiSelectMode = false;
        _selectedIds.clear();
      });
      // Take a fresh generation so this run always owns the latest token.
      _startSearch();
    });
  }

  // Bump the generation and kick off a search for the current pending text.
  void _startSearch() {
    final gen = ++_queryGen;
    _runSearch(gen);
  }

  // Bump the generation and re-run the search after the current frame, used
  // when the library list changed and the published results went stale.
  void _scheduleSearch() {
    final gen = ++_queryGen;
    _searchScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchScheduled = false;
      if (!mounted) return;
      _runSearch(gen);
    });
  }

  // Filter the library and publish the result, but only when this run still
  // owns the active generation. Guards against stale async writes.
  Future<void> _runSearch(int gen) async {
    if (mounted && !_searching) setState(() => _searching = true);
    final lib = context.read<LibraryProvider>();
    final source = lib.songs;
    final version = lib.songsVersion;
    final key = '$version:${_filter.name}';
    try {
      // Build and ship the haystacks once per version and filter. Each later
      // keystroke sends only the query text and generation to the isolate.
      // A superseded build returns false: the newer search owns the result.
      if (!await _ensureHaystacks(source, version)) return;
      if (!mounted || gen != _queryGen) return;
      await _searchIsolate.start();
      _searchIsolate.prepare(
        key: key,
        haystacks: _haystacks,
        suggestHaystacks: _suggestHaystacks,
      );
      final found = await _searchIsolate.search(
        key: key,
        query: _pendingQuery,
        // Advanced filters remove hits after the text search. A fixed 500
        // would hide matches beyond that window on large libraries, so the
        // cap only applies to the plain search.
        limit: (_genreFilter != null ||
                _yearFilter != null ||
                _labelFilter != null)
            ? source.length
            : _resultsLimit,
        generation: gen,
      );
      if (!mounted || gen != _queryGen) return;
      setState(() {
        final foundSongs = <Song>[
          for (final i in found.indices)
            if (i >= 0 && i < source.length) source[i],
        ];
        final labelById = context.read<LibraryProvider>().labels;
        _results = foundSongs.where((song) {
          if (_genreFilter != null &&
              (song.genre ?? '') != _genreFilter) {
            return false;
          }
          if (_yearFilter != null &&
              song.addedAt?.year != _yearFilter) {
            return false;
          }
          if (_labelFilter != null && labelById[song.id] != _labelFilter) {
            return false;
          }
          return true;
        }).toList();
        _suggestion = found.suggestion;
        _resultsLibVersion = version;
        _searching = false;
      });
    } catch (_) {
      if (!mounted || gen != _queryGen) return;
      setState(() {
        _results = const <Song>[];
        _suggestion = null;
        _searching = false;
        // Remember the failed version: retrying it every frame would spin
        // forever. A library change or a new query starts a fresh attempt.
        _resultsLibVersion = version;
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    ++_queryGen;
    _searchIsolate.dispose();
    _controller.dispose();
    super.dispose();
  }

  // Exit multi-select and clear the selection.
  void _exitMultiSelect() => setState(() {
        _multiSelectMode = false;
        _selectedIds.clear();
      });

  // Toggle one song id. Leaving zero selected exits the mode.
  void _toggleSelect(int id) => setState(() {
        if (_selectedIds.contains(id)) {
          _selectedIds.remove(id);
          if (_selectedIds.isEmpty) _multiSelectMode = false;
        } else {
          _selectedIds.add(id);
        }
      });

  // Load playlists once when first needed. Guarded by mounted.
  Future<void> _ensurePlaylistsLoaded() async {
    if (_playlistsRequested) return;
    _playlistsRequested = true;
    if (!mounted) return;
    try {
      await context.read<PlaylistProvider>().load();
    } catch (e) {
      if (!mounted) return;
      // Keep silent here, the picker below will show the empty state.
    }
  }

  // Bulk add the selected songs to a chosen playlist.
  Future<void> _bulkAddToPlaylist(List<Song> songs) async {
    try {
      await _ensurePlaylistsLoaded();
      if (!mounted) return;
      final provider = context.read<PlaylistProvider>();
      final playlists = provider.playlists;
      if (playlists.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(
            content: Text(
                AppLocalizations.of(context)!.bulkCreatePlaylistFirst),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
        return;
      }
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.9,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                        AppLocalizations.of(context)!.libraryChoosePlaylist,
                        style:
                            const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  ...playlists.map((p) => ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 16),
                        leading: const Icon(Icons.queue_music),
                        title: Text('${p['name']}'),
                        onTap: () async {
                          final name = '${p['name']}';
                          // One transaction for the whole selection. The per
                          // song path re-read the entire playlist every time,
                          // which made a large selection quadratic.
                          var added = 0;
                          var failed = 0;
                          try {
                            added = await provider.addSongs(
                                p['id'], songs.map((s) => s.id).toList());
                          } catch (_) {
                            failed = songs.length;
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (!mounted) return;
                          _exitMultiSelect();
                          // Report the real outcome, never the request count.
                          final partial =
                              AppLocalizations.of(context)!
                                  .libraryPartialAddedToPlaylist(
                                      added, songs.length, name, failed);
                          ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                            SnackBar(
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 2),
                              backgroundColor: failed > 0 ? Theme.of(context).colorScheme.error : null,
                              content: Text(failed > 0
                                  ? partial
                                  : AppLocalizations.of(context)!
                                      .libraryAddedToPlaylist(added, name)),
                            ),
                          );
                        },
                      )),
                ],
              ),
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          content: Text(AppLocalizations.of(context)!
              .bulkActionFailed(e.toString())),
        ),
      );
    }
  }

  // Bulk mark the selected songs as favorites.
  Future<void> _bulkAddToFavorites(List<Song> songs) async {
    final lib = context.read<LibraryProvider>();
    // setFavoritesBulk reports a failure through scanError instead of
    // throwing, so keep the previous value to tell success from failure.
    final previousError = lib.scanError;
    try {
      await lib.setFavoritesBulk(songs, true);
      if (!mounted) return;
      final error = lib.scanError != previousError ? lib.scanError : null;
      _exitMultiSelect();
      final done =
          AppLocalizations.of(context)!.libraryFavoritesAdded(songs.length);
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          backgroundColor: error != null ? Theme.of(context).colorScheme.error : null,
          content: Text(error != null
              ? AppLocalizations.of(context)!.bulkFavoriteFailed(error)
              : done),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          backgroundColor: Theme.of(context).colorScheme.error,
          content: Text(AppLocalizations.of(context)!
              .bulkFavoriteFailed(e.toString())),
        ),
      );
    }
  }

  // Selection action bar shown under the filter chips in multi-select mode.
  Widget _buildMultiSelectBar(List<Song> results) {
    if (!_multiSelectMode) return const SizedBox.shrink();
    final selected =
        results.where((s) => _selectedIds.contains(s.id)).toList();
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Text(
              AppLocalizations.of(context)!
                  .librarySelectedCount(selected.length),
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const Spacer(),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.playlist_add),
            tooltip:
                AppLocalizations.of(context)!.libraryAddToPlaylist,
            onPressed:
                selected.isEmpty ? null : () => _bulkAddToPlaylist(selected),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.favorite_border),
            tooltip:
                AppLocalizations.of(context)!.libraryAddToFavorites,
            onPressed:
                selected.isEmpty ? null : () => _bulkAddToFavorites(selected),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.close),
            tooltip: AppLocalizations.of(context)!.cancel,
            onPressed: _exitMultiSelect,
          ),
        ],
      ),
    );
  }

  // Rebuild the haystacks only when the library content or the filter tab
  // changed. A new query then reuses them instead of rebuilding a string
  // per song on the UI thread before the isolate hop.
  Future<bool> _ensureHaystacks(List<Song> songs, int version) async {
    if (_haystackLibVersion == version &&
        _haystackFilter == _filter &&
        _haystackLength == songs.length &&
        _suggestHaystacks.length == songs.length) {
      return true;
    }
    final token = ++_haystackBuildToken;
    final filter = _filter;
    // The lyrics tab is the only one that reads Song.lyrics, and list paths
    // load songs without them. Read the lyric set only when that tab is used.
    final lyricsById = filter == _SearchFilter.lyrics
        ? await DBHelper.instance.getAllLyrics()
        : const <int, String?>{};
    if (token != _haystackBuildToken) return false;
    final haystacks = <String>[];
    final suggest = <String>[];
    for (var i = 0; i < songs.length; i++) {
      haystacks.add(_haystackFor(songs[i], filter, lyricsById));
      suggest.add('${songs[i].title} ${songs[i].artist} ${songs[i].album}');
      // Yield between chunks. The lyrics tab runs an LRC regex over every
      // song, so one uninterrupted pass would hold a frame for the whole
      // library on a first open.
      if (i % 400 == 399) {
        await Future<void>.delayed(Duration.zero);
        if (token != _haystackBuildToken) return false;
      }
    }
    if (token != _haystackBuildToken) return false;
    _haystacks = haystacks;
    _suggestHaystacks = suggest;
    _haystackLibVersion = version;
    _haystackFilter = filter;
    _haystackLength = songs.length;
    return true;
  }

  // Filter the library with the given query text and the active filter tab.
  // Returns the full match set plus an optional spelling hint; the caller
  // renders the matches lazily.
  //
  // Matching runs in a background isolate: every haystack is normalized
  // with regular expressions and the typo tolerant pass can run a bounded
  // edit distance against every word of every song, which used to cost a
  // frame per keystroke on a large library.
  String _haystackFor(Song s, _SearchFilter filter,
      [Map<int, String?> lyricsById = const <int, String?>{}]) {
    switch (filter) {
      case _SearchFilter.lagu:
        return '${s.title} ${s.artist}';
      case _SearchFilter.album:
        return s.album;
      case _SearchFilter.artis:
        return s.artist;
      case _SearchFilter.folder:
        final parts = s.filePath.split('/');
        return parts.length > 1 ? parts[parts.length - 2] : '';
      case _SearchFilter.genre:
        return s.genre ?? '';
      case _SearchFilter.lyrics:
        // The lazily loaded set wins; a song row that already carries lyrics
        // (queue restore, playlist detail) is the fallback.
        final raw = lyricsById[s.id] ?? s.lyrics ?? '';
        if (raw.isEmpty) return '';
        final text = raw.replaceAll(_lrcStampPattern, ' ');
        return text.length > _kLyricsHaystackLimit
            ? text.substring(0, _kLyricsHaystackLimit)
            : text;
    }
  }

  // Group results by album/artist/folder/genre for the grouped view
  Map<String, List<Song>> _groupResults(List<Song> results) {
    final l = AppLocalizations.of(context)!;
    final map = <String, List<Song>>{};
    for (final s in results) {
      String key;
      switch (_filter) {
        case _SearchFilter.album:
          key = s.album;
          break;
        case _SearchFilter.artis:
          key = s.artist;
          break;
        case _SearchFilter.folder:
          final parts = s.filePath.split('/');
          key = parts.length > 1 ? parts[parts.length - 2] : l.searchOther;
          break;
        case _SearchFilter.genre:
          key = s.genre ?? l.unknown;
          break;
        default:
          key = '';
      }
      map.putIfAbsent(key, () => []).add(s);
    }
    return map;
  }

  Widget _buildFilterChips() {
    final l = AppLocalizations.of(context)!;
    final filters = [
      (_SearchFilter.lagu, l.searchFilterSong),
      (_SearchFilter.album, l.searchFilterAlbum),
      (_SearchFilter.artis, l.searchFilterArtist),
      (_SearchFilter.folder, l.searchFilterFolder),
      (_SearchFilter.genre, l.searchFilterGenre),
      (_SearchFilter.lyrics, l.searchFilterLyrics),
    ];
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final (filter, label) = filters[i];
          final isSelected = _filter == filter;
          return FilterChip(
            label: Text(label),
            selected: isSelected,
            onSelected: (_) {
              setState(() {
                _filter = filter;
                // Switching filter invalidates the old selection.
                _multiSelectMode = false;
                _selectedIds.clear();
              });
              // Re-run the search for the same text under the new filter.
              _startSearch();
            },
            showCheckmark: false,
          );
        },
      ),
    );
  }

  Widget _buildAdvancedFilters() {
    final lib = context.read<LibraryProvider>();
    _ensureFilterOptions(lib);
    final genres = _genreOptions;
    final years = _yearOptions;
    final labels = _labelOptions;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Wrap(
        spacing: 8,
        children: [
          // Bounded width with an expanded button: at large text scales
          // the hint or a long selected value ellipsizes inside its box
          // instead of overflowing the row (the menu still shows the
          // full text).
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: DropdownButton<String>(
            isExpanded: true,
            value: _genreFilter,
            hint: Text(AppLocalizations.of(context)!.advancedFilters,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            underline: const SizedBox.shrink(),
            items: [
              DropdownMenuItem<String>(
                  value: null,
                  child: Text(AppLocalizations.of(context)!.all,
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
              for (final g in genres)
                DropdownMenuItem<String>(
                    value: g,
                    child: Text(g,
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) {
              setState(() => _genreFilter = v);
              _startSearch();
            },
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: DropdownButton<int>(
            isExpanded: true,
            value: _yearFilter,
            hint: Text(AppLocalizations.of(context)!.advancedFilters,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            underline: const SizedBox.shrink(),
            items: [
              DropdownMenuItem<int>(
                  value: null,
                  child: Text(AppLocalizations.of(context)!.all,
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
              for (final y in years)
                DropdownMenuItem<int>(
                    value: y,
                    child: Text('$y',
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) {
              setState(() => _yearFilter = v);
              _startSearch();
            },
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: DropdownButton<String>(
            isExpanded: true,
            value: _labelFilter,
            hint: Text(AppLocalizations.of(context)!.label,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            underline: const SizedBox.shrink(),
            items: [
              DropdownMenuItem<String>(
                  value: null,
                  child: Text(AppLocalizations.of(context)!.all,
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
              for (final label in labels)
                DropdownMenuItem<String>(
                    value: label,
                    child: Text(label,
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) {
              setState(() => _labelFilter = v);
              _startSearch();
            },
            ),
          ),
        ],
      ),
    );
  }

  // Recent queries as chips, shown only while the query is empty.
  // Tap fills the field and searches, X or long-press removes one entry.
  Widget _buildHistoryChips() {
    if (_query.trim().isNotEmpty || _history.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AppLocalizations.of(context)!.histRecent,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _clearHistory,
                child: Container(
                  alignment: Alignment.centerRight,
                  constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                  child: Text(
                      AppLocalizations.of(context)!.histClear,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final item in _history)
                GestureDetector(
                  // Long-press removes the entry, same as the X button.
                  onLongPress: () => _removeHistoryItem(item),
                  child: InputChip(
                    label: Text(item,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    onPressed: () => _useHistoryItem(item),
                    onDeleted: () => _removeHistoryItem(item),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _clampRowText(BuildContext context, Widget child) => child;

  // One result row. Mirrors the library_screen tile: the row is wrapped in a
  // per row Selector, so a track change, a play or pause toggle rebuilds only
  // the affected rows instead of the whole result list on every notify.
  Widget _buildSongTile(Song song, List<Song> queue, int index) {
    final isSelected = _selectedIds.contains(song.id);
    return ChangeNotifierProvider.value(
      value: PlayerService.instance,
      child: Selector<PlayerService, bool>(
        selector: (_, ps) => ps.currentSong?.id == song.id,
        builder: (context, isCurrent, _) => _songTileBody(
          song: song,
          queue: queue,
          index: index,
          isCurrent: isCurrent,
          isSelected: isSelected,
        ),
      ),
    );
  }

  Widget _songTileBody({
    required Song song,
    required List<Song> queue,
    required int index,
    required bool isCurrent,
    required bool isSelected,
  }) {
    final cs = Theme.of(context).colorScheme;
    return _clampRowText(
      context,
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        tileColor: isSelected
            ? cs.primaryContainer.withValues(alpha: 0.5)
            : isCurrent
                ? cs.primaryContainer.withValues(alpha: 0.25)
                : null,
        leading: _multiSelectMode
            ? Checkbox(
                value: isSelected,
                onChanged: (_) => _toggleSelect(song.id),
              )
            : _SearchNowPlayingIcon(songId: song.id, fallback: _artFallback(song)),
        title: Text(song.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal)),
        subtitle: Text('${song.artist} \u00B7 ${song.album}',
            maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(formatDuration(song.durationMs),
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            if (!_multiSelectMode)
              IconButton(
                constraints:
                    const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.more_vert),
                tooltip: AppLocalizations.of(context)!.moreOptions,
                onPressed: () => showSongOptions(context, song),
              ),
          ],
        ),
        onTap: () async {
          // In multi-select mode a tap toggles the checkbox, no playback.
          if (_multiSelectMode) {
            _toggleSelect(song.id);
            return;
          }
          try {
            await PlayerService.instance.setQueueAndPlay(queue, index);
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                SnackBar(
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                    content: Text(AppLocalizations.of(context)!
                        .libraryPlayFailed('$e'))),
              );
            }
          }
        },
        // Long-press enters multi-select, mirrors library_screen pattern.
        // Only the flat song list uses this; grouped views keep normal taps.
        onLongPress: () {
          if (_filter != _SearchFilter.lagu) return;
          setState(() {
            _multiSelectMode = true;
            _selectedIds.add(song.id);
          });
        },
      ),
    );
  }

  // Artwork used when this row is not the current song.
  // Embedded art wins over network fetch; see SongArtImage.
  Widget _artFallback(Song song) => ClipRRect(
        borderRadius: BorderRadius.circular(SwaraRadius.chip),
        child: SongArtImage(
          song: song,
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          // Decode thumbnail size only to save image memory.
          cacheWidth: 88,
          fallback: Container(
            width: 40,
            height: 40,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Icon(Icons.music_note,
                size: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
      );

  // Empty states stay centered while they fit and scroll when a large
  // text scale makes them taller than the space under the filters,
  // instead of overflowing.
  Widget _centeredScrollable(Widget child) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(child: child),
          ),
        ),
      );

  Widget _buildResults(List<Song> results) {
    final l = AppLocalizations.of(context)!;
    if (_query.trim().isEmpty) {
      return _centeredScrollable(
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search, size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              l.searchPromptTitle,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Text(
              l.searchPromptSubtitle,
              style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    if (results.isEmpty) {
      return _centeredScrollable(
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              l.searchNoResults,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Text(
              l.searchNotFound(_query),
              style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            // Spelling hint for a near miss, for example "fadde" when the
            // library has "Faded".
            if (_suggestion != null) ...[
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: () {
                  final suggestion = _suggestion;
                  if (suggestion == null) return;
                  _controller.text = suggestion;
                  _controller.selection = TextSelection.collapsed(
                      offset: suggestion.length);
                  _pendingQuery = suggestion;
                  _query = suggestion;
                  _exitMultiSelect();
                  _startSearch();
                },
                icon: const Icon(Icons.auto_fix_high, size: 18),
                label: Text(
                  AppLocalizations.of(context)!
                      .searchDidYouMean(_suggestion!),
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (_filter == _SearchFilter.lagu) {
      // Full flat result set, still built one row at a time by the builder.
      // No AnimatedBuilder here: each row watches the player by itself, so a
      // track change or a play and pause toggle no longer rebuilds the list.
      return ListView.builder(
        itemCount: results.length,
        itemExtent: scaledRowHeight(context, 72),
        itemBuilder: (context, i) => SizedBox(
            height: scaledRowHeight(context, 72), child: _buildSongTile(results[i], results, i)),
      );
    }

    // Grouped view for album/artist/folder/genre
    final grouped = _groupResults(results);
    final groups = grouped.keys.toList()..sort();

    // Flatten the groups into a single row list so every header and every
    // song stays lazily built, without a per group eager Column.
    final rows = <_GroupRow>[];
    for (final groupKey in groups) {
      final groupSongs = grouped[groupKey]!;
      rows.add(_GroupRow.header(groupKey, groupSongs.length));
      for (var k = 0; k < groupSongs.length; k++) {
        rows.add(_GroupRow.song(groupSongs[k], groupSongs, k));
      }
    }

    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (context, gi) {
        final row = rows[gi];
        if (row.headerKey != null) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(row.headerKey!,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold)),
                    ),
                    Text(l.librarySongCount(row.headerCount!),
                        style:
                            TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              const Divider(height: 1),
            ],
          );
        }
        return _buildSongTile(row.song!, row.queue!, row.index);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    // Only the songsVersion token triggers a rebuild (metadata scans notify
    // on every batch, so watching the whole provider is too wide).
    final songsVersion = context.select<LibraryProvider, int>((lib) => lib.songsVersion);
    // A library change invalidates the published results, re-run the search.
    // Compared on the version token, not the length: a metadata scan can
    // change every title while the song count stays the same.
    if (!_searchScheduled && songsVersion != _resultsLibVersion) {
      _scheduleSearch();
    }
    // Results live in state, published only by a generation checked search.
    final results = _results;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        bottom: _searching
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
        // In multi-select mode the AppBar shows the count + cancel action.
        title: _multiSelectMode
            ? Text(AppLocalizations.of(context)!
                .librarySelectedCount(_selectedIds.length))
            : TextField(
                controller: _controller,
                autofocus: true,
                style: const TextStyle(fontSize: 16),
                decoration: InputDecoration(
                  hintText: l.searchHint,
                  // The search field lives in the app bar: it keeps the bare
                  // inline look instead of the filled box the shared input
                  // theme gives dialog fields.
                  filled: false,
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 4),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          constraints: const BoxConstraints(
                              minWidth: 48, minHeight: 48),
                          icon: const Icon(Icons.close),
                          tooltip: AppLocalizations.of(context)!.cancel,
                          onPressed: () {
                            _debounce?.cancel();
                            _controller.clear();
                            setState(() {
                              _query = '';
                              _pendingQuery = '';
                              _multiSelectMode = false;
                              _selectedIds.clear();
                            });
                            _startSearch();
                          },
                        )
                      : null,
                ),
                onChanged: _onQueryChanged,
                onSubmitted: _submitQuery,
                textInputAction: TextInputAction.search,
              ),
        actions: [
          if (_multiSelectMode)
            IconButton(
              constraints:
                  const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.close),
              tooltip: AppLocalizations.of(context)!.cancel,
              onPressed: _exitMultiSelect,
            ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 8),
          _buildFilterChips(),
          _buildAdvancedFilters(),
          _buildHistoryChips(),
          const SizedBox(height: 8),
          _buildMultiSelectBar(results),
          if (_query.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: AnimatedSwitcher(
                duration: motionDuration(context, const Duration(milliseconds: 200)),
                child: Align(
                  key: ValueKey(_query + _filter.name),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l.searchResultCount(results.length),
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: motionDuration(context, const Duration(milliseconds: 200)),
              child: _buildResults(results),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const MiniPlayer(),
    );
  }
}

/// Leading icon of a search result row. Provides the player singleton locally
/// so the two Selectors work without touching main.dart: the outer one rebuilds
/// only when this row becomes the current song, the inner one only on play and
/// pause.
class _SearchNowPlayingIcon extends StatelessWidget {
  final int songId;
  final Widget fallback;
  const _SearchNowPlayingIcon({required this.songId, required this.fallback});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: PlayerService.instance,
      child: Selector<PlayerService, bool>(
        selector: (_, ps) => ps.currentSong?.id == songId,
        builder: (context, isCurrent, _) {
          if (!isCurrent) return fallback;
          final cs = Theme.of(context).colorScheme;
          return Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(SwaraRadius.chip),
            ),
            child: Selector<PlayerService, bool>(
              selector: (_, ps) => ps.player.playing,
              builder: (context, playing, _) =>
                  PlayingIndicator(isPlaying: playing, color: cs.primary),
            ),
          );
        },
      ),
    );
  }
}

/// One row of the grouped search result list. Either a group header or a
/// single song. Flattening the groups into rows keeps every element lazily
/// built by ListView.builder instead of building a whole group eagerly.
class _GroupRow {
  /// Group name when this row is a header, otherwise null.
  final String? headerKey;

  /// Song count shown next to the header, otherwise null.
  final int? headerCount;

  /// Song shown when this row is a song, otherwise null.
  final Song? song;

  /// Full group queue so playback covers the whole group.
  final List<Song>? queue;

  /// Position of [song] inside [queue].
  final int index;

  const _GroupRow.header(this.headerKey, this.headerCount)
      : song = null,
        queue = null,
        index = 0;

  const _GroupRow.song(this.song, this.queue, this.index)
      : headerKey = null,
        headerCount = null;
}
