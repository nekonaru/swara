import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.0.0 feature release.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('v19 schema carries v8 tables', () {
    final db = read('lib/services/db_helper.dart');
    expect(db.contains('version: 20'), isTrue);
    for (final table in [
      'song_notes',
      'queue_presets',
      'artist_profiles',
      'metadata_history',
      'label_colors',
    ]) {
      expect(db.contains(table), isTrue, reason: table);
    }
    expect(db.contains('setLabelColor('), isTrue);
    expect(db.contains('getHourWeekdayMatrix('), isTrue);
  });

  test('notes, artist profiles and shuffle tuning are reachable', () {
    final options = read('lib/utils/song_options.dart');
    expect(options.contains('V8.songNotes'), isTrue);
    expect(options.contains('V8.artistProfile'), isTrue);
    final settings = read('lib/screens/settings_screen.dart');
    expect(settings.contains('setShuffleWeights('), isTrue);
    final player = read('lib/services/player_service.dart');
    expect(player.contains('artistOverride: _artistTrims[song.artist]'), isTrue);
  });

  test('player gains presets, karaoke and album sleep', () {
    final extras = read('lib/screens/v5_extras_screen.dart');
    expect(extras.contains('_saveQueuePreset'), isTrue);
    expect(extras.contains('_loadQueuePreset('), isTrue);
    expect(extras.contains('FilterChip('), isTrue);
    final player = read('lib/screens/player_screen.dart');
    expect(player.contains('_karaokeMode'), isTrue);
    expect(player.contains('_stampSyncedLine('), isTrue);
    final timer = read('lib/widgets/sleep_timer_sheet.dart');
    expect(timer.contains('_TimerMode.album'), isTrue);
    expect(timer.contains('_TimerMode.playlist'), isTrue);
  });

  test('icons and widget instances are native', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    expect(manifest.contains('.AliasWave'), isTrue);
    expect(manifest.contains('.AliasNote'), isTrue);
    final kt = read(
      'android/app/src/main/kotlin/com/nikodwidharma/offline_music_player/'
      'MainActivity.kt',
    );
    expect(kt.contains('swara/app_icon'), isTrue);
    expect(kt.contains('getWidgetIds'), isTrue);
    expect(kt.contains('setWidgetConfig'), isTrue);
    final extras = read('lib/screens/v5_extras_screen.dart');
    expect(extras.contains('AppIconPreference.load()'), isTrue);
    expect(extras.contains('quick_tile_action_v8'), isTrue);
  });

  test('tools, stats and voice cover v8 additions', () {
    final tools = read('lib/screens/v8_tools_screen.dart');
    expect(tools.contains('_batchRename'), isTrue);
    expect(tools.contains('swara_package.json'), isTrue);
    final insights = read('lib/screens/insights_screen.dart');
    expect(insights.contains('getHourWeekdayMatrix()'), isTrue);
    expect(insights.contains('_exportJson'), isTrue);
    final handler = read('lib/services/swara_audio_handler.dart');
    expect(handler.contains('playlistMatch'), isTrue);
    expect(handler.contains('folderMatch'), isTrue);
    final dup = read('lib/screens/duplicates_screen.dart');
    expect(dup.contains('lengthSync()'), isTrue);
    expect(tools.contains('item.\$3,\n                          title: item.\$1'), isTrue);
    expect(tools.contains('_searchNotes('), isTrue);
    final labelManager = read('lib/screens/label_manager_screen.dart');
    expect(labelManager.contains('getLabelColors()'), isTrue);
    final badges = read('lib/services/badges_service.dart');
    expect(badges.contains('getSongCount()'), isTrue);
    expect(badges.contains("query('songs', columns: ['id'])"), isFalse);
    expect(tools.contains('_missingSongIndices('), isTrue);
  });
}
