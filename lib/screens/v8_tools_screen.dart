import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/gen/app_localizations.dart';
import '../models/song.dart';
import '../providers/library_provider.dart';
import '../services/backup_service.dart';
import '../services/db_helper.dart';
import '../services/extra_features_service.dart';
import '../utils/tag_cleanup.dart';

List<int> _missingSongIndices(List<String> paths) {
  final out = <int>[];
  for (var i = 0; i < paths.length; i++) {
    if (!File(paths[i]).existsSync()) out.add(i);
  }
  return out;
}

/// Tools added in v8. All local, all confirmed before any write.
class V8ToolsScreen extends StatefulWidget {
  const V8ToolsScreen({super.key});

  @override
  State<V8ToolsScreen> createState() => _V8ToolsScreenState();
}

class _V8ToolsScreenState extends State<V8ToolsScreen> {
  List<(String, int, String)> _missing = const [];
  List<(String, String, String, String)> _history = const [];
  List<(String, int)> _noteResults = const [];
  final _noteController = TextEditingController();

  Future<void> _load() async {
    try {
      final lib = context.read<LibraryProvider>();
      final missing = <(String, int, String)>[];
      final songs = List<Song>.from(lib.songs);
      final indices = await compute(
        _missingSongIndices,
        [for (final song in songs) song.filePath],
      );
      for (final index in indices) {
        final song = songs[index];
        missing.add((song.title, song.id, song.filePath));
      }
      final rows = await DBHelper.instance.db.then((db) => db.query(
            'metadata_history', orderBy: 'changedAt DESC', limit: 100));
      _missing = missing;
      _history = [
        for (final row in rows)
          (
            (row['field'] as String?) ?? '',
            (row['oldValue'] as String?) ?? '',
            (row['newValue'] as String?) ?? '',
            (row['changedAt'] as String?) ?? '',
          ),
      ];
      if (mounted) setState(() {});
    } catch (e) {
      // Surfaced instead of an unhandled async error and a stuck spinner.
      debugPrint('Tools load failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(AppLocalizations.of(context)!.dataFailedGeneric)));
      setState(() {});
    }
  }

  Future<void> _searchNotes(String query) async {
    _noteResults = query.trim().isEmpty
        ? const []
        : await DBHelper.instance.searchNotes(query.trim());
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _batchRename() async {
    final lib = context.read<LibraryProvider>();
    if (lib.songs.isEmpty) return;
    final previews = <(Song, String, String)>[];
    for (final song in lib.songs) {
      final parsed = FilenameTagService.parse(song.filePath.split(Platform.pathSeparator).last);
      if (parsed.title.isNotEmpty && parsed.title != song.title) {
        previews.add((song, parsed.title, parsed.artist));
      }
    }
    if (previews.isEmpty || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.batchRename),
        content: SizedBox(
          height: 300,
          width: 400,
          child: ListView(
            children: [
              for (final p in previews.take(100))
                ListTile(
                  dense: true,
                  title: Text(p.$1.title),
                  subtitle: Text('${p.$2} - ${p.$3}'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx)!.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(ctx)!.save),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    var failed = false;
    try {
      for (final p in previews) {
        await DBHelper.instance.recordMetadataChange(
            p.$1.id, 'title', p.$1.title, p.$2);
        p.$1.title = p.$2;
        if (p.$3.isNotEmpty) p.$1.artist = p.$3;
        await DBHelper.instance.updateSongMetadata(p.$1);
      }
    } catch (e) {
      failed = true;
      debugPrint('Batch rename failed: $e');
    } finally {
      // The loop mutates Song objects in place: always resync with the DB,
      // even when it stopped halfway.
      await lib.loadFromDb();
    }
    if (failed && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(AppLocalizations.of(context)!.dataFailedGeneric)));
    }
  }

  Future<void> _batchOrganize() async {
    final lib = context.read<LibraryProvider>();
    if (lib.songs.isEmpty) return;
    final plan = buildOrganizePlan(lib.songs);
    if (plan.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(AppLocalizations.of(context)!.batchOrganizeClean)));
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.batchOrganize),
        content: SizedBox(
          height: 300,
          width: 400,
          child: ListView(
            children: [
              for (final entry in plan.take(100))
                ListTile(
                  dense: true,
                  title: Text(entry.song.title),
                  subtitle: Text('${entry.title} - ${entry.artist}'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx)!.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(ctx)!.save),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    var failed = false;
    try {
      for (final entry in plan) {
        final song = entry.song;
        // Every field change is recorded first, so the metadata history can
        // explain (and the user can see) what the organizer did.
        if (entry.title != song.title) {
          await DBHelper.instance
              .recordMetadataChange(song.id, 'title', song.title, entry.title);
          song.title = entry.title;
        }
        if (entry.artist != song.artist) {
          await DBHelper.instance.recordMetadataChange(
              song.id, 'artist', song.artist, entry.artist);
          song.artist = entry.artist;
        }
        if (entry.album != song.album) {
          await DBHelper.instance
              .recordMetadataChange(song.id, 'album', song.album, entry.album);
          song.album = entry.album;
        }
        await DBHelper.instance.updateSongMetadata(song);
      }
    } catch (e) {
      failed = true;
      debugPrint('Batch organize failed: $e');
    } finally {
      // In-place song mutations may have stopped halfway: resync always.
      await lib.loadFromDb();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(failed
              ? AppLocalizations.of(context)!.dataFailedGeneric
              : AppLocalizations.of(context)!.batchOrganizeDone(plan.length))));
  }

  Future<void> _relocate(Song song) async {
    final picked = await FilePicker.pickFiles(type: FileType.audio);
    if (picked.isEmpty) return;
    final path = picked.first.path;
    if (path == null || !File(path).existsSync()) return;
    // The picker may hand back a cache copy for a SAF URI, and that file is
    // deleted later: relinking to it would leave the song unplayable.
    final temp = await getTemporaryDirectory();
    if (p.isWithin(temp.path, path)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(AppLocalizations.of(context)!.dataFailedGeneric)));
      return;
    }
    final ok = await DBHelper.instance.updateSongFilePath(song.id,
        oldPath: song.filePath, newPath: path, newTitle: song.title);
    if (!mounted) return;
    if (!ok) {
      // A path collision or a stale old path: say so instead of reloading
      // and leaving the song missing.
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(AppLocalizations.of(context)!.dataFailedGeneric)));
      return;
    }
    await context.read<LibraryProvider>().loadFromDb();
    await _load();
  }

  Future<void> _makePackage() async {
    final raw = await BackupService.exportLibrary();
    final bytes = await compute(utf8.encode, raw);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}swara_package.json');
    await file.writeAsBytes(bytes);
    if (!mounted) return;
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.songNotes)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: TextField(
                    controller: _noteController,
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(context)!.songNotes,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onSubmitted: _searchNotes,
                  ),
                ),
                for (final result in _noteResults)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.note_alt_outlined),
                    title: Text(result.$1),
                    subtitle: Text(
                        AppLocalizations.of(context)!.songIdLabel(result.$2)),
                  ),
                ListTile(
                  leading: const Icon(Icons.edit_note),
                  title: Text(AppLocalizations.of(context)!.batchRename),
                  onTap: _batchRename,
                ),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: Text(AppLocalizations.of(context)!.batchOrganize),
                  onTap: _batchOrganize,
                ),
                ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: Text(AppLocalizations.of(context)!.swaraPackage),
                  onTap: _makePackage,
                ),
              ],
            ),
          ),
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(AppLocalizations.of(context)!.missingFiles,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                for (final item in _missing)
                  ListTile(
                    title: Text(item.$1),
                    trailing: TextButton(
                      onPressed: () => _relocate(Song(
                          id: item.$2,
                          filePath: item.$3,
                          title: item.$1,
                          artist: '',
                          album: '')),
                      child: Text(AppLocalizations.of(context)!.relocate),
                    ),
                  ),
                if (_missing.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(AppLocalizations.of(context)!.notFound),
                  ),
              ],
            ),
          ),
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(AppLocalizations.of(context)!.metadataHistoryTitle,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                for (final item in _history.take(30))
                  ListTile(
                    dense: true,
                    title: Text(item.$1),
                    subtitle: Text('${item.$2} -> ${item.$3}'),
                    trailing: Text(item.$4),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
