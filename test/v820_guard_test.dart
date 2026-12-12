import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.2 native and performance pass.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('sleep timer mode chips are Wrap-safe', () {
    final sheet = read('lib/widgets/sleep_timer_sheet.dart');
    final selectorStart = sheet.indexOf('// Mode selector');
    expect(selectorStart, greaterThan(-1));
    final wrapStart = sheet.indexOf('Wrap(', selectorStart);
    expect(wrapStart, greaterThan(-1));
    final wrapEnd = sheet.indexOf('if (_mode ==', wrapStart);
    expect(wrapEnd, greaterThan(wrapStart));
    final body = sheet.substring(wrapStart, wrapEnd);
    // Expanded under a Wrap throws at layout in release builds.
    expect(body.contains('Expanded('), isFalse);
    expect(body.contains('ChoiceChip('), isTrue);
  });

  test('audio focus is owned by the service', () {
    final player = read('lib/services/player_service.dart');
    // just_audio must stay out of interruption handling (no double pause).
    expect(player.contains('AudioPlayer(handleInterruptions: false)'), isTrue);
    expect(player.contains('interruptionEventStream'), isTrue);
    // A permanent loss must never set the resume flag.
    expect(player.contains('AudioInterruptionType.unknown'), isTrue);
  });

  test('art cache eviction is throttled and single flight', () {
    final art = read('lib/services/art_cache_service.dart');
    expect(art.contains('_scheduleEnforceCap'), isTrue);
    expect(art.contains('_trackedBytes'), isTrue);
    // The old unconditional pass after every download must not return.
    expect(art.contains('await _enforceCap(dir);'), isFalse);
  });

  test('hot database paths are indexed and batched', () {
    final db = read('lib/services/db_helper.dart');
    expect(db.contains('idx_playlist_songs_song'), isTrue);
    // upsertSong must never use REPLACE: it deletes the colliding row.
    final upsertStart = db.indexOf('Future<void> upsertSong(');
    expect(upsertStart, greaterThan(-1));
    final rest = db.substring(upsertStart);
    final nextMethod = rest.indexOf('\n  Future<', 1);
    final upsert = nextMethod == -1 ? rest : rest.substring(0, nextMethod);
    expect(upsert.contains('conflictAlgorithm: ConflictAlgorithm.replace'),
        isFalse);
  });

  test('player streams are cached per audible player', () {
    final mini = read('lib/widgets/mini_player.dart');
    expect(mini.contains('_refreshStreams'), isTrue);
    final screen = read('lib/screens/player_screen.dart');
    expect(screen.contains('_refreshStreamCache'), isTrue);
  });

  test('lyric highlight does not rebuild the scaffold', () {
    final screen = read('lib/screens/player_screen.dart');
    expect(screen.contains('ValueNotifier<int> _lrcIndex'), isTrue);
    expect(screen.contains('ValueListenableBuilder<int>'), isTrue);
    // The old per-line setState on the whole screen must not return.
    expect(screen.contains('setState(() => _lrcIndex ='), isFalse);
  });
}
