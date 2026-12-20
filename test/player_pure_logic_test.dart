import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swara/services/player_service.dart';

// Behavior tests for the PlayerService logic that runs without an audio
// engine: A-B repeat validation, repeat mode cycling and empty queue safety.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() {
    PlayerService.instance.clearABRepeat();
    PlayerService.instance.cancelSleepTimer();
  });

  test('A-B repeat accepts only a valid forward segment', () {
    final player = PlayerService.instance;
    player.clearABRepeat();
    expect(player.hasABRepeat, isFalse);

    expect(
        player.setABRepeat(
            const Duration(seconds: 10), const Duration(seconds: 10)),
        isFalse,
        reason: 'an empty segment has nothing to loop');
    expect(
        player.setABRepeat(
            const Duration(seconds: 20), const Duration(seconds: 10)),
        isFalse,
        reason: 'B must come after A');
    expect(player.hasABRepeat, isFalse,
        reason: 'a rejected segment must not be half applied');

    expect(
        player.setABRepeat(
            const Duration(seconds: 5), const Duration(seconds: 15)),
        isTrue);
    expect(player.hasABRepeat, isTrue);
    expect(player.abRepeatA, const Duration(seconds: 5));
    expect(player.abRepeatB, const Duration(seconds: 15));

    player.clearABRepeat();
    expect(player.hasABRepeat, isFalse);
    expect(player.abRepeatA, isNull);
    expect(player.abRepeatB, isNull);
  });

  test('repeat mode cycles off, all, one and wraps', () {
    final player = PlayerService.instance;
    expect(player.repeatMode, SwaraRepeatMode.off);
    player.cycleRepeatMode();
    expect(player.repeatMode, SwaraRepeatMode.all);
    player.cycleRepeatMode();
    expect(player.repeatMode, SwaraRepeatMode.one);
    player.cycleRepeatMode();
    expect(player.repeatMode, SwaraRepeatMode.off);
  });

  test('queue slot helpers are null safe on an empty queue', () {
    final player = PlayerService.instance;
    expect(player.queue, isEmpty);
    expect(player.queueSlotIdAt(0), isNull);
    expect(player.queueSlotIdAt(-1), isNull);
    expect(player.queuePosForSlot(0), isNull);
  });
}
