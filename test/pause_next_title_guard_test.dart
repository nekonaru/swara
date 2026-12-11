import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards the pause + next stale title. next() while paused reloads through
// _playCurrent, which used to await just_audio's play(). That future completes
// only when playback pauses or ends, so the rest of the load (bookkeeping, the
// position listener and notifyListeners) was deferred for the whole song while
// the next song audibly played.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('a load never awaits the play future that ends with the song', () {
    final player = read('lib/services/player_service.dart');
    final load = player.substring(
        player.indexOf('Future<void> _playCurrent() async {'),
        player.indexOf('Future<void> togglePlayPause() async {'));
    expect(load.contains('await _player.play()'), isFalse,
        reason: 'play() completes on pause or end, so awaiting it froze the UI '
            'title and the position listener for the whole song');
    expect(load.contains('unawaited(_player.play().catchError'), isTrue,
        reason: 'play errors must still reach lastError and the UI');
    // The final notify must not sit behind the play future.
    final play = load.indexOf('_player.play()');
    final notify = load.lastIndexOf('notifyListeners();');
    expect(play >= 0 && notify > play, isTrue);
  });

  test('resuming never awaits the play future either', () {
    final player = read('lib/services/player_service.dart');
    final resume = player.substring(
        player.indexOf('Future<void> togglePlayPause() async {'),
        player.indexOf('/// Cancel an in flight manual pause fade.'));
    expect(resume.contains('await target.play()'), isFalse,
        reason: 'the resume path skipped the EQ attach, the position listener '
            'and the watchdog while it waited for the song to end');
    expect(resume.contains('unawaited(target.play()'), isTrue);
  });

  test('the crossfade fade loop never waits on the incoming play future', () {
    final player = read('lib/services/player_service.dart');
    final fade = player.substring(
        player.indexOf('Future<void> _startCrossfadeToNext() async {'),
        player.indexOf('/// True while a crossfade is running'));
    expect(fade.contains('await incoming.play()'), isFalse,
        reason: 'the fade loop after it could never run');
    expect(fade.contains('unawaited(incoming.play()'), isTrue);
    // A failed play must still abort into the restore path.
    expect(fade.contains('throw incomingPlayError!'), isTrue);
    // Three abort points: after the zero duration cut, inside the loop, and
    // after the loop before the outgoing player is paused for the flip. A
    // failure landing after the last loop check would otherwise flip to a
    // silent incoming player.
    expect('throw incomingPlayError!'.allMatches(fade).length, 3);
    expect(fade.lastIndexOf('throw incomingPlayError!'),
        lessThan(fade.indexOf('outgoing.pause()')));
  });

  test('stopping the standby pauses the non audible player after a flip',
      () {
    final player = read('lib/services/player_service.dart');
    final stop = player.substring(
        player.indexOf('void _stopStandbyPlayer() {'),
        player.indexOf('int? get pendingCrossfadePosition'));
    // After one completed fade the audible player IS _crossfadePlayer and
    // the standby is _player. Selecting the standby unconditionally from
    // _crossfadePlayer paused the music and left the real standby fading
    // in faintly after an abort.
    expect(stop.contains('_usingCrossfadePlayer ? _player : _crossfadePlayer'),
        isTrue);
    expect(stop.contains('final standby = _crossfadePlayer;'), isFalse);
    expect(stop.indexOf('final standby'), lessThan(stop.indexOf('.pause()')));
  });
}
