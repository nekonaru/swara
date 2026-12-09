import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.3 tone effects (bass, spatial, reverb).
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('native tone effects attach, set and release', () {
    final kotlin = read(
        'android/app/src/main/kotlin/com/nikodwidharma/offline_music_player/SwaraAudioEffects.kt');
    for (final name in [
      'attachBassBoost',
      'setBassBoostStrength',
      'releaseBassBoost',
      'attachVirtualizer',
      'setVirtualizerStrength',
      'releaseVirtualizer',
      'attachReverb',
      'setReverbPreset',
      'releaseReverb',
    ]) {
      expect(kotlin.contains('"$name"'), isTrue, reason: '$name handler missing');
    }
    // Every effect must be released when the engine detaches.
    final detach = kotlin.substring(
        kotlin.indexOf('override fun onDetachedFromEngine'),
        kotlin.indexOf('override fun onMethodCall'));
    expect(detach.contains('releaseBassBoost()'), isTrue);
    expect(detach.contains('releaseVirtualizer()'), isTrue);
    expect(detach.contains('releaseReverb()'), isTrue);
  });

  test('the Dart bridge exposes the tone effects', () {
    final bridge = read('lib/services/audio_effects_service.dart');
    for (final name in ['attachBassBoost', 'attachVirtualizer', 'attachReverb']) {
      expect(bridge.contains(name), isTrue);
    }
    final service = read('lib/services/audio_enhancements_service.dart');
    expect(service.contains('tone_bass_v10'), isTrue);
    expect(service.contains('tone_virtualizer_v10'), isTrue);
    expect(service.contains('tone_reverb_v10'), isTrue);
    // Attach must be idempotent per session.
    expect(service.contains('if (_sessionId == sessionId) return;'), isTrue);
  });

  test('tone effects attach wherever the equalizer does', () {
    final player = read('lib/services/player_service.dart');
    final eq = RegExp(r'EqualizerService\.instance\.attach\(').allMatches(player).length;
    final tone =
        RegExp(r'AudioEnhancementsService\.instance\.attach\(').allMatches(player).length;
    expect(tone, greaterThanOrEqualTo(3));
    expect(tone, eq);
    expect(player.contains('AudioEnhancementsService.instance.release()'), isTrue);
    final main = read('lib/main.dart');
    expect(main.contains('AudioEnhancementsService.instance.load()'), isTrue);
  });

  test('the tone UI commits on release', () {
    final controls = read('lib/widgets/eq_controls.dart');
    expect(controls.contains('_toneSlider('), isTrue);
    expect(controls.contains('onChangeEnd'), isTrue);
    expect(controls.contains('eqToneEffects'), isTrue);
  });
}
