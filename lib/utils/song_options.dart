import 'dart:io';

import 'package:flutter/material.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:provider/provider.dart';
// Requires adding share_plus to pubspec dependencies to compile.
// Standard API used below: Share.shareXFiles([XFile(path)], text: ...)
// with Share.share(text) as fallback. Verify against the installed
// share_plus version if the API differs.
import 'package:share_plus/share_plus.dart';
import 'package:path/path.dart' as p;
import '../models/song.dart';
import '../providers/library_provider.dart';
import '../providers/playlist_provider.dart';
import '../services/db_helper.dart';
import '../services/extra_features_service.dart';
import '../services/file_rename_service.dart';
import '../services/player_service.dart';
import '../screens/edit_metadata_screen.dart';
import '../widgets/playback_settings_sheet.dart';
import 'format.dart';

/// Shared song options menu (bottom sheet) used on all screens.
///
/// - From All Songs/Folders/History/Queue: [showFullDelete] true (default) -
///   "Delete from Library" removes from ALL places (including favorites and playlists),
///   but the original file on the phone stays safe and reappears when folders are rescanned.
/// - From Favorites: pass [showFullDelete]=false - the delete option is just
///   "Remove from Favorites" (a plain toggle), the song stays in All Songs/Folders/other playlists.
/// - From a specific playlist: pass [playlistId] - a "Remove from This Playlist"
///   option appears which only removes the song from that playlist and touches nothing else.
Future<void> showSongOptions(
  BuildContext context,
  Song song, {
  bool showFullDelete = true,
  int? playlistId,
}) async {
  final lib = context.read<LibraryProvider>();
  final playlistProvider = context.read<PlaylistProvider>();
  final l = AppLocalizations.of(context)!;

  await showModalBottomSheet(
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              song.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.queue_music),
            title: Text(l.songOptionsPlayNext),
            onTap: () {
              PlayerService.instance.playNext(song);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                SnackBar(duration: const Duration(seconds: 2),content: Text(l.songOptionsAddedPlayNext)),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add_check),
            title: Text(l.songOptionsAddToQueueEnd),
            onTap: () {
              PlayerService.instance.addToQueueEnd(song);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                SnackBar(duration: const Duration(seconds: 2),content: Text(l.songOptionsAddedToQueue)),
              );
            },
          ),
          ListTile(
            leading: Icon(song.isFavorite ? Icons.favorite : Icons.favorite_border,
                color: song.isFavorite ? Colors.red : null),
            title: Text(song.isFavorite ? l.songOptionsRemoveFavorite : l.songOptionsAddFavorite),
            onTap: () async {
              try {
                await lib.toggleFavorite(song, !song.isFavorite);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                    SnackBar(duration: const Duration(seconds: 2),content: Text(l.songOptionsFavoriteFailed(e.toString()))),
                  );
                }
                return;
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add),
            title: Text(l.songOptionsAddToPlaylist),
            onTap: () async {
              Navigator.pop(ctx);
              pickPlaylist(context, song, playlistProvider);
            },
          ),
          ListTile(
            leading: const Icon(Icons.drive_file_rename_outline),
            title: Text(l.songOptionsRename),
            onTap: () async {
              Navigator.pop(ctx);
              _renameSong(context, song, lib);
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit),
            title: Text(l.songOptionsEditMetadata),
            onTap: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => EditMetadataScreen(song: song)));
            },
          ),
          ListTile(
            leading: const Icon(Icons.tune_outlined),
            title: Text(l.playbackSettingsTitle),
            onTap: () async {
              Navigator.pop(ctx);
              final settings = PlayerService.instance.settingsFor(song);
              await PlaybackSettingsSheet.show(
                context,
                songId: song.id,
                title: song.title,
                durationMs: song.durationMs,
                gainDb: settings.gainDb,
                skipStartMs: settings.skipStartMs,
                skipEndMs: settings.skipEndMs,
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.cloud_sync_outlined),
            title: Text(l.songOptionsScanMetadata),
            onTap: () async {
              Navigator.pop(ctx);
              try {
                final limited = await lib.rescanSingleMetadata(song);
                if (!context.mounted) return;
                final snack = limited
                    ? l.editMetadataRescanRateLimited
                    : l.artRefreshed;
                ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                  SnackBar(duration: const Duration(seconds: 2),content: Text(snack)),
                );
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                  SnackBar(duration: const Duration(seconds: 2),
                      content: Text(l.editMetadataRescanFailed(e.toString()))),
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.share_outlined),
            title: Text(l.songShare),
            onTap: () async {
              Navigator.pop(ctx);
              await _shareSong(context, song);
            },
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l.songDetailsTitle),
            onTap: () async {
              Navigator.pop(ctx);
              await showSongDetails(context, song);
            },
          ),
          if (playlistId != null)
            ListTile(
              leading: const Icon(Icons.playlist_remove, color: Colors.red),
              title: Text(l.songOptionsRemoveFromPlaylist, style: const TextStyle(color: Colors.red)),
              onTap: () async {
                try {
                  await playlistProvider.removeSong(playlistId, song.id);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                      SnackBar(duration: const Duration(seconds: 2),content: Text(l.songOptionsRemoveFromPlaylistFailed(e.toString()))),
                    );
                  }
                  return;
                }
                if (ctx.mounted) Navigator.pop(ctx);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                  SnackBar(duration: const Duration(seconds: 2),content: Text(l.songOptionsRemovedFromPlaylist)),
                );
              },
            ),
          ListTile(
            leading: const Icon(Icons.note_alt_outlined),
            title: Text(l.songNotes),
            onTap: () async {
              Navigator.pop(ctx);
              final existing = await DBHelper.instance.getNote(song.id);
              if (!context.mounted) return;
              final controller = TextEditingController(text: existing);
              final l = AppLocalizations.of(context)!;
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(l.noteFor(song.title)),
                  content: TextField(
                    controller: controller,
                    maxLines: 4,
                    decoration: InputDecoration(labelText: l.noteHint),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: Text(l.cancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(l.save),
                    ),
                  ],
                ),
              );
              if (ok != true || !context.mounted) {
                controller.dispose();
                return;
              }
              try {
                await DBHelper.instance.setNote(song.id, controller.text);
              } finally {
                controller.dispose();
              }
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(l.notesSaved)));
            },
          ),
          ListTile(
            leading: const Icon(Icons.graphic_eq),
            title: Text(l.artistProfile),
            subtitle: Text(song.artist),
            onTap: () async {
              Navigator.pop(ctx);
              final current = await DBHelper.instance.getArtistProfile(song.artist);
              if (!context.mounted) return;
              final gain = TextEditingController(
                  text: '${(current['gainDb'] as num?) ?? 0}');
              // Stored in milliseconds, edited in whole seconds.
              final start = TextEditingController(
                  text: '${(((current['skipStartMs'] as num?) ?? 0) / 1000).round()}');
              final end = TextEditingController(
                  text: '${(((current['skipEndMs'] as num?) ?? 0) / 1000).round()}');
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(l.artistProfile),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: gain,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: l.artistProfileGain),
                      ),
                      TextField(
                        controller: start,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: l.artistProfileSkipStart),
                      ),
                      TextField(
                        controller: end,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: l.artistProfileSkipEnd),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: Text(l.cancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(l.save),
                    ),
                  ],
                ),
              );
              if (ok != true || !context.mounted) {
                gain.dispose();
                start.dispose();
                end.dispose();
                return;
              }
              try {
                await DBHelper.instance.setArtistProfile(
                  song.artist,
                  gainDb: double.tryParse(gain.text) ?? 0,
                  skipStartMs: ((double.tryParse(start.text) ?? 0) * 1000).round(),
                  skipEndMs: ((double.tryParse(end.text) ?? 0) * 1000).round(),
                  // Keep a speed restored from backup: this dialog does not
                  // edit it, and hardcoding 1 used to reset it.
                  speed: (current['speed'] as num?)?.toDouble() ?? 1,
                );
              } finally {
                gain.dispose();
                start.dispose();
                end.dispose();
              }
              await PlayerService.instance.refreshPlaybackSettings();
            },
          ),
          ListTile(
            leading: const Icon(Icons.star_outline),
            title: Text(AppLocalizations.of(context)!.rate),
            onTap: () async {
              Navigator.pop(ctx);
              final current = song.rating;
              final picked = await showDialog<int>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(AppLocalizations.of(context)!.rate),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var n = 0; n <= 5; n++)
                        ListTile(
                          dense: true,
                          leading: Icon(
                            n == 0 ? Icons.star_border : Icons.star,
                            color: n == 0
                                ? null
                                : Theme.of(context).colorScheme.primary,
                          ),
                          title: Text(n == 0
                              ? AppLocalizations.of(context)!.clearRating
                              : AppLocalizations.of(context)!.ratePrompt(n)),
                          selected: current == n,
                          onTap: () => Navigator.pop(c, n),
                        ),
                    ],
                  ),
                ),
              );
              if (picked == null || !context.mounted) return;
              await context.read<LibraryProvider>().setRating(song.id, picked);
            },
          ),
          ListTile(
            leading: const Icon(Icons.insights_outlined),
            title: Text(AppLocalizations.of(context)!.songStats),
            onTap: () async {
              Navigator.pop(ctx);
              final l = AppLocalizations.of(context)!;
              final stats =
                  await DBHelper.instance.getSongListeningStats(song.id);
              if (!context.mounted) return;
              final indonesian =
                  Localizations.localeOf(context).languageCode == 'id';
              final maxMs = stats.daily30.fold<int>(
                  0, (m, d) => d.ms > m ? d.ms : m);
              await showDialog<void>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text('${l.songStats}: ${song.title}'),
                  content: stats.plays == 0
                      ? Text(l.songStatsNone)
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.songStatsPlays(stats.plays)),
                            Text(l.songStatsTime(formatDurationLong(
                                stats.totalMs,
                                indonesian: indonesian))),
                            if (stats.lastPlayedAt != null)
                              Text(l.songStatsLast(
                                  stats.lastPlayedAt!.split('T').first)),
                            const SizedBox(height: 12),
                            Text(l.songStatsDaily,
                                style: Theme.of(c).textTheme.titleSmall),
                            const SizedBox(height: 6),
                            // Tiny bar row instead of a chart dependency.
                            SizedBox(
                              height: 48,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  for (final d in stats.daily30)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 1),
                                        child: Container(
                                          height: maxMs == 0
                                              ? 2
                                              : (4 + 44 * d.ms / maxMs)
                                                  .clamp(2.0, 48.0),
                                          decoration: BoxDecoration(
                                            color: Theme.of(c)
                                                .colorScheme
                                                .primary,
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: Text(l.ok),
                    ),
                  ],
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.auto_graph_outlined),
            title: Text(AppLocalizations.of(context)!.similarSongs),
            onTap: () async {
              Navigator.pop(ctx);
              final lib = context.read<LibraryProvider>();
              final similar = SimilarSongsService.find(
                song,
                lib.songs,
                labels: lib.labels,
              );
              if (!context.mounted || similar.isEmpty) return;
              await showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (ctx) => ListView.builder(
                  shrinkWrap: true,
                  itemCount: similar.length,
                  itemBuilder: (context, i) {
                    final item = similar[i];
                    return ListTile(
                      title: Text(item.title),
                      subtitle: Text(item.artist),
                      onTap: () {
                        Navigator.pop(ctx);
                        PlayerService.instance.playNext(item);
                      },
                    );
                  },
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.label_outline),
            title: Text(AppLocalizations.of(context)!.setLabel),
            onTap: () async {
              Navigator.pop(ctx);
              final current = context.read<LibraryProvider>().labels[song.id] ?? '';
              final controller = TextEditingController(text: current);
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(AppLocalizations.of(context)!.setLabel),
                  content: TextField(
                    controller: controller,
                    decoration: InputDecoration(labelText: AppLocalizations.of(context)!.labelHint),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: Text(l.cancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(l.save),
                    ),
                  ],
                ),
              );
              final next = controller.text.trim();
              controller.dispose();
              if (ok != true || !context.mounted) return;
              await context.read<LibraryProvider>().setLabel(song.id, next);
            },
          ),
          if (showFullDelete)
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: Text(l.songOptionsDeleteFromLibrary, style: const TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(ctx);
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: Text(l.songOptionsDeleteTitle),
                    content: Text(AppLocalizations.of(context)!.trashConfirm(song.title)),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l.delete)),
                    ],
                  ),
                );
                if (confirm == true) {
                  try {
                    await lib.moveToTrash(song);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                        SnackBar(duration: const Duration(seconds: 2),content: Text(l.songOptionsDeleteFailed(e.toString()))),
                      );
                    }
                  }
                }
              },
            ),
        ],
          ),
        ),
      ),
    ),
  );
}

// Details sheet: artist, album, genre, format, size, path and play count.
Future<void> showSongDetails(BuildContext context, Song song) async {
  final l = AppLocalizations.of(context)!;
  final file = File(song.filePath);
  // A file deleted mid-tap or a locked DB must not abort the details sheet.
  int? sizeBytes;
  try {
    if (await file.exists()) sizeBytes = await file.length();
  } catch (_) {}
  // A real extension only: splitting on '.' shows a path fragment for an
  // extensionless file and the folder tail when a directory contains a dot.
  final ext = p
      .extension(song.filePath)
      .replaceFirst('.', '')
      .toUpperCase();
  var played = 0;
  try {
    played = await DBHelper.instance.getPlayCountForSong(song.id);
  } catch (_) {
    // Best effort: a failed count just shows zero in the sheet.
  }
  if (!context.mounted) return;

  String formatBytes(int? bytes) {
    if (bytes == null) return '?';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  final List<MapEntry<String, String>> rows = [
    MapEntry(l.songDetailsArtist, song.artist),
    MapEntry(l.songDetailsAlbum, song.album),
    MapEntry(l.songDetailsGenre, song.genre ?? l.unknown),
    MapEntry(l.songDetailsFormat, ext.isEmpty ? l.unknown : ext),
    MapEntry(l.songDetailsDuration, _fmtMs(song.durationMs)),
    MapEntry(l.songDetailsSize, formatBytes(sizeBytes)),
    MapEntry(l.songDetailsPath, song.filePath),
    MapEntry(l.songDetailsPlayCount, l.songDetailsPlays(played)),
  ];

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.8,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: rows
                  .map((row) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 84,
                              child: Text(
                                row.key,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            Expanded(child: SelectableText(row.value)),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ),
        ),
      ),
    ),
  );
}

String _fmtMs(int ms) {
  final secs = ms ~/ 1000;
  final minutes = secs ~/ 60;
  final seconds = secs % 60;
  return '$minutes:${seconds.toString().padLeft(2, "0")}';
}

Future<void> _shareSong(BuildContext context, Song song) async {
  // Share "title - artist" text plus the audio file when it still exists.
  final text = '${song.title} - ${song.artist}';
  try {
    final file = File(song.filePath);
    if (await file.exists()) {
      await SharePlus.instance
          .share(ShareParams(files: [XFile(song.filePath)], text: text));
    } else {
      // File is gone, so share the text label only.
      await SharePlus.instance.share(ShareParams(text: text));
    }
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
      SnackBar(duration: const Duration(seconds: 2),
          content: Text(AppLocalizations.of(context)!
              .songShareFailed(e.toString()))),
    );
  }
}

Future<void> _renameSong(BuildContext context, Song song, LibraryProvider lib) async {
  final controller = TextEditingController(text: song.title);
  final l = AppLocalizations.of(context)!;
  try {
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.songOptionsRename),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: Text(l.save)),
        ],
      ),
    );
    final trimmed = newName?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == song.title) return;
    final safeBase = trimmed.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (safeBase.isEmpty) return;
    final displayName = safeBase + p.extension(song.filePath);
    final result = await lib.renameSongFile(song, displayName);
    if (result.status == FileRenameStatus.renamed) return;
    if (result.fileRenamed) {
      // The file already changed. Reload from disk so the library row is
      // repaired instead of left pointing at the old path.
      await lib.forceScanDevice();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(l.songOptionsRenameRepairFailed),
          ),
        );
      }
      return;
    }
    // The OS refused the real rename. Keep the database title edit and say so
    // explicitly so the user is not misled into thinking the file changed.
    final oldTitle = song.title;
    song.title = trimmed;
    try {
      await lib.updateMetadata(song);
    } catch (e) {
      song.title = oldTitle;
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(duration: const Duration(seconds: 2),content: Text(l.songOptionsRenameFailed(e.toString()))),
        );
      }
      return;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(l.songOptionsRenameFileOnlyTitle(
              result.error ?? result.status.name)),
        ),
      );
    }
  } finally {
    controller.dispose();
  }
}

Future<void> pickPlaylist(BuildContext context, Song song, PlaylistProvider provider) {
  final l = AppLocalizations.of(context)!;
  return showModalBottomSheet(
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
          for (final p in provider.playlists)
            ListTile(
              title: Text(p['name']),
              onTap: () async {
                try {
                  await provider.addSong(p['id'], song.id);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                      SnackBar(duration: const Duration(seconds: 2),content: Text(l.songOptionsAddToPlaylistFailed(e.toString()))),
                    );
                  }
                  return;
                }
                // Guard the sheet context before closing it.
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
          ListTile(
            leading: const Icon(Icons.add),
            title: Text(l.songOptionsCreatePlaylist),
            onTap: () async {
              // Guard the sheet context before closing it.
              if (ctx.mounted) Navigator.pop(ctx);
              final controller = TextEditingController();
              try {
                final name = await showDialog<String>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: Text(l.songOptionsPlaylistNameTitle),
                    content: TextField(controller: controller, autofocus: true),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
                      TextButton(onPressed: () => Navigator.pop(c, controller.text), child: Text(l.create)),
                    ],
                  ),
                );
                final trimmed = name?.trim() ?? '';
                if (trimmed.isEmpty || !context.mounted) return;
                try {
                  // Take the id from the insert result - not playlists.first,
                  // because load order (createdAt DESC) is not guaranteed.
                  final newId = await DBHelper.instance.createPlaylist(trimmed);
                  await provider.load();
                  await provider.addSong(newId, song.id);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                    SnackBar(duration: const Duration(seconds: 2),content: Text(l.songOptionsPlaylistCreated(trimmed))),
                  );
                } catch (e) {
                  if (!context.mounted) return;
                  final msg = e.toString().contains('UNIQUE')
                      ? l.songOptionsPlaylistExists(trimmed)
                      : l.songOptionsCreatePlaylistFailed(e.toString());
                  ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                    SnackBar(duration: const Duration(seconds: 2),content: Text(msg)),
                  );
                }
              } finally {
                controller.dispose();
              }
            },
          ),
            ],
          ),
        ),
      ),
    ),
  );
}
