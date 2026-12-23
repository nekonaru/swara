import '../utils/motion.dart';
import '../utils/row_layout.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:share_plus/share_plus.dart';
import '../models/song.dart';
import '../providers/library_provider.dart';
import '../providers/playlist_provider.dart';
import '../services/player_service.dart';
import '../services/db_helper.dart';
import '../services/m3u_service.dart';
import '../theme/app_theme.dart';
import '../widgets/az_scrollbar.dart';
import '../widgets/playing_indicator.dart';
import '../widgets/song_art_image.dart';
import '../widgets/sort_chip.dart';
import '../utils/song_options.dart';
import '../utils/format.dart';
import '../providers/language_provider.dart';
import '../utils/scan_controls.dart';
import 'missing_art_screen.dart';
import 'missing_lyrics_screen.dart';
import 'bulk_edit_screen.dart';
import 'spotify_export_screen.dart';

// Hoisted so the pattern is compiled once per file instead of once per row
// (and once per build) by the A-Z index and the A-Z jumps.
final RegExp _leadingLetterReg = RegExp(r'^[a-zA-Z]');

// Row height grows with the effective text scale so accessibility sizes
// are never silently reduced.
/// Rows keep the effective text scale; their height grows with it.
TextScaler _rowTextScaler(BuildContext context) =>
    MediaQuery.textScalerOf(context);

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

// ------------------------------------------------------------------------
// First load skeleton: grey pulsing boxes, no new dependency.
// ------------------------------------------------------------------------

/// Single grey bar that fades in once on first load.
class _SkeletonBar extends StatelessWidget {
  final double height;
  final double width;
  const _SkeletonBar({required this.height, this.width = double.infinity});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.35, end: 0.7),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeInOut,
      builder: (context, v, _) => Opacity(
        opacity: v,
        child: Container(
          height: height,
          width: width,
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }
}

/// Simple vertical skeleton list for the library first load.
class _LibrarySkeleton extends StatelessWidget {
  const _LibrarySkeleton();
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      itemCount: 10,
      itemBuilder: (context, i) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            _SkeletonBar(height: 40, width: 40),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SkeletonBar(height: 12, width: 160),
                  SizedBox(height: 6),
                  _SkeletonBar(height: 10, width: 110),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryScreenState extends State<LibraryScreen> {
  final ScrollController _scrollController = ScrollController();
  // Measures the header sliver so A-Z jumps target the row itself, see
  // _jumpToLetter.
  final GlobalKey _headerKey = GlobalKey();
  static const double _itemHeight = 72.0;

  // Above this row count "select all" is refused: every bulk action writes one
  // row at a time, so a huge selection freezes the UI and locks the database.
  static const int _selectAllLimit = 500;

  bool _multiSelectMode = false;
  final Set<int> _selectedIds = {};

  // The whole filtered and sorted list is rendered. Rendering stays lazy
  // because the sliver uses a fixed item extent, so a list of 20k rows
  // costs the same per frame as a list of 200 rows.
  // Removed: the jump to playing FAB was driven by a scroll listener that
  // called setState on every fling and blocked gesture handling on large
  // libraries. The A-Z rail and sort/play buttons already cover navigation.

  // Letter to row index map, rebuilt only when the visible list changes.
  // A-Z jumps are therefore a scroll offset lookup instead of a DB query.
  // The key includes LibraryProvider.songsVersion so a content change with an
  // unchanged length (metadata edit, one file gone and one new) also rebuilds
  // it, otherwise the jump lands on the wrong row and the rail shows letters
  // the list no longer has.
  Map<String, int>? _azIndex;
  int _azIndexLength = -1;
  int _azIndexVersion = -1;
  SortOption? _azIndexSort;

  // Song id to row index map for the rendered list, rebuilt only when the
  // library version changes. The scroll listener resolves the playing row with
  // one lookup instead of a linear scan of the whole list per scroll event.
  Map<int, int> _rowIndexById = const <int, int>{};
  int _rowIndexVersion = -1;

  // Jump to playing FAB removed: see the note on the removed scroll listener.

  // Playlists are loaded lazily on first use to keep startup cheap.
  bool _playlistsRequested = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // Track whether the currently playing row is far outside the viewport so
  // the jump button can appear. Only a boolean flips, never a setState per
  // pixel, because the state changes are compared before rebuilding.
// The scroll listener that drove the jump to playing button has been
  // removed: it called setState on every fling, which rebuilt the whole
  // library screen and blocked gesture handling on large libraries. The
  // A-Z rail and the sort/play buttons already cover navigation.

  // Rebuild the id to row index map only when the library version changed, so
  // it is never rebuilt on an unrelated rebuild of this screen.
  void _syncRowIndex(List<Song> songs, int version) {
    if (_rowIndexVersion == version && _rowIndexById.length == songs.length) {
      return;
    }
    _rowIndexVersion = version;
    _rowIndexById = {for (var i = 0; i < songs.length; i++) songs[i].id: i};
  }

  // Load playlists once when first needed. Guarded by mounted.
  Future<void> _ensurePlaylistsLoaded() async {
    if (_playlistsRequested) return;
    _playlistsRequested = true;
    if (!mounted) return;
    await context.read<PlaylistProvider>().load();
  }

  // Song options need the playlist list, so ensure it is ready first.
  Future<void> _openSongOptions(Song song) async {
    await _ensurePlaylistsLoaded();
    if (!mounted) return;
    showSongOptions(context, song);
  }

  void _exitMultiSelect() => setState(() {
        _multiSelectMode = false;
        _selectedIds.clear();
      });

  void _toggleSelect(int id) => setState(() {
        if (_selectedIds.contains(id)) {
          _selectedIds.remove(id);
          if (_selectedIds.isEmpty) _multiSelectMode = false;
        } else {
          _selectedIds.add(id);
        }
      });

  /// Build (or reuse) the letter to row index map for the visible list. One
  /// linear pass, no DB access, so an A-Z jump is a single scroll.
  Map<String, int> _buildAzIndex(List<Song> songs, SortOption sort, int version) {
    final cached = _azIndex;
    if (cached != null &&
        _azIndexLength == songs.length &&
        _azIndexVersion == version &&
        _azIndexSort == sort) {
      return cached;
    }
    final map = <String, int>{};
    for (var i = 0; i < songs.length; i++) {
      final title = songs[i].title;
      final letter = title.isNotEmpty && _leadingLetterReg.hasMatch(title)
          ? safeInitial(title)
          : '#';
      // Keep the first row of each letter so the jump lands on the group head.
      map.putIfAbsent(letter, () => i);
    }
    _azIndex = map;
    _azIndexLength = songs.length;
    _azIndexVersion = version;
    _azIndexSort = sort;
    return map;
  }

  void _jumpToLetter(String letter, Map<String, int> azIndex) {
    if (!_scrollController.hasClients) return;
    final index = azIndex[letter];
    if (index == null) return;
    // The sort header sits above the rows in the same scroll view, so its
    // extent must be added or every jump lands one or two rows early.
    final headerExtent =
        (_headerKey.currentContext?.findRenderObject() as RenderBox?)
                ?.size
                .height ??
            0;
    final offset = (headerExtent + index * scaledRowHeight(context, _itemHeight))
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.animateTo(
      offset,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  // Single source of truth for the selection: the selected ids intersected
  // with the rows that are actually rendered.
  List<Song> _selectedOf(List<Song> visible) =>
      visible.where((s) => _selectedIds.contains(s.id)).toList();

  // Select every song of the currently visible list, or clear the selection
  // when every visible row is already selected. Membership decides, never a
  // length compare, so a stale id cannot flip the action into "clear".
  void _toggleSelectAll(List<Song> visible) {
    // Too many rows: one write per song would freeze the UI.
    if (visible.length > _selectAllLimit) {
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
          content: Text(AppLocalizations.of(context)!
              .librarySelectAllTooMany(_selectAllLimit)),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2)));
      return;
    }
    final allSelected =
        visible.isNotEmpty && _selectedIds.containsAll(visible.map((s) => s.id));
    setState(() {
      if (allSelected) {
        _selectedIds.clear();
        _multiSelectMode = false;
      } else {
        for (final s in visible) {
          _selectedIds.add(s.id);
        }
      }
    });
  }

  Future<void> _playSong(List<Song> queue, int index) async {
    await PlayerService.instance.setQueueAndPlay(queue, index);
    _showPlayErrorIfAny();
  }

  Future<void> _playShuffled(List<Song> queue) async {
    await PlayerService.instance.playShuffled(queue);
    _showPlayErrorIfAny();
  }

  void _showPlayErrorIfAny() {
    final err = PlayerService.instance.lastError;
    if (err != null && mounted) {
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(
              content: Text(err),
              backgroundColor: Theme.of(context).colorScheme.error,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2)));
    }
  }

  // Play a song from the visible list by id so the queue matches what the
  // user sees, including every row of a long list.
  Future<void> _playSongInFullList(List<Song> allSongs, int songId) async {
    var index = allSongs.indexWhere((s) => s.id == songId);
    if (index < 0) index = 0;
    if (allSongs.isEmpty) return;
    await _playSong(allSongs, index);
  }

  Future<void> _playOrdered(List<Song> songs, int mode) async {
    if (songs.isEmpty) return;
    final ordered = List<Song>.of(songs);
    if (mode == 1) {
      ordered.sort((a, b) =>
          (b.addedAt?.compareTo(a.addedAt ?? DateTime(0)) ?? 0));
    } else if (mode == 2) {
      ordered.removeWhere((s) => s.rating < 4 && !s.isFavorite);
      ordered.sort((a, b) => b.rating.compareTo(a.rating));
    }
    if (ordered.isEmpty) return;
    await PlayerService.instance.setQueueAndPlay(ordered, 0);
  }

  Future<void> _autoDj(LibraryProvider lib) async {
    final unplayed = await DBHelper.instance.getUnplayedSongs(
        limit: 60,
        offset: 0,
        excludedFolders: await DBHelper.instance.getExcludedFolders());
    final picked = <int, Song>{
      for (final song in unplayed) song.id: song,
    };
    for (final song in lib.songs) {
      if (song.rating >= 4 || song.isFavorite) picked.putIfAbsent(song.id, () => song);
    }
    final queue = picked.values.toList()..shuffle();
    if (queue.isEmpty || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.autoDj),
        content: Text(AppLocalizations.of(context)!.djReady(queue.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx)!.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context)!.djApply),
          ),
        ],
      ),
    );
    if (ok != true || queue.isEmpty) return;
    await PlayerService.instance.setQueueAndPlay(queue, 0);
  }

  void _showSortMenu(BuildContext context, LibraryProvider lib) {
    final l = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        // Cap height at 90 percent of the screen and scroll on small phones.
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.9,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(l.librarySortBy,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ),
            ...SortOption.values.map((opt) => ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16),
                  dense: true,
                  leading: lib.sortOption == opt
                      ? Icon(Icons.check,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary)
                      : const SizedBox(width: 18),
                  title: Text(_sortLabel(context, opt)),
                  onTap: () {
                    lib.setSortOption(opt);
                    Navigator.pop(ctx);
                  },
                )),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Text(AppLocalizations.of(context)!.playModes,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15)),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.new_releases_outlined),
              title: Text(AppLocalizations.of(context)!.playNewest),
              onTap: () {
                Navigator.pop(ctx);
                _playOrdered(lib.songs, 1);
              },
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.star_outline),
              title: Text(AppLocalizations.of(context)!.topRated),
              onTap: () {
                Navigator.pop(ctx);
                _playOrdered(lib.songs, 2);
              },
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.auto_awesome_outlined),
              title: Text(AppLocalizations.of(context)!.autoDj),
              onTap: () {
                Navigator.pop(ctx);
                _autoDj(lib);
              },
            ),
            const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _sortLabel(BuildContext context, SortOption opt) {
    final l = AppLocalizations.of(context)!;
    switch (opt) {
      case SortOption.titleAZ:
        return l.librarySortTitleAsc;
      case SortOption.titleZA:
        return l.librarySortTitleDesc;
      case SortOption.artistAZ:
        return l.librarySortArtistAsc;
      case SortOption.artistZA:
        return l.librarySortArtistDesc;
      case SortOption.albumAZ:
        return l.librarySortAlbumAsc;
      case SortOption.albumZA:
        return l.librarySortAlbumDesc;
      case SortOption.dateAddedNewest:
        return l.librarySortDateNewest;
      case SortOption.dateAddedOldest:
        return l.librarySortDateOldest;
      case SortOption.genre:
        return l.librarySortGenre;
    }
  }

  Future<void> _bulkAddToPlaylist(List<Song> songs) async {
    // Lazy load playlists on first need instead of at startup.
    await _ensurePlaylistsLoaded();
    if (!mounted) return;
    final l = AppLocalizations.of(context)!;
    final provider = context.read<PlaylistProvider>();
    final playlists = provider.playlists;
    if (playlists.isEmpty) {
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(
              content: Text(l.libraryCreatePlaylistFirst),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2)));
      return;
    }
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        // Cap height at 90 percent of the screen and scroll long lists.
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
                child: Text(l.libraryChoosePlaylist,
                    style: const TextStyle(fontWeight: FontWeight.bold))),
            ...playlists.map((p) => ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16),
                  leading: const Icon(Icons.queue_music),
                  title: Text(p['name']),
                  onTap: () async {
                    final name = '${p['name']}';
                    // One transaction for the whole selection. The per song
                    // path re-read the entire playlist every time, which
                    // made a large selection quadratic and froze the UI.
                    var added = 0;
                    var failed = 0;
                    try {
                      added = await provider
                          .addSongs(p['id'], songs.map((s) => s.id).toList());
                    } catch (_) {
                      failed = songs.length;
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (!mounted) return;
                    _exitMultiSelect();
                    // Report what really happened, never the requested count.
                    final partial = failed > 0
                        ? l.libraryPartialAddedToPlaylist(
                            added, songs.length, name, failed)
                        : '';
                    ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                        backgroundColor: failed > 0 ? Theme.of(context).colorScheme.error : null,
                        content: Text(failed > 0
                            ? partial
                            : l.libraryAddedToPlaylist(added, name))));
                  },
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _selectionPruneScheduled = false;

  void _scheduleSelectionPrune() {
    if (_selectionPruneScheduled) return;
    _selectionPruneScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _selectionPruneScheduled = false;
      if (!mounted || !_multiSelectMode) return;
      final before = _selectedIds.length;
      _selectedIds.removeWhere((id) => !_rowIndexById.containsKey(id));
      if (_selectedIds.length != before) setState(() {});
    });
  }

  Future<void> _bulkLabel(List<Song> songs) async {
    final controller = TextEditingController();
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.setLabel),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: AppLocalizations.of(context)!.labelHint),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(l.save)),
        ],
      ),
    );
    final labelText = controller.text.trim();
    controller.dispose();
    if (ok != true || !mounted) return;
    final lib = context.read<LibraryProvider>();
    await lib.setLabels({
      for (final song in songs) song.id: labelText,
    });
    _exitMultiSelect();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context)!.labelApplied(songs.length))));
  }

  Future<void> _bulkTrash(List<Song> songs) async {
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.trash),
        content: Text(AppLocalizations.of(context)!.trashConfirm(l.librarySelectedCount(songs.length))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(l.delete)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final lib = context.read<LibraryProvider>();
    await lib.moveToTrashBulk(songs);
    _exitMultiSelect();
  }

  Widget _buildMultiSelectBar(LibraryProvider lib, List<Song> visible) {
    final l = AppLocalizations.of(context)!;
    if (!_multiSelectMode) return const SizedBox.shrink();
    // Drop ids that vanished from the library (file deleted during a scan)
    // off the build path: mutating a set from build() can drop selection
    // state mid-frame and has no matching setState.
    _scheduleSelectionPrune();
    final selected = _selectedOf(visible);
    final allSelected = visible.isNotEmpty && selected.length == visible.length;
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Wrap(
        spacing: 2,
        runSpacing: 0,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(l.librarySelectedCount(selected.length),
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(width: 4),
          IconButton(
              constraints:
                  const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: Icon(allSelected
                  ? Icons.deselect
                  : Icons.select_all),
              tooltip: allSelected
                  ? AppLocalizations.of(context)!.libraryClearSelection
                  : AppLocalizations.of(context)!.librarySelectAll,
              onPressed: () => _toggleSelectAll(visible)),
          IconButton(
              constraints:
                  const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.playlist_add),
              tooltip: l.libraryAddToPlaylist,
              onPressed:
                  selected.isEmpty ? null : () => _bulkAddToPlaylist(selected)),
          IconButton(
              constraints:
                  const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.edit),
              tooltip:
                  AppLocalizations.of(context)!.bulkEditAction,
              onPressed: selected.isEmpty
                  ? null
                  : () async {
                      try {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                BulkEditScreen(songs: selected),
                          ),
                        );
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                            backgroundColor: Theme.of(context).colorScheme.error,
                            content: Text(l.bulkActionFailed('$e'))));
                        return;
                      }
                      if (!mounted) return;
                      _exitMultiSelect();
                    }),
          IconButton(
              constraints:
                  const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.favorite_border),
              tooltip: l.libraryAddToFavorites,
              onPressed: selected.isEmpty
                  ? null
                  : () async {
                      // setFavoritesBulk writes one batch and reports a
                      // failure through scanError instead of throwing, so
                      // compare it against the value from before the call.
                      final previousError = lib.scanError;
                      try {
                        await lib.setFavoritesBulk(selected, true);
                        if (!mounted) return;
                        final error = lib.scanError != previousError
                            ? lib.scanError
                            : null;
                        _exitMultiSelect();
                        final done =
                            l.libraryFavoritesAdded(selected.length);
                        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                            backgroundColor:
                                error != null ? Theme.of(context).colorScheme.error : null,
                            content: Text(error != null
                                ? l.bulkFavoriteFailed(error)
                                : done)));
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                            backgroundColor: Theme.of(context).colorScheme.error,
                            content: Text(l.bulkFavoriteFailed('$e'))));
                      }
                    }),
          IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.label_outline),
              tooltip: AppLocalizations.of(context)!.setLabel,
              onPressed: selected.isEmpty ? null : () => _bulkLabel(selected)),
          IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.play_arrow_outlined),
              tooltip: AppLocalizations.of(context)!.markPlayed,
              onPressed: selected.isEmpty
                  ? null
                  : () async {
                      await DBHelper.instance
                          .markPlayedBulk([for (final s in selected) s.id]);
                      _exitMultiSelect();
                    }),
          IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.download_outlined),
              tooltip: AppLocalizations.of(context)!.exportM3u,
              onPressed: selected.isEmpty
                  ? null
                  : () async {
                      try {
                        final dir = await M3uService.outputDirectory();
                        final file = await M3uService.saveM3uToDownloads(
                            'Swara Selection',
                            M3uService.buildM3uContent(selected,
                                baseDir: dir.path));
                        if (!mounted) return;
                        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
                            content: Text('${AppLocalizations.of(context)!.m3uSaved}: ${file.path}')));
                        _exitMultiSelect();
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
                            content: Text(l.bulkActionFailed('$e'))));
                      }
                    }),
          IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.share_outlined),
              tooltip: AppLocalizations.of(context)!.share,
              onPressed: selected.isEmpty
                  ? null
                  : () async {
                      try {
                        await SharePlus.instance.share(ShareParams(
                            text: selected
                                .map((s) => '${s.artist} - ${s.title}')
                                .join('\n')));
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
                            content: Text(l.bulkActionFailed('$e'))));
                      }
                    }),
          IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.cloud_upload_outlined),
              tooltip: AppLocalizations.of(context)!.spotify,
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SpotifyExportScreen(songs: selected),
                        ),
                      )),
          IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.delete_outline),
              tooltip: AppLocalizations.of(context)!.trash,
              onPressed: selected.isEmpty ? null : () => _bulkTrash(selected)),
          IconButton(
              constraints:
                  const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.close),
              tooltip: AppLocalizations.of(context)!.cancel,
              onPressed: _exitMultiSelect),
        ],
      ),
    );
  }

  Widget _buildSortHeader(LibraryProvider lib, List<Song> songs) {
    final l = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Sort chip + total info
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              // Shared ripple chip, same label as before.
              SortChip(
                label: _sortLabel(context, lib.sortOption),
                onTap: () => _showSortMenu(context, lib),
              ),
              // Expanded, not Spacer + Text: at large text scales the
              // count must be able to wrap inside the space the sort
              // chip and scan button leave, instead of overflowing.
              Expanded(
                child: Text(
                  l.librarySongCountDuration(
                      lib.totalCount,
                      formatDurationLong(lib.totalDurationMs,
                          indonesian:
                              LanguageProvider.instance.isIndonesian)),
                  textAlign: TextAlign.end,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ),
              // While a metadata scan runs the refresh icon turns into a stop
              // button, so the scan started here can also be ended here.
              lib.isBulkScanningMetadata
                  ? IconButton(
                      constraints: const BoxConstraints(
                          minWidth: 48, minHeight: 48),
                      icon: lib.bulkScanCancelRequested
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.stop_circle_outlined, size: 18),
                      tooltip: l.settingsScanCancel,
                      onPressed: lib.bulkScanCancelRequested
                          ? null
                          : () => stopBulkMetadataScan(context),
                    )
                  : IconButton(
                      constraints: const BoxConstraints(
                          minWidth: 48, minHeight: 48),
                      icon:
                          const Icon(Icons.cloud_sync_outlined, size: 18),
                      tooltip: l.libraryScanMetadata,
                      onPressed: () => _showScanMenu(context, lib),
                    ),
            ],
          ),
        ),
        // Play buttons
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: songs.isEmpty
                      ? null
                      : () => _playSong(songs, 0),
                  icon: const Icon(Icons.play_arrow, size: 18),
                  label: Text(l.libraryStartPlaying),
                  style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: songs.isEmpty
                      ? null
                      : () => _playShuffled(songs),
                  icon: const Icon(Icons.shuffle, size: 18),
                  label: Text(l.libraryShuffle),
                  style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Consumer<LibraryProvider>(builder: (context, lib, _) {
      if (lib.isScanning && lib.songs.isEmpty) {
        return Column(
          children: [
            const Expanded(child: _LibrarySkeleton()),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(l.libraryScanningMusic,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
          ],
        );
      }
      if (lib.songs.isEmpty) {
        final error = lib.scanError;
        return Center(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.library_music_outlined, size: 72, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 16),
          Text(l.libraryNoMusic,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          // Surface why the last scan found nothing instead of failing
          // silently. Without this a denied permission or a MediaStore error
          // looked identical to an empty library.
          if (error != null) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(error,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
              onPressed: () => lib.forceScanDevice(),
              icon: const Icon(Icons.search),
              label: Text(l.libraryScanMusic)),
          // A permanently denied permission can never be granted from the
          // in-app dialog, so offer a direct jump to the app settings.
          if (lib.permissionDenied) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
                onPressed: () => openAppSettings(),
                icon: const Icon(Icons.settings),
                label: Text(l.libraryOpenSettings)),
          ],
        ]));
      }

      // One list, no paging. The sliver below has a fixed item extent so
      // only the visible rows are built even with tens of thousands of songs.
      final songs = lib.filteredSongs('');
      // Content and order token, it also invalidates the A-Z cache below.
      final version = lib.songsVersion;
      _syncRowIndex(songs, version);
      final showAz = lib.sortOption == SortOption.titleAZ;
      final azIndex = showAz
          ? _buildAzIndex(songs, lib.sortOption, version)
          : <String, int>{};
      final available = azIndex.keys.toSet();

      return Column(
        children: [
          if (lib.isScanning) const LinearProgressIndicator(),
          if (lib.isBulkScanningMetadata)
            LinearProgressIndicator(
                value: lib.bulkScanTotal == 0
                    ? null
                    : lib.bulkScanProgress / lib.bulkScanTotal),
          _buildMultiSelectBar(lib, songs),
          Expanded(
            child: Stack(
              children: [
                RefreshIndicator(
                  onRefresh: () => lib.forceScanDevice(),
                  child: CustomScrollView(
                      controller: _scrollController,
                      slivers: [
                        // Header: sort + play buttons (hidden on scroll)
                        SliverToBoxAdapter(
                          child: KeyedSubtree(
                            key: _headerKey,
                            child: _buildSortHeader(lib, songs),
                          ),
                        ),

                        // Full list with a fixed row height. Rows outside the
                        // viewport are never built, so the cost per frame is
                        // the same regardless of the library size.
                        SliverFixedExtentList(
                          itemExtent: scaledRowHeight(context, _itemHeight),
                          delegate: SliverChildBuilderDelegate(
                            (context, i) {
                              final song = songs[i];
                              final isSelected =
                                  _selectedIds.contains(song.id);
                              return _SongTile(
                                song: song,
                                index: i,
                                isSelected: isSelected,
                                isMultiSelect: _multiSelectMode,
                                onTap: () => _multiSelectMode
                                    ? _toggleSelect(song.id)
                                    : _playSongInFullList(songs, song.id),
                                onLongPress: () => setState(() {
                                  _multiSelectMode = true;
                                  _selectedIds.add(song.id);
                                }),
                                onOptions: _openSongOptions,
                              );
                            },
                            childCount: songs.length,
                          ),
                        ),
                        // Bottom padding so the last row is not flush against
                        // the mini player.
                        const SliverToBoxAdapter(
                          child: SizedBox(height: 24),
                        ),

                        ],
                    ),
                  ),
                if (showAz && !_multiSelectMode)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: AzScrollbar(
                      availableLetters: available,
                      onLetterSelected: (letter) =>
                          _jumpToLetter(letter, azIndex),
                    ),
                  ),
                // Jump to playing FAB removed: it was driven by a scroll listener that
                // called setState on every fling and blocked gesture handling
                // on large libraries. The A-Z rail and sort/play buttons
                // already cover navigation.
              ],
            ),
          ),
        ],
      );
    });
  }

  void _showScanMenu(BuildContext context, LibraryProvider lib) {
    final l = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      // Both counters walk the whole library, so compute them only while the
      // sheet is actually built instead of on every tap that opens the menu.
      builder: (ctx) {
        // Count of songs with neither local art nor remote art URL.
        final missingCount = lib.songs.where((s) {
          final path = (s.albumArtPath ?? '').trim();
          final url = (s.albumArtUrl ?? '').trim();
          return path.isEmpty && url.isEmpty;
        }).length;
        return SafeArea(
          child: Wrap(children: [
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16),
              leading: const Icon(Icons.cloud_sync_outlined),
              title: Text(l.libraryScanMissing),
              onTap: () {
                Navigator.pop(ctx);
                lib.bulkScanMetadata(onlyMissing: true);
              },
            ),
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16),
              leading: const Icon(Icons.refresh),
              title: Text(l.libraryRescanAll),
              onTap: () async {
                Navigator.pop(ctx);
                final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                          title: Text(l.libraryRescanAll),
                          content: Text(
                              l.libraryRescanConfirm(lib.totalCount)),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(c, false),
                                child: Text(l.cancel)),
                            FilledButton(
                                onPressed: () => Navigator.pop(c, true),
                                child: Text(l.libraryStart)),
                          ],
                        ));
                if (ok == true) lib.bulkScanMetadata(onlyMissing: false);
              },
            ),
            // Entry to the screen listing songs without cover art.
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16),
              leading: const Icon(Icons.image_not_supported_outlined),
              title: Text(AppLocalizations.of(context)!.artMissingEntry),
              trailing: missingCount > 0
                  ? CircleAvatar(
                      radius: 12,
                      child: Text('$missingCount',
                          style: const TextStyle(fontSize: 12)),
                    )
                  : null,
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const MissingArtScreen()),
                );
              },
            ),
            // Entry to the screen listing songs without lyrics.
            // The count comes from the DB: list rows are loaded without
            // lyrics, so counting in memory would flag every song.
            FutureBuilder<int>(
              future: DBHelper.instance.countSongsWithoutLyrics(),
              builder: (context, snapshot) {
                final missingLyricsCount = snapshot.data ?? 0;
                return ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16),
                  leading: const Icon(Icons.lyrics_outlined),
                  title: Text(AppLocalizations.of(context)!.missLyricsEntry),
                  trailing: missingLyricsCount > 0
                      ? CircleAvatar(
                          radius: 12,
                          child: Text('$missingLyricsCount',
                              style: const TextStyle(fontSize: 12)),
                        )
                      : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const MissingLyricsScreen()),
                    );
                  },
                );
              },
            ),
          ]),
        );
      },
    );
  }
}

// ------------------------------------------------------------------------
// Song Tile
// ------------------------------------------------------------------------

// Small now playing icon that rebuilds only itself when the current
// song or the play state changes. The rest of the tile and the list
// stay untouched on PlayerService notifies.
class _NowPlayingIcon extends StatelessWidget {
  final int songId;
  final Widget fallback;
  const _NowPlayingIcon({required this.songId, required this.fallback});

  @override
  Widget build(BuildContext context) {
    // Provide the singleton locally so Selector works without
    // touching the global provider setup in main.dart.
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
                borderRadius: BorderRadius.circular(SwaraRadius.chip)),
            // Inner selector so play and pause only rebuild the bars.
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

class _SongTile extends StatelessWidget {
  final Song song;
  final int index;
  final bool isSelected, isMultiSelect;
  final VoidCallback onTap, onLongPress;
  final Future<void> Function(Song song)? onOptions;

  const _SongTile({
    required this.song,
    required this.index,
    required this.isSelected,
    required this.isMultiSelect,
    required this.onTap,
    required this.onLongPress,
    this.onOptions,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Normal artwork shown when this row is not the current song.
    // Embedded art wins over network fetch; see SongArtImage.
    final Widget artFallback = ClipRRect(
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
          color: cs.surfaceContainerHighest,
          child: Icon(Icons.music_note,
              size: 20, color: cs.onSurfaceVariant),
        ),
      ),
    );
    // Provide the singleton locally so the Selector below works
    // without touching the global provider setup in main.dart.
    // Only this tile rebuilds when its own isCurrent flag flips.
    // Play and pause only rebuild the small icon inside.
    return ChangeNotifierProvider.value(
      value: PlayerService.instance,
      child: Selector<PlayerService, bool>(
        selector: (_, ps) => ps.currentSong?.id == song.id,
        builder: (context, isPlaying, _) => InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        // Selected rows read as a filled block; the current song gets a
        // soft accent wash that fades out to the right instead of a second
        // solid colour competing with the selection.
        decoration: isSelected
            ? BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.5),
              )
            : isPlaying
                ? BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        cs.primary.withValues(alpha: 0.14),
                        cs.primary.withValues(alpha: 0),
                      ],
                    ),
                  )
                : null,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        height: scaledRowHeight(context, 72),
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: motionDuration(context, const Duration(milliseconds: 200)),
              child: isMultiSelect
                  ? Checkbox(
                      key: const ValueKey('cb'),
                      value: isSelected,
                      onChanged: (_) => onTap())
                  : Padding(
                      key: const ValueKey('av'),
                      padding: const EdgeInsets.only(left: 8),
                      child: _NowPlayingIcon(
                          songId: song.id, fallback: artFallback),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // Row height scales with the accessibility setting.
                      textScaler: _rowTextScaler(context),
                      style: TextStyle(
                          fontSize: 16,
                          letterSpacing: -0.1,
                          fontWeight: isPlaying
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isPlaying ? cs.primary : null)),
                  const SizedBox(height: 2),
                  Text(
                      [
                        song.artist,
                        if ((song.genre ?? '').trim().isNotEmpty)
                          song.genre!.trim(),
                      ].join(' \u00B7 '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: _rowTextScaler(context),
                      style: TextStyle(
                          fontSize: 12, color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            Text(formatDuration(song.durationMs),
                textScaler: _rowTextScaler(context),
                style: TextStyle(
                    fontSize: 11.5, color: cs.onSurfaceVariant)),
            if (!isMultiSelect)
              IconButton(
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(Icons.more_vert, size: 20),
                  tooltip: AppLocalizations.of(context)!.moreOptions,
                  onPressed: () => onOptions?.call(song) ??
                      showSongOptions(context, song)),
          ],
        ),
      ),
        ),
      ),
    );
  }
}
