import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v5.1.2 player layout and native correctness patch.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('player uses one horizontal icon row and keeps the queue reachable', () {
    final player = read('lib/screens/player_screen.dart');
    // Fixed-size icon buttons with tooltips, no laid-out text labels:
    // labelled controls inside a Wrap stacked vertically on phones.
    expect(player.contains('class PlayerSecondaryControls extends'), isTrue);
    expect(player.contains('width: 48'), isTrue);
    expect(player.contains('height: 48'), isTrue);
    expect(player.contains('Widget _labelledControl('), isFalse);
    expect(player.contains('Icons.queue_music_outlined'), isTrue);
    expect(player.contains('AppLocalizations.of(context)!.more'), isTrue);
    expect(player.contains('Future<void> _showMoreSheet('), isTrue);
    // The secondary row is one Row, and stays reactive to the player
    // state it renders.
    final secondary = player
        .split('Widget _buildSecondaryRow(')[1]
        .split('String _fmt(Duration d)')[0];
    expect(secondary.contains('PlayerSecondaryControls('), isTrue);
    expect(secondary.contains('Wrap('), isFalse);
    expect(secondary.contains('ListenableBuilder('), isTrue);
    expect(secondary.contains('ActionChip('), isFalse);
  });

  test('multi-select bar wraps instead of clipping', () {
    final lib = read('lib/screens/library_screen.dart');
    final bar = lib
        .split('Widget _buildMultiSelectBar(')[1]
        .split('Widget _buildSortHeader(')[0];
    expect(bar.contains('child: Wrap('), isTrue);
    expect(bar.contains('const Spacer()'), isFalse);
    expect(lib.contains('AppLocalizations.of(context)!.trashConfirm(l.librarySelectedCount('), isTrue);
  });

  test('widget queue length accepts every value in range', () {
    final service = read('lib/services/extra_features_service.dart');
    expect(service.contains('return value.clamp(3, 8);'), isTrue);
    expect(
        service.contains('await prefs.setInt(_queueKey, length.clamp(3, 8));'),
        isTrue);
  });

  test('trash survives rescan and labels survive backup', () {
    final db = read('lib/services/db_helper.dart');
    expect(db.contains('Future<Set<String>> getTrashedPaths()'), isTrue);
    final scanner = read('lib/services/library_scanner.dart');
    expect(scanner.contains('getTrashedPaths()'), isTrue);
    final backup = read('lib/services/backup_service.dart');
    expect(backup.contains("'label': labelById[song.id] ?? ''"), isTrue);
    expect(
        backup.contains(
            'final labelById = await DBHelper.instance.getSongLabels();'),
        isTrue);
    expect(
        backup.contains(
            'final localLabels = await DBHelper.instance.getSongLabels();'),
        isTrue);
    expect(backup.contains("(localLabels[localId] ?? '').isEmpty"), isTrue);
    final history = read('lib/screens/player_screen.dart');
    expect(history.contains('ListenableBuilder('), isTrue);
  });

  test('lyrics stamping and Auto browse respect their scope', () {
    final lyrics = read('lib/screens/edit_lyrics_screen.dart');
    expect(lyrics.contains('LrcEditorScreen('), isTrue);
    // The stamp guard lives in the editor now: never stamp a line with
    // another song's playhead.
    final editor = read('lib/screens/lrc_editor_screen.dart');
    expect(editor.contains('currentSong?.id == widget.song.id'), isTrue);
    final catalog = read('lib/services/swara_browse_catalog.dart');
    expect(catalog.contains('excludedFolders: excluded'), isTrue);
    final search = read('lib/screens/search_screen.dart');
    expect(search.contains('Text(AppLocalizations.of(context)!.all,'), isTrue);
  });
}
