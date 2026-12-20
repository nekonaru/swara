import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../models/song.dart';
import '../services/db_helper.dart';
import '../services/player_service.dart';
import '../utils/lrc.dart';

/// Full screen visual LRC editor.
///
/// Lines are stamped at the live playhead (tap), nudged, edited or deleted,
/// and the whole set can be shifted. The stored offset is preserved exactly
/// like the earlier timeline sheet did, so an [offset] tag keeps working.
class LrcEditorScreen extends StatefulWidget {
  final Song song;
  final List<LrcLine> initialLines;
  final int savedOffsetMs;

  const LrcEditorScreen({
    super.key,
    required this.song,
    required this.initialLines,
    required this.savedOffsetMs,
  });

  @override
  State<LrcEditorScreen> createState() => _LrcEditorScreenState();
}

class _LrcEditorScreenState extends State<LrcEditorScreen> {
  late List<LrcLine> _lines = List.of(widget.initialLines);
  Timer? _ticker;
  int _positionMs = 0;
  bool _saving = false;

  /// Stamping is only allowed while the edited song is the loaded one,
  /// otherwise a line would take another song's playhead.
  bool get _isCurrentSong =>
      PlayerService.instance.currentSong?.id == widget.song.id;

  @override
  void initState() {
    super.initState();
    _positionMs = PlayerService.instance.positionForWidget;
    // Half a second keeps the playhead readable and the active line in step
    // without listening to every position tick.
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      final next = PlayerService.instance.positionForWidget;
      if (next == _positionMs) return;
      setState(() => _positionMs = next);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Replace the working list, keeping it time ordered so the active line
  /// lookup and the saved LRC stay consistent.
  void _setLines(List<LrcLine> next) {
    next.sort((a, b) => a.timeMs.compareTo(b.timeMs));
    setState(() => _lines = next);
  }

  String _formatMs(int ms) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(ms ~/ 60000)}:${two((ms ~/ 1000) % 60)}.${two((ms % 1000) ~/ 10)}';
  }

  Future<void> _seekBy(int deltaMs) async {
    if (!_isCurrentSong) return;
    final target = (_positionMs + deltaMs).clamp(0, 1 << 30);
    await PlayerService.instance
        .seekFromExternal(Duration(milliseconds: target));
    if (mounted) setState(() => _positionMs = target);
  }

  void _stamp(int index) {
    if (!_isCurrentSong) return;
    _setLines(replaceLrcLine(_lines, index, timeMs: _positionMs));
  }

  void _nudge(int index, int deltaMs) {
    _setLines(
        replaceLrcLine(_lines, index, timeMs: _lines[index].timeMs + deltaMs));
  }

  void _delete(int index) {
    _setLines(List.of(_lines)..removeAt(index));
  }

  Future<void> _editLine(int index) async {
    final line = _lines[index];
    final timeController = TextEditingController(text: _formatMs(line.timeMs));
    final textController = TextEditingController(text: line.text);
    String? error;
    final result = await showDialog<(int, String)>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(AppLocalizations.of(ctx)!.lrcEditLine),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: timeController,
                keyboardType: TextInputType.datetime,
                decoration: InputDecoration(
                    labelText: AppLocalizations.of(ctx)!.lrcTimeHint, errorText: error),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: textController,
                decoration: InputDecoration(labelText: AppLocalizations.of(ctx)!.lrcTextHint),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(ctx)!.cancel)),
            FilledButton(
              onPressed: () {
                final parsed = parseLrcTimestamp(timeController.text);
                if (parsed == null) {
                  setDialogState(() => error = AppLocalizations.of(ctx)!.lrcTimeInvalid);
                  return;
                }
                Navigator.pop(ctx, (parsed, textController.text.trim()));
              },
              child: Text(AppLocalizations.of(ctx)!.save),
            ),
          ],
        ),
      ),
    );
    timeController.dispose();
    textController.dispose();
    if (result == null || !mounted) return;
    _setLines(
        replaceLrcLine(_lines, index, timeMs: result.$1, text: result.$2));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await DBHelper.instance.setSyncedLyrics(
        widget.song.id,
        buildLrc(_lines),
        offsetMs: widget.savedOffsetMs,
      );
      PlayerService.instance.lyricsRevision.value++;
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(
                AppLocalizations.of(context)!.editLyricsSaveFailed(e.toString()))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _transport(ThemeData theme) {
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        child: Column(
          children: [
            if (!_isCurrentSong)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  AppLocalizations.of(context)!.lrcPlayToSync,
                  style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.replay_10),
                  tooltip: AppLocalizations.of(context)!.notificationRewind,
                  onPressed: _isCurrentSong ? () => _seekBy(-5000) : null,
                ),
                AnimatedBuilder(
                  animation: PlayerService.instance,
                  builder: (context, _) => IconButton.filledTonal(
                    icon: Icon(PlayerService.instance.player.playing
                        ? Icons.pause
                        : Icons.play_arrow),
                    tooltip: AppLocalizations.of(context)!.playerPlayPause,
                    onPressed: _isCurrentSong
                        ? () => PlayerService.instance.togglePlayPause()
                        : null,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.forward_10),
                  tooltip: AppLocalizations.of(context)!.notificationForward,
                  onPressed: _isCurrentSong ? () => _seekBy(5000) : null,
                ),
                const Spacer(),
                Text(
                  _formatMs(_positionMs),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(width: 8),
              ],
            ),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => _setLines(shiftLrc(_lines, -100)),
                  icon: const Icon(Icons.keyboard_double_arrow_left, size: 18),
                  label: Text(AppLocalizations.of(context)!.lrcShiftBack),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _setLines(shiftLrc(_lines, 100)),
                  icon: const Icon(Icons.keyboard_double_arrow_right, size: 18),
                  label: Text(AppLocalizations.of(context)!.lrcShiftForward),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final active = activeLrcIndex(_lines, _positionMs);
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.lrcEditor),
        actions: [
          IconButton(
              icon: const Icon(Icons.check),
              tooltip: l.save,
              onPressed: _saving ? null : _save),
        ],
      ),
      body: Column(
        children: [
          _transport(theme),
          Expanded(
            child: _lines.isEmpty
                ? Center(child: Text(AppLocalizations.of(context)!.lrcEmpty))
                : ListView.builder(
                    itemCount: _lines.length,
                    itemBuilder: (context, i) {
                      final line = _lines[i];
                      return ListTile(
                        selected: i == active,
                        selectedTileColor:
                            theme.colorScheme.primaryContainer.withValues(
                                alpha: 0.35),
                        dense: true,
                        leading: Text(
                          _formatMs(line.timeMs),
                          style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant),
                        ),
                        title: Text(line.text,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        onTap: () => _stamp(i),
                        trailing: PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert),
                          onSelected: (action) {
                            switch (action) {
                              case 'edit':
                                _editLine(i);
                              case 'nudgeBack':
                                _nudge(i, -100);
                              case 'nudgeForward':
                                _nudge(i, 100);
                              case 'delete':
                                _delete(i);
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                                value: 'edit',
                                child: Text(AppLocalizations.of(context)!.lrcEditLine)),
                            PopupMenuItem(
                                value: 'nudgeBack',
                                child: Text(AppLocalizations.of(context)!.lrcNudgeBack)),
                            PopupMenuItem(
                                value: 'nudgeForward',
                                child: Text(AppLocalizations.of(context)!.lrcNudgeForward)),
                            PopupMenuItem(
                                value: 'delete', child: Text(l.delete)),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
