import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the player control redesign. The removed buttons and the moved
// actions are the part that is easy to lose silently in a later refactor, so
// each one is pinned here.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('the transport is previous, a larger centered play/pause, next', () {
    final player = read('lib/screens/player_screen.dart');
    final transport = player.substring(
        player.indexOf('Widget _buildTransportRow('),
        player.indexOf('Widget _buildSecondaryRow('));
    expect(transport.contains('Icons.skip_previous'), isTrue);
    expect(transport.contains('Icons.skip_next'), isTrue);
    // The play/pause is a filled tonal circle and visibly the largest button.
    expect(transport.contains('IconButton.filledTonal('), isTrue);
    expect(transport.contains('width: 72'), isTrue);
    expect(transport.contains('height: 72'), isTrue);
    expect(transport.contains('iconSize: 40'), isTrue);
    expect('iconSize: 32'.allMatches(transport).length, 2,
        reason: 'previous and next stay smaller than play/pause');
    // Order: previous before play/pause before next.
    final prev = transport.indexOf('Icons.skip_previous');
    final play = transport.indexOf('IconButton.filledTonal(');
    final next = transport.indexOf('Icons.skip_next');
    expect(prev < play && play < next, isTrue);
  });

  test('the 10 second skips left the player but stay in the notification', () {
    final player = read('lib/screens/player_screen.dart');
    expect(player.contains('Icons.replay_10'), isFalse);
    expect(player.contains('Icons.forward_10'), isFalse);
    final handler = read('lib/services/swara_audio_handler.dart');
    expect(handler.contains('MediaAction.rewind'), isTrue);
    expect(handler.contains('MediaAction.fastForward'), isTrue);
  });

  test('the secondary row is one horizontal row with every toggle', () {
    final player = read('lib/screens/player_screen.dart');
    final secondary = player.substring(
        player.indexOf('Widget _buildSecondaryRow('),
        player.indexOf('String _fmt(Duration d)'));
    // One Row of fixed-size icon buttons, never a Wrap: a Wrap (or a
    // per-control text label) is what stacked the controls vertically
    // on a normal phone width.
    expect(secondary.contains('PlayerSecondaryControls('), isTrue);
    expect(secondary.contains('Wrap('), isFalse,
        reason: 'the secondary controls must stay on one horizontal line');
    final controls = player
        .substring(player.indexOf('class PlayerSecondaryControls extends'));
    expect(controls.contains('child: Row('), isTrue);
    expect(controls.contains('Wrap('), isFalse);
    expect(controls.contains('width: 48'), isTrue,
        reason: 'fixed compact size keeps five buttons on one line');
    expect(controls.contains('height: 48'), isTrue);
    for (final action in [
      'toggleShuffle',
      'cycleRepeatMode',
      'toggleFavorite',
      '_pickSleepTimer',
      'QueueScreen',
    ]) {
      expect(secondary.contains(action), isTrue, reason: '$action is missing');
    }
  });

  test('every action removed from the rows is reachable from More', () {
    final player = read('lib/screens/player_screen.dart');
    final more = player.substring(
        player.indexOf('Future<void> _showMoreSheet('),
        player.indexOf('Future<void> _openPlaybackSettings('));
    for (final action in [
      'pickPlaylist',
      '_openBookmarks',
      '_pickPlaybackSpeed',
      '_openPlaybackSettings',
      '_openEqualizer',
      '_showABRepeatDialog',
      'showSongDetails',
      '_showSessionHistory',
    ]) {
      expect(more.contains(action), isTrue,
          reason: '$action became unreachable after the redesign');
    }
    // The More entry itself lives in the top bar, so the sheet stays one tap
    // away without taking a slot in the control rows.
    expect(player.contains('tooltip: AppLocalizations.of(context)!.more'), isTrue);
  });

  test('every IconButton keeps a tooltip', () {
    final player = read('lib/screens/player_screen.dart');
    var index = player.indexOf('IconButton(');
    var checked = 0;
    while (index >= 0) {
      checked++;
      final next = player.indexOf('IconButton(', index + 1);
      final chunk = player.substring(index, next < 0 ? player.length : next);
      expect(chunk.contains('tooltip:'), isTrue,
          reason: 'an IconButton without a tooltip at byte $index');
      index = next;
    }
    expect(checked, greaterThan(5));
  });
}
