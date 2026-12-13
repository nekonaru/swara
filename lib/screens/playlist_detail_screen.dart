import 'dart:io';
import '../utils/row_layout.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/song.dart';
import '../providers/playlist_provider.dart';
import '../services/m3u_service.dart';
import '../services/player_service.dart';
import '../services/playlist_art_service.dart';
import '../utils/format.dart';
import '../providers/language_provider.dart';
import '../utils/song_options.dart';
import '../l10n/v8_strings.dart';
import 'spotify_export_screen.dart';
import '../widgets/az_scrollbar.dart';
import '../widgets/entrance_fade.dart';
import '../widgets/playing_indicator.dart';
import '../widgets/song_art_image.dart';

enum _PlsSortOption { custom, titleAZ, titleZA, artistAZ }

// Hoisted so the pattern is compiled once instead of once per row (and once
// per build) by the A-Z bar and the letter jumps.
final RegExp _leadingLetterReg = RegExp(r'^[a-zA-Z]');

class PlaylistDetailScreen extends StatefulWidget {
  final int playlistId;
  final String playlistName;
  const PlaylistDetailScreen({super.key, required this.playlistId, required this.playlistName});

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  List<Song> _songs = [];
  _PlsSortOption _sortOption = _PlsSortOption.custom;
  String _query = '';
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  static const double _itemHeight = 72;

  String get _kPlsSort => 'pls_sort_${widget.playlistId}';

  @override
  void initState() {
    super.initState();
    _loadPrefs().catchError((Object _) {}).then((_) => _load());
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final idx = prefs.getInt(_kPlsSort) ?? 0;
    if (!mounted) return;
    setState(() => _sortOption = _PlsSortOption.values[idx.clamp(0, _PlsSortOption.values.length - 1)]);
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kPlsSort, _sortOption.index);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final songs = await context.read<PlaylistProvider>().songsIn(widget.playlistId);
      if (!mounted) return;
      setState(() => _songs = songs);
      _scheduleArtRefresh();
    } catch (e) {
      if (!mounted) return;
      final l = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text(l.playlistLoadFailed(e.toString()))),
      );
    }
  }

  // Fire and forget collage rebuild after content changes.
  // Never blocks the UI and never throws: failures keep the fallback.
  void _scheduleArtRefresh() {
    final songs = List<Song>.of(_songs);
    final playlistId = widget.playlistId;
    Future(() async {
      try {
        await PlaylistArtService.buildPlaylistArt(playlistId, songs);
        // Bump the revision so the header re-resolves its art instead of
        // keeping the future it captured before the collage existed.
        if (mounted) setState(() => _artRevision++);
      } catch (_) {
        // Keep the fallback art on any failure.
      }
    });
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    final previousOrder = List<Song>.of(_songs);
    // Replace the source list instead of mutating it in place: _displayed
    // memoizes on identical(_displayedSource, source), so an in-place edit
    // would keep serving the old order on the next rebuild.
    setState(() {
      final reordered = List<Song>.of(_songs);
      final song = reordered.removeAt(oldIndex);
      reordered.insert(newIndex, song);
      _songs = reordered;
    });
    try {
      await context.read<PlaylistProvider>().reorder(widget.playlistId, _songs.map((s) => s.id).toList());
      _scheduleArtRefresh();
    } catch (e) {
      if (!mounted) return;
      // DB failed - roll back to the previous order.
      setState(() => _songs = previousOrder);
      final l = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text(l.playlistReorderFailed(e.toString()))),
      );
    }
  }

  // Bumped when a dismissal is cancelled or fails, so the dismissed row is
  // rebuilt as a fresh Dismissible. Rebuilding with the same key would keep
  // the completed dismiss state and trip the "dismissed widget is still part
  // of the tree" assert.
  int _dismissEpoch = 0;

  Future<void> _removeSong(Song song) async {
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.playlistRemoveConfirmTitle),
        content: Text(l.playlistRemoveConfirmMessage(song.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (ok != true) {
      // The tile was dismissed before the question. A new key restores it.
      setState(() => _dismissEpoch++);
      return;
    }
    try {
      await context.read<PlaylistProvider>().removeSong(widget.playlistId, song.id);
    } catch (e) {
      if (!mounted) return;
      // Failed - a new key brings the dismissed tile back.
      setState(() => _dismissEpoch++);
      final l = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text(l.playlistRemoveFailed(e.toString()))),
      );
      return;
    }
    if (!mounted) return;
    // Replace the list instead of mutating it: _displayed memoizes on the
    // source list identity, so an in-place removal keeps serving the stale
    // cached view until some unrelated rebuild replaces the source.
    setState(() =>
        _songs = _songs.where((s) => s.id != song.id).toList(growable: true));
    _scheduleArtRefresh();
  }

  // Export the current playlist songs to an M3U file in Downloads.
  // Shows the saved path on success or the error on failure.
  Future<void> _exportM3u() async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final songs = List<Song>.of(_songs);
      if (songs.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
            content: Text(l10n.m3uExportEmpty),
          ),
        );
        return;
      }
      final content = M3uService.buildM3uContent(songs);
      final file =
          await M3uService.saveM3uToDownloads(widget.playlistName, content);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          content: Text(l10n.m3uExported(file.path)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          content: Text(l10n.m3uExportFailed(e.toString())),
        ),
      );
    }
  }

  // Merge songs from another playlist into this one.
  // Only songs not already present are added (checked via songsIn),
  // so the target never gets duplicates. Shows a summary snackbar.
  // Bumped after a cover change so the header art widget, which resolves its
  // file once, is rebuilt with a new key.
  int _coverRevision = 0;

  // Bumped when a collage build finishes, so the header resolves its art
  // again instead of keeping the lookup captured before the collage existed.
  int _artRevision = 0;

  Future<void> _pickCover() async {
    final l = AppLocalizations.of(context)!;
    final withArt = _songs
        .where((s) => (s.albumArtPath ?? '').isNotEmpty)
        .toList();
    if (withArt.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(l.playlistNoArt)));
      return;
    }
    final picked = await showModalBottomSheet<Song>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView.builder(
        shrinkWrap: true,
        itemCount: withArt.length,
        itemBuilder: (_, i) {
          final song = withArt[i];
          return ListTile(
            leading: SongArtImage(
              song: song,
              width: 44,
              height: 44,
              fit: BoxFit.cover,
              cacheWidth: 88,
              fallback: const Icon(Icons.music_note),
            ),
            title:
                Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(song.artist,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => Navigator.pop(ctx, song),
          );
        },
      ),
    );
    if (picked == null || !mounted) return;
    final art = picked.albumArtPath;
    if (art == null) return;
    final saved = await PlaylistArtService.setManualCover(widget.playlistId, art);
    if (!mounted) return;
    setState(() => _coverRevision++);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 2),
          content:
              Text(saved == null ? l.dataFailedGeneric : l.playlistCoverUpdated)));
  }

  Future<void> _resetCover() async {
    await PlaylistArtService.clearManualCover(widget.playlistId);
    if (!mounted) return;
    setState(() => _coverRevision++);
  }

  Future<void> _mergeFromOther() async {
    final prov = context.read<PlaylistProvider>();
    try {
      await prov.load();
    } catch (_) {
      // Fall through and use the cached list on load failure.
    }
    if (!mounted) return;
    final others = prov.playlists
        .where((p) => (p['id'] as int) != widget.playlistId)
        .toList();
    if (others.isEmpty) {
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          content: Text(AppLocalizations.of(context)!.mergeNoOthers),
        ),
      );
      return;
    }
    // Simple source picker dialog: list other playlists by name.
    final picked = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(AppLocalizations.of(c)!.mergeFrom),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final p in others)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.queue_music),
                  title: Text((p['name'] as String?) ?? ''),
                  onTap: () => Navigator.pop(c, p),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(AppLocalizations.of(c)!.cancel),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final sourceId = picked['id'] as int;
    final sourceName = (picked['name'] as String?) ?? '';
    try {
      final current = await prov.songsIn(widget.playlistId);
      final source = await prov.songsIn(sourceId);
      if (!mounted) return;
      final existingIds = current.map((s) => s.id).toSet();
      // Only the songs the target does not have yet. The batch insert
      // re-checks inside its transaction, so a concurrent change cannot
      // create a duplicate, and the count it returns is the real one.
      final toAdd = <int>[];
      for (final s in source) {
        if (existingIds.contains(s.id)) continue;
        existingIds.add(s.id);
        toAdd.add(s.id);
      }
      final skipped = source.length - toAdd.length;
      var added = 0;
      try {
        added = await prov.addSongs(widget.playlistId, toAdd);
      } catch (_) {
        // The insert is atomic, so a failure means nothing was added.
        added = 0;
      }
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          content: Text(AppLocalizations.of(context)!.mergeSummary(
              added, sourceName, widget.playlistName, skipped)),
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
              .mergeFailed(e.toString())),
        ),
      );
    }
  }

  // Cache of the sorted and filtered view. Rebuilt only when the source list
  // identity, the sort mode or the query changes, so a rebuild of this screen
  // (keyboard, favorite change, playback tick) no longer re-sorts the whole
  // playlist per build.
  List<Song>? _displayedCache;
  List<Song>? _displayedSource;
  _PlsSortOption? _displayedSort;
  String? _displayedQuery;
  // Same idea for the total duration: one fold per source list, not per build.
  int _totalMsCache = 0;
  List<Song>? _totalMsSource;

  List<Song> get _displayed {
    final source = _songs;
    final cached = _displayedCache;
    if (cached != null &&
        identical(_displayedSource, source) &&
        _displayedSort == _sortOption &&
        _displayedQuery == _query) {
      return cached;
    }
    List<Song> list;
    switch (_sortOption) {
      case _PlsSortOption.custom:
        list = List<Song>.of(source);
        break;
      case _PlsSortOption.titleAZ:
        list = List<Song>.of(source)..sort((a, b) => compareTitles(a.title, b.title));
        break;
      case _PlsSortOption.titleZA:
        list = List<Song>.of(source)..sort((a, b) => compareTitles(b.title, a.title));
        break;
      case _PlsSortOption.artistAZ:
        list = List<Song>.of(source)
          ..sort((a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
        break;
    }
    List<Song> result;
    if (_query.trim().isEmpty) {
      result = list;
    } else {
      final q = _query.toLowerCase();
      result = list.where((s) =>
          s.title.toLowerCase().contains(q) || s.artist.toLowerCase().contains(q)).toList();
    }
    _displayedCache = result;
    _displayedSource = source;
    _displayedSort = _sortOption;
    _displayedQuery = _query;
    return result;
  }

  int get _totalMs {
    final source = _songs;
    if (!identical(_totalMsSource, source)) {
      _totalMsSource = source;
      _totalMsCache = source.fold(0, (sum, s) => sum + s.durationMs);
    }
    return _totalMsCache;
  }

  void _jumpToLetter(String letter, List<Song> songs) {
    int index;
    if (letter == '#') {
      index = songs.indexWhere((s) => !_leadingLetterReg.hasMatch(s.title));
    } else {
      index = songs.indexWhere((s) => s.title.toUpperCase().startsWith(letter));
    }
    if (index == -1) return;
    _scrollController.animateTo(
      index * scaledRowHeight(context, _itemHeight),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final displayed = _displayed;
    final totalMs = _totalMs;
    final showAzBar = _query.isEmpty && _sortOption == _PlsSortOption.titleAZ;
    final availableLetters = <String>{
      for (final s in displayed)
        _leadingLetterReg.hasMatch(s.title) ? s.title[0].toUpperCase() : '#'
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.playlistName,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: AppLocalizations.of(context)!.m3uExportMenu,
            icon: const Icon(Icons.file_download_outlined),
            onPressed: _exportM3u,
          ),
          PopupMenuButton<_PlsSortOption>(
            tooltip: AppLocalizations.of(context)!.librarySortBy,
            icon: const Icon(Icons.sort),
            onSelected: (v) {
              setState(() => _sortOption = v);
              _savePrefs();
            },
            itemBuilder: (context) => [
              _sortMenuItem(_PlsSortOption.custom, l.playlistSortCustom),
              _sortMenuItem(_PlsSortOption.titleAZ, l.playlistSortTitleAZ),
              _sortMenuItem(_PlsSortOption.titleZA, l.playlistSortTitleZA),
              _sortMenuItem(_PlsSortOption.artistAZ, l.playlistSortArtistAZ),
            ],
          ),
          // Extra actions menu: merge another playlist into this one.
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: AppLocalizations.of(context)!.moreOptions,
            onSelected: (action) {
              if (action == 'merge') _mergeFromOther();
              if (action == 'cover') _pickCover();
              if (action == 'coverReset') _resetCover();
              if (action == 'spotify') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SpotifyExportScreen(
                      songs: _songs,
                      initialPlaylistName: widget.playlistName,
                    ),
                  ),
                );
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'merge',
                child:
                    Text(AppLocalizations.of(context)!.mergeMenu),
              ),
              PopupMenuItem(
                value: 'cover',
                child: Text(AppLocalizations.of(context)!.playlistCoverMenu),
              ),
              PopupMenuItem(
                value: 'coverReset',
                child:
                    Text(AppLocalizations.of(context)!.playlistCoverResetMenu),
              ),
              PopupMenuItem(
                value: 'spotify',
                child: Text(V8.spotify),
              ),
            ],
          ),
        ],
      ),
      body: _songs.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.queue_music_outlined,
                      size: 64, color: Theme.of(context).colorScheme.outline),
                  const SizedBox(height: 16),
                  Text(l.playlistEmpty, textAlign: TextAlign.center),
                ],
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Center(
                    child: PlaylistHeaderArt(
                        key: ValueKey(
                            'playlist_art_${widget.playlistId}_$_coverRevision'),
                        playlistId: widget.playlistId,
                        playlistName: widget.playlistName,
                        songCount: _songs.length,
                        revision: _artRevision),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      l.playlistSummary(
                          _songs.length,
                          formatDurationLong(totalMs,
                              indonesian: LanguageProvider.instance.isIndonesian)),
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ),
                ),
                // Search
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: l.playlistSearchHint,
                      prefixIcon: const Icon(Icons.search),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              constraints: const BoxConstraints(
                                  minWidth: 48, minHeight: 48),
                              icon: const Icon(Icons.close),
                              tooltip: AppLocalizations.of(context)!.cancel,
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: displayed.isEmpty ? null : () => PlayerService.instance.setQueueAndPlay(displayed, 0),
                          icon: const Icon(Icons.play_arrow),
                          label: Text(l.playlistPlay),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: displayed.isEmpty ? null : () async {
                            final randomStart = Random().nextInt(displayed.length);
                            await PlayerService.instance.setQueueAndPlay(displayed, randomStart);
                            PlayerService.instance.setShuffle(true);
                          },
                          icon: const Icon(Icons.shuffle),
                          label: Text(l.playlistShuffle),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_sortOption == _PlsSortOption.custom && _query.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Icon(Icons.drag_handle, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Text(l.playlistReorderHint,
                            style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                Expanded(
                  child: displayed.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.search_off,
                                  size: 56, color: Theme.of(context).colorScheme.outline),
                              const SizedBox(height: 16),
                              Text(l.playlistNoResults,
                                  textAlign: TextAlign.center),
                            ],
                          ),
                        )
                      : Stack(
                          children: [
                            // Only the rows whose current/playing flags flip
                            // rebuild; see _buildTile. No AnimatedBuilder here.
                            _sortOption == _PlsSortOption.custom && _query.isEmpty
                            ? ReorderableListView.builder(
                            scrollController: _scrollController,
                            itemCount: displayed.length,
                            itemExtent: scaledRowHeight(context, _itemHeight),
                            onReorderItem: _onReorder,
                            itemBuilder: (context, i) => _buildTile(displayed, i, reorderable: true),
                          )
                            : ListView.builder(
                            controller: _scrollController,
                            itemCount: displayed.length,
                            itemExtent: scaledRowHeight(context, _itemHeight),
                            itemBuilder: (context, i) => _buildTile(displayed, i, reorderable: false),
                          ),
                            if (showAzBar)
                              Positioned(
                                right: 0, top: 0, bottom: 0,
                                child: AzScrollbar(
                                  availableLetters: availableLetters,
                                  onLetterSelected: (letter) => _jumpToLetter(letter, displayed),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildTile(List<Song> songs, int i, {required bool reorderable}) {
    final song = songs[i];
    final songId = song.id;
    // Provide the singleton locally so Selector works; only rows whose
    // current/playing state flips rebuild on PlayerService notifies.
    return ChangeNotifierProvider.value(
      value: PlayerService.instance,
      child: Selector<PlayerService, bool>(
        selector: (_, ps) => ps.currentSong?.id == songId,
        builder: (context, isCurrentlyPlaying, _) {
    final tile = Dismissible(
      key: ValueKey('pls_${song.id}_$_dismissEpoch'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _removeSong(song),
      background: Container(
        color: Theme.of(context).colorScheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        tileColor: isCurrentlyPlaying
            ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3)
            : null,
        leading: isCurrentlyPlaying
            ? Container(
                width: 40, height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                // Inner selector: play/pause only rebuilds the bars.
                child: Selector<PlayerService, bool>(
                  selector: (_, ps) => ps.player.playing,
                  builder: (context, playing, _) => PlayingIndicator(
                    isPlaying: playing,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              )
            : const Icon(Icons.music_note),
        title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: isCurrentlyPlaying ? FontWeight.bold : FontWeight.normal)),
        subtitle: Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(formatDuration(song.durationMs),
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            IconButton(
              constraints:
                  const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.more_vert),
              tooltip: AppLocalizations.of(context)!.moreOptions,
              onPressed: () async {
                await showSongOptions(context, song,
                    showFullDelete: false, playlistId: widget.playlistId);
                _load();
              },
            ),
            if (reorderable) Icon(Icons.drag_handle, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ],
        ),
        onTap: () => PlayerService.instance.setQueueAndPlay(songs, i),
      ),
    );

    return EntranceFade(
      index: i,
      key: ValueKey('plssong_$songId'), // without $i - avoid re-animation on reorder
      child: tile,
    );
        },
      ),
    );
  }

  PopupMenuItem<_PlsSortOption> _sortMenuItem(_PlsSortOption value, String label) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          if (_sortOption == value) ...[
            Icon(Icons.check, size: 16, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
          ] else
            const SizedBox(width: 24),
          Text(label),
        ],
      ),
    );
  }
}

// Large header cover showing the chosen cover or the generated collage
// when one exists on disk. A completed collage build bumps [revision], and
// the header then re-resolves instead of keeping the lookup captured before
// the collage existed. With no art at all it falls back to a gradient
// derived from the playlist name, its initial letter and its song count.
class PlaylistHeaderArt extends StatefulWidget {
  final int playlistId;
  final String playlistName;
  final int songCount;
  final int revision;

  const PlaylistHeaderArt({
    super.key,
    required this.playlistId,
    required this.playlistName,
    required this.songCount,
    this.revision = 0,
  });

  @override
  State<PlaylistHeaderArt> createState() => _PlaylistHeaderArtState();
}

class _PlaylistHeaderArtState extends State<PlaylistHeaderArt> {
  // Existing art resolution is memoized in PlaylistArtService; storing the
  // future here additionally avoids re-running even a cached lookup per
  // build and keeps the header from flickering to the fallback.
  late Future<File?> _artFuture;

  @override
  void initState() {
    super.initState();
    _artFuture = PlaylistArtService.existingArt(widget.playlistId);
  }

  @override
  void didUpdateWidget(covariant PlaylistHeaderArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playlistId != widget.playlistId ||
        oldWidget.revision != widget.revision) {
      _artFuture = PlaylistArtService.existingArt(widget.playlistId,
          forceRefresh: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Deterministic per playlist name: pick two neighbouring container
    // colours from the theme so each playlist keeps its own gradient.
    final seed = widget.playlistName.codeUnits.fold<int>(0, (sum, c) => sum + c);
    final tones = <Color>[
      cs.primaryContainer,
      cs.secondaryContainer,
      cs.tertiaryContainer,
    ];
    final trimmed = widget.playlistName.trim();
    // By rune, not code unit: a name starting with an emoji must not
    // split its surrogate pair into a replacement character.
    final initial = trimmed.isEmpty
        ? '?'
        : String.fromCharCode(trimmed.runes.first).toUpperCase();
    final fallback = Semantics(
      container: true,
      label: '${widget.playlistName} ${widget.songCount}',
      child: Container(
        width: 160,
        height: 160,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              tones[seed % tones.length],
              tones[(seed + 1) % tones.length],
            ],
          ),
        ),
        // Flexible shares with scale-down fitting: at a 2.3x text scale
        // the two lines outgrow the fixed 160dp tile and overflow the
        // column, so each line shrinks to its share instead.
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  initial,
                  style: Theme.of(context)
                      .textTheme
                      .displayMedium
                      ?.copyWith(
                        color: cs.onSurface,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${widget.songCount}',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: cs.onSurface.withValues(alpha: 0.75),
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return FutureBuilder<File?>(
      future: _artFuture,
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file == null) return fallback;
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.file(
            file,
            width: 160,
            height: 160,
            fit: BoxFit.cover,
            cacheWidth: 320,
            errorBuilder: (_, __, ___) => fallback,
          ),
        );
      },
    );
  }
}
