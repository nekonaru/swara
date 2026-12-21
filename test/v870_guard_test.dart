import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.7.0 update round. One test per feature.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('per-song position stays wired into the player and settings', () {
    // The storage side is behavior-tested in song_position_test.dart, and
    // resumePositionMs in playback_settings_test.dart. What is left is the
    // wiring: the player must use all three calls and the toggle must exist.
    final player = read('lib/services/player_service.dart');
    expect(player.contains('getSongPosition'), isTrue);
    expect(player.contains('saveSongPosition'), isTrue);
    expect(player.contains('clearSongPosition'), isTrue);
    expect(player.contains('resumePositionMs('), isTrue);
    final settings = read('lib/screens/settings_screen.dart');
    expect(settings.contains('setRememberPosition'), isTrue);
  });

  test('the notification offers rewind and forward, clamped to the track', () {
    final handler = read('lib/services/swara_audio_handler.dart');
    expect(handler.contains('MediaAction.rewind'), isTrue);
    expect(handler.contains('MediaAction.fastForward'), isTrue);
    expect(handler.contains('Future<void> rewind()'), isTrue);
    expect(handler.contains('Future<void> fastForward()'), isTrue);
    // The relative seek must clamp at both ends.
    final seek = handler.substring(
        handler.indexOf('Future<void> _seekBy('),
        handler.indexOf('Future<dynamic> customAction('));
    expect(seek.contains('Duration.zero'), isTrue);
    expect(seek.contains('target > duration'), isTrue);
    // Ordering invariant: both clamps must run before the seek is issued.
    // Presence alone would pass with the seek moved above the clamps.
    final lowClamp = seek.indexOf('if (target < Duration.zero)');
    final highClamp = seek.indexOf('if (duration != null && target > duration)');
    final issuedSeek = seek.indexOf('seekFromExternal(target)');
    expect(lowClamp >= 0 && highClamp > lowClamp && issuedSeek > highClamp,
        isTrue,
        reason: 'clamp low, then high, then seek, in that order');
    // Compact indices must point at prev/play/next inside the full layout.
    expect(handler.contains('const [2, 3, 4]'), isTrue);
  });

  test('EQ profiles stay wired into track start and the controls', () {
    // Resolution precedence and storage are behavior-tested in
    // eq_preset_test.dart and eq_profile_storage_test.dart. What is left is
    // the wiring: the player fires the hook on both play paths, main connects
    // it to the service, and the controls edit profiles.
    final player = read('lib/services/player_service.dart');
    expect(player.contains('onTrackStarted'), isTrue);
    expect(player.contains('_fireTrackStarted(song)'), isTrue);
    expect(player.contains('_fireTrackStarted(nextSong)'), isTrue);
    final service = read('lib/services/eq_profile_service.dart');
    expect(service.contains('resolveEqProfile'), isTrue);
    expect(service.contains('applyToken'), isTrue);
    final main = read('lib/main.dart');
    expect(main.contains('onTrackStarted ='), isTrue);
    expect(main.contains('EqProfileService.instance.applyForSong'), isTrue);
    final controls = read('lib/widgets/eq_controls.dart');
    expect(controls.contains('setProfile('), isTrue);
    expect(controls.contains('removeProfile('), isTrue);
    // Profiles travel with the backup payload.
    final backup = read('lib/services/backup_service.dart');
    expect(backup.contains("'eqProfiles'"), isTrue);
    expect(backup.contains("v8Raw['eqProfiles']"), isTrue);
  });

  test('ReplayGain is scanned once, cached, and applied to the trim', () {
    final db = read('lib/services/db_helper.dart');
    expect(db.contains('replay_gain'), isTrue);
    final service = read('lib/services/replay_gain_service.dart');
    expect(service.contains('findReplayGainInBytes'), isTrue);
    expect(service.contains('saveReplayGain'), isTrue);
    final player = read('lib/services/player_service.dart');
    expect(player.contains('_applyReplayGain(song, _player)'), isTrue);
    expect(player.contains('_applyReplayGain(nextSong, incoming)'), isTrue);
    expect(player.contains('replayGainMultiplier'), isTrue);
    final settings = read('lib/screens/settings_screen.dart');
    expect(settings.contains('ReplayGainService.instance.setEnabled'), isTrue);
  });

  test('the LRC editor is visual: transport, stamp, nudge, shift, save', () {
    final screen = read('lib/screens/lrc_editor_screen.dart');
    expect(screen.contains('Timer.periodic'), isTrue);
    expect(screen.contains('_stamp('), isTrue);
    expect(screen.contains('_nudge('), isTrue);
    expect(screen.contains('shiftLrc('), isTrue);
    expect(screen.contains('buildLrc('), isTrue);
    expect(screen.contains('activeLrcIndex('), isTrue);
    expect(screen.contains('setSyncedLyrics'), isTrue);
    // The old bottom sheet is gone: the entry button pushes the new screen.
    final lyrics = read('lib/screens/edit_lyrics_screen.dart');
    expect(lyrics.contains('LrcEditorScreen('), isTrue);
    expect(lyrics.contains('showModalBottomSheet<bool>'), isFalse);
  });

  test('Swara Wrapped aggregates a year from the listening history', () {
    final db = read('lib/services/db_helper_history.dart');
    expect(db.contains('getWrappedSummary'), isTrue);
    expect(db.contains('getListeningYears'), isTrue);
    // Year bounds are bound parameters, never interpolated into the SQL.
    expect(db.contains('le.timestamp >= ? AND le.timestamp < ?'), isTrue);
    expect(db.contains("final start = '\$year-01-01';"), isTrue);
    expect(db.contains('[start, end]'), isTrue);
    final screen = read('lib/screens/wrapped_screen.dart');
    expect(screen.contains('getWrappedSummary'), isTrue);
    expect(screen.contains('ChoiceChip'), isTrue);
    expect(screen.contains('LinearProgressIndicator'), isTrue);
    // A slower year must not overwrite a newer selection.
    expect(screen.contains('year != _selected'), isTrue);
    final insights = read('lib/screens/insights_screen.dart');
    expect(insights.contains('WrappedScreen()'), isTrue);
  });

  test('backups can be encrypted and stay importable either way', () {
    final crypto = read('lib/utils/backup_crypto.dart');
    expect(crypto.contains('GCMBlockCipher'), isTrue);
    expect(crypto.contains('PBKDF2KeyDerivator'), isTrue);
    expect(crypto.contains('Random.secure()'), isTrue);
    final backup = read('lib/services/backup_service.dart');
    expect(backup.contains('_decryptEntry'), isTrue);
    expect(backup.contains('isEncryptedBackup'), isTrue);
    expect(backup.contains('_encryptBackupEntry'), isTrue);
    final settings = read('lib/screens/settings_screen.dart');
    expect(settings.contains('BackupPasswordWrong'), isTrue);
    expect(settings.contains('BackupPasswordRequired'), isTrue);
  });

  test('the widget shows progress and toggles the favorite', () {
    final main = read('lib/main.dart');
    expect(main.contains("'durationMs': durationMs"), isTrue);
    expect(main.contains("'favorite': favorite"), isTrue);
    expect(main.contains('swara.widget.FAVORITE'), isTrue);
    expect(main.contains('toggleCurrentFavorite'), isTrue);
    // The snapshot bar is refreshed while playing instead of every tick.
    expect(main.contains('widgetProgressRefresh'), isTrue);
    final provider = read('android/app/src/main/kotlin/com/nikodwidharma/'
        'offline_music_player/SwaraWidgetProvider.kt');
    expect(provider.contains('setProgressBar'), isTrue);
    expect(provider.contains('KEY_DURATION'), isTrue);
    expect(provider.contains('KEY_FAVORITE'), isTrue);
    expect(provider.contains('ACTION_FAVORITE'), isTrue);
    final layout =
        read('android/app/src/main/res/layout/swara_widget.xml');
    expect(layout.contains('widget_progress'), isTrue);
    expect(layout.contains('widget_favorite'), isTrue);
  });

  test('smart collections evaluate their rule on open', () {
    final db = read('lib/services/db_helper.dart');
    expect(db.contains('smart_collections'), isTrue);
    expect(db.contains('getSmartCollections'), isTrue);
    expect(db.contains('deleteSmartCollection'), isTrue);
    final screen = read('lib/screens/collections_screen.dart');
    expect(screen.contains('_createSmartCollection'), isTrue);
    expect(screen.contains('SmartCollectionScreen('), isTrue);
    final viewer = read('lib/screens/smart_collection_screen.dart');
    expect(viewer.contains('SmartPlaylistService.instance.evaluate'), isTrue);
    expect(viewer.contains('setQueueAndPlay'), isTrue);
    // Order of the evaluated ids must survive the id lookup.
    expect(viewer.contains('byId[id]'), isTrue);
  });

  test('every favorite surface shares one toggle path', () {
    final player = read('lib/services/player_service.dart');
    expect(player.contains('Future<bool> toggleCurrentFavorite()'), isTrue);
    final handler = read('lib/services/swara_audio_handler.dart');
    expect(handler.contains('toggleCurrentFavorite'), isTrue);
    // No second copy of the DB write in the handler.
    expect(handler.contains('setFavorite(song.id'), isFalse);
    final main = read('lib/main.dart');
    final widgetAction = main.substring(
        main.indexOf("case 'swara.widget.FAVORITE':"),
        main.indexOf("case 'swara.widget.OPEN_QUEUE':"));
    expect(widgetAction.contains('toggleCurrentFavorite'), isTrue);
    expect(widgetAction.contains('setFavorite'), isFalse);
    // The service flip must also reach the library provider, or the
    // version-gated favorites cache keeps the pre-flip state until the
    // next reload. main wires the service hook to the provider patch.
    expect(player.contains('onFavoriteChanged'), isTrue);
    expect(player.contains('hook(song.id, next)'), isTrue);
    expect(main.contains('onFavoriteChanged = (songId, isFavorite)'), isTrue);
    expect(main.contains('applyFavoriteChange(songId, isFavorite)'), isTrue);
    final provider = read('lib/providers/library_provider.dart');
    final apply = provider.substring(
        provider.indexOf('void applyFavoriteChange('),
        provider.indexOf('/// Set favorites for many songs at once'));
    expect(apply.contains('_setFavoriteInMemory(songId, value)'), isTrue);
    expect(apply.contains('_bumpVersionKeepingIdIndex()'), isTrue);
    expect(apply.contains('notifyListeners()'), isTrue);
    expect(apply.contains('setFavorite(song.id'), isFalse,
        reason: 'the provider patch must not write the DB a second time');
  });
}
