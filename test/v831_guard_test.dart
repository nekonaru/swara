import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.3.1 skip silence option.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('skip silence is persisted and re-applied per load', () {
    final player = read('lib/services/player_service.dart');
    expect(player.contains("_prefsSkipSilenceKey = 'skipSilence'"), isTrue);
    expect(player.contains('setSkipSilenceEnabled(_skipSilence)'), isTrue);
    // A new source resets the flag, so every load must re-apply it.
    final sync = player.substring(
        player.indexOf('Future<void> _syncSpeedPitch('),
        player.indexOf('/// Replace the queue entry'));
    expect(sync.contains('_applySkipSilence(target)'), isTrue);
  });

  test('the settings toggle reads the live value', () {
    final settings = read('lib/screens/settings_screen.dart');
    expect(settings.contains('PlayerService.instance.skipSilence'), isTrue);
    expect(settings.contains('PlayerService.instance.setSkipSilence(v)'), isTrue);
  });
}
