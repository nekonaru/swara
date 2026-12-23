import '../utils/row_layout.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import '../models/song.dart';
import '../providers/library_provider.dart';
import '../providers/playlist_provider.dart';
import '../services/player_service.dart';
import '../services/metadata_service.dart';
import '../services/db_helper.dart';
import '../theme/app_theme.dart';
import '../utils/song_options.dart';
import '../utils/format.dart';
import '../providers/language_provider.dart';
import '../widgets/mini_player.dart';
import '../widgets/entrance_fade.dart';
import '../widgets/playback_settings_sheet.dart';
import '../widgets/song_art_image.dart';
import '../widgets/sort_chip.dart';
import '../widgets/az_scrollbar.dart';
import '../widgets/playing_indicator.dart';

// Upper bound for the standalone "full list" screens (Recently Added, Most
// Played). They must show every row, so this is a safety ceiling rather than a
// paging window: rendering stays lazy through the sliver list.
const int _kFullListLimit = 100000;

// Hoisted so the pattern is compiled once per file instead of once per row by
// the A-Z rails and the A-Z jumps of the folder and favorites screens.
final RegExp _leadingLetterReg = RegExp(r'^[a-zA-Z]');

// Row extents grow with the effective text scale, so rows keep the full
// accessibility size instead of silently shrinking their text.
TextScaler _rowTextScaler(BuildContext context) =>
    MediaQuery.textScalerOf(context);

Widget _clampRowText(BuildContext context, Widget child) => child;

// ------------------------------------------------------------------------
// SHARED WIDGET: consistent song list tile used on every screen
// ------------------------------------------------------------------------

// ------------------------------------------------------------------------
// SHARED WIDGET: pulsing grey placeholder for first load.
// Uses only Container and TweenAnimationBuilder, no new dependency.
// ------------------------------------------------------------------------

/// Single grey bar that fades in once on first load.
class _SkeletonBar extends StatelessWidget {
  final double height;
  final double width;
  final BorderRadius borderRadius;
  const _SkeletonBar({
    required this.height,
    this.width = double.infinity,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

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
            borderRadius: borderRadius,
          ),
        ),
      ),
    );
  }
}

/// Simple vertical skeleton list used for first load states.
class _SkeletonList extends StatelessWidget {
  const _SkeletonList();

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      itemCount: 8,
      itemBuilder: (context, i) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            _SkeletonBar(
              height: 40,
              width: 40,
              borderRadius: BorderRadius.circular(20),
            ),
            const SizedBox(width: 12),
            const Expanded(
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

Widget buildSongTile(
  BuildContext context,
  Song song,
  List<Song> queue,
  int index, {
  Widget? leading,
  bool showOptions = true,
}) {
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
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Icon(Icons.music_note,
            size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
  // Provide the singleton locally so Selector works without
  // touching the global provider setup in main.dart.
  // Only this tile rebuilds when its own isCurrent flag flips.
  // Play and pause only rebuild the small icon inside.
  return ChangeNotifierProvider.value(
    value: PlayerService.instance,
    child: Selector<PlayerService, bool>(
      selector: (_, ps) => ps.currentSong?.id == song.id,
      builder: (context, isPlaying, _) {
        final cs = Theme.of(context).colorScheme;
        // Isolate each tile so the mini player animation does not repaint the list.
        return RepaintBoundary(
          // Fixed extent row: clamp the text scale so the two line tile cannot
          // overflow its box at large app text scales.
          child: _clampRowText(
            context,
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              tileColor:
                  isPlaying ? cs.primaryContainer.withValues(alpha: 0.25) : null,
              leading: leading ??
                  _NowPlayingIcon(songId: song.id, fallback: artFallback),
              title: Text(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: isPlaying ? FontWeight.bold : FontWeight.normal,
                  color: isPlaying ? cs.primary : null,
                ),
              ),
              subtitle: Text(
                song.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
              onTap: () async {
                // setQueueAndPlay can fail (missing file/unsupported format) -
                // catch it so playback errors do not disappear without a trace.
                try {
                  await PlayerService.instance.setQueueAndPlay(queue, index);
                } catch (e) {
                  if (context.mounted) {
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
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(formatDuration(song.durationMs),
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  if (showOptions)
                    IconButton(
                      icon: const Icon(Icons.more_vert),
                      tooltip: AppLocalizations.of(context)!.moreOptions,
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () => showSongOptions(context, song),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

// Small now playing icon that rebuilds only itself when the current
// song or the play state changes. Used as the default leading widget
// for buildSongTile so lists no longer rebuild on every notify.
class _NowPlayingIcon extends StatelessWidget {
  final int songId;
  final Widget fallback;
  const _NowPlayingIcon({required this.songId, required this.fallback});

  @override
  Widget build(BuildContext context) {
    return Selector<PlayerService, bool>(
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
            shape: BoxShape.circle,
          ),
          // Inner selector so play and pause only rebuild the bars.
          child: Selector<PlayerService, bool>(
            selector: (_, ps) => ps.player.playing,
            builder: (context, playing, _) =>
                PlayingIndicator(isPlaying: playing, color: cs.primary),
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------------------
// SHARED WIDGET: info header + play/shuffle buttons
// ------------------------------------------------------------------------

Widget buildCollectionHeader({
  required BuildContext context,
  required int songCount,
  required int totalMs,
  required List<Song> songs,
  Widget? extraAction,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Text(
          AppLocalizations.of(context)!
              .librarySongCountDuration(songCount, formatDurationLong(totalMs,
                            indonesian:
                                LanguageProvider.instance.isIndonesian)),
          style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: songs.isEmpty
                    ? null
                    : () async {
                        try {
                          await PlayerService.instance.setQueueAndPlay(songs, 0);
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                              SnackBar(
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(seconds: 2),
                                  content: Text(
                                      AppLocalizations.of(context)!
                                          .libraryPlayFailed('$e'))),
                            );
                          }
                        }
                      },
                icon: const Icon(Icons.play_arrow, size: 18),
                label: Text(AppLocalizations.of(context)!.libraryStartPlaying),
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: songs.isEmpty
                    ? null
                    : () async {
                        try {
                          await PlayerService.instance.playShuffled(songs);
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                              SnackBar(
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(seconds: 2),
                                  content: Text(
                                      AppLocalizations.of(context)!
                                          .libraryPlayFailed('$e'))),
                            );
                          }
                        }
                      },
                icon: const Icon(Icons.shuffle, size: 18),
                label: Text(AppLocalizations.of(context)!.libraryShuffle),
                style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10)),
              ),
            ),
            if (extraAction != null) ...[
              const SizedBox(width: 8),
              extraAction,
            ],
          ],
        ),
      ),
    ],
  );
}

// ------------------------------------------------------------------------
// SHARED WIDGET: compact play all + shuffle for the group screens
// (Artists, Genres, Albums). Reuses the same flow as buildCollectionHeader:
// build the whole queue, then PlayerService.setQueueAndPlay / setShuffle.
// ------------------------------------------------------------------------

Widget buildGroupPlayActions(BuildContext context, List<Song> queue) {
  final l = AppLocalizations.of(context)!;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton.filled(
        icon: const Icon(Icons.play_arrow, size: 18),
        tooltip: l.libraryStartPlaying,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: queue.isEmpty
            ? null
            : () async {
                try {
                  await PlayerService.instance.setQueueAndPlay(queue, 0);
                } catch (e) {
                  if (context.mounted) {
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
      ),
      const SizedBox(width: 4),
      IconButton.outlined(
        icon: const Icon(Icons.shuffle, size: 18),
        tooltip: l.libraryShuffle,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: queue.isEmpty
            ? null
            : () async {
                try {
                  await PlayerService.instance.playShuffled(queue);
                } catch (e) {
                  if (context.mounted) {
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
      ),
    ],
  );
}

// ------------------------------------------------------------------------
// SHARED WIDGET: flatten a grouped map into a full song queue,
// preserving the on screen group order. Used by the group screens
// so "play all" walks the library exactly like the list does.
// ------------------------------------------------------------------------

List<Song> buildGroupQueue(List<String> keys, Map<String, List<Song>> grouped) {
  final queue = <Song>[];
  for (final key in keys) {
    queue.addAll(grouped[key] ?? const <Song>[]);
  }
  return queue;
}

// ------------------------------------------------------------------------
// FOLDERS SCREEN
// ------------------------------------------------------------------------

enum FolderSortOption { nameAZ, nameZA, songCountDesc }

class FoldersScreen extends StatefulWidget {
  const FoldersScreen({super.key});
  @override
  State<FoldersScreen> createState() => _FoldersScreenState();
}

class _FoldersScreenState extends State<FoldersScreen> {
  List<String> _folders = [];
  Set<String> _excluded = {};
  bool _showHidden = false;
  Map<String, List<Song>> _songsByFolder = {};
  // Per folder total duration, computed once per load instead of folding the
  // whole folder on every row build.
  Map<String, int> _folderTotalMs = const {};
  // Sorted and visibility filtered folder list, recomputed on load, sort
  // change and hidden toggle. The build method used to sort a fresh copy per
  // frame.
  List<String> _visibleSorted = const [];
  FolderSortOption _sortOption = FolderSortOption.nameAZ;
  static const _kFolderSort = 'folder_list_sort';

  @override
  void initState() {
    super.initState();
    // A prefs failure (corrupt/unavailable) must not blank the screen -
    // keep going and show folders from the DB.
    _loadPrefs().catchError((Object _) {}).then((_) => _load());
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final idx = prefs.getInt(_kFolderSort) ?? 0;
    if (!mounted) return;
    setState(() => _sortOption =
        FolderSortOption.values[idx.clamp(0, FolderSortOption.values.length - 1)]);
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kFolderSort, _sortOption.index);
  }

  Future<void> _load() async {
    try {
      // ONE getAllSongs() call, then group in memory with folderOf.
      // Previously N+1: listMusicFolders + getSongsInFolder per folder,
      // where each call did a full-table-scan getAllSongs().
      final all = await DBHelper.instance.getAllSongs();
      final excluded = await DBHelper.instance.getExcludedFolders();
      final songsByFolder = <String, List<Song>>{};
      for (final s in all) {
        final folder = folderOf(s.filePath);
        (songsByFolder[folder] ??= []).add(s);
      }
      final folders = songsByFolder.keys.toList()..sort();
      final totals = <String, int>{};
      for (final entry in songsByFolder.entries) {
        var total = 0;
        for (final s in entry.value) {
          total += s.durationMs;
        }
        totals[entry.key] = total;
      }
      if (!mounted) return;
      setState(() {
        _folders = folders;
        _excluded = excluded;
        _songsByFolder = songsByFolder;
        _folderTotalMs = totals;
        _visibleSorted = _computeVisible(folders, excluded, _showHidden, _sortOption);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _folders = [];
        _songsByFolder = {};
      });
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text(AppLocalizations.of(context)!
                .foldersLoadFailed('$e'))),
      );
    }
  }

  Future<void> _toggleHideFolder(String folder) async {
    final isHidden = _excluded.contains(folder);
    try {
      await DBHelper.instance.setFolderIncluded(folder, isHidden);
      // Hiding a folder changes nothing about the song set or the folder list,
      // so recompute only the exclusion filter instead of reloading the whole
      // library twice (once here, once in the provider).
      final excluded = await DBHelper.instance.getExcludedFolders();
      if (!mounted) return;
      setState(() {
        _excluded = excluded;
        _visibleSorted =
            _computeVisible(_folders, excluded, _showHidden, _sortOption);
      });
      await context.read<LibraryProvider>().loadFromDb();
    } catch (e) {
      // A failed toggle must say so instead of looking like an ignored tap.
      debugPrint('Folder visibility toggle failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content:
                Text(AppLocalizations.of(context)!.dataFailedGeneric)),
      );
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
        SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text(isHidden
                ? AppLocalizations.of(context)!.foldersShownAgain
                : AppLocalizations.of(context)!.foldersHidden)),
      );
    }
  }

  /// Sort and visibility filter in one pass, called whenever the inputs
  /// change (load, sort option, hidden toggle) instead of per build.
  List<String> _computeVisible(
    List<String> folders,
    Set<String> excluded,
    bool showHidden,
    FolderSortOption sortOption,
  ) {
    final base = showHidden
        ? List<String>.of(folders)
        : folders.where((f) => !excluded.contains(f)).toList();
    switch (sortOption) {
      case FolderSortOption.nameAZ:
        base.sort(
            (a, b) => compareTitles(a.split('/').last, b.split('/').last));
        break;
      case FolderSortOption.nameZA:
        base.sort(
            (a, b) => compareTitles(b.split('/').last, a.split('/').last));
        break;
      case FolderSortOption.songCountDesc:
        base.sort((a, b) => (_songsByFolder[b]?.length ?? 0)
            .compareTo(_songsByFolder[a]?.length ?? 0));
        break;
    }
    return base;
  }


  @override
  Widget build(BuildContext context) {
    final visibleFolders = _visibleSorted;

    if (_folders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_outlined, size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(AppLocalizations.of(context)!.foldersEmpty,
                textAlign: TextAlign.center),
          ],
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  AppLocalizations.of(context)!
                      .foldersCount(visibleFolders.length),
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ),
              PopupMenuButton<FolderSortOption>(
                icon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.sort, size: 16),
                    const SizedBox(width: 4),
                    Text(_folderSortLabel(_sortOption),
                        style: const TextStyle(fontSize: 12)),
                  ],
                ),
                onSelected: (v) {
                  setState(() {
                    _sortOption = v;
                    _visibleSorted =
                        _computeVisible(_folders, _excluded, _showHidden, v);
                  });
                  _savePrefs();
                },
                itemBuilder: (context) => [
                  _sortItem(
                      FolderSortOption.nameAZ,
                      AppLocalizations.of(context)!.foldersSortNameAsc),
                  _sortItem(
                      FolderSortOption.nameZA,
                      AppLocalizations.of(context)!.foldersSortNameDesc),
                  _sortItem(
                      FolderSortOption.songCountDesc,
                      AppLocalizations.of(context)!.foldersSortCount),
                ],
              ),
              IconButton(
                constraints:
                    const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                    _showHidden ? Icons.visibility_off : Icons.visibility_outlined,
                    size: 18),
                tooltip: _showHidden
                    ? AppLocalizations.of(context)!.foldersHideHidden
                    : AppLocalizations.of(context)!.foldersShowHidden,
                onPressed: () => setState(() {
                      _showHidden = !_showHidden;
                      _visibleSorted =
                          _computeVisible(_folders, _excluded, _showHidden, _sortOption);
                    }),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            // Fixed extent matches the two line tile height, no visual change.
            itemExtent: scaledRowHeight(context, 72),
            itemCount: visibleFolders.length,
            itemBuilder: (context, i) {
              final folder = visibleFolders[i];
              final isHidden = _excluded.contains(folder);
              final songsInFolder = _songsByFolder[folder] ?? [];
              final totalMs = _folderTotalMs[folder] ?? 0;
              return _clampRowText(
                  context,
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.folder_outlined,
                        color: isHidden ? Theme.of(context).colorScheme.onSurfaceVariant : Theme.of(context).colorScheme.primary),
                    title: Text(folder.split('/').last,
                        style: isHidden ? TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant) : null),
                    subtitle: Text(
                        AppLocalizations.of(context)!
                            .librarySongCountDuration(songsInFolder.length,
                                formatDurationLong(totalMs,
                            indonesian:
                                LanguageProvider.instance.isIndonesian)),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          icon: const Icon(Icons.tune_outlined, size: 18),
                          tooltip: AppLocalizations.of(context)!.playbackSettingsTitle,
                          onPressed: () async {
                            final folderSettings =
                                await DBHelper.instance.getAllFolderPlaybackSettings();
                            final s = folderSettings[folder] ?? const {};
                            if (!context.mounted) return;
                            await PlaybackSettingsSheet.show(
                              context,
                              folderPath: folder,
                              title: folder.split('/').last,
                              durationMs: 0,
                              gainDb: s['gainDb']?.toDouble() ?? 0,
                              skipStartMs: s['skipStartMs']?.toInt() ?? 0,
                              skipEndMs: s['skipEndMs']?.toInt() ?? 0,
                            );
                          },
                        ),
                        IconButton(
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          icon: Icon(
                              isHidden ? Icons.visibility_off : Icons.visibility_outlined,
                              size: 18),
                          tooltip: isHidden
                              ? AppLocalizations.of(context)!.foldersShowHidden
                              : AppLocalizations.of(context)!.foldersHideHidden,
                          onPressed: () => _toggleHideFolder(folder),
                        ),
                      ],
                    ),
                    onTap: () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => _FolderSongsScreen(
                                folderName: folder.split('/').last,
                                songs: songsInFolder),
                          ));
                      _load();
                    },
                  ),
                );
            },
          ),
        ),
      ],
    );
  }

  String _folderSortLabel(FolderSortOption opt) {
    final l = AppLocalizations.of(context)!;
    switch (opt) {
      case FolderSortOption.nameAZ: return l.foldersSortNameAsc;
      case FolderSortOption.nameZA: return l.foldersSortNameDesc;
      case FolderSortOption.songCountDesc: return l.foldersSortCountShort;
    }
  }

  PopupMenuItem<FolderSortOption> _sortItem(FolderSortOption value, String label) {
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

// ------------------------------------------------------------------------
// FOLDER SONGS SCREEN
// ------------------------------------------------------------------------

enum _SongSortOption { titleAZ, titleZA, artistAZ, dateAddedNewest }

class _FolderSongsScreen extends StatefulWidget {
  final String folderName;
  final List<Song> songs;
  const _FolderSongsScreen({required this.folderName, required this.songs});
  @override
  State<_FolderSongsScreen> createState() => _FolderSongsScreenState();
}

class _FolderSongsScreenState extends State<_FolderSongsScreen> {
  late List<Song> _localSongs;
  final _scrollController = ScrollController();
  // Measures the header sliver so the A-Z jumps can offset past it.
  final GlobalKey _headerKey = GlobalKey();
  bool _isScanning = false;
  int _scanProgress = 0;
  // Denominator of the progress bar. Targets can be only the unscanned
  // songs, so this is not always the library size of the folder.
  int _scanTotal = 0;
  // Set by the stop control in the app bar, checked before every batch so a
  // folder scan can be interrupted. Songs already enriched are kept.
  bool _scanCancelRequested = false;
  _SongSortOption _sortOption = _SongSortOption.titleAZ;
  static const double _itemHeight = 72;
  static const _kFolderSongSort = 'folder_song_sort';
  // Memoized result of [_sorted], invalidated whenever _localSongs or
  // _sortOption changes. The getter used to copy and re-sort the full list
  // on every build, including every scan progress tick.
  List<Song>? _sortedCache;
  // Derived build values, recomputed together with [_sortedCache] so the
  // build method does no per frame folding of the whole folder.
  int _totalMs = 0;
  Set<String> _availableLetters = const <String>{};

  @override
  void initState() {
    super.initState();
    _localSongs = List.of(widget.songs);
    _sortedCache = null;
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final idx = prefs.getInt(_kFolderSongSort) ?? 0;
    if (mounted) {
      setState(() {
        _sortOption =
            _SongSortOption.values[idx.clamp(0, _SongSortOption.values.length - 1)];
        _sortedCache = null;
      });
    }
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kFolderSongSort, _sortOption.index);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<Song> get _sorted {
    final cached = _sortedCache;
    if (cached != null) return cached;
    final list = List<Song>.of(_localSongs);
    switch (_sortOption) {
      case _SongSortOption.titleAZ:
        list.sort((a, b) => compareTitles(a.title, b.title));
        break;
      case _SongSortOption.titleZA:
        list.sort((a, b) => compareTitles(b.title, a.title));
        break;
      case _SongSortOption.artistAZ:
        list.sort((a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
        break;
      case _SongSortOption.dateAddedNewest:
        list.sort((a, b) {
          final da = a.addedAt; final db = b.addedAt;
          if (da == null && db == null) return 0;
          if (da == null) return 1;
          if (db == null) return -1;
          return db.compareTo(da);
        });
        break;
    }
    _sortedCache = list;
    _availableLetters = <String>{
      for (final s in list)
        _leadingLetterReg.hasMatch(s.title) ? s.title[0].toUpperCase() : '#'
    };
    _totalMs = 0;
    for (final s in _localSongs) {
      _totalMs += s.durationMs;
    }
    return list;
  }



  void _jumpToLetter(String letter, List<Song> songs) {
    final index = letter == '#'
        ? songs.indexWhere((s) => !_leadingLetterReg.hasMatch(s.title))
        : songs.indexWhere((s) => s.title.toUpperCase().startsWith(letter));
    if (index == -1) return;
    // The header sits above the rows inside the same scroll view, so its
    // extent must be added or every jump lands a row or two early.
    final headerExtent =
        (_headerKey.currentContext?.findRenderObject() as RenderBox?)
                ?.size
                .height ??
            0;
    _scrollController.animateTo(
        headerExtent + index * scaledRowHeight(context, _itemHeight),
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  Future<void> _scanThisFolder({required bool onlyMissing}) async {
    final targets = onlyMissing
        ? _localSongs.where((s) => !s.metadataScanned).toList()
        : List<Song>.of(_localSongs);
    if (targets.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
              content: Text(
                  AppLocalizations.of(context)!.foldersAllScanned)),
        );
      }
      return;
    }
    setState(() {
      _isScanning = true;
      _scanCancelRequested = false;
      _scanProgress = 0;
      _scanTotal = targets.length;
    });
    const batchSize = 5;
    var stoppedEarly = false;
    var failed = false;
    try {
      for (int i = 0; i < targets.length; i += batchSize) {
        // Stop before the next batch starts. The batch already in flight
        // completes and keeps its results, because every finished song is
        // persisted below before the next batch starts.
        if (_scanCancelRequested) break;
        final batch = targets.skip(i).take(batchSize).toList();
        final results = await Future.wait(
            batch.map((s) => MetadataService.instance.enrichSong(s)));
        // enrichSong only upserts file facts for a row that already
        // exists, so the enriched fields must be written explicitly or
        // the reload below replaces them with the stored ones. The
        // library bulk scan persists the same way.
        for (final s in batch) {
          try {
            await DBHelper.instance.applyEnrichedMetadata(s);
          } catch (e) {
            debugPrint('Folder scan persist failed for ${s.id}: $e');
          }
        }
        if (mounted) setState(() => _scanProgress += batch.length);
        // enrichSong returns true when iTunes rate limited the fetch:
        // stop now and keep the rest for a later scan, like the library
        // bulk scan and the missing art fetch do.
        if (results.any((limited) => limited)) {
          stoppedEarly = true;
          break;
        }
      }
    } catch (e) {
      // A failing batch must not leave the screen stuck in the scanning
      // state: fall through to the summary and reset below.
      debugPrint('Folder scan failed: $e');
      failed = true;
    }
    // Captured before the flag is cleared below, so the message can tell a
    // user stop apart from a scan that ran to the end.
    final cancelled = _scanCancelRequested;
    if (mounted) {
      final lib = context.read<LibraryProvider>();
      try {
        await lib.loadFromDb();
      } catch (e) {
        debugPrint('Folder reload after scan failed: $e');
      }
      if (!mounted) return;
      final updatedIds = _localSongs.map((s) => s.id).toSet();
      setState(() {
        _isScanning = false;
        _scanCancelRequested = false;
        _localSongs = lib.songs.where((s) => updatedIds.contains(s.id)).toList();
        _sortedCache = null;
      });
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text(cancelled
                ? AppLocalizations.of(context)!.scanStopped
                : failed
                    ? AppLocalizations.of(context)!.dataFailedGeneric
                    : stoppedEarly
                        ? AppLocalizations.of(context)!
                            .editMetadataRescanRateLimited
                        : AppLocalizations.of(context)!.foldersScanDone)),
      );
    }
  }

  String _sortLabel(_SongSortOption opt) {
    final l = AppLocalizations.of(context)!;
    switch (opt) {
      case _SongSortOption.titleAZ: return l.foldersSortTitleAsc;
      case _SongSortOption.titleZA: return l.foldersSortTitleDesc;
      case _SongSortOption.artistAZ: return l.foldersSortArtistAsc;
      case _SongSortOption.dateAddedNewest: return l.foldersSortDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    // _sorted computes _totalMs and _availableLetters on first access after
    // an invalidation, so nothing here folds the list per frame.
    final displayed = _sorted;
    final totalMs = _totalMs;
    final availableLetters = _availableLetters;
    final showAzBar = _sortOption == _SongSortOption.titleAZ;

    return Scaffold(
      appBar: AppBar(
        // Expanded (a Flexible) with a one-line ellipsized title: a long
        // folder name shrinks instead of pushing the sort and scan actions
        // out at large text scales.
        title: Row(
          children: [
            Expanded(
              child: Text(
                widget.folderName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<_SongSortOption>(
            icon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.sort, size: 16),
                const SizedBox(width: 4),
                Text(_sortLabel(_sortOption), style: const TextStyle(fontSize: 12)),
                const SizedBox(width: 4),
              ],
            ),
            onSelected: (v) { setState(() { _sortOption = v; _sortedCache = null; }); _savePrefs(); },
            itemBuilder: (context) => [
              _sortMenuItem(
                  _SongSortOption.titleAZ,
                  AppLocalizations.of(context)!.foldersSortTitleAsc),
              _sortMenuItem(
                  _SongSortOption.titleZA,
                  AppLocalizations.of(context)!.foldersSortTitleDesc),
              _sortMenuItem(
                  _SongSortOption.artistAZ,
                  AppLocalizations.of(context)!.foldersSortArtistAsc),
              _sortMenuItem(
                  _SongSortOption.dateAddedNewest,
                  AppLocalizations.of(context)!.foldersSortDate),
            ],
          ),
          // While the folder scan runs the refresh icon turns into a stop
          // button, so this screen can also end the scan it started.
          _isScanning
              ? IconButton(
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: _scanCancelRequested
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child:
                              CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.stop_circle_outlined),
                  tooltip: AppLocalizations.of(context)!.settingsScanCancel,
                  onPressed: _scanCancelRequested
                      ? null
                      : () => setState(() => _scanCancelRequested = true),
                )
              : IconButton(
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(Icons.cloud_sync_outlined),
                  tooltip: AppLocalizations.of(context)!.libraryScanMetadata,
                  onPressed: _localSongs.isEmpty
                      ? null
                      : () => _pickScanMode(),
                ),
        ],
      ),
      body: Column(
        children: [
          if (_isScanning)
            LinearProgressIndicator(
                value: _scanTotal == 0 ? null : _scanProgress / _scanTotal),
          Expanded(
            child: displayed.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.music_note_outlined,
                            size: 64, color: Theme.of(context).colorScheme.outline),
                        const SizedBox(height: 16),
                        Text(
                            AppLocalizations.of(context)!.foldersNoSongs,
                            textAlign: TextAlign.center),
                      ],
                    ),
                  )
                : Stack(
                    children: [
                      CustomScrollView(
                        controller: _scrollController,
                        slivers: [
                          SliverToBoxAdapter(
                            child: KeyedSubtree(
                              key: _headerKey,
                              child: buildCollectionHeader(
                                context: context,
                                songCount: _localSongs.length,
                                totalMs: totalMs,
                                songs: displayed,
                              ),
                            ),
                          ),
                          SliverFixedExtentList(
                            itemExtent: scaledRowHeight(context, _itemHeight),
                            delegate: SliverChildBuilderDelegate(
                              (context, i) => buildSongTile(context, displayed[i], displayed, i),
                              childCount: displayed.length,
                            ),
                          ),
                        ],
                      ),
                      if (showAzBar)
                        Positioned(
                          right: 0, top: 0, bottom: 0,
                          child: AzScrollbar(
                            availableLetters: availableLetters,
                            onLetterSelected: (l) => _jumpToLetter(l, displayed),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
      bottomNavigationBar: const MiniPlayer(),
    );
  }

  void _pickScanMode() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16),
              leading: const Icon(Icons.cloud_sync_outlined),
              title: Text(AppLocalizations.of(context)!.libraryScanMissing),
              onTap: () { Navigator.pop(ctx); _scanThisFolder(onlyMissing: true); },
            ),
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16),
              leading: const Icon(Icons.refresh),
              title: Text(AppLocalizations.of(context)!.libraryRescanAll),
              onTap: () { Navigator.pop(ctx); _scanThisFolder(onlyMissing: false); },
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<_SongSortOption> _sortMenuItem(_SongSortOption value, String label) {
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

// ------------------------------------------------------------------------
// ARTISTS SCREEN
// ------------------------------------------------------------------------

class ArtistsScreen extends StatefulWidget {
  const ArtistsScreen({super.key});

  @override
  State<ArtistsScreen> createState() => _ArtistsScreenState();
}

class _ArtistsScreenState extends State<ArtistsScreen> {
  // The grouping, the artist keys and the "play all" queue are all derived
  // from the library. They are rebuilt only when LibraryProvider.songsVersion
  // changes, so a notify that does not touch the song list (scan progress,
  // scanning flag) no longer regroups the whole library inside build.
  Map<String, List<Song>> _grouped = const <String, List<Song>>{};
  List<String> _artists = const <String>[];
  List<Song> _queue = const <Song>[];
  int _groupedVersion = -1;

  void _syncGroups(LibraryProvider lib) {
    if (_groupedVersion == lib.songsVersion) return;
    _groupedVersion = lib.songsVersion;
    _grouped = lib.groupedByArtist;
    _artists = _grouped.keys.toList()..sort();
    _queue = buildGroupQueue(_artists, _grouped);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LibraryProvider>(
      builder: (context, lib, _) {
        if (lib.songs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.person_outline, size: 64, color: Theme.of(context).colorScheme.outline),
                const SizedBox(height: 16),
                Text(AppLocalizations.of(context)!.artistsEmpty,
                    textAlign: TextAlign.center),
              ],
            ),
          );
        }
        _syncGroups(lib);
        final grouped = _grouped;
        final artists = _artists;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(AppLocalizations.of(context)!
                        .artistsCount(artists.length),
                        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ),
                  // Play all and shuffle the whole artist list.
                  buildGroupPlayActions(context, _queue),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                // Fixed extent matches the two line tile height, no visual change.
                itemExtent: scaledRowHeight(context, 72),
                itemCount: artists.length,
                itemBuilder: (context, i) {
                  final artist = artists[i];
                  final songs = grouped[artist]!;
                  return EntranceFade(
                    index: i,
                    key: ValueKey('artist_$artist'),
                    // Fixed extent row: clamp the text scale of the tile.
                    child: _clampRowText(
                      context,
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor:
                              Theme.of(context).colorScheme.primaryContainer,
                          child: Text(
                            safeInitial(artist),
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer),
                          ),
                        ),
                        title: Text(artist,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                            AppLocalizations.of(context)!
                                .librarySongCount(songs.length),
                            style: TextStyle(
                                fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => _ArtistSongsScreen(
                                artist: artist, songs: songs),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ArtistSongsScreen extends StatelessWidget {
  final String artist;
  final List<Song> songs;
  const _ArtistSongsScreen({required this.artist, required this.songs});

  @override
  Widget build(BuildContext context) {
    final totalMs = songs.fold(0, (sum, s) => sum + s.durationMs);
    return Scaffold(
      appBar: AppBar(
          title: Text(artist, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: buildCollectionHeader(
              context: context,
              songCount: songs.length,
              totalMs: totalMs,
              songs: songs,
            ),
          ),
          SliverFixedExtentList(
            itemExtent: scaledRowHeight(context, 72),
            delegate: SliverChildBuilderDelegate(
              (context, i) => buildSongTile(context, songs[i], songs, i),
              childCount: songs.length,
            ),
          ),
        ],
      ),
      bottomNavigationBar: const MiniPlayer(),
    );
  }
}

// ------------------------------------------------------------------------
// GENRES SCREEN
// ------------------------------------------------------------------------

class GenresScreen extends StatefulWidget {
  const GenresScreen({super.key});

  @override
  State<GenresScreen> createState() => _GenresScreenState();
}

class _GenresScreenState extends State<GenresScreen> {
  // Same memoization as ArtistsScreen: rebuild the grouping, the keys and the
  // play all queue only when the library version changes, not on every
  // provider notify (for example each metadata scan batch).
  Map<String, List<Song>> _grouped = const <String, List<Song>>{};
  List<String> _genres = const <String>[];
  List<Song> _queue = const <Song>[];
  int _groupedVersion = -1;

  void _syncGroups(LibraryProvider lib) {
    if (_groupedVersion == lib.songsVersion) return;
    _groupedVersion = lib.songsVersion;
    _grouped = lib.groupedByGenre;
    _genres = _grouped.keys.toList()..sort();
    _queue = buildGroupQueue(_genres, _grouped);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LibraryProvider>(
      builder: (context, lib, _) {
        if (lib.songs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.category_outlined,
                    size: 64, color: Theme.of(context).colorScheme.outline),
                const SizedBox(height: 16),
                Text(AppLocalizations.of(context)!.genresEmpty,
                    textAlign: TextAlign.center),
              ],
            ),
          );
        }
        _syncGroups(lib);
        final grouped = _grouped;
        final genres = _genres;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(AppLocalizations.of(context)!
                        .genresCount(genres.length),
                        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ),
                  // Play all and shuffle the whole genre list.
                  buildGroupPlayActions(context, _queue),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                // Fixed extent matches the two line tile height, no visual change.
                itemExtent: scaledRowHeight(context, 72),
                itemCount: genres.length,
                itemBuilder: (context, i) {
                  final genre = genres[i];
                  final songs = grouped[genre]!;
                  return EntranceFade(
                    index: i,
                    key: ValueKey('genre_$genre'),
                    // Fixed extent row: clamp the text scale of the tile.
                    child: _clampRowText(
                      context,
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color:
                                Theme.of(context).colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(Icons.music_note,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSecondaryContainer,
                              size: 20),
                        ),
                        title: Text(genre,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                            AppLocalizations.of(context)!
                                .librarySongCount(songs.length),
                            style: TextStyle(
                                fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                _GenreSongsScreen(genre: genre, songs: songs),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GenreSongsScreen extends StatelessWidget {
  final String genre;
  final List<Song> songs;
  const _GenreSongsScreen({required this.genre, required this.songs});

  @override
  Widget build(BuildContext context) {
    final totalMs = songs.fold(0, (sum, s) => sum + s.durationMs);
    return Scaffold(
      appBar: AppBar(
          title: Text(genre, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: Column(
        children: [
          buildCollectionHeader(
              context: context,
              songCount: songs.length,
              totalMs: totalMs,
              songs: songs),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverFixedExtentList(
                  itemExtent: scaledRowHeight(context, 72),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => buildSongTile(context, songs[i], songs, i),
                    childCount: songs.length,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: const MiniPlayer(),
    );
  }
}

// ------------------------------------------------------------------------
// FAVORITES SCREEN
// ------------------------------------------------------------------------

enum _FavSortOption { titleAZ, titleZA, artistAZ, dateAddedNewest }

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  _FavSortOption _sortOption = _FavSortOption.titleAZ;
  final _scrollController = ScrollController();
  static const double _itemHeight = 72;
  static const _kFavSort = 'fav_sort_option';

  // Multi-select state, mirrors library_screen pattern. Session only.
  bool _multiSelectMode = false;
  final Set<int> _selectedIds = {};

  // Derived from the library: the sorted favorite rows, the total duration and
  // the A-Z letter set. Rebuilt only when the library version or the sort
  // changes, so a scan progress notify no longer re-sorts the whole list and
  // rebuilds the letter set inside build.
  List<Song> _favs = const <Song>[];
  int _totalMs = 0;
  Set<String> _letters = const <String>{};
  int _favsVersion = -1;
  _FavSortOption? _favsSort;

  void _syncFavorites(LibraryProvider lib) {
    if (_favsVersion == lib.songsVersion && _favsSort == _sortOption) return;
    _favsVersion = lib.songsVersion;
    _favsSort = _sortOption;
    final allFavs = lib.favorites;
    final sorted = _applySortAndFilter(allFavs);
    _favs = sorted;
    // Drop selections whose song left the favorites (unfavorited on
    // another surface), like the library list prunes its selection, so
    // a re-favorited song does not come back secretly selected and the
    // mode does not stick on with zero selected. _toggleSelect already
    // exits the mode at zero, so match it here.
    final favIds = sorted.map((s) => s.id).toSet();
    _selectedIds.removeWhere((id) => !favIds.contains(id));
    if (_selectedIds.isEmpty) _multiSelectMode = false;
    _totalMs = allFavs.fold(0, (sum, s) => sum + s.durationMs);
    _letters = <String>{
      for (final s in sorted)
        _leadingLetterReg.hasMatch(s.title) ? s.title[0].toUpperCase() : '#'
    };
  }

  // Playlists are loaded lazily on first bulk action to keep startup cheap.
  bool _playlistsRequested = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final idx = prefs.getInt(_kFavSort) ?? 0;
    if (mounted) {
      setState(() => _sortOption =
          _FavSortOption.values[idx.clamp(0, _FavSortOption.values.length - 1)]);
    }
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kFavSort, _sortOption.index);
  }

  @override
  void dispose() {
    _scrollController.dispose();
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
    } catch (_) {
      // Picker below handles the empty state, no toast needed here.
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
                        style: const TextStyle(fontWeight: FontWeight.bold)),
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
                          final partial = AppLocalizations.of(context)!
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

  // Bulk remove the selected songs from favorites.
  Future<void> _bulkRemoveFavorites(
      LibraryProvider lib, List<Song> songs) async {
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.bulkRemoveFavorite),
        content: Text(l.destructiveConfirmMessage('${songs.length}')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.bulkRemoveFavorite),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await lib.setFavoritesBulk(songs, false);
      if (!mounted) return;
      _exitMultiSelect();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          content: Text(AppLocalizations.of(context)!
              .bulkUnfavoriteFailed(e.toString())),
        ),
      );
    }
  }

  // Selection action bar, mirrors library_screen multi-select bar.
  Widget _buildMultiSelectBar(LibraryProvider lib, List<Song> favs) {
    if (!_multiSelectMode) return const SizedBox.shrink();
    final selected =
        favs.where((s) => _selectedIds.contains(s.id)).toList();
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
            icon: const Icon(Icons.heart_broken_outlined),
            tooltip:
                AppLocalizations.of(context)!.bulkRemoveFavorite,
            onPressed: selected.isEmpty
                ? null
                : () => _bulkRemoveFavorites(lib, selected),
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

  List<Song> _applySortAndFilter(List<Song> favs) {
    final list = List<Song>.of(favs);
    switch (_sortOption) {
      case _FavSortOption.titleAZ:
        list.sort((a, b) => compareTitles(a.title, b.title));
        break;
      case _FavSortOption.titleZA:
        list.sort((a, b) => compareTitles(b.title, a.title));
        break;
      case _FavSortOption.artistAZ:
        list.sort((a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
        break;
      case _FavSortOption.dateAddedNewest:
        list.sort((a, b) {
          final da = a.addedAt; final db = b.addedAt;
          if (da == null && db == null) return 0;
          if (da == null) return 1; if (db == null) return -1;
          return db.compareTo(da);
        });
        break;
    }
    return list;
  }

  void _jumpToLetter(String letter, List<Song> songs) {
    final index = letter == '#'
        ? songs.indexWhere((s) => !_leadingLetterReg.hasMatch(s.title))
        : songs.indexWhere((s) => s.title.toUpperCase().startsWith(letter));
    if (index == -1) return;
    _scrollController.animateTo(index * scaledRowHeight(context, _itemHeight),
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  String _sortLabel(_FavSortOption opt) {
    final l = AppLocalizations.of(context)!;
    switch (opt) {
      case _FavSortOption.titleAZ: return l.foldersSortTitleAsc;
      case _FavSortOption.titleZA: return l.foldersSortTitleDesc;
      case _FavSortOption.artistAZ: return l.foldersSortArtistAsc;
      case _FavSortOption.dateAddedNewest: return l.foldersSortDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LibraryProvider>(
      builder: (context, lib, _) {
        // Recomputed only when the library or the sort changed, see
        // _syncFavorites. No favorites means an empty list here too.
        _syncFavorites(lib);
        if (_favs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.favorite_border, size: 64, color: Theme.of(context).colorScheme.outline),
                const SizedBox(height: 16),
                Text(AppLocalizations.of(context)!.collectionsFavoritesEmpty,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text(AppLocalizations.of(context)!.collectionsFavoritesHint,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          );
        }
        final favs = _favs;
        final totalMs = _totalMs;
        final showAzBar = _sortOption == _FavSortOption.titleAZ;
        final availableLetters = _letters;

        return Column(
          children: [
            // Sort + total row
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  // Shared ripple chip, same label as before.
                  SortChip(
                    label: _sortLabel(_sortOption),
                    onTap: () => _showSortMenu(context),
                  ),
                  // Expanded, not Spacer + Text: at large text scales
                  // the count wraps in the leftover space instead of
                  // overflowing the row (albums header does the same).
                  Expanded(
                    child: Text(AppLocalizations.of(context)!
                        .librarySongCountDuration(
                            favs.length, formatDurationLong(totalMs,
                              indonesian:
                                  LanguageProvider.instance.isIndonesian)),
                        textAlign: TextAlign.end,
                        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: favs.isEmpty
                          ? null
                          : () async {
                              try {
                                await PlayerService.instance.setQueueAndPlay(favs, 0);
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                                    SnackBar(
                                        behavior: SnackBarBehavior.floating,
                                        duration: const Duration(seconds: 2),
                                        content: Text(
                                            AppLocalizations.of(context)!
                                                .libraryPlayFailed('$e'))),
                                  );
                                }
                              }
                            },
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: Text(AppLocalizations.of(context)!
                          .libraryStartPlaying),
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 10)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: favs.isEmpty ? null : () async {
                        try {
                          await PlayerService.instance.playShuffled(favs);
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                              SnackBar(
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(seconds: 2),
                                  content: Text(
                                      AppLocalizations.of(context)!
                                          .libraryPlayFailed('$e'))),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.shuffle, size: 18),
                      label: Text(AppLocalizations.of(context)!
                          .libraryShuffle),
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 10)),
                    ),
                  ),
                ],
              ),
            ),
            // Multi-select action bar, mirrors library_screen pattern.
            _buildMultiSelectBar(lib, favs),
            Expanded(
              child: Stack(
                children: [
                  RefreshIndicator(
                    onRefresh: () => lib.loadFromDb(),
                    // No AnimatedBuilder around the scroll view: every row
                    // watches the player on its own, so a track change, a play
                    // or pause toggle, the sleep timer or the crossfade no
                    // longer rebuilds the whole favorites list.
                    child: CustomScrollView(
                      controller: _scrollController,
                      slivers: [
                        SliverFixedExtentList(
                          itemExtent: scaledRowHeight(context, _itemHeight),
                          delegate: SliverChildBuilderDelegate(
                            (context, i) => _FavSongTile(
                              song: favs[i],
                              queue: favs,
                              index: i,
                              isSelected: _selectedIds.contains(favs[i].id),
                              isMultiSelect: _multiSelectMode,
                              onToggleSelect: () => _toggleSelect(favs[i].id),
                              onLongPress: () => setState(() {
                                _multiSelectMode = true;
                                _selectedIds.add(favs[i].id);
                              }),
                            ),
                            childCount: favs.length,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (showAzBar && !_multiSelectMode)
                    Positioned(
                      right: 0, top: 0, bottom: 0,
                      child: AzScrollbar(
                        availableLetters: availableLetters,
                        onLetterSelected: (l) => _jumpToLetter(l, favs),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  void _showSortMenu(BuildContext context) {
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
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                  AppLocalizations.of(context)!.librarySortBy,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15)),
            ),
            ..._FavSortOption.values.map((opt) => ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16),
                  dense: true,
                  leading: _sortOption == opt
                      ? Icon(Icons.check, size: 18, color: Theme.of(context).colorScheme.primary)
                      : const SizedBox(width: 18),
                  title: Text(_sortLabel(opt)),
                  onTap: () {
                    setState(() => _sortOption = opt);
                    _savePrefs();
                    Navigator.pop(ctx);
                  },
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------------
// FAVORITES ROW
// ------------------------------------------------------------------------

/// One favorites row. Same per row player watching as buildSongTile: only the
/// row whose isCurrent flag flips is rebuilt, and the bars inside it rebuild
/// only on play and pause.
class _FavSongTile extends StatelessWidget {
  final Song song;
  final List<Song> queue;
  final int index;
  final bool isSelected, isMultiSelect;
  final VoidCallback onToggleSelect, onLongPress;

  const _FavSongTile({
    required this.song,
    required this.queue,
    required this.index,
    required this.isSelected,
    required this.isMultiSelect,
    required this.onToggleSelect,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    // Provide the singleton locally so the Selector works without touching
    // the global provider setup in main.dart.
    return ChangeNotifierProvider.value(
      value: PlayerService.instance,
      child: Selector<PlayerService, bool>(
        selector: (_, ps) => ps.currentSong?.id == song.id,
        builder: (context, isCurrent, _) {
          final cs = Theme.of(context).colorScheme;
          // Row text is clamped: the row keeps a fixed 72 px extent.
          final scaler = _rowTextScaler(context);
          return InkWell(
            onTap: () {
              if (isMultiSelect) {
                onToggleSelect();
                return;
              }
              _playQueue(context, queue, index);
            },
            onLongPress: onLongPress,
            child: Container(
              color: isSelected
                  ? cs.primaryContainer.withValues(alpha: 0.5)
                  : isCurrent
                      ? cs.primaryContainer.withValues(alpha: 0.25)
                      : null,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              height: scaledRowHeight(context, 72),
              child: Row(
                children: [
                  if (isMultiSelect)
                    Checkbox(
                        value: isSelected, onChanged: (_) => onToggleSelect())
                  else if (isCurrent)
                    const _FavNowPlayingBadge()
                  else
                    Icon(Icons.favorite, color: Theme.of(context).colorScheme.error, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: scaler,
                          style: TextStyle(
                            fontWeight: isCurrent
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: isCurrent ? cs.primary : null,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          song.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: scaler,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text(formatDuration(song.durationMs),
                      textScaler: scaler,
                      style: TextStyle(
                          fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  if (!isMultiSelect)
                    IconButton(
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      icon: const Icon(Icons.more_vert),
                      tooltip: AppLocalizations.of(context)!.moreOptions,
                      onPressed: () => showSongOptions(context, song),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Circular now playing badge of a favorites row. Inner selector so play and
/// pause only rebuild the bars.
class _FavNowPlayingBadge extends StatelessWidget {
  const _FavNowPlayingBadge();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Selector<PlayerService, bool>(
      selector: (_, ps) => ps.player.playing,
      builder: (context, playing, _) => Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: PlayingIndicator(isPlaying: playing, color: cs.primary),
      ),
    );
  }
}

/// Play a queue position and surface a playback failure instead of dropping it.
Future<void> _playQueue(BuildContext context, List<Song> queue, int index) async {
  try {
    await PlayerService.instance.setQueueAndPlay(queue, index);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text(
                AppLocalizations.of(context)!.libraryPlayFailed('$e'))),
      );
    }
  }
}

// ------------------------------------------------------------------------
// RECENTLY ADDED SCREEN
// ------------------------------------------------------------------------

class RecentlyAddedScreen extends StatefulWidget {
  const RecentlyAddedScreen({super.key});
  @override
  State<RecentlyAddedScreen> createState() => _RecentlyAddedScreenState();
}

class _RecentlyAddedScreenState extends State<RecentlyAddedScreen> {
  List<Song> _songs = [];
  bool _loading = true;
  int _totalMs = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Only the first load swaps in the skeleton. A pull-to-refresh keeps
    // the loaded list (and its RefreshIndicator) mounted instead of
    // flashing the skeleton over it, like the history list does.
    if (_songs.isEmpty) setState(() => _loading = true);
    final lib = context.read<LibraryProvider>();
    try {
      // Full list, no artificial cap: the sliver list builds rows lazily.
      final songs = await lib.getRecentlyAdded(limit: _kFullListLimit);
      if (!mounted) return;
      var total = 0;
      for (final s in songs) {
        total += s.durationMs;
      }
      setState(() { _songs = songs; _loading = false; _totalMs = total; });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),content: Text(AppLocalizations.of(context)!.dataFailedGeneric)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _SkeletonList();
    if (_songs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.new_releases_outlined,
                size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(
                AppLocalizations.of(context)!.collectionsRecentlyAddedEmpty,
                textAlign: TextAlign.center),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        slivers: [
          // Header play buttons - collapses on scroll
          SliverToBoxAdapter(
            child: buildCollectionHeader(
                context: context,
                songCount: _songs.length,
                totalMs: _totalMs,
                songs: _songs),
          ),
          SliverFixedExtentList(
            itemExtent: scaledRowHeight(context, 72),
            delegate: SliverChildBuilderDelegate(
              (context, i) {
                final song = _songs[i];
                return buildSongTile(context, song, _songs, i,
                    leading: ClipRRect(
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
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                            child: Icon(Icons.music_note,
                                size: 20,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant),
                          ),
                        ),
                      ));
              },
              childCount: _songs.length,
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------
// MOST PLAYED SCREEN
// ------------------------------------------------------------------------

class MostPlayedScreen extends StatefulWidget {
  const MostPlayedScreen({super.key});
  @override
  State<MostPlayedScreen> createState() => _MostPlayedScreenState();
}

class _MostPlayedScreenState extends State<MostPlayedScreen> {
  List<Song> _songs = [];
  bool _loading = true;
  int _totalMs = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Only the first load swaps in the skeleton. A pull-to-refresh keeps
    // the loaded list (and its RefreshIndicator) mounted instead of
    // flashing the skeleton over it, like the history list does.
    if (_songs.isEmpty) setState(() => _loading = true);
    final lib = context.read<LibraryProvider>();
    try {
      // Full list, no artificial cap: the sliver list builds rows lazily.
      final songs = await lib.getMostPlayed(limit: _kFullListLimit);
      if (!mounted) return;
      var total = 0;
      for (final s in songs) {
        total += s.durationMs;
      }
      setState(() { _songs = songs; _loading = false; _totalMs = total; });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),content: Text(AppLocalizations.of(context)!.dataFailedGeneric)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _SkeletonList();
    if (_songs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.trending_up_outlined, size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(AppLocalizations.of(context)!.collectionsMostPlayedEmpty,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(AppLocalizations.of(context)!.collectionsMostPlayedHint,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: buildCollectionHeader(
                context: context,
                songCount: _songs.length,
                totalMs: _totalMs,
                songs: _songs),
          ),
          SliverFixedExtentList(
            itemExtent: scaledRowHeight(context, 72),
            delegate: SliverChildBuilderDelegate(
              (context, i) => buildSongTile(
                  context, _songs[i], _songs, i,
                  leading: SizedBox(
                    width: 40, height: 40,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(SwaraRadius.chip),
                          child: SongArtImage(
                            song: _songs[i],
                            width: 40,
                            height: 40,
                            fit: BoxFit.cover,
                            // Decode thumbnail size only to save image memory.
                            cacheWidth: 88,
                            fallback: Container(
                              width: 40,
                              height: 40,
                              color: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest,
                              child: Icon(Icons.music_note,
                                  size: 18,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant),
                            ),
                          ),
                        ),
                        if (i < 3)
                          Positioned(
                            bottom: 0, right: 0,
                            child: Container(
                              width: 16, height: 16,
                              decoration: BoxDecoration(
                                // Medal colours, not muted text: gold, silver
                                // and bronze for the top three rows.
                                color: i == 0
                                    ? Colors.amber
                                    : i == 1
                                        ? Theme.of(context).colorScheme.outline
                                        : Colors.brown[300],
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text('${i + 1}',
                                    style: const TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white)),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                childCount: _songs.length,
              ),
            ),
          ],
        ),
      );
  }
}
