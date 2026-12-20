import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:swara/l10n/v5_strings.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/song.dart';
import '../providers/library_provider.dart';
import '../services/db_helper.dart';
import '../utils/lrc.dart';
import '../services/lrc_import_service.dart';
import '../services/player_service.dart';
import 'lrc_editor_screen.dart';

class EditLyricsScreen extends StatefulWidget {
  final Song song;
  const EditLyricsScreen({super.key, required this.song});

  @override
  State<EditLyricsScreen> createState() => _EditLyricsScreenState();
}

class _EditLyricsScreenState extends State<EditLyricsScreen> {
  late final TextEditingController _controller;

  /// Lyrics length cap (100KB) so the DB does not bloat - same as the
  /// cap in MetadataService.fetchLyricsOnly.
  static const _kMaxLyricsChars = 100 * 1024;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.song.lyrics ?? '');
    _loadStoredLyrics();
  }

  /// List paths load songs without lyrics, so read the stored text once.
  /// Never overwrite what the user already typed while the read was running.
  Future<void> _loadStoredLyrics() async {
    if (widget.song.lyrics != null) return;
    final stored = await DBHelper.instance.getLyrics(widget.song.id);
    if (!mounted || stored == null || _controller.text.isNotEmpty) return;
    widget.song.lyrics = stored;
    setState(() => _controller.text = stored);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final clipboardText = data?.text ?? '';
    if (clipboardText.trim().isEmpty) {
      final l = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),content: Text(l.editLyricsClipboardEmpty)),
      );
      return;
    }

    if (_controller.text.trim().isEmpty) {
      // No lyrics yet, paste directly
      setState(() => _controller.text = clipboardText);
      return;
    }

    // Lyrics already exist - ask whether to overwrite or append
    final l = AppLocalizations.of(context)!;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.editLyricsPasteTitle),
        content: Text(l.editLyricsPasteMessage),
        // Stack the three actions vertically on narrow screens.
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'cancel'), child: Text(l.cancel)),
          TextButton(onPressed: () => Navigator.pop(ctx, 'append'), child: Text(l.editLyricsAppend)),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'overwrite'), child: Text(l.editLyricsOverwrite)),
        ],
      ),
    );
    if (choice == 'overwrite') {
      setState(() => _controller.text = clipboardText);
    } else if (choice == 'append') {
      setState(() => _controller.text = '${_controller.text}\n$clipboardText');
    }
  }

  Future<void> _searchOnWeb() async {
    final query = Uri.encodeComponent('${widget.song.artist} ${widget.song.title} lyrics lirik');
    final url = Uri.parse('https://www.google.com/search?q=$query');
    // No canLaunchUrl gate: on Android 11+ the http/https check always returns
    // false without a <queries> manifest entry, which blocked the browser.
    try {
      final launched =
          await launchUrl(url, mode: LaunchMode.externalApplication);
      if (launched || !mounted) return;
      _showSearchFailed();
    } catch (_) {
      if (!mounted) return;
      _showSearchFailed();
    }
  }

  void _showSearchFailed() {
    ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
      SnackBar(duration: const Duration(seconds: 2),
        content: Text(
            AppLocalizations.of(context)!.editLyricsSearchOpenFailed),
      ),
    );
  }

  void _clear() {
    setState(() => _controller.clear());
  }

  Future<void> _openTimelineEditor() async {
    // Both values belong to the same row, so one read returns them together.
    final synced =
        await DBHelper.instance.getSyncedLyricsWithOffset(widget.song.id);
    final existing = synced.lrc;
    final savedOffset = synced.offsetMs;
    final lines = (existing == null || existing.isEmpty)
        ? _controller.text
            .split('\n')
            .where((line) => line.trim().isNotEmpty)
            .map((line) => LrcLine(timeMs: 0, text: line.trim()))
            .toList()
        : parseLrc(existing)
            .map((line) => LrcLine(
                timeMs: (line.timeMs - savedOffset) < 0
                    ? 0
                    : line.timeMs - savedOffset,
                text: line.text))
            .toList();
    if (lines.isEmpty || !mounted) return;
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => LrcEditorScreen(
          song: widget.song,
          initialLines: lines,
          savedOffsetMs: savedOffset,
        ),
      ),
    );
  }

  Future<void> _importLrc() async {
    final l = AppLocalizations.of(context)!;
    try {
      final imported = await LrcImportService.pick(widget.song);
      final count = imported.count;
      if (!mounted || count == 0) return;
      if (count < 0) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(duration: const Duration(seconds: 2),content: Text(l.editLyricsLrcTooLarge)),
        );
        return;
      }
      // An existing timed lyric set would be replaced. Ask first, before any
      // write happens, so cancelling leaves the stored lyrics untouched.
      final hadLrc =
          await DBHelper.instance.getSyncedLyrics(widget.song.id) != null;
      if (!mounted) return;
      if (hadLrc) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l.destructiveConfirmTitle),
            content: Text(l.destructiveUpdateMessage(l.editLyricsLrcImported(count))),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l.dataSnapshotRestore),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
      }
      await LrcImportService.apply(widget.song, imported);
      final s = widget.song;
      final updated = Song(
        id: s.id,
        filePath: s.filePath,
        title: s.title,
        artist: s.artist,
        album: s.album,
        genre: s.genre,
        region: s.region,
        albumArtPath: s.albumArtPath,
        albumArtUrl: s.albumArtUrl,
        lyrics: imported.plain,
        durationMs: s.durationMs,
        isFavorite: s.isFavorite,
        addedAt: s.addedAt,
        metadataScanned: s.metadataScanned,
        rating: s.rating,
      );
      if (!mounted) return;
      await context.read<LibraryProvider>().updateMetadata(updated);
      s.lyrics = imported.plain;
      PlayerService.instance.lyricsRevision.value++;
      if (!mounted) return;
      setState(() => _controller.text = widget.song.lyrics ?? '');
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),content: Text(l.editLyricsLrcImported(count))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),content: Text(l.editLyricsSaveFailed(e.toString()))),
      );
    }
  }

  Future<void> _shareLrc() async {
    try {
      await LrcImportService.share(widget.song);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),content: Text(AppLocalizations.of(context)!.editLyricsSaveFailed(e.toString()))),
      );
    }
  }

  Future<void> _save() async {
    var text = _controller.text.trim();
    var truncated = false;
    if (text.length > _kMaxLyricsChars) {
      text = text.substring(0, _kMaxLyricsChars);
      truncated = true;
    }
    // Empty string clears the stored lyrics; null would mean "not loaded"
    // and the DB write guards would keep the old text.
    final newLyrics = text.isEmpty ? '' : text;

    // Save via a copy first - widget.song.lyrics is only mutated after DB success.
    final s = widget.song;
    final updated = Song(
      id: s.id,
      filePath: s.filePath,
      title: s.title,
      artist: s.artist,
      album: s.album,
      genre: s.genre,
      region: s.region,
      albumArtPath: s.albumArtPath,
      albumArtUrl: s.albumArtUrl,
      lyrics: newLyrics,
      durationMs: s.durationMs,
      isFavorite: s.isFavorite,
      addedAt: s.addedAt,
      metadataScanned: s.metadataScanned,
      rating: s.rating,
    );
    try {
      await context.read<LibraryProvider>().updateMetadata(updated);
    } catch (e) {
      if (mounted) {
        final l = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(duration: const Duration(seconds: 2),content: Text(l.editLyricsSaveFailed(e.toString()))),
        );
      }
      return;
    }
    s.lyrics = newLyrics;
    PlayerService.instance.lyricsRevision.value++;
    if (!mounted) return;
    // ScaffoldMessenger lives above the route, so the snackbar still shows
    // on the previous screen even though this page is popped immediately.
    if (truncated) {
      final l = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),content: Text(l.editLyricsTruncated)),
      );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        // The song title is unbounded user data: at a large text scale
        // it wrapped past the toolbar height and clipped, so it stays
        // on one ellipsized line like the other detail screens.
        title: Text(l.editLyricsTitle(widget.song.title),
            maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(icon: const Icon(Icons.check), tooltip: AppLocalizations.of(context)!.save, onPressed: _save),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            // Labels stay on one line: a wrapped two-line button at a
            // large text scale would squeeze the editor below it.
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _paste,
                  icon: const Icon(Icons.content_paste),
                  label: Text(l.editLyricsPasteButton, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                OutlinedButton.icon(
                  onPressed: _searchOnWeb,
                  icon: const Icon(Icons.search),
                  label: Text(l.editLyricsSearchWeb, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                OutlinedButton.icon(
                  onPressed: _importLrc,
                  icon: const Icon(Icons.file_open_outlined),
                  label: Text(l.editLyricsImportLrc, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                OutlinedButton.icon(
                  onPressed: _shareLrc,
                  icon: const Icon(Icons.ios_share),
                  label: Text(l.editLyricsShareLrc, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                OutlinedButton.icon(
                  onPressed: _openTimelineEditor,
                  icon: const Icon(Icons.timeline),
                  label: Text(V5.lrcTimeline, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                OutlinedButton.icon(
                  onPressed: _clear,
                  icon: const Icon(Icons.close),
                  label: Text(l.delete, maxLines: 1, overflow: TextOverflow.ellipsis),
                  style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _controller,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration(
                  hintText: l.editLyricsHint,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: _save,
              child: Text(l.editLyricsSaveButton),
            ),
          ),
        ],
      ),
    );
  }
}
