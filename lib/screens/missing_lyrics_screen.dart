import 'package:flutter/material.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:provider/provider.dart';
import '../models/song.dart';
import '../providers/library_provider.dart';
import '../services/db_helper.dart';
import '../services/metadata_service.dart';

// Screen listing songs that have no lyrics, with per song and bulk refetch.
// Mirrors MissingArtScreen. All user-facing strings come from AppLocalizations.
class MissingLyricsScreen extends StatefulWidget {
  const MissingLyricsScreen({super.key});

  @override
  State<MissingLyricsScreen> createState() => _MissingLyricsScreenState();
}

bool _hasNoLyrics(Song s) {
  final lyrics = (s.lyrics ?? '').trim();
  return lyrics.isEmpty;
}

class _MissingLyricsScreenState extends State<MissingLyricsScreen> {
  // Ids currently being refreshed, to show a spinner on that tile only.
  final Set<int> _refreshingIds = {};
  // Bulk fetch progress state. Simple counters only, no extra dependency.
  bool _fetchingAll = false;
  int _done = 0;
  int _total = 0;
  // Set by the stop control in the app bar, checked before every song so a
  // bulk fetch can be interrupted. Everything already fetched is kept,
  // because enrichSong stores each song as it completes.
  bool _cancelRequested = false;

  // Cached filter result, rebuilt only when the library version changes.
  // Same reason as MissingArtScreen: the Consumer rebuilds on scan progress.
  List<Song> _missingCache = const <Song>[];
  int _missingVersion = -1;

  @override
  void initState() {
    super.initState();
    _loadLyricsIntoLibrary();
  }

  /// List paths load songs without lyrics. This screen is about lyrics, so
  /// fill the library rows once from the dedicated lyrics columns (decoded
  /// off the UI isolate) instead of reading a full row per song.
  Future<void> _loadLyricsIntoLibrary() async {
    try {
      final lyricsById = await DBHelper.instance.getAllLyrics();
      if (!mounted) return;
      final lib = context.read<LibraryProvider>();
      for (final song in lib.songs) {
        song.lyrics ??= lyricsById[song.id];
      }
      setState(() => _missingVersion = -1);
    } catch (e) {
      debugPrint('Missing lyrics load failed: $e');
    }
  }

  List<Song> _missing(LibraryProvider lib) {
    if (_missingVersion != lib.songsVersion) {
      _missingVersion = lib.songsVersion;
      _missingCache = lib.songs.where(_hasNoLyrics).toList();
    }
    return _missingCache;
  }

  // Fetch lyrics without letting the metadata response rewrite user edited
  // title, artist, album or artwork. enrichSong still owns the rate-limit
  // contract, so only those identity fields are restored afterwards.
  Future<bool> _fetchLyricsKeepingMetadata(Song song) async {
    final title = song.title;
    final artist = song.artist;
    final album = song.album;
    final genre = song.genre;
    final artUrl = song.albumArtUrl;
    final region = song.region;
    try {
      return await MetadataService.instance.enrichSong(song, bypassCache: true);
    } finally {
      song.title = title;
      song.artist = artist;
      song.album = album;
      song.genre = genre;
      song.albumArtUrl = artUrl;
      song.region = region;
    }
  }

  Future<void> _refreshOne(Song song) async {
    if (_refreshingIds.contains(song.id)) return;
    setState(() => _refreshingIds.add(song.id));
    final library = context.read<LibraryProvider>();
    try {
      final limited = await _fetchLyricsKeepingMetadata(song);
      if (!limited) await DBHelper.instance.applyEnrichedMetadata(song);
      await library.loadFromDb();
      await _loadLyricsIntoLibrary();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.lyrRefreshed),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!
              .lyrRefreshFailed(e.toString())),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _refreshingIds.remove(song.id));
      } else {
        _refreshingIds.remove(song.id);
      }
    }
  }

  Future<void> _fetchAll(List<Song> targets) async {
    if (_fetchingAll || targets.isEmpty) return;
    setState(() {
      _fetchingAll = true;
      _cancelRequested = false;
      _done = 0;
      _total = targets.length;
    });
    var stoppedEarly = false;
    var cancelled = false;
    try {
      // Sequential lyrics fetch in small batches. The helper returns true
      // on 429 (or active backoff), so stop at once and keep leftovers.
      const batchSize = 5;
      for (var i = 0; i < targets.length; i += batchSize) {
        final end =
            (i + batchSize) < targets.length ? i + batchSize : targets.length;
        final batch = targets.sublist(i, end);
        for (final song in batch) {
          // A stop request ends the run before the next song starts. What
          // was already fetched stays stored, so the count is not wasted.
          if (_cancelRequested) {
            cancelled = true;
            break;
          }
          final limited = await _fetchLyricsKeepingMetadata(song);
          // The fetch fills the in-memory song; persist it so the list does
          // not revert on the next reload.
          try {
            await DBHelper.instance.applyEnrichedMetadata(song);
          } catch (e) {
            debugPrint('Missing lyrics persist failed for ${song.id}: $e');
          }
          if (limited) {
            stoppedEarly = true;
            break;
          }
          if (mounted) {
            setState(() => _done += 1);
          } else {
            _done += 1;
          }
        }
        if (stoppedEarly || cancelled) break;
      }
      // Reload once so the list reflects newly fetched lyrics.
      if (!mounted) return;
      await context.read<LibraryProvider>().loadFromDb();
      await _loadLyricsIntoLibrary();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
          content: Text(cancelled
              ? l10n.scanStopped
              : stoppedEarly
                  ? l10n.lyrFetchStopped(_done, _total)
                  : l10n.lyrFetchFinished(_done, _total)),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!
              .lyrFetchFailed(e.toString())),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _fetchingAll = false;
          _cancelRequested = false;
        });
      } else {
        _fetchingAll = false;
        _cancelRequested = false;
      }
    }
  }

  // Ask the running bulk fetch to stop at the next song. The button shows a
  // spinner from then on so a second tap cannot race the shutdown.
  void _cancelFetch() {
    if (!_fetchingAll || _cancelRequested) return;
    setState(() => _cancelRequested = true);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LibraryProvider>(
      builder: (context, lib, _) {
        final missing = _missing(lib);
        final l = AppLocalizations.of(context)!;
        final fetchLabel =
            _fetchingAll ? '$_done/$_total' : l.lyrFetchAll;
        // At a large text scale the icon plus label button alone can
        // outgrow a narrow toolbar and crush the title, so it becomes
        // icon-only with the label as its tooltip, like the collections
        // sort bar flow.
        final largeText =
            MediaQuery.textScalerOf(context).scale(1.0) > 1.25;
        // While a fetch runs this button becomes the stop control: the
        // count keeps showing progress, and pressing it ends the run
        // without losing what was already fetched.
        final fetchAction = TextButton.icon(
          onPressed: missing.isEmpty
              ? null
              : _fetchingAll
                  ? _cancelFetch
                  : () => _fetchAll(missing),
          icon: _fetchingAll
              ? (_cancelRequested
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.stop, size: 18))
              : const Icon(Icons.cloud_download_outlined, size: 18),
          label: largeText
              ? const SizedBox.shrink()
              : Text(fetchLabel,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
        );
        return Scaffold(
          appBar: AppBar(
            title: Text(l.lyrMissingTitle,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              largeText
                  ? Tooltip(message: fetchLabel, child: fetchAction)
                  : fetchAction,
            ],
            bottom: _fetchingAll && _total > 0
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(4),
                    child: LinearProgressIndicator(value: _done / _total),
                  )
                : null,
          ),
          body: missing.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lyrics_outlined,
                          size: 64, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      const SizedBox(height: 12),
                      Text(AppLocalizations.of(context)!.lyrAllHave),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: missing.length,
                  itemBuilder: (context, i) {
                    final song = missing[i];
                    final busy = _refreshingIds.contains(song.id);
                    return ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                      leading: const CircleAvatar(
                        child: Icon(Icons.music_note, size: 20),
                      ),
                      title: Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${song.artist} - ${song.album}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: busy
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : IconButton(
                              constraints: const BoxConstraints(
                                  minWidth: 48, minHeight: 48),
                              icon: const Icon(Icons.refresh, size: 20),
                              tooltip:
                                  AppLocalizations.of(context)!.lyrRefetch,
                              onPressed: _fetchingAll
                                  ? null
                                  : () => _refreshOne(song),
                            ),
                    );
                  },
                ),
        );
      },
    );
  }
}
