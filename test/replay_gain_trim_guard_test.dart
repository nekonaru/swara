import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the ReplayGain trim lifecycle: a gain scan that finishes
// after a skip or a settings reload must not multiply the fresh trim,
// and a settings reload must reapply the gain it reset.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('stale replay gain scans are dropped by trim generation', () {
    final p = read('lib/services/player_service.dart');
    final apply = p.split('Future<void> _applyReplayGain')[1].split('/// Audio focus')[0];
    expect(apply.contains('final generation = _trimGenerationByPlayer[key]'), isTrue);
    expect(
      apply.contains('if ((_trimGenerationByPlayer[key] ?? 0) != generation) return;'),
      isTrue,
    );
    expect(apply.contains('identical(_songByPlayer[key], song)'), isTrue);

    final trim = p.split('void applyTrimToPlayer')[1].split('}')[0];
    expect(trim.contains('_bumpTrimGeneration(player)'), isTrue);
  });

  test('the gain cache is keyed by id and path together', () {
    final svc = read('lib/services/replay_gain_service.dart');
    expect(
      svc.contains('Map<int, (String, ReplayGainEntry)>'),
      isTrue,
    );
    expect(svc.contains(r'cached.$1 == song.filePath'), isTrue);
  });

  test('the replay gain toggle reloads the playing trim at once', () {
    final settings = read('lib/screens/settings_screen.dart');
    final toggle = settings
        .split('title: Text(l10n.replayGain)')[1]
        .split('title: Text(l10n.eqProfiles)')[0];
    expect(toggle.contains('refreshPlaybackSettings()'), isTrue);
  });

  test('settings reload reapplies replay gain after the trim reset', () {
    final p = read('lib/services/player_service.dart');
    final refresh = p
        .split('Future<void> refreshPlaybackSettings()')[1]
        .split('Map<int, Map<String, num>>')[0];
    expect(refresh.contains('_bumpTrimGeneration(_player)'), isTrue);
    expect(refresh.contains('_applyReplayGain(loadedPrimary, _player)'), isTrue);
    expect(refresh.contains('_applyReplayGain(loadedStandby, standby)'), isTrue);
  });
}
