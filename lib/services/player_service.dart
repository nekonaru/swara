import 'dart:async';
import 'dart:math';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'extra_features_service.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:just_audio/just_audio.dart';
import 'package:swara/providers/language_provider.dart';
import '../models/song.dart';
import 'db_helper.dart';
import 'audio_enhancements_service.dart';
import 'equalizer_service.dart';
import 'loudness_service.dart';
import 'replay_gain_service.dart';
import 'smart_playlist_service.dart';
import 'package:swara/utils/playback_settings.dart';
import 'package:swara/utils/replay_gain.dart';

enum SwaraRepeatMode { off, all, one }

// Decision returned by _onNaturalTrackEnd after applying sleep logic.
enum _TrackEndDecision { stop, repeatOne, advance }

class PlayerService extends ChangeNotifier {
  PlayerService._();
  static final PlayerService instance = PlayerService._();

  // Per-player volume trim factors, keyed by AudioPlayer identity. Crossfade
  // can have two players with different gains, so the factor must not be
  // global. Every volume write goes through _setVol, keeping all fade curves
  // intact while the trim multiplies the final level.
  final Map<int, double> _trimByPlayer = <int, double>{};
  // Bumped on every trim reset (new track load or settings reload). A
  // ReplayGain scan that finishes after its reset must not multiply the
  // fresh trim: the gain belongs to the previous load.
  final Map<int, int> _trimGenerationByPlayer = <int, int>{};
  // Which song is loaded into each player. A settings reload must re-resolve
  // the trim for both players, not copy the current song's value onto the
  // standby player that is still holding the next song.
  final Map<int, Song> _songByPlayer = <int, Song>{};

  Future<void> _setVol(AudioPlayer player, double base) =>
      player.setVolume((base * (_trimByPlayer[player.hashCode] ?? 1.0)).clamp(0.0, 1.0));

  Future<void> refreshPlaybackSettings() async {
    try {
      final songs = await DBHelper.instance.getAllSongPlaybackSettings();
      final folders = await DBHelper.instance.getAllFolderPlaybackSettings();
      final artists = await DBHelper.instance.getAllArtistProfiles();
      _songTrims = songs;
      _folderTrims = folders;
      _artistTrims = artists;
      _settingsCache.clear();
      final primarySong = _songByPlayer[_player.hashCode] ??
          currentSong ??
          (_queue.isNotEmpty ? _queue.first : null) ??
          Song(id: 0, filePath: '', title: '', artist: '', album: '');
      _trimByPlayer[_player.hashCode] =
          settingsFor(primarySong).volumeMultiplier;
      _bumpTrimGeneration(_player);
      final standby = _crossfadePlayer;
      Song? standbySong;
      if (standby != null) {
        standbySong =
            _songByPlayer[standby.hashCode] ?? currentSong ?? primarySong;
        _trimByPlayer[standby.hashCode] =
            settingsFor(standbySong).volumeMultiplier;
        _bumpTrimGeneration(standby);
      }
      // The reset above drops any ReplayGain factor the loaded songs were
      // carrying. Reapply it for the songs actually loaded in each player
      // before the volume below reads the trim, or a settings edit would
      // silently cancel ReplayGain until the next track.
      final loadedPrimary = _songByPlayer[_player.hashCode];
      if (loadedPrimary != null) {
        await _applyReplayGain(loadedPrimary, _player);
      }
      if (standby != null) {
        final loadedStandby = _songByPlayer[standby.hashCode];
        if (loadedStandby != null) {
          await _applyReplayGain(loadedStandby, standby);
        }
      }
      // Apply the new trim to the audible player immediately, keeping fade
      // state intact by routing through the normal volume chain.
      unawaited(_vol(() => _setVol(_activePlayer, 1)));
      notifyListeners();
    } catch (e) {
      debugPrint('Playback settings reload failed: $e');
    }
  }

  Map<int, Map<String, num>> _songTrims = const {};
  Map<String, Map<String, num>> _folderTrims = const {};
  Map<String, Map<String, num>> _artistTrims = const {};

  /// Resolve the effective settings for [song].
  EffectivePlaybackSettings settingsFor(Song song) =>
      EffectivePlaybackSettings.resolve(
        songOverride: _songTrims[song.id],
        folderOverride: _folderTrims[EffectivePlaybackSettings.folderOf(song.filePath)],
        artistOverride: _artistTrims[song.artist],
        durationMs: song.durationMs,
      );

  /// App-level hook fired when a song becomes the loaded track, so features
  /// outside the player (EQ profiles) can react without the player knowing
  /// them. Errors are logged, never thrown into the playback path.
  void Function(Song song)? onTrackStarted;

  /// App-level hook fired after a favorite flip made through this service
  /// (notification action or home widget) has been persisted, so the
  /// library provider can patch its in-memory row and bump its version
  /// exactly like its own toggle does. Without it the favorites list
  /// kept serving the pre-flip cache until the next library reload.
  void Function(int songId, bool isFavorite)? onFavoriteChanged;

  void _fireTrackStarted(Song song) {
    final hook = onTrackStarted;
    if (hook == null) return;
    try {
      hook(song);
    } catch (e) {
      debugPrint('Track started hook failed: $e');
    }
  }

  void _bumpTrimGeneration(AudioPlayer player) {
    final key = player.hashCode;
    _trimGenerationByPlayer[key] = (_trimGenerationByPlayer[key] ?? 0) + 1;
  }

  /// Apply the trim for the track loaded into [player], if any.
  void applyTrimToPlayer(AudioPlayer player, Song song) {
    _songByPlayer[player.hashCode] = song;
    _trimByPlayer[player.hashCode] = settingsFor(song).volumeMultiplier;
    _bumpTrimGeneration(player);
  }

  /// Pull the loaded track down by its ReplayGain tag, when enabled.
  ///
  /// Attenuation only: the volume trim is capped at 1.0, so a positive gain
  /// is left to the native loudness enhancer instead of pretending to boost.
  /// Must run after [applyTrimToPlayer]: it multiplies the freshly resolved
  /// trim, so it can never accumulate across songs on one player.
  Future<void> _applyReplayGain(Song song, AudioPlayer target) async {
    if (!ReplayGainService.instance.enabled) return;
    final key = target.hashCode;
    final generation = _trimGenerationByPlayer[key] ?? 0;
    final gainDb = await ReplayGainService.instance.gainFor(song);
    if (gainDb == null || gainDb >= 0) return;
    // A skip or settings reload during the scan reset the trim for this
    // player. Multiplying now would stack this song's gain onto the next
    // song (or apply it twice on a repeat of the same song).
    if ((_trimGenerationByPlayer[key] ?? 0) != generation) return;
    if (!identical(_songByPlayer[key], song)) return;
    _trimByPlayer[key] =
        (_trimByPlayer[key] ?? 1.0) * replayGainMultiplier(gainDb);
  }

  /// Audio focus and route changes are handled ONCE, on the main isolate.
  // just_audio's default handling would pause silently (no state notify, no
  // saved position) while our native receiver also toggled, so the two raced.
  final AudioPlayer _player = AudioPlayer(handleInterruptions: false);
  // Second player for crossfade, created lazily only when crossfade is
  // actually used, so idle playback never pays its memory cost.
  AudioPlayer? _crossfadePlayer;
  bool _usingCrossfadePlayer = false;

  // _queue: the original song list (source order, never changed by shuffle)
  List<Song> _queue = [];
  // _playOrder: the actual playback order (holds indices into _queue).
  // When shuffle is off: [0,1,2,...]. When shuffle is on: shuffled once,
  // kept stable across next/previous.
  List<int> _playOrder = [];
  int _posInOrder = 0;

  bool _shuffle = false;
  SwaraRepeatMode _repeatMode = SwaraRepeatMode.off;
  // A-B repeat state. When both are non null, playback loops the segment
  // from _abRepeatA to _abRepeatB. Null means the feature is off.
  // Reset on every track change. Independent of crossfade, sleep and speed.
  Duration? _abRepeatA;
  Duration? _abRepeatB;
  // Tolerance for the B trigger, so a coarse position tick still loops.
  static const Duration abRepeatTolerance = Duration(milliseconds: 200);
  bool crossfadeEnabled = false;
  // Overlap between songs. 0 means no overlap (direct switch), max 12.
  static const int crossfadeMinSeconds = 0;
  static const int crossfadeMaxSeconds = 12;
  static const int crossfadeDefaultSeconds = 3;
  static const String _prefsCrossfadeSecondsKey = 'crossfadeSeconds';
  static const String _prefsCrossfadeEnabledKey = 'crossfadeEnabled';
  Duration crossfadeDuration = const Duration(seconds: 3);

  // Smart shuffle preference, persisted with the same pattern as the
  // crossfade seconds key.
  static const String _prefsSmartShuffleKey = 'smartShuffle';
  static const String _prefsFairShuffleKey = 'fairShuffleV6';
  bool _smartShuffle = false;
  bool _fairShuffle = false;

  // Playback speed and pitch. Both are clamped to 0.5..2.0 and re-applied on
  // every track change, so the values survive song switches and crossfades.
  static const double speedMin = 0.5;
  static const double speedMax = 2.0;
  static const double pitchMin = 0.5;
  static const double pitchMax = 2.0;
  // Persisted with the same pattern as the crossfade seconds key, so the
  // chosen rate survives an app restart instead of resetting to 1.0.
  static const String _prefsSpeedKey = 'playbackSpeed';
  static const String _prefsPitchKey = 'playbackPitch';
  static const String _prefsSkipSilenceKey = 'skipSilence';
  // Android-only (just_audio): jump over silent stretches.
  bool _skipSilence = false;
  bool get skipSilence => _skipSilence;

  // Remember where each song stopped and resume it there on the next play.
  // On by default; turning it off also drops the stored positions.
  static const String _prefsRememberPositionKey = 'rememberSongPosition';
  bool _rememberPosition = true;
  // Song whose stored position was just cleared on natural completion, so a
  // repeat-one reload of the same song starts at zero despite the async delete.
  int? _skipRestoreSongId;
  bool get rememberPosition => _rememberPosition;

  Future<void> setRememberPosition(bool value) async {
    _rememberPosition = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsRememberPositionKey, value);
    } catch (e) {
      debugPrint('Remember position save failed: $e');
    }
    if (!value) {
      unawaited(DBHelper.instance.clearAllSongPositions());
    }
    notifyListeners();
  }

  Future<void> setSkipSilence(bool value) async {
    _skipSilence = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsSkipSilenceKey, value);
    } catch (e) {
      debugPrint('Skip silence save failed: $e');
    }
    await _applySkipSilence(_player);
    final standby = _crossfadePlayer;
    if (standby != null) await _applySkipSilence(standby);
    notifyListeners();
  }

  Future<void> _applySkipSilence(AudioPlayer target) async {
    try {
      await target.setSkipSilenceEnabled(_skipSilence);
    } catch (e) {
      // Not every platform or device supports it; playback is unaffected.
      debugPrint('Skip silence unavailable: $e');
    }
  }
  // Resume playback state, so a cold start can restore paused at the same
  // minute:second the user left the app at. The queue is stored as the play
  // order song ids, which covers shuffle order as well.
  static const String _prefsResumeQueueKey = 'resume_queue_ids';
  static const String _prefsResumeOriginalQueueKey =
      'resume_queue_original_ids';
  static const String _prefsResumeIndexKey = 'resume_pos_in_order';
  static const String _prefsResumePositionMsKey = 'resume_position_ms';
  static const String _prefsResumeSongIdKey = 'resume_current_song_id';
  static const String _prefsResumeShuffleKey = 'resume_shuffle';
  static const String _prefsResumeRepeatKey = 'resume_repeat_mode';
  // Player setup choices, persisted independently of the resume slice.
  static const String _prefsShuffleKey = 'shuffle';
  static const String _prefsRepeatModeKey = 'repeatMode';
  bool _resumeRestored = false;
  // While true, position events never trigger crossfade or track end.
  // Set during a cold-start resume so a saved position near the end of a
  // song never starts the next song on its own while the app is paused.
  bool _suspendAutoActions = false;
  // Offset (millis) the cold-start restore seeked to; null once playback
  // starts. Used so the home widget can show the restored position even
  // before the platform re-emits a position event.
  int? _restoredPositionMs;
  Timer? _resumeSaveTimer;
  // Memo of the serialized queue so the 5s resume-save tick does not join
  // thousands of ids into a string on every tick.
  int _resumeSavedQueueVersion = -1;
  String? _resumeQueueKeyCache;
  String? _resumeOriginalQueueKeyCache;
  static const Duration _resumeSaveInterval = Duration(seconds: 5);
  double _speed = 1.0;
  double _pitch = 1.0;
  // Minimum gap between two real platform speed/pitch calls. A slider drag
  // fires dozens of events per second, each one a platform channel round
  // trip and a full screen rebuild, so the apply is throttled here and the
  // final value is always applied by the trailing call.
  static const Duration speedPitchThrottleInterval =
      Duration(milliseconds: 120);
  DateTime? _lastSpeedPitchApply;
  Timer? _speedPitchApplyTimer;
  // Prefs writes are deferred the same way, so a drag never touches disk
  // more than once.
  static const Duration speedPitchPersistDelay = Duration(milliseconds: 400);
  Timer? _speedPitchPersistTimer;

  // In-memory smart shuffle statistics. Play counts come from the listening
  // history table and the last played stamp is kept locally, updated whenever
  // a song starts. They are only read while the queue order is built, so no
  // database call is ever added to the playback path.
  Map<int, int> _playCounts = const {};
  final Map<int, DateTime> _lastPlayTimes = {};

  // Overlap length in whole seconds, clamped to the allowed range.
  int get crossfadeSeconds => crossfadeDuration.inSeconds;

  // Public version counter for queue/order mutations. Incremented on every
  // queue or order change so UI can detect stale snapshots.
  int queueVersion = 0;
  int _playGeneration = 0;

  Timer? _sleepTimer;
  DateTime? sleepTimerEndTime;

  // Daily sleep schedule. Persisted separately from a running sleep timer, so
  // the schedule survives a restart while the countdown stays in memory only.
  static const String _prefsSleepScheduleEnabledKey = 'sleepScheduleEnabled';
  static const String _prefsSleepScheduleHourKey = 'sleepScheduleHour';
  static const String _prefsSleepScheduleMinuteKey = 'sleepScheduleMinute';
  static const int sleepScheduleDefaultHour = 22;
  static const int sleepScheduleDefaultMinute = 0;
  // How often the schedule clock is polled, and how long the automatic
  // session lasts once it fires.
  static const Duration sleepScheduleTickInterval = Duration(seconds: 30);
  static const Duration sleepScheduleDuration = Duration(minutes: 30);
  bool _sleepScheduleEnabled = false;
  int _sleepScheduleHour = sleepScheduleDefaultHour;
  int _sleepScheduleMinute = sleepScheduleDefaultMinute;
  Timer? _sleepScheduleTicker;
  // Day stamp (yyyy-mm-dd) of the last day the schedule already fired, so a
  // schedule never triggers twice on the same day.
  String? _sleepScheduleFiredDay;
  int? sleepSongsRemaining;
  bool _finishCurrentSongOnSleep = false;
  bool _pendingSleepStop = false;
  // Sleep fade out state. When a time based timer expires in direct stop
  // mode, volume fades to 0 over [sleepFadeDuration] instead of pausing
  // at once. Generation guards against overlapping fades.
  bool _sleepFadeActive = false;
  int _sleepFadeGeneration = 0;
  static const Duration sleepFadeDuration = Duration(seconds: 30);
  // Manual pause/resume fade state. Short 300ms ramp used only around
  // togglePlayPause, separate from the 30s sleep fade and crossfade.
  // Generation guards against overlapping fades when toggle is pressed
  // mid fade. Only the audible player is faded, never the standby one.
  int _pauseFadeGeneration = 0;
  bool _pauseFadeOutActive = false;
  static const Duration pauseFadeDuration = Duration(milliseconds: 300);
  static const int pauseFadeSteps = 4;
  // Serializes every volume and pause operation (fades, cancels,
  // restores). Overlapping fades used to interleave setVolume calls,
  // leaving the player stuck quiet. Chained ops run strictly in call
  // order and the chain never breaks (errors are logged, not rethrown).
  Future<void> _volumeChain = Future<void>.value();

  Future<void> _vol(Future<void>? Function() op) {
    final next = _volumeChain.then((_) async {
      try {
        await op();
      } catch (e) {
        debugPrint('Volume op failed: $e');
      }
    });
    _volumeChain = next;
    return next;
  }
  String? lastError;

  DateTime? _playStartedAt;
  int _accumulatedListenedMs = 0;

  StreamSubscription? _positionSub;
  StreamSubscription? _playerStateSub;
  StreamSubscription? _crossfadeStateSub;
  // Effect session broadcast listeners, one per player. Attached on every
  // init so playing reflects playback state for external effect apps.
  StreamSubscription? _effectStateSub;
  StreamSubscription? _effectCrossfadeSub;
  // Crossfade generation guards overlapping fades. Incremented on every
  // start and every cancel. A fade loop captures its own generation and
  // aborts when the global value no longer matches. _crossfadeActiveGeneration
  // tracks the in flight fade for the current song (-1 means idle) so the
  // position trigger fires only once per song without a bool flag.
  int _crossfadeGeneration = 0;
  int _crossfadeActiveGeneration = -1;
  // Bumped at each audible-player swap (repeat-one crossfades keep the same
  // song id), so widgets watching the song id alone can re-key their streams.
  int _playbackFlipCount = 0;

  int get playbackFlipCount => _playbackFlipCount;
  bool _disposed = false;
  // Set on every load, cleared only when a new track actually starts. The
  // just_audio completed event and the position watchdog both call
  // [_handleCompletionOnce], which drops every signal after the first for
  // the same load, so auto advance can never fire twice, and can never be
  // missed either when the reused player fails to emit completed again.
  // True while the user drags the seek slider. A-B loops and crossfade
  // triggers must not yank the playhead back mid-drag.
  bool _userSeeking = false;

  void setUserSeeking(bool value) => _userSeeking = value;

  /// Seek requested by an external client (notification or Android Auto).
  /// Route through here so the A-B/crossfade trigger is suppressed for the
  /// jump and the new position is persisted immediately, not on the next
  /// five second tick that a process kill can interrupt.
  Future<void> seekFromExternal(Duration position) async {
    if (_disposed) return;
    // An in-app slider drag may be in flight. Restore its guard instead of
    // clearing it, or crossfade and A-B ticks resume mid-drag.
    final wasSeeking = _userSeeking;
    setUserSeeking(true);
    try {
      await _activePlayer.seek(position);
    } catch (e) {
      debugPrint('External seek failed: $e');
    } finally {
      setUserSeeking(wasSeeking);
    }
    _restoredPositionMs = null;
    unawaited(_saveResumeState());
    notifyListeners();
  }

  bool _completionHandled = false;

  // Serializes subscribe and unsubscribe, the same way _volumeChain and
  // _resumeSaveChain do. Both await the old subscription's cancel, so an
  // overlapping pair could resume out of order: the unsubscribe continuation
  // would clear the field after a newer subscribe stored its listener,
  // leaving that listener running with no reference left to cancel it.
  Future<void> _positionSubChain = Future<void>.value();

  /// Subscribe to the active player position stream for crossfade triggers.
  /// Cancels any previous subscription first so only one stays active.
  Future<void> _subscribePosition() {
    final next = _positionSubChain.then((_) async {
      if (_disposed) return;
      await _positionSub?.cancel();
      _positionSub = null;
      if (_disposed) return;
      _positionSub = _activePlayer.positionStream.listen(_onPosition);
    });
    _positionSubChain = next.catchError((Object e) {
      debugPrint('Position subscribe failed: $e');
    });
    return next;
  }

  /// Stop listening to position updates to save battery while paused.
  Future<void> _unsubscribePosition() {
    final next = _positionSubChain.then((_) async {
      await _positionSub?.cancel();
      _positionSub = null;
    });
    _positionSubChain = next.catchError((Object e) {
      debugPrint('Position unsubscribe failed: $e');
    });
    return next;
  }

  /// Serialized entry point: several callers fire this without awaiting, so
  /// two writes could interleave at awaits and the older one could finish
  /// last with a stale index. Chaining makes the newest call win.
  Future<void> _saveResumeState() {
    final next = _resumeSaveChain.then((_) => _saveResumeStateNow());
    _resumeSaveChain = next.catchError((Object _) {});
    return next;
  }

  Future<void> _resumeSaveChain = Future<void>.value();
  // Last value written per preference key, so a 5 second tick rewrites only
  // what actually changed instead of ten platform writes.
  final Map<String, Object> _resumeMemo = <String, Object>{};

  Future<void> _putChanged(
      SharedPreferences prefs, String key, Object value) async {
    if (_resumeMemo.containsKey(key) && _resumeMemo[key] == value) return;
    _resumeMemo[key] = value;
    if (value is String) {
      await prefs.setString(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    } else if (value is bool) {
      await prefs.setBool(key, value);
    }
  }

  /// Write the current queue, index, position and repeat mode so a cold
  /// start can resume paused at the same minute:second. Cheap enough to call
  /// often; the 5 second timer plus explicit calls on pause and track change
  /// keep the stored state fresh.
  Future<void> _saveResumeStateNow() async {
    if (_playOrder.isEmpty || _queue.isEmpty) return;
    try {
      final idx = _posInOrder.clamp(0, _playOrder.length - 1);
      // The queue can be huge; persist it only when it changed since the
      // last write to avoid hammering the preferences file on every 5s tick.
      final String queueKey;
      final String originalQueueKey;
      if (_resumeQueueKeyCache != null &&
          _resumeOriginalQueueKeyCache != null &&
          _resumeSavedQueueVersion == queueVersion) {
        queueKey = _resumeQueueKeyCache!;
        originalQueueKey = _resumeOriginalQueueKeyCache!;
      } else {
        queueKey = <int>[
          for (final i in _playOrder) _queue[i].id,
        ].join(',');
        originalQueueKey = <int>[
          for (final song in _queue) song.id,
        ].join(',');
        _resumeQueueKeyCache = queueKey;
        _resumeOriginalQueueKeyCache = originalQueueKey;
        _resumeSavedQueueVersion = queueVersion;
      }
      final prefs = await SharedPreferences.getInstance();
      await _putChanged(prefs, _prefsResumeQueueKey, queueKey);
      await _putChanged(prefs, _prefsResumeOriginalQueueKey, originalQueueKey);
      await _putChanged(prefs, _prefsResumeIndexKey, idx);
      // Save the song id alongside its index so a library change that drops
      // one song before it does not shift the resume position by one.
      final currentId = _queue[_playOrder[idx]].id;
      await _putChanged(prefs, _prefsResumeSongIdKey, currentId);
      await _putChanged(prefs, _prefsResumePositionMsKey,
          _activePlayer.position.inMilliseconds);
      await _putChanged(prefs, _prefsResumeShuffleKey, _shuffle);
      await _putChanged(prefs, _prefsResumeRepeatKey, _repeatMode.index);
      await _putChanged(prefs, 'resume_ab_a_ms',
          '${_abRepeatA?.inMilliseconds ?? ''}');
      await _putChanged(
          prefs, 'resume_ab_b_ms', '${_abRepeatB?.inMilliseconds ?? ''}');
      await _putChanged(prefs, 'resume_sleep_end',
          sleepTimerEndTime?.toIso8601String() ?? '');
      await _putChanged(
          prefs, 'resume_sleep_songs', sleepSongsRemaining ?? 0);
      await _putChanged(
          prefs, 'resume_sleep_finish_song', _finishCurrentSongOnSleep);
      await _putChanged(prefs, 'resume_sleep_pending_stop', _pendingSleepStop);
      // Per-song position for the track currently loaded. The resume slice
      // above only covers the current session; this one survives queue moves.
      if (_rememberPosition) {
        final song = currentSong;
        final ms = _activePlayer.position.inMilliseconds;
        if (song != null && ms > 0) {
          unawaited(DBHelper.instance.saveSongPosition(song.id, ms));
        }
      }
    } catch (e) {
      debugPrint('Failed to persist resume state: $e');
    }
  }

  /// Public entry used by the app lifecycle observer so backgrounding the
  /// app persists the playback position immediately.
  Future<void> saveResumeStateNow() => _saveResumeState();

  /// Rebuild the queue from the stored song ids, load the same file paused,
  /// and seek to the stored position. The user sees the song they were
  /// listening to and decides when to continue; nothing plays on its own.
  Future<void> _restoreResumeState() async {
    if (_resumeRestored) return;
    _resumeRestored = true;
    // The restore runs unawaited from init. If the user starts a song while it
    // is still loading, every later write here would fight the user's own
    // play: the queue, the source file and the position belong to them now.
    final playGen = _playGeneration;
    bool stillOurs() => playGen == _playGeneration && !_disposed;
    try {
      final prefs = await SharedPreferences.getInstance();
      List<int> parseIds(String? value) => <int>[
            for (final token in (value ?? '').split(','))
              if (int.tryParse(token) != null) int.parse(token),
          ];
      final ids = parseIds(prefs.getString(_prefsResumeQueueKey));
      final originalIds =
          parseIds(prefs.getString(_prefsResumeOriginalQueueKey));
      if (ids.isEmpty) return;
      // The paused track must never trigger anything on its own while we
      // rebuild the session; set the guards BEFORE the restore writes the
      // source, or a near-end restored track could fire crossfade / A-B /
      // auto-advance on its own.
      _completionHandled = true;
      _suspendAutoActions = true;
      final songs = await DBHelper.instance.getSongsByIds(ids);
      if (!stillOurs()) return;
      if (songs.isEmpty) return;
      // Rebuild both orders: _queue follows the saved original order, while
      // _playOrder follows the saved playback order. Older resumes have no
      // original-order key and fall back to treating playback order as the
      // queue order.
      final byId = <int, Song>{for (final song in songs) song.id: song};
      final playCounts = <int, int>{};
      for (final id in ids) {
        playCounts[id] = (playCounts[id] ?? 0) + 1;
      }
      final restoredQueue = <Song>[];
      final originalOccurrences = <int, List<int>>{};
      final includedOriginal = <int, int>{};
      for (final id in originalIds) {
        final included = includedOriginal[id] ?? 0;
        if (included >= (playCounts[id] ?? 0)) continue;
        final song = byId[id];
        if (song == null) continue;
        (originalOccurrences[id] ??= <int>[]).add(restoredQueue.length);
        restoredQueue.add(song);
        includedOriginal[id] = included + 1;
      }
      final restoredPlayOrder = <int>[];
      final usedOccurrences = <int, int>{};
      for (final id in ids) {
        final song = byId[id];
        if (song == null) continue;
        final used = usedOccurrences[id] ?? 0;
        final occurrences = originalOccurrences[id];
        if (occurrences != null && used < occurrences.length) {
          restoredPlayOrder.add(occurrences[used]);
        } else {
          final queueIndex = restoredQueue.length;
          restoredQueue.add(song);
          (originalOccurrences[id] ??= <int>[]).add(queueIndex);
          restoredPlayOrder.add(queueIndex);
        }
        usedOccurrences[id] = used + 1;
      }
      if (restoredQueue.isEmpty || restoredPlayOrder.isEmpty) return;
      _queue = restoredQueue;
      _playOrder = restoredPlayOrder;
      // Shuffle and repeat come from their own persistent keys (loaded in
      // init), not from the resume slice, so the settings the user changed
      // survive a cold start even when there is no restore data.
      // Prefer the stored song id to locate the position inside the restored
      // playback order; the raw index breaks when a song was deleted or moved.
      final storedSongId = prefs.getInt(_prefsResumeSongIdKey);
      final restoredIndex = storedSongId == null
          ? -1
          : _playOrder.indexWhere(
              (queueIndex) => _queue[queueIndex].id == storedSongId);
      _posInOrder = restoredIndex >= 0
          ? restoredIndex
          : (prefs.getInt(_prefsResumeIndexKey) ?? 0)
              .clamp(0, _playOrder.length - 1);
      queueVersion++;
      final initialSong = currentSong;
      if (initialSong == null) return;
      var song = initialSong;
      var restorePositionApplies = true;
      while (true) {
        try {
          await _player.setFilePath(song.filePath);
          break;
        } catch (e) {
          debugPrint('Restore song unavailable, skipping it: $e');
          if (!stillOurs()) return;
          final nextIndex = _posInOrder + 1;
          if (nextIndex >= _playOrder.length) {
            // Keep the rebuilt queue. One missing file must not erase the
            // whole restored session; the user can skip or remove it.
            _restoredPositionMs = null;
            _suspendAutoActions = false;
            _completionHandled = false;
            lastError =
                lookupAppLocalizations(LanguageProvider.instance.locale)
                    .coreRestoreFailed;
            queueVersion++;
            notifyListeners();
            return;
          }
          restorePositionApplies = false;
          _posInOrder = nextIndex;
          final nextSong = currentSong;
          if (nextSong == null) return;
          song = nextSong;
        }
      }
      if (!stillOurs()) return;
      // The resume slice rebuilt the queue, so resolve the restored song's
      // trim now instead of relying on the empty-queue bootstrap.
      await refreshPlaybackSettings();
      if (!stillOurs()) return;
      applyTrimToPlayer(_player, song);
      await _applyReplayGain(song, _player);
      if (!stillOurs()) return;
      unawaited(_vol(() => _setVol(_player, 1)));
      final savedMs = restorePositionApplies
          ? (prefs.getInt(_prefsResumePositionMsKey) ?? 0)
          : 0;
      final durMs = song.durationMs;
      final position = savedMs <= 0
          ? Duration.zero
          : (durMs > 0 && savedMs >= durMs)
              ? Duration.zero
              : Duration(milliseconds: savedMs);
      await _player.seek(position);
      if (!stillOurs()) return;
      // Expose the restored offset so the widget can display it before the
      // platform re-emits a position event; cleared on the first real play.
      _restoredPositionMs = position.inMilliseconds;
      // The restored song must not trigger anything on its own while paused,
      // and its half-finished position must not be handed to the crossfade
      // trigger on the next position event.
      _completionHandled = true;
      _suspendAutoActions = true;
      _syncSpeedPitch(_player).catchError((Object e) {
        debugPrint('Resume speed/pitch sync failed: $e');
      });
      // A-B and sleep settings travel with the resume session. Re-arm after
      // the guards are set so neither can advance playback by itself.
      final aMs = int.tryParse(prefs.getString('resume_ab_a_ms') ?? '');
      final bMs = int.tryParse(prefs.getString('resume_ab_b_ms') ?? '');
      if (aMs != null && bMs != null && bMs > aMs) {
        setABRepeat(Duration(milliseconds: aMs), Duration(milliseconds: bMs));
      }
      final sleepEnd = DateTime.tryParse(prefs.getString('resume_sleep_end') ?? '');
      if (sleepEnd != null && sleepEnd.isAfter(DateTime.now())) {
        setSleepTimer(
          sleepEnd.difference(DateTime.now()),
          finishCurrentSong:
              prefs.getBool('resume_sleep_finish_song') ?? false,
        );
      } else {
        final sleepSongs = prefs.getInt('resume_sleep_songs') ?? 0;
        if (sleepSongs > 0) {
          setSleepTimerBySongs(sleepSongs);
        } else if (prefs.getBool('resume_sleep_pending_stop') ?? false) {
          // The timer fired while the app was closed and was waiting for the
          // current song to finish. Keep that decision across the restart.
          _pendingSleepStop = true;
        }
      }
    } catch (e) {
      debugPrint('Failed to restore resume state: $e');
      // A failure after the user took over must not roll back their session.
      if (!stillOurs()) return;
      // Roll the phantom session back: an unplayable restored file must not
      // leave a mini player with no source behind it.
      _queue = const <Song>[];
      _playOrder = const <int>[];
      _posInOrder = 0;
      _restoredPositionMs = null;
      _suspendAutoActions = false;
      _completionHandled = false;
      queueVersion++;
      lastError = lookupAppLocalizations(LanguageProvider.instance.locale)
          .coreRestoreFailed;
      notifyListeners();
    }
  }

  /// Broadcast the audio effect session for [player] with [playing] as the
  /// current state. Fire and forget; failures are logged, never thrown.
  /// Deduplicated per player: seeks and similar re-emissions that keep the
  /// same playing flag do not re-broadcast the session, so Wavelet-class
  /// receivers are not spammed with OPEN/CLOSE duplicates.
  final Map<int, bool> _lastEffectEmit = <int, bool>{};

  void _emitEffectSession(AudioPlayer player, bool playing) {
    final sessionId = player.androidAudioSessionId;
    if (sessionId == null) return;
    final key = player.hashCode;
    if (_lastEffectEmit[key] == playing) return;
    _lastEffectEmit[key] = playing;
    if (playing) {
      unawaited(EqualizerService.instance
          .openSystemAudioEffectSession(sessionId));
    } else {
      unawaited(EqualizerService.instance
          .closeSystemAudioEffectSession(sessionId));
    }
  }

  /// Headset unplugged or bluetooth route lost: pause like the user asked
  /// instead of blasting the speakers. togglePlayPause fades the volume
  /// out, which is the same audible behavior as a manual pause.
  /// Force a pause even while a manual pause fade is running. Notification,
  /// headset and Assistant pause/stop must never be swallowed by the fade's
  /// cancel branch (which is only for a second toggle-tap).
  Future<void> pausePlayback() async {
    if (_disposed) return;
    // Settle the listening clock here too, or the paused gap would be
    // counted as listening time by the next track change's log.
    _logListening();
    // Restore both players' volumes and abort any fade before forcing pause.
    _cancelPauseFade();
    if (isCrossfadeActive) _abortCrossfadeForQueueEdit();
    if (_sleepFadeActive) _cancelSleepFadeOut();
    _cancelCrossfade();
    await _vol(() => _activePlayer.pause());
    await _unsubscribePosition();
    unawaited(_saveResumeState());
    notifyListeners();
  }

  /// Force pause for an external audio-focus/noisy event. The native
  /// receiver is the single owner of route changes, so this is the only
  /// pause path used for them.
  void _onBecomingNoisy() {
    unawaited(pausePlayback());
  }

  // Audio focus. just_audio's interruption handling is off (see _player), so
  // the app responds to focus changes itself, with the same semantics:
  // pause on a call or another media app, duck for short prompts, and resume
  // only after a transient pause. A permanent loss never resumes.
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  bool _resumeAfterInterruption = false;
  bool _interruptionDucked = false;

  Future<void> _listenForAudioFocus() async {
    await _interruptionSub?.cancel();
    try {
      final session = await AudioSession.instance;
      _interruptionSub =
          session.interruptionEventStream.listen(_onInterruption);
    } catch (e) {
      debugPrint('Audio focus listener failed: $e');
    }
  }

  void _onInterruption(AudioInterruptionEvent event) {
    if (_disposed) return;
    if (event.begin) {
      switch (event.type) {
        case AudioInterruptionType.duck:
          if (!player.playing) return;
          // A fade in flight owns both players' volumes. Abort it first so
          // its next step cannot overwrite the duck level.
          if (isCrossfadeActive) _abortCrossfadeForQueueEdit();
          _interruptionDucked = true;
          unawaited(_vol(() => _setVol(_activePlayer, 0.3)));
        case AudioInterruptionType.pause:
          // Transient, for example a phone call: resume when it ends.
          _resumeAfterInterruption = player.playing;
          unawaited(pausePlayback());
        case AudioInterruptionType.unknown:
          // Permanent: another app owns playback now, never fight it.
          _resumeAfterInterruption = false;
          unawaited(pausePlayback());
      }
    } else {
      if (_interruptionDucked) {
        _interruptionDucked = false;
        unawaited(_vol(() => _setVol(_activePlayer, 1)));
      }
      if (_resumeAfterInterruption) {
        _resumeAfterInterruption = false;
        // The user may have resumed by hand during the interruption: never
        // toggle into a pause in that case.
        if (!player.playing) unawaited(togglePlayPause());
      }
    }
  }

  /// The player that is CURRENTLY audible (switches each time a crossfade finishes)
  AudioPlayer get _activePlayer {
    final crossfade = _crossfadePlayer;
    if (_usingCrossfadePlayer && crossfade != null) return crossfade;
    return _player;
  }

  /// Incremented whenever lyrics change outside the player screen so an open
  /// Now Playing view reloads the stored text and its saved timing offset.
  final ValueNotifier<int> lyricsRevision = ValueNotifier<int>(0);

  /// Public, context-free notification for external MediaSession actions.
  void syncUiState() => notifyListeners();

  /// Flip the favorite flag of the current song, persist it and refresh every
  /// surface (app UI, notification, widget) through one notify.
  ///
  /// Shared by the notification action, the widget star and the in-app
  /// controls, so the three can never diverge on what a favorite is.
  /// Returns the new favorite state, or null when there is no current song
  /// or the write failed. Callers can tell failure apart from turning the
  /// favorite off.
  Future<bool?> toggleCurrentFavorite() async {
    final song = currentSong;
    if (song == null) return null;
    final next = !song.isFavorite;
    try {
      await DBHelper.instance.setFavorite(song.id, next);
    } catch (e) {
      debugPrint('Favorite toggle failed: $e');
      return null;
    }
    song.isFavorite = next;
    // Queue copies (and the current object via the forced notify) must show
    // the new state at once.
    syncQueueSong(song);
    // Let the library provider patch its own row too: the DB write above
    // is shared, but its version-gated caches only move when it patches
    // and bumps. A hook failure must not turn a persisted flip into a
    // reported failure.
    final hook = onFavoriteChanged;
    if (hook != null) {
      try {
        hook(song.id, next);
      } catch (e) {
        debugPrint('Favorite changed hook failed: $e');
      }
    }
    syncUiState();
    return next;
  }

  /// Public view of the audible player for UI stream subscriptions: during a
  /// crossfade the primary player is paused, so binding progress/state to it
  /// would freeze the mini player and lyrics.
  AudioPlayer get activePlayer => _activePlayer;

  /// The "standby" player used to fade in the next song. Creates the
  /// crossfade player on first real use so normal playback stays light.
  AudioPlayer get _fadeTargetPlayer {
    if (_usingCrossfadePlayer) return _player;
    return _ensureCrossfadePlayer();
  }

  /// Create the crossfade player on demand and attach its completion
  /// listener. Copies the current speed and pitch so the fade in starts in
  /// sync with the audible player.
  AudioPlayer _ensureCrossfadePlayer() {
    final existing = _crossfadePlayer;
    if (existing != null) return existing;
    final created = AudioPlayer(handleInterruptions: false);
    _crossfadePlayer = created;
    _syncSpeedPitch(created).catchError((Object e) {
      debugPrint('Crossfade speed/pitch sync failed: $e');
    });
    _crossfadeStateSub?.cancel();
    _crossfadeStateSub = created.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed &&
          _usingCrossfadePlayer &&
          _crossfadeActiveGeneration == -1) {
        _handleCompletionOnce();
      }
    });
    _effectCrossfadeSub?.cancel();
    _effectCrossfadeSub = created.playerStateStream.listen((state) {
      _emitEffectSession(created, state.playing);
    });
    return created;
  }

  /// Release the standby crossfade player and drop the reference so it
  /// holds no audio resources. Skipped while it is the audible player;
  /// that case is released on the next track change instead.
  void _releaseCrossfadePlayer() {
    if (_usingCrossfadePlayer) return;
    _crossfadeStateSub?.cancel();
    _crossfadeStateSub = null;
    // The effect session listener belongs to this player too. Leaving it
    // attached keeps a callback alive on a disposed player.
    _effectCrossfadeSub?.cancel();
    _effectCrossfadeSub = null;
    final standby = _crossfadePlayer;
    _crossfadePlayer = null;
    if (standby != null) {
      _trimByPlayer.remove(standby.hashCode);
      _trimGenerationByPlayer.remove(standby.hashCode);
      _songByPlayer.remove(standby.hashCode);
      _lastEffectEmit.remove(standby.hashCode);
    }
    standby?.dispose().catchError((Object e) {
      debugPrint('Crossfade dispose failed: $e');
    });
  }

  /// Copy the current speed and pitch onto [target]. Used on every track load
  /// so a song never starts at the default rate while another one is fast.
  Future<void> _syncSpeedPitch(AudioPlayer target) async {
    await target.setSpeed(_speed);
    await target.setPitch(_pitch);
    // Re-applied per load: a new source resets the skip-silence flag.
    await _applySkipSilence(target);
  }

  /// Replace the queue entry for [source] with a rebuilt Song (for example
  /// after a real file rename changed its immutable filePath).
  void replaceQueueSong(Song source) {
    for (var i = 0; i < _queue.length; i++) {
      if (_queue[i].id != source.id) continue;
      // The rebuilt song may come from a lazy list path with no lyrics
      // loaded. Keep what the queue entry already has in that case.
      source.lyrics ??= _queue[i].lyrics;
      _queue[i] = source;
      queueVersion++;
      notifyListeners();
      return;
    }
  }

  /// O(1) song lookup in play order. Avoid materializing the whole queue on
  /// notification ticks and widget state pushes.
  Song? songAtOrderIndex(int index) {
    if (index < 0 || index >= _playOrder.length) return null;
    return _queue[_playOrder[index]];
  }

  /// Title of the next entry in play order, or null at the end of the queue.
  /// The widget uses this as a lightweight "up next" hint.
  String? get nextTitle {
    if (_posInOrder < 0 || _posInOrder + 1 >= _playOrder.length) return null;
    return _queue[_playOrder[_posInOrder + 1]].title;
  }

  AudioPlayer get player => _activePlayer;

  Song? get currentSong {
    if (_playOrder.isEmpty || _posInOrder < 0 || _posInOrder >= _playOrder.length) return null;
    return _queue[_playOrder[_posInOrder]];
  }

  bool get isShuffle => _shuffle;
  SwaraRepeatMode get repeatMode => _repeatMode;
  /// Songs played in this process, newest last. Only session scoped: nothing
  /// is written to disk and nothing is deleted automatically.
  final List<Song> _sessionHistory = <Song>[];

  List<Song> get sessionHistory => List<Song>.unmodifiable(_sessionHistory);

  void _recordHistory(Song song) {
    if (_sessionHistory.isNotEmpty && _sessionHistory.last.id == song.id) {
      return;
    }
    _sessionHistory.add(song);
    if (_sessionHistory.length > 100) _sessionHistory.removeAt(0);
  }

  void clearSessionHistory() {
    _sessionHistory.clear();
    notifyListeners();
  }

  /// Replay a song from session history without discarding the current queue.
  Future<void> playSongAgain(Song song) async {
    final pos = _playOrder.indexWhere((i) => _queue[i].id == song.id);
    if (pos >= 0) {
      await playAtQueueIndex(pos);
      return;
    }
    await addToQueueEnd(song);
    await playAtQueueIndex(_playOrder.length - 1);
  }

  /// Incremented once for every A-B loop seek. Consumers can ignore exactly
  /// the position event caused by that seek without guessing from position.
  int abLoopSeekSerial = 0;

  Duration? get abRepeatA => _abRepeatA;
  Duration? get abRepeatB => _abRepeatB;
  bool get hasABRepeat => _abRepeatA != null && _abRepeatB != null;

  /// Copy the mutable song fields of [source] onto every queued copy with
  /// the same id. The queue snapshots its songs at insertion time by object
  /// reference, but the reference usually came from the library list anyway.
  /// Some screens (history, playlist detail) hand in fresh DB rows, so a
  /// copy kept by the queue would drift from the library row otherwise.
  void syncQueueSong(Song source) {
    var changed = false;
    for (var i = 0; i < _queue.length; i++) {
      final row = _queue[i];
      if (row.id != source.id || identical(row, source)) continue;
      if (row.title != source.title) changed = true;
      if (row.artist != source.artist) changed = true;
      if (row.album != source.album) changed = true;
      if (row.genre != source.genre) changed = true;
      if (row.region != source.region) changed = true;
      if (row.albumArtPath != source.albumArtPath) changed = true;
      if (row.albumArtUrl != source.albumArtUrl) changed = true;
      // Null lyrics mean "not loaded", so they never count as a change and
      // never overwrite the queue copy.
      if (source.lyrics != null && row.lyrics != source.lyrics) changed = true;
      if (row.durationMs != source.durationMs) changed = true;
      if (row.isFavorite != source.isFavorite) changed = true;
      if (row.addedAt != source.addedAt) changed = true;
      if (row.metadataScanned != source.metadataScanned) changed = true;
      if (row.rating != source.rating) changed = true;
      row.title = source.title;
      row.artist = source.artist;
      row.album = source.album;
      row.genre = source.genre;
      row.region = source.region;
      row.albumArtPath = source.albumArtPath;
      row.albumArtUrl = source.albumArtUrl;
      if (source.lyrics != null) row.lyrics = source.lyrics;
      row.durationMs = source.durationMs;
      row.isFavorite = source.isFavorite;
      row.addedAt = source.addedAt;
      row.metadataScanned = source.metadataScanned;
      row.rating = source.rating;
    }
    if (changed) {
      queueVersion++;
      notifyListeners();
    }
  }

  /// Queue in the actual playback order (used by the Queue page)
  List<Song> get queue => _playOrder.map((i) => _queue[i]).toList();
  int get currentIndex => _posInOrder;

  Future<void> loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(_prefsCrossfadeSecondsKey);
      if (saved != null) {
        final clamped =
            saved.clamp(crossfadeMinSeconds, crossfadeMaxSeconds);
        crossfadeDuration = Duration(seconds: clamped);
      }
      crossfadeEnabled = prefs.getBool(_prefsCrossfadeEnabledKey) ?? false;
      // Smart shuffle is a plain bool flag, same persistence pattern.
      _smartShuffle = prefs.getBool(_prefsSmartShuffleKey) ?? false;
      _fairShuffle = prefs.getBool(_prefsFairShuffleKey) ?? false;
      _rarityWeight = prefs.getDouble('shuffle_rarity_v8') ?? 1;
      _freshnessWeight = prefs.getDouble('shuffle_freshness_v8') ?? 1;
      // Daily sleep schedule: enabled flag plus a 24h hour/minute pair.
      _sleepScheduleEnabled =
          prefs.getBool(_prefsSleepScheduleEnabledKey) ?? false;
      final hour = prefs.getInt(_prefsSleepScheduleHourKey);
      final minute = prefs.getInt(_prefsSleepScheduleMinuteKey);
      if (hour != null && hour >= 0 && hour <= 23) _sleepScheduleHour = hour;
      if (minute != null && minute >= 0 && minute <= 59) {
        _sleepScheduleMinute = minute;
      }
      // Playback speed and pitch. Clamped on read as well, so a corrupted or
      // out of range stored value can never produce an unplayable rate.
      final savedSpeed = prefs.getDouble(_prefsSpeedKey);
      if (savedSpeed != null && savedSpeed.isFinite) {
        _speed = savedSpeed.clamp(speedMin, speedMax).toDouble();
      }
      final savedPitch = prefs.getDouble(_prefsPitchKey);
      if (savedPitch != null && savedPitch.isFinite) {
        _pitch = savedPitch.clamp(pitchMin, pitchMax).toDouble();
      }
      // Shuffle and repeat are persisted on every change. Fall back to the
      // resume slice when the dedicated key was never written (existing
      // installs), and migrate the value forward on first read.
      final savedShuffle = prefs.getBool(_prefsShuffleKey);
      if (savedShuffle != null) {
        _shuffle = savedShuffle;
      } else {
        final legacy = prefs.getBool(_prefsResumeShuffleKey);
        if (legacy != null) {
          _shuffle = legacy;
          await prefs.setBool(_prefsShuffleKey, legacy);
        }
      }
      final savedRepeat = prefs.getInt(_prefsRepeatModeKey);      if (savedRepeat != null) {
        _repeatMode = SwaraRepeatMode.values[
            savedRepeat.clamp(0, SwaraRepeatMode.values.length - 1)];
      } else {
        final legacy = prefs.getInt(_prefsResumeRepeatKey);
        if (legacy != null) {
          _repeatMode = SwaraRepeatMode.values[
              legacy.clamp(0, SwaraRepeatMode.values.length - 1)];
          await prefs.setInt(_prefsRepeatModeKey, legacy);
        }
      }
      _skipSilence = prefs.getBool(_prefsSkipSilenceKey) ?? false;
      _rememberPosition = prefs.getBool(_prefsRememberPositionKey) ?? true;
      unawaited(refreshPlaybackSettings());
    } catch (e) {
      debugPrint('Player settings load failed: $e');
    }
  }

  // Completed at the end of init() so external MediaSession actions can wait
  // for the cold-start resume before touching currentSong.
  final Completer<void> _readyCompleter = Completer<void>();

  Future<void> get ready => _readyCompleter.future;

  Future<void> init() async {
    await loadPreferences();
    if (_sleepScheduleEnabled) {
      // App start counts as arming time: do not fire retroactively when the
      // configured time already passed today, wait for tomorrow instead.
      _skipTodayIfAlreadyPast();
      _startSleepScheduleTicker();
    }
    // Warm the smart shuffle statistics in the background when the feature
    // was already enabled from a previous session.
    if (_smartShuffle) unawaited(refreshSmartShuffleStats());
    await _playerStateSub?.cancel();
    await _unsubscribePosition();
    _playerStateSub = _player.playerStateStream.listen((state) {
      // A running crossfade ends this track on its own and advances the
      // position itself. Without this guard the natural completion event
      // fired in the middle of the fade, called next(), bumped the play
      // generation and aborted the fade loop: an audible jump plus the
      // incoming song restarting from its first second.
      if (state.processingState == ProcessingState.completed &&
          !_usingCrossfadePlayer &&
          _crossfadeActiveGeneration == -1) {
        _handleCompletionOnce();
      }
    });
    // Broadcast the audio effect session for both players whenever the
    // playing state flips, so system effect apps (Wavelet and similar)
    // attach while music plays and detach on pause, the same contract
    // the system effect layer expects. Attaching on every play event also keeps the broadcast
    // correct across crossfade flips and per-source session ids.
    _effectStateSub?.cancel();
    _effectStateSub = _player.playerStateStream.listen((state) {
      _emitEffectSession(_player, state.playing);
    });
    // Listen for ACTION_AUDIO_BECOMING_NOISY (headset unplug, bluetooth
    // route lost) so playback pauses instead of blasting the speakers.
    EqualizerService.instance.onBecomingNoisy(_onBecomingNoisy);
    // Audio focus (calls, Assistant, another media app) is owned here too.
    await _listenForAudioFocus();
    // The crossfade completion listener is attached inside
    // _ensureCrossfadePlayer, so nothing is created here. Reattach only
    // when the standby player already exists (for example after hot restart).
    final standby = _crossfadePlayer;
    if (standby != null) {
      _effectCrossfadeSub?.cancel();
      _effectCrossfadeSub = standby.playerStateStream.listen((state) {
        _emitEffectSession(standby, state.playing);
      });
      await _crossfadeStateSub?.cancel();
      _crossfadeStateSub = standby.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed &&
            _usingCrossfadePlayer &&
            _crossfadeActiveGeneration == -1) {
          _handleCompletionOnce();
        }
      });
    }
    // Subscribe only while playing so crossfade triggers keep working
    // without draining battery while paused.
    await _subscribePosition();
    // Cold start: rebuild the last session paused at the saved minute:second.
    // Do it outside the boot gate: opening an audio source and decoding the
    // saved queue must not hold the first useful frame. External actions
    // still wait on [ready], which completes when this restore finishes.
    unawaited(_restoreAfterBoot());
  }

  Future<void> _restoreAfterBoot() async {
    try {
      await _restoreResumeState();
    } catch (e) {
      debugPrint('Resume restore failed: $e');
    }
    if (!_disposed) {
      // Persist every 5 seconds while anything is playing, so a force kill
      // loses at most a few seconds of progress.
      _resumeSaveTimer?.cancel();
      _resumeSaveTimer = Timer.periodic(_resumeSaveInterval, (_) {
        if (player.playing && _playOrder.isNotEmpty) {
          unawaited(_saveResumeState());
        }
      });
      // UI built before restore finishes needs the persisted speed, pitch,
      // crossfade seconds, smart shuffle and sleep schedule values.
      notifyListeners();
    }
    if (!_readyCompleter.isCompleted) _readyCompleter.complete();
  }

  /// Shared position tick for the active player. A-B repeat is checked
  /// first so the segment loops before the crossfade trigger near the
  /// track end can fire.
  /// Shared completion handler. Whichever source of "this track ended" fires
  /// first (just_audio's completed event, or the position watchdog below)
  /// handles it exactly once per load; everything later is dropped.
  void _handleCompletionOnce() {
    if (_completionHandled) return;
    _completionHandled = true;
    _logListening();
    // A finished track starts fresh next time. The id is also remembered so
    // an immediate repeat-one reload never resumes near the end it just
    // cleared (the delete below is async).
    final finished = currentSong;
    if (_rememberPosition && finished != null) {
      _skipRestoreSongId = finished.id;
      unawaited(DBHelper.instance.clearSongPosition(finished.id));
    }
    _onTrackFinished();
  }

  /// Failsafe for devices where a reused AudioPlayer stops emitting
  /// processingState == completed (a known just_audio/Android gap). The
  /// position stream keeps running, so once the playhead reaches the end we
  /// treat the track as finished and advance the same way the completed
  /// listener does.
  ///
  /// Never fires while a crossfade fade is in flight: the fade loop owns the
  /// outgoing track's end-of-life, and an early advance would abort the fade
  /// and restart the incoming song from zero.
  /// Effective end of the current song: the real duration minus its outro
  /// skip. Used by the watchdog and the crossfade trigger so both fire
  /// earlier on tracks with a configured outro.
  Duration get _effectiveEnd {
    final song = currentSong;
    final dur = _activePlayer.duration;
    if (song == null || dur == null) return Duration.zero;
    // Called several times per position tick; resolve the trim stack once
    // per song instead of re-running folderOf and three map lookups each time.
    final outro = _effectiveSettingsFor(song).skipEndMs;
    final end = dur - Duration(milliseconds: outro);
    return end > Duration.zero ? end : dur;
  }

  final Map<int, EffectivePlaybackSettings> _settingsCache =
      <int, EffectivePlaybackSettings>{};

  EffectivePlaybackSettings _effectiveSettingsFor(Song song) =>
      _settingsCache[song.id] ??= settingsFor(song);

  /// Returns true when the tick was consumed by a track completion, so the
  /// crossfade trigger does not also start a transition for the same song.
  bool _maybeAdvanceAtDuration(Duration position) {
    if (_crossfadeActiveGeneration != -1) return false; // fade owns this track's end
    if (_completionHandled) return false;
    final dur = _effectiveEnd;
    if (dur <= Duration.zero) return false;
    if (position < dur - const Duration(milliseconds: 100)) return false;
    _handleCompletionOnce();
    return true;
  }

  /// Subscribe to the active player's position stream for A-B repeat,
  /// crossfade triggers and the duration watchdog. Pauses nothing but
  /// naturally fires again on resume.
  void _onPosition(Duration position) {
    // Cold-start resume must not trigger anything on its own: the user sees
    // the paused song first and decides when to continue.
    if (_suspendAutoActions) return;
    // The user owns the playhead while dragging: no A-B yank, no crossfade.
    if (_userSeeking) return;
    if (_checkABRepeat(position)) return;
    // The watchdog advances the track synchronously before suspending, so a
    // crossfade started after it would run a second transition on top.
    if (_maybeAdvanceAtDuration(position)) return;
    _maybeStartCrossfade(position);
  }

  /// Seek back to A once the position reaches B (with a small tolerance).
  /// Returns true when a loop seek was issued, so crossfade stays out.
  bool _abSeekInFlight = false;

  bool _checkABRepeat(Duration position) {
    final a = _abRepeatA;
    final b = _abRepeatB;
    if (a == null || b == null) return false;
    if (position + abRepeatTolerance >= b) {
      // While the loop seek is in flight, ticks still past B must not queue
      // more seeks: each one would restart playback at A again.
      if (_abSeekInFlight) return true;
      _abSeekInFlight = true;
      abLoopSeekSerial++;
      _activePlayer
          .seek(a)
          .catchError((Object e) {
            debugPrint('A-B repeat seek failed: $e');
          })
          .whenComplete(() => _abSeekInFlight = false);
      return true;
    }
    return false;
  }

  void _maybeStartCrossfade(Duration position) {
    // Trigger only once per song: an in flight fade is marked by a
    // non idle _crossfadeActiveGeneration, so later position ticks skip.
    // Repeat-one owns the natural end; starting completion work here would
    // cut the outgoing tail by the whole crossfade window.
    if (!crossfadeEnabled ||
        _crossfadeActiveGeneration != -1 ||
        _interruptionDucked ||
        _repeatMode == SwaraRepeatMode.one) {
      return;
    }
    final dur = _effectiveEnd;
    if (dur <= Duration.zero) return;
    final remaining = dur - position;
    if (remaining <= crossfadeDuration && remaining > Duration.zero) {
      _startCrossfadeToNext();
    }
  }

  Future<void> _startCrossfadeToNext() async {
    if (_disposed) return;
    if (_playOrder.isEmpty) return;
    // Defensive guard for direct callers: repeat-one must reach its natural
    // end, where the completion handler reloads the same song.
    if (_repeatMode == SwaraRepeatMode.one) return;
    final playGen = _playGeneration;
    final nextPos = _computeNextPosition();
    if (nextPos == null) return;
    // A sleep stop is due at this natural end: do not bring the next song in
    // at full volume for the crossfade overlap, then pause on it.
    if (_pendingSleepStop || sleepSongsRemaining == 1) return;
    final nextSong = _queue[_playOrder[nextPos]];

    // Use the dynamic getters, never hardcode _player/_crossfadePlayer, so this
    // stays correct for any crossfade count, not just the first one.
    final outgoing = _activePlayer;
    final incoming = _fadeTargetPlayer;
    // Claim the trigger slot so position ticks do not start a second fade.
    final fadeGen = ++_crossfadeGeneration;
    _crossfadeActiveGeneration = fadeGen;
    var flipped = false;

    try {
      await incoming.setFilePath(nextSong.filePath);
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
      await _syncSpeedPitch(incoming);
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
      applyTrimToPlayer(incoming, nextSong);
      final introMs = settingsFor(nextSong).skipStartMs;
      if (introMs > 0) await incoming.seek(Duration(milliseconds: introMs));
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
      // Match the normal load path: a remembered position is restored for
      // the incoming song instead of always fading in from zero.
      final skipRestore = _skipRestoreSongId == nextSong.id;
      if (skipRestore) _skipRestoreSongId = null;
      if (_rememberPosition && !skipRestore) {
        final savedMs = await DBHelper.instance.getSongPosition(nextSong.id);
        if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
        final resumeMs = resumePositionMs(
          savedMs: savedMs ?? 0,
          durationMs: nextSong.durationMs,
          introSkipMs: introMs,
        );
        if (resumeMs > 0) {
          await incoming.seek(Duration(milliseconds: resumeMs));
        }
      }
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
      await _applyReplayGain(nextSong, incoming);
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
      await _vol(() => _setVol(incoming, 0));
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
      // just_audio completes play() only when playback pauses or ends, so
      // awaiting it here would keep the fade loop below from ever running.
      // Keep the error so the fade still aborts into the restore path.
      Object? incomingPlayError;
      unawaited(incoming.play().catchError((Object e) {
        incomingPlayError = e;
      }));
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
      _completionHandled = false; // fresh load: completion may fire again

      // Zero duration means no overlap: cut straight to the next song
      // at full volume instead of running a fade loop with no length.
      if (crossfadeDuration <= Duration.zero) {
        await _vol(() => _setVol(incoming, 1));
        if (incomingPlayError != null) throw incomingPlayError!;
        if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
      } else {
        const steps = 20;
        final stepDuration = crossfadeDuration ~/ steps;
        for (int i = 1; i <= steps; i++) {
          await Future.delayed(stepDuration);
          if (incomingPlayError != null) throw incomingPlayError!;
          // Abort without side effects when a newer navigation took over.
          if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
          final v = i / steps;
          await _vol(() => _setVol(incoming, v));
          if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
          await _vol(() => _setVol(outgoing, 1 - v));
        }
        if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
      }
      // A play failure that lands after the last loop check must still
      // abort here: past this point the outgoing player is paused and the
      // flip makes the (silent) incoming player the audible one.
      if (incomingPlayError != null) throw incomingPlayError!;

      await _vol(() => outgoing.pause());
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
      // Keep the outgoing player muted at restore level; its volume is
      // reset to full so a later reuse starts loud. Do not release it here.
      await _vol(() => _setVol(outgoing, 1));
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;

      // IMPORTANT: record the listening history of the OLD song first (using
      // currentSong while it still points at the old song, before _posInOrder
      // moves), then reset the start clock for the NEW song, so
      // listening entries never get the wrong attribution or doubled duration.
      _logListening();
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;
      _usingCrossfadePlayer = !_usingCrossfadePlayer;
      flipped = true;
      _playbackFlipCount++;
      // Attach the equalizer only after the flip, to the now audible player.
      // The outgoing player is left alone until its pause above.
      unawaited(EqualizerService.instance.attach(_activePlayer));
      unawaited(LoudnessService.instance.attach(_activePlayer));
      unawaited(AudioEnhancementsService.instance.attach(_activePlayer));
      _posInOrder = nextPos;
      _clearABRepeatSilent(); // new track, drop any A-B segment
      _playStartedAt = DateTime.now();
      _accumulatedListenedMs = 0;
      _crossfadeActiveGeneration = -1;
      _markSongPlayed(nextSong);
      _recordHistory(nextSong);
      unawaited(DBHelper.instance.markPlayed(nextSong.id));
      unawaited(SmartPlaylistService.instance
          .rebuildAll(playStatsOnly: true)
          .catchError((Object e) {
        debugPrint('Smart playlist rebuild failed: $e');
      }));
      unawaited(_saveResumeState());
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;

      await _subscribePosition();
      if (playGen != _playGeneration || fadeGen != _crossfadeGeneration || _disposed) return;

      _fireTrackStarted(nextSong);
      // Apply the same natural end completion (sleep decrement first, then
      // repeat decision). When sleep is exhausted this pauses both players
      // at full restored volume and notifies, so return without extra notify.
      final decision = _onNaturalTrackEnd();
      if (decision == _TrackEndDecision.stop) return;

      notifyListeners();
    } catch (e) {
      debugPrint('Crossfade failed, continue normal: $e');
      if (fadeGen == _crossfadeGeneration) {
        _crossfadeActiveGeneration = -1;
        if (!flipped) {
          // Before the flip, `incoming` is the standby and `outgoing` is
          // still audible. Pause the standby and restore the live volume.
          unawaited(incoming.pause().catchError((Object pauseError) {
            debugPrint('Standby pause after crossfade failure: $pauseError');
          }));
          unawaited(_setVol(incoming, 1).catchError((Object volError) {
            debugPrint('Standby volume reset after crossfade failure: $volError');
          }));
          unawaited(_vol(() => _setVol(outgoing, 1)));
        } else {
          // After the flip the roles are reversed: `incoming` is now the
          // audible player and must keep playing at full volume.
          unawaited(_vol(() => _setVol(incoming, 1)));
        }
        notifyListeners();
      }
    }
  }

  /// True while a crossfade is running between the current song and the next
  /// one. The next song is already loaded in the standby player during that
  /// window, so the queue must not drop it.
  bool get isCrossfadeActive => _crossfadeActiveGeneration != -1;

  /// Queue slot (position in the play order) of the song that a running
  /// crossfade is fading in, or null when no crossfade is running.
  ///
  /// Exposed so the queue screen can leave that song alone while the user
  /// clears everything after the current one.
  /// Cancel a crossfade that is still in flight because the queue is about to
  /// change shape.
  ///
  /// The fade captured the target slot before it started, so any insert,
  /// remove or reorder while it runs makes that captured index point at a
  /// different song. Cancelling is safe: the outgoing player was never
  /// paused, so playback continues uninterrupted. The standby player is paused
  /// and its volume restored, otherwise it would keep playing faintly in the
  /// background.
  void _abortCrossfadeForQueueEdit() {
    if (!isCrossfadeActive) return;
    _cancelCrossfade();
    _stopStandbyPlayer();
    // The fade loop returns on the generation mismatch without running its
    // final volume restore, so put the audible player back to full level.
    unawaited(_vol(() => _setVol(_activePlayer, 1)));
  }

  /// Keep the live queue in step with library deletions. A song removed from
  /// the library must not keep playing with a stale id (which would log
  /// listening history against a row that no longer exists).
  Future<void> onLibrarySongsRemoved(Set<int> ids) async {
    if (_disposed || ids.isEmpty || _queue.isEmpty) return;
    final oldQueue = _queue;
    final oldOrder = _playOrder;
    final nextQueue = <Song>[];
    final remap = <int, int>{};
    for (var i = 0; i < oldQueue.length; i++) {
      if (ids.contains(oldQueue[i].id)) continue;
      remap[i] = nextQueue.length;
      nextQueue.add(oldQueue[i]);
    }
    if (nextQueue.length == oldQueue.length) return;
    final currentId = currentSong?.id;
    final wasPlaying = _player.playing || (_crossfadePlayer?.playing ?? false);
    // Remember the old play-order slot: the old numeric index is misleading
    // once deleted songs before it are removed from the order.
    final oldSlot = _posInOrder < oldOrder.length ? oldOrder[_posInOrder] : null;
    if (wasPlaying && isCrossfadeActive) _abortCrossfadeForQueueEdit();
    final nextOrder = <int>[
      for (final slot in oldOrder)
        if (remap.containsKey(slot)) remap[slot]!,
    ];
    _queue = nextQueue;
    _playOrder = nextOrder;
    queueVersion++;
    if (nextOrder.isEmpty) {
      _posInOrder = 0;
      // A completed crossfade leaves the standby player audible, so both
      // players must be paused when the last song is removed.
      await _vol(() async {
        await _player.pause();
        await (_crossfadePlayer?.pause() ?? Future<void>.value());
      });
      await _unsubscribePosition();
      _usingCrossfadePlayer = false;
      _restoredPositionMs = null;
      notifyListeners();
      return;
    }
    if (currentId != null && ids.contains(currentId)) {
      // The audible song was deleted: find the first surviving slot at or
      // after its old position (wrapping to the start), then map that slot
      // into the rebuilt order. Using the old numeric index directly would
      // skip songs whenever a deleted entry sat before the current one.
      int? targetSlot;
      if (oldSlot != null) {
        for (var i = _posInOrder; i < oldOrder.length; i++) {
          if (remap.containsKey(oldOrder[i])) {
            targetSlot = oldOrder[i];
            break;
          }
        }
        if (targetSlot == null) {
          for (var i = _posInOrder - 1; i >= 0; i--) {
            if (remap.containsKey(oldOrder[i])) {
              targetSlot = oldOrder[i];
              break;
            }
          }
        }
      }
      final mapped = targetSlot == null ? -1 : remap[targetSlot]!;
      final newPos = nextOrder.indexOf(mapped);
      _posInOrder = newPos >= 0 ? newPos : 0;
      if (wasPlaying) {
        _cancelCrossfade();
        _usingCrossfadePlayer = false;
        await _vol(() => _crossfadePlayer?.pause() ?? Future<void>.value());
        await _playCurrent();
        return;
      }
      // Paused: load the new source without playing it, otherwise pressing
      // play would resume the deleted file while the UI shows the new song.
      _usingCrossfadePlayer = false;
      final next = currentSong;
      if (next != null) {
        try {
          await _player.setFilePath(next.filePath);
          await _syncSpeedPitch(_player);
          // The old source's trim would otherwise stay cached for this
          // player and be reused by the next settings reload.
          applyTrimToPlayer(_player, next);
          unawaited(_vol(() => _setVol(_player, 1)));
          await _player.seek(Duration.zero);
          _completionHandled = true;
        } catch (e) {
          debugPrint('Deleted-song source reload failed: $e');
        }
      }
    } else if (currentId != null) {
      final idx =
          nextOrder.indexWhere((slot) => nextQueue[slot].id == currentId);
      if (idx >= 0) _posInOrder = idx;
    }
    notifyListeners();
    unawaited(_saveResumeState());
  }

  /// Pause the standby player and restore its volume, so a cancelled fade
  /// cannot keep playing faintly in the background.
  void _stopStandbyPlayer() {
    // The standby is whichever player is not audible: _fadeTargetPlayer
    // returns _player once a completed fade flipped playback onto the
    // crossfade player. Hardcoding _crossfadePlayer here paused the
    // audible player on that path, and the real standby kept fading in
    // faintly after the abort returned on the generation mismatch.
    final standby = _usingCrossfadePlayer ? _player : _crossfadePlayer;
    if (standby == null) return;
    unawaited(standby.pause().catchError((Object e) {
      debugPrint('Failed to stop the standby player: $e');
    }));
    unawaited(_setVol(standby, 1).catchError((Object e) {
      debugPrint('Failed to restore the standby volume: $e');
    }));
  }

  int? get pendingCrossfadePosition {
    if (!isCrossfadeActive) return null;
    final next = _computeNextPosition();
    return next;
  }

  int? _computeNextPosition() {
    // SwaraRepeatMode.one must be checked FIRST, before every other condition,
    // so crossfade also repeats the same song instead of moving to the next one.
    if (_repeatMode == SwaraRepeatMode.one) return _posInOrder;
    if (_posInOrder < _playOrder.length - 1) return _posInOrder + 1;
    if (_repeatMode == SwaraRepeatMode.all) return 0;
    return null;
  }

  /// Cancel any in flight crossfade by bumping the generation. The fade loop
  /// aborts without side effects when its captured generation mismatches.
  void _cancelCrossfade() {
    _crossfadeGeneration++;
    _crossfadeActiveGeneration = -1;
  }

  /// Start playing a new song list. This ALWAYS replaces the whole queue
  /// with just `songs` (called from the All Songs / Folder / Playlist /
  /// Favorites pages respectively, so the queue is automatically scoped to
  /// its source).
  Future<void> setQueueAndPlay(List<Song> songs, int startIndex) async {
    if (_disposed) return;
    _playGeneration++;
    queueVersion++;
    _logListening();
    if (_sleepFadeActive) _cancelSleepFadeOut();
    _cancelPauseFade();
    _cancelCrossfade();
    _clearABRepeatSilent(); // new track, drop any A-B segment
    // Manual navigation means the user took over, so a pending "stop after
    // this song" sleep flag must not survive. The natural end path clears it
    // inside _onNaturalTrackEnd before it ever reaches these methods.
    _pendingSleepStop = false;
    _usingCrossfadePlayer = false;
    await _vol(() => _crossfadePlayer?.pause() ?? Future<void>.value());
    // Drop the standby player while crossfade is off so manual
    // navigation does not leave audio resources allocated.
    if (!crossfadeEnabled) _releaseCrossfadePlayer();
    if (songs.isEmpty) {
      _queue = const <Song>[];
      _playOrder = const <int>[];
      _posInOrder = 0;
      // The audible player may be either one after a completed crossfade.
      // Pause both so an empty queue never leaves an orphaned song playing.
      await _vol(() async {
        await _player.pause();
        await (_crossfadePlayer?.pause() ?? Future<void>.value());
      });
      await _unsubscribePosition();
      _restoredPositionMs = null;
      _usingCrossfadePlayer = false;
      queueVersion++;
      notifyListeners();
      return;
    }
    _queue = List.of(songs);
    final clampedStart = startIndex.clamp(0, songs.length - 1);

    if (_shuffle) {
      _playOrder = _buildShuffledOrder(_queue.length, clampedStart);
      _posInOrder = 0;
    } else {
      _playOrder = List.generate(_queue.length, (i) => i);
      _posInOrder = clampedStart;
    }

    // Early notify gives immediate mini-player feedback; _playCurrent
    // notifies again when the new track is actually ready.
    notifyListeners();
    await _playCurrent();
  }

  /// Replace the queue with [songs] shuffled and start at a random song.
  /// Centralizes the shortcut and screen shuffle actions so every entry
  /// point gets the same random-start behavior.
  Future<void> playShuffled(List<Song> songs) async {
    if (_disposed || songs.isEmpty) return;
    _shuffle = true;
    unawaited(_persistShuffleRepeat());
    await setQueueAndPlay(songs, Random().nextInt(songs.length));
  }

  List<int> _buildShuffledOrder(int length, int startIndex) {
    final indices = List.generate(length, (i) => i);
    indices.remove(startIndex);
    final order = <int>[startIndex, ..._shuffleRest(indices)];
    if (_fairShuffle) _spreadArtists(order);
    return order;
  }

  /// One entry point for every shuffle rebuild, so fair shuffle applies when
  /// shuffle is toggled, when smart shuffle changes, and when the setting is
  /// switched on while music is already playing.
  List<int> _shuffledTailAfter(int currentQueueIndex) {
    final rest = List<int>.generate(_queue.length, (i) => i)
      ..remove(currentQueueIndex);
    final order = <int>[currentQueueIndex, ..._shuffleRest(rest)];
    if (_fairShuffle) _spreadArtists(order);
    return order;
  }

  /// Swap consecutive songs with the same artist. Applied to the final order,
  /// including the first transition, and after any smart-shuffle weighting.
  void _spreadArtists(List<int> order) {
    for (var i = 1; i < order.length; i++) {
      if (i >= _queue.length || order[i - 1] >= _queue.length) continue;
      final previousArtist = _queue[order[i - 1]].artist;
      if (previousArtist.isEmpty ||
          order[i] >= _queue.length ||
          previousArtist != _queue[order[i]].artist) {
        continue;
      }
      final swap = order.indexWhere(
        (idx) => idx < _queue.length && _queue[idx].artist != previousArtist,
        i + 1,
      );
      if (swap < 0) continue;
      final held = order[i];
      order[i] = order[swap];
      order[swap] = held;
    }
  }

  /// Order the songs after the current one. With smart shuffle on, the song
  /// that was played least often and longest ago comes first, so the queue
  /// naturally favors forgotten tracks. Falls back to a plain shuffle when no
  /// statistics are available.
  List<int> _shuffleRest(List<int> indices) {
    if (_smartShuffle && _playCounts.isNotEmpty) {
      final weighted = _smartShuffleOrder(indices);
      if (weighted != null) return weighted;
    }
    indices.shuffle(Random());
    return indices;
  }

  Future<void> setFairShuffle(bool value) async {
    if (_fairShuffle == value) return;
    // A fade captures its target song ahead of time. Rebuilding the order
    // while it is in flight would make the audible song disagree with the UI.
    if (value) _abortCrossfadeForQueueEdit();
    _fairShuffle = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsFairShuffleKey, value);
    } catch (_) {
      // Best effort: the toggle still applies for this session.
    }
    if (value && _shuffle && currentSong != null) {
      _playOrder = _shuffledTailAfter(_playOrder[_posInOrder]);
      _posInOrder = 0;
      queueVersion++;
    }
    notifyListeners();
  }

  bool get fairShuffle => _fairShuffle;

  double _rarityWeight = 1;
  double _freshnessWeight = 1;

  double get rarityWeight => _rarityWeight;
  double get freshnessWeight => _freshnessWeight;

  Future<void> setShuffleWeights({
    required double rarity,
    required double freshness,
  }) async {
    _rarityWeight = rarity.clamp(0, 2);
    _freshnessWeight = freshness.clamp(0, 2);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('shuffle_rarity_v8', _rarityWeight);
      await prefs.setDouble('shuffle_freshness_v8', _freshnessWeight);
    } catch (_) {
      // Best effort: the weights still apply for this session.
    }
    if (_shuffle && currentSong != null) {
      // A fade in flight captured its target slot before the reorder, so it
      // would land on a different song. Every other order rebuild aborts it
      // first; do the same here.
      _abortCrossfadeForQueueEdit();
      _playOrder = _shuffledTailAfter(_playOrder[_posInOrder]);
      _posInOrder = 0;
      queueVersion++;
    }
    notifyListeners();
  }

  /// Weighted random order: the lower the weight, the earlier the song plays.
  /// Weight combines a rarity score from the play count and a staleness score
  /// from the last played stamp, then a random jitter keeps equal songs from
  /// always landing in the same spot. Returns null when the queue has no song
  /// with known statistics, which lets the caller fall back to plain shuffle.
  List<int>? _smartShuffleOrder(List<int> indices) {
    final now = DateTime.now();
    final maxCount = _playCounts.values.fold<int>(0, (a, b) => a > b ? a : b);
    if (maxCount <= 0) return null;
    final weights = <int, double>{};
    for (final i in indices) {
      if (i < 0 || i >= _queue.length) continue;
      final id = _queue[i].id;
      final count = (_playCounts[id] ?? 0).toDouble();
      final last = _lastPlayTimes[id];
      // Rarity: 0 for the most played song, close to 1 for a never played one.
      final rarity = 1.0 - (count / maxCount);
      // Staleness: 0 when just played, grows with the idle time.
      final staleness = last == null
          ? 1.0
          : (now.difference(last).inHours / (24.0 * 30))
              .clamp(0.0, 1.0)
              .toDouble();
      final total = _rarityWeight + _freshnessWeight;
      final rarityPart = total <= 0 ? 0.5 : _rarityWeight / total;
      final freshPart = total <= 0 ? 0.5 : _freshnessWeight / total;
      weights[i] = rarity * rarityPart +
          staleness * freshPart +
          Random().nextDouble() * 0.05;
    }
    if (weights.isEmpty) return null;
    final ordered = List<int>.of(indices)
      ..sort((a, b) =>
          (weights[a] ?? double.maxFinite)
              .compareTo(weights[b] ?? double.maxFinite));
    return ordered;
  }

  // Bounded consecutive load failures, so a queue of deleted files skips
  // forward instead of leaving playback dead on the first bad file.
  int _consecutiveLoadFailures = 0;

  Future<void> _skipUnplayableAndContinue() async {
    if (_disposed || _playOrder.isEmpty) return;
    if (_consecutiveLoadFailures >= _queue.length) {
      // Every file in the queue failed. Stop trying instead of looping.
      _consecutiveLoadFailures = 0;
      return;
    }
    _consecutiveLoadFailures++;
    if (_posInOrder < _playOrder.length - 1) {
      _posInOrder++;
    } else if (_repeatMode == SwaraRepeatMode.all) {
      _posInOrder = 0;
    } else {
      return;
    }
    queueVersion++;
    notifyListeners();
    await _playCurrent();
  }

  Future<void> _playCurrent() async {
    if (_disposed) return;
    final playGen = _playGeneration;
    final song = currentSong;
    if (song == null) return;
    try {
      await _player.setFilePath(song.filePath);
      if (playGen != _playGeneration || _disposed) return;
      await _syncSpeedPitch(_player);
      if (playGen != _playGeneration || _disposed) return;
      // Apply this song's trim and jump past its intro once, before playback.
      applyTrimToPlayer(_player, song);
      final intro = settingsFor(song).skipStartMs;
      if (intro > 0) await _player.seek(Duration(milliseconds: intro));
      if (playGen != _playGeneration || _disposed) return;
      // Continue a song from where it last stopped, unless it just finished.
      final skipRestore = _skipRestoreSongId == song.id;
      if (skipRestore) _skipRestoreSongId = null;
      if (_rememberPosition && !skipRestore) {
        final savedMs = await DBHelper.instance.getSongPosition(song.id);
        final resumeMs = resumePositionMs(
          savedMs: savedMs ?? 0,
          durationMs: song.durationMs,
          introSkipMs: intro,
        );
        if (resumeMs > 0) {
          await _player.seek(Duration(milliseconds: resumeMs));
        }
      }
      if (playGen != _playGeneration || _disposed) return;
      await _applyReplayGain(song, _player);
      if (playGen != _playGeneration || _disposed) return;
      await _vol(() => _setVol(_player, 1));
    } catch (e) {
      if (playGen != _playGeneration || _disposed) return;
      debugPrint('Failed to play song: $e');
      DiagnosticsService.instance.add('play', e.toString());
      lastError = '${lookupAppLocalizations(LanguageProvider.instance.locale).corePlayFailed} "${song.title}": $e';
      notifyListeners();
      // The file may have been moved or deleted outside the app. Skip it
      // instead of leaving the queue stuck with no audible source.
      unawaited(_skipUnplayableAndContinue());
      return;
    }
    if (playGen != _playGeneration || _disposed) return;
    // A cold-start restore leaves _suspendAutoActions true so the passive
    // resume cannot self-advance. A load is an explicit user action, so the
    // guard must lift now or the watchdog and crossfade stay dead forever.
    _suspendAutoActions = false;
    _restoredPositionMs = null;
    _completionHandled = false; // fresh load: completion may fire again
    // just_audio completes play() only when playback pauses or ends, so
    // awaiting it here stalls everything below for the whole song. That was
    // the pause + next bug: the next song audibly played, but the bookkeeping,
    // the position re-subscription and notifyListeners() never ran, so the UI
    // kept showing the old title. Start it and report failures without
    // blocking the rest of the load.
    unawaited(_player.play().catchError((Object e) {
      if (playGen != _playGeneration || _disposed) return;
      debugPrint('Play failed: $e');
      lastError = '${lookupAppLocalizations(LanguageProvider.instance.locale).corePlayFailed} "${song.title}": $e';
      notifyListeners();
    }));
    _playStartedAt = DateTime.now();
    _accumulatedListenedMs = 0;
    _markSongPlayed(song);
    _recordHistory(song);
    // Best effort and self-logging: do not hold the watchdog, position
    // subscription and notification behind a DB write on a busy database.
    unawaited(DBHelper.instance.markPlayed(song.id));
    unawaited(SmartPlaylistService.instance
          .rebuildAll(playStatsOnly: true)
          .catchError((Object e) {
        debugPrint('Smart playlist rebuild failed: $e');
      }));
    if (playGen != _playGeneration || _disposed) return;
    lastError = null;
    _consecutiveLoadFailures = 0;
    // Attach the system equalizer to this session (fire and forget,
    // the service guards its own errors and never blocks playback).
    unawaited(EqualizerService.instance.attach(_player));
    unawaited(LoudnessService.instance.attach(_player));
    unawaited(AudioEnhancementsService.instance.attach(_player));
    // Re-attach the position listener to the now-active player, so
    // crossfade keeps triggering for the following songs too (not just once).
    await _subscribePosition();
    if (playGen != _playGeneration || _disposed) return;
    // Persist the fresh queue and position immediately so a kill right after
    // a track change resumes on the right song.
    unawaited(_saveResumeState());
    notifyListeners();
    _fireTrackStarted(song);
  }

  Future<void> togglePlayPause() async {
    // Second press while a pause fade out is still running cancels the
    // pause and keeps playback at full volume.
    if (_pauseFadeOutActive) {
      _pauseFadeGeneration++;
      _pauseFadeOutActive = false;
      await _vol(() => _setVol(_activePlayer, 1));
      notifyListeners();
      return;
    }
    if (player.playing) {
      // A manual pause during an interruption is the user taking over:
      // do not resume on focus gain after it.
      _resumeAfterInterruption = false;
      // A manual pause during a sleep fade stops the fade so the volume
      // does not keep dropping in the background.
      if (_sleepFadeActive) _cancelSleepFadeOut();
      // A crossfade in flight owns the next track: stop it so the pause
      // applies to the blended pair, not only the outgoing song.
      if (isCrossfadeActive) _abortCrossfadeForQueueEdit();
      // Cancel any in flight resume fade before starting the pause fade.
      final generation = ++_pauseFadeGeneration;
      _pauseFadeOutActive = true;
      _logListening();
      final target = _activePlayer;
      try {
        final stepDuration = pauseFadeDuration ~/ pauseFadeSteps;
        for (int i = 1; i <= pauseFadeSteps; i++) {
          await Future.delayed(stepDuration);
          if (_disposed) return;
          if (generation != _pauseFadeGeneration) return;
          final v = (1 - i / pauseFadeSteps).clamp(0.0, 1.0);
          await _vol(() => _setVol(target, v));
        }
        if (_disposed) return;
        if (generation != _pauseFadeGeneration) return;
        await _vol(() => target.pause());
        // Restore full volume on both players so the next play starts loud.
        await _vol(() => _setVol(_player, 1));
        await _vol(
            () => (_crossfadePlayer == null ? Future<void>.value() : _setVol(_crossfadePlayer!, 1)));
      } catch (e) {
        debugPrint('Pause fade failed: $e');
      } finally {
        if (generation == _pauseFadeGeneration) {
          _pauseFadeOutActive = false;
        }
      }
      // Stop position updates while paused to save battery.
      await _unsubscribePosition();
      // Persist the position of every pause immediately, so re-opening the
      // app anywhere in the song continues from the right minute:second.
      unawaited(_saveResumeState());
    } else {
      // Resume path: NO volume dip. A previous resume fade left players
      // stuck silent on some devices (0 volume + aborted ramp), so resume
      // always restores full volume first, then plays. The pause fade-out
      // above keeps the audible nicety; fade-in is not worth the risk.
      if (_sleepFadeActive) _cancelSleepFadeOut();
      // Cancel any in flight pause fade before resuming.
      final generation = ++_pauseFadeGeneration;
      _pauseFadeOutActive = false;
      // Resuming is the user taking over: the cold-start restore guard must
      // lift, and the track at this position must be allowed to finish
      // normally (or auto advance) from here.
      // A restore still in flight is cancelled like a song tap cancels it,
      // so it cannot seek the resumed track back or re-arm its guards.
      if (_suspendAutoActions) _playGeneration++;
      _suspendAutoActions = false;
      _completionHandled = false;
      // The widget now reports the live player position again, not the
      // frozen cold-start offset.
      _restoredPositionMs = null;
      _playStartedAt = DateTime.now();
      final target = _activePlayer;
      await _vol(() => _setVol(target, 1));
      if (_disposed) return;
      if (generation != _pauseFadeGeneration) return;
      // just_audio completes play() only when playback pauses or ends, so
      // awaiting it would defer the effects, the position listener, the
      // watchdog and the notify below for the whole song.
      unawaited(target.play().catchError((Object e) {
        debugPrint('Resume play failed: $e');
        lastError =
            '${lookupAppLocalizations(LanguageProvider.instance.locale).corePlayFailed}: $e';
        notifyListeners();
      }));
      // A cold restore loads the source while paused and the old effects
      // were released on dispose. Without this the first resumed song plays
      // dry until the next track change. Both services dedupe by session id.
      unawaited(EqualizerService.instance.attach(target));
      unawaited(LoudnessService.instance.attach(target));
      unawaited(AudioEnhancementsService.instance.attach(target));
      // Resume position updates for crossfade triggers.
      await _subscribePosition();
      // The restored or paused song gets its EQ profile here: pressing play
      // never reloads the track, so no other hook would fire for it.
      final resumed = currentSong;
      if (resumed != null) _fireTrackStarted(resumed);
      // Watchdog: some devices report playing while staying silent or
      // drop the play call. If we are not audible shortly after resume
      // with no newer command, retry once instead of staying quiet.
      final watchGen = generation;
      // The pause and playback generations are independent counters, so the
      // playback one has to be captured here as well. Comparing the pause
      // generation against it (as this did) bailed out almost every time and
      // the retry below never ran.
      final watchPlayGen = _playGeneration;
      Future.delayed(const Duration(milliseconds: 600), () async {
        if (_disposed) return;
        if (watchGen != _pauseFadeGeneration) return;
        if (watchPlayGen != _playGeneration) return;
        try {
          if (!target.playing) {
            await _vol(() => _setVol(target, 1));
            // Same contract: start it, never await the song-long future.
            unawaited(target.play().catchError((Object e) {
              debugPrint('Resume watchdog play failed: $e');
            }));
            notifyListeners();
          }
        } catch (e) {
          debugPrint('Resume watchdog failed: $e');
        }
      });
    }
    notifyListeners();
  }

  /// Cancel an in flight manual pause fade. Restores go through the
  /// volume chain so they can never land before a stale fade step.
  void _cancelPauseFade() {
    _pauseFadeGeneration++;
    _pauseFadeOutActive = false;
    // Restore full volume so a cancelled resume fade never leaves the
    // player quiet. Ordered by the chain, fire and forget is safe.
    _vol(() => _setVol(_player, 1));
    _vol(() => (_crossfadePlayer == null ? Future<void>.value() : _setVol(_crossfadePlayer!, 1)));
  }

  /// Next song FOLLOWING the queue order (_playOrder). When shuffle is on,
  /// the shuffled order is fixed once up front, next never reshuffles.
  Future<void> next() async {
    if (_disposed) return;
    _playGeneration++;
    final playGen = _playGeneration;
    queueVersion++;
    _logListening();
    final wasCrossfadeActive = isCrossfadeActive;
    if (_sleepFadeActive) _cancelSleepFadeOut();
    _cancelPauseFade();
    _cancelCrossfade();
    // Manual navigation means the user took over, so a pending "stop after
    // this song" sleep flag must not survive. The natural end path clears it
    // inside _onNaturalTrackEnd before it ever reaches these methods.
    _pendingSleepStop = false;
    // Check the destination before touching the players. A crossfade can
    // leave the standby player audible; pausing it and then returning on the
    // last song would kill playback that should simply continue.
    if (_posInOrder >= _playOrder.length - 1 &&
        _repeatMode != SwaraRepeatMode.all) {
      if (wasCrossfadeActive) {
        // abort by generation leaves the fade loop without cleanup. Settle
        // both players so the last song keeps playing at full volume and the
        // standby player does not keep echoing it.
        final audibleIsCrossfade = _usingCrossfadePlayer;
        await _vol(() async {
          if (audibleIsCrossfade) {
            await _player.pause();
            await _setVol(_crossfadePlayer!, 1);
          } else {
            await _crossfadePlayer?.pause();
            await _setVol(_player, 1);
          }
        });
      }
      return;
    }
    await _vol(() => _crossfadePlayer?.pause() ?? Future<void>.value());
    // A newer transport command ran while that pause was in flight: it owns
    // the index now, so this one must not move it again.
    if (playGen != _playGeneration || _disposed) return;
    _usingCrossfadePlayer = false;
    if (!crossfadeEnabled) _releaseCrossfadePlayer();
    // Only now that a real destination exists: new track, drop A-B.
    _clearABRepeatSilent();
    if (_posInOrder < _playOrder.length - 1) {
      _posInOrder++;
    } else {
      _posInOrder = 0;
    }
    await _playCurrent();
  }

  /// Previous song FOLLOWING the queue order, truly steps one position
  /// back in _playOrder instead of picking a new random song.
  Future<void> previous() async {
    if (_disposed) return;
    _playGeneration++;
    final playGen = _playGeneration;
    queueVersion++;
    _logListening();
    if (_sleepFadeActive) _cancelSleepFadeOut();
    _cancelPauseFade();
    _cancelCrossfade();
    _clearABRepeatSilent(); // new track, drop any A-B segment
    // Manual navigation means the user took over, so a pending "stop after
    // this song" sleep flag must not survive. The natural end path clears it
    // inside _onNaturalTrackEnd before it ever reaches these methods.
    _pendingSleepStop = false;
    await _vol(() => _crossfadePlayer?.pause() ?? Future<void>.value());
    if (playGen != _playGeneration || _disposed) return;
    _usingCrossfadePlayer = false;
    if (!crossfadeEnabled) _releaseCrossfadePlayer();
    if (_posInOrder > 0) {
      _posInOrder--;
    } else if (_repeatMode == SwaraRepeatMode.all) {
      _posInOrder = _playOrder.length - 1;
    } else {
      _posInOrder = 0;
    }
    await _playCurrent();
  }

  DateTime? _lastPreviousPressAt;
  static const _previousDoubleTapWindow = Duration(seconds: 3);

  /// Smart "previous" logic shared by the player screen and the
  /// notification button: past the first few seconds one press restarts
  /// the song; near its start, or on a quick second press after a restart,
  /// it moves to the previous song.
  Future<void> smartPrevious() async {
    final now = DateTime.now();
    final withinDoubleTap = _lastPreviousPressAt != null &&
        now.difference(_lastPreviousPressAt!) < _previousDoubleTapWindow;
    final position = _activePlayer.position;
    if (position <= const Duration(seconds: 3) || withinDoubleTap) {
      _lastPreviousPressAt = null;
      await previous();
      return;
    }
    _lastPreviousPressAt = now;
    try {
      // A previous press on a cold-restored session is an explicit user
      // action; the guard that keeps the restored track silent must lift,
      // or a later play can never advance on its own. A restore still in
      // flight is cancelled first, so it cannot seek back to the saved
      // offset and re-arm the guard afterwards.
      if (_suspendAutoActions) _playGeneration++;
      if (!_disposed) await _activePlayer.seek(Duration.zero);
      _suspendAutoActions = false;
    } catch (e) {
      debugPrint('smartPrevious seek failed: $e');
    }
    notifyListeners();
  }

  Future<void> playAtQueueIndex(int posInOrder) async {
    if (_disposed) return;
    if (posInOrder < 0 || posInOrder >= _playOrder.length) return;
    _playGeneration++;
    final playGen = _playGeneration;
    queueVersion++;
    _logListening();
    if (_sleepFadeActive) _cancelSleepFadeOut();
    _cancelPauseFade();
    _cancelCrossfade();
    _clearABRepeatSilent(); // new track, drop any A-B segment
    // Manual navigation means the user took over, so a pending "stop after
    // this song" sleep flag must not survive. The natural end path clears it
    // inside _onNaturalTrackEnd before it ever reaches these methods.
    _pendingSleepStop = false;
    await _vol(() => _crossfadePlayer?.pause() ?? Future<void>.value());
    if (playGen != _playGeneration || _disposed) return;
    _usingCrossfadePlayer = false;
    if (!crossfadeEnabled) _releaseCrossfadePlayer();
    _posInOrder = posInOrder;
    await _playCurrent();
  }

  Future<void> playNext(Song song) async {
    if (_queue.isEmpty) {
      await setQueueAndPlay([song], 0);
      return;
    }
    // Inserting right after the current slot would shift the song an in
    // flight crossfade already captured its target position for, so the fade
    // would land on the wrong song. Drop the pending transition instead.
    _abortCrossfadeForQueueEdit();
    queueVersion++;
    _queue.add(song);
    _playOrder.insert(_posInOrder + 1, _queue.length - 1);
    // The next song changed, so any cached preload is stale.
    notifyListeners();
  }

  Future<void> addToQueueEnd(Song song) async {
    if (_queue.isEmpty) {
      await setQueueAndPlay([song], 0);
      return;
    }
    _abortCrossfadeForQueueEdit();
    queueVersion++;
    _queue.add(song);
    _playOrder.add(_queue.length - 1);
    notifyListeners();
  }

  /// Queue-slot IDs (original indices in _queue) for each _playOrder position,
  /// used by the UI so it can delete the correct song even when the list
  /// changed mid-swipe (a plain positional index may be stale, this slot ID is not).
  List<int> get queueSlotIds => List.unmodifiable(_playOrder);

  /// Length of the active play order without materializing a list.
  int get queueOrderLength => _playOrder.length;

  /// Force listeners to re-evaluate against the current in-memory state.
  /// Needed by flows that change underlying data outside a player action,
  /// e.g. clearing the art cache under a deleted file.
  void rebroadcastState() {
    if (_disposed) return;
    notifyListeners();
  }

  /// Restored cold-start offset when the platform has not re-emitted a
  /// position yet, otherwise the live position. Used by the home widget so
  /// the elapsed-time display is never a misleading zero after a restore.
  int get positionForWidget =>
      _restoredPositionMs ?? _activePlayer.position.inMilliseconds;

  /// Slot id at a play order position, or null when out of range.
  int? queueSlotIdAt(int orderIndex) {
    if (orderIndex < 0 || orderIndex >= _playOrder.length) return null;
    return _playOrder[orderIndex];
  }

  /// Position in _playOrder for a stable slot ID, or null when gone.
  int? queuePosForSlot(int slotId) {
    final pos = _playOrder.indexOf(slotId);
    if (pos == -1) return null;
    return pos;
  }

  /// Remove from the queue (position in _playOrder, not the currently playing item)
  void removeFromQueue(int posInOrder) {
    if (posInOrder == _posInOrder || posInOrder < 0 || posInOrder >= _playOrder.length) return;
    // The song a running crossfade is fading in is already loaded in the
    // standby player. Dropping it from the queue would leave that song
    // audible while the queue no longer contains it.
    if (isCrossfadeActive && posInOrder == pendingCrossfadePosition) return;
    // The fade captured its target index; any other removal shifts it.
    if (isCrossfadeActive) _abortCrossfadeForQueueEdit();
    queueVersion++;
    _playOrder.removeAt(posInOrder);
    if (posInOrder < _posInOrder) _posInOrder--;
    // Compact _queue: drop entries no longer referenced by any _playOrder slot
    // so _queue does not keep growing for the whole session without an app restart.
    _compactQueue();
    // Order changed, so any cached preload is stale.
    notifyListeners();
  }

  /// Drop _queue entries that are no longer in _playOrder.
  /// After compacting, remap every index in _playOrder to its new position.
  void _compactQueue() {
    final used = _playOrder.toSet();
    if (used.length == _queue.length) return; // nothing to drop

    // Build the old-index to new-index mapping
    final Map<int, int> remap = {};
    int newIdx = 0;
    final newQueue = <Song>[];
    for (int oldIdx = 0; oldIdx < _queue.length; oldIdx++) {
      if (used.contains(oldIdx)) {
        remap[oldIdx] = newIdx++;
        newQueue.add(_queue[oldIdx]);
      }
    }
    _queue = newQueue;
    _playOrder = _playOrder.map((old) => remap[old]!).toList();
  }

  /// Remove every play-order slot after [keepThroughSlot] in one pass.
  /// "Clear Up Next" used to call [removeFromQueue] in a loop, which
  /// re-materialized the queue and compacted it on every iteration (O(n^2)).
  /// The current song and, when a crossfade is loading it, the pending
  /// standby song are kept, so playback is never interrupted.
  Future<int> removeQueueTail(int keepThroughSlot) async {
    if (_disposed) return 0;
    final keep = keepThroughSlot.clamp(-1, _playOrder.length - 1);
    final removed = _playOrder.length - keep - 1;
    if (removed <= 0) return 0;
    if (isCrossfadeActive) _abortCrossfadeForQueueEdit();
    _playOrder = List<int>.of(_playOrder.sublist(0, keep + 1));
    _compactQueue();
    queueVersion++;
    notifyListeners();
    unawaited(_saveResumeState());
    return removed;
  }

  /// Remove from the queue by (stable) slot ID instead of a plain positional
  /// index, safe to call from swipe-to-dismiss even when the list changed
  /// midway.
  void removeQueueSlot(int slotId) {
    final pos = _playOrder.indexOf(slotId);
    if (pos == -1) return; // already removed or changed first, safe to ignore
    queueVersion++;
    removeFromQueue(pos);
  }

  /// Drag reorder on the Queue page, only the _playOrder sequence changes
  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _playOrder.length) return;
    if (newIndex < 0 || newIndex >= _playOrder.length) return;
    // A fade in flight holds a target by index; reordering shifts it.
    if (isCrossfadeActive) _abortCrossfadeForQueueEdit();
    queueVersion++;
    final moved = _playOrder.removeAt(oldIndex);
    _playOrder.insert(newIndex, moved);

    if (oldIndex == _posInOrder) {
      _posInOrder = newIndex;
    } else if (oldIndex < _posInOrder && newIndex >= _posInOrder) {
      _posInOrder--;
    } else if (oldIndex > _posInOrder && newIndex <= _posInOrder) {
      _posInOrder++;
    }
    // Order changed, so any cached preload is stale.
    notifyListeners();
  }

  double get playbackSpeed => _speed;

  /// Current pitch multiplier (1.0 = untouched).
  double get playbackPitch => _pitch;

  /// Current playback speed as a display string, for example "1.0x".
  String get playbackSpeedLabel => '${_speed.toStringAsFixed(1)}x';

  /// Set the playback speed, clamped to speedMin..speedMax and applied to
  /// every player that exists right now (the standby player is only touched
  /// when it already exists, it is never created just for this).
  /// The platform call is throttled, so a slider drag stays cheap, and the
  /// new value is persisted (debounced) for the next app run.
  /// Re-apply speed/pitch to the live player after preferences were replaced
  /// by a backup import (setters early-return when the value is unchanged).
  Future<void> reapplyAudioSettings() async {
    if (_disposed) return;
    await _applySpeedPitch();
  }

  Future<void> setPlaybackSpeed(double speed) async {
    if (_disposed) return;
    final clamped = speed.clamp(speedMin, speedMax).toDouble();
    if (clamped == _speed) return; // no real change, no notify and no apply
    _speed = clamped;
    notifyListeners();
    _scheduleSpeedPitchApply();
    _scheduleSpeedPitchPersist();
  }

  /// Set the pitch, clamped to pitchMin..pitchMax. Pitch is independent from
  /// speed: the tempo stays the same, only the tone height changes.
  Future<void> setPlaybackPitch(double pitch) async {
    if (_disposed) return;
    final clamped = pitch.clamp(pitchMin, pitchMax).toDouble();
    if (clamped == _pitch) return; // no real change, no notify and no apply
    _pitch = clamped;
    notifyListeners();
    _scheduleSpeedPitchApply();
    _scheduleSpeedPitchPersist();
  }

  /// Restore both speed and pitch to 1.0 in one call.
  Future<void> resetSpeedAndPitch() async {
    if (_disposed) return;
    _speed = 1.0;
    _pitch = 1.0;
    notifyListeners();
    _scheduleSpeedPitchApply();
    _scheduleSpeedPitchPersist();
  }

  /// Apply the current values now when the throttle window has passed, else
  /// queue exactly one trailing apply. That trailing call guarantees the last
  /// value always reaches the platform, while a drag stays limited to about
  /// one platform call per [speedPitchThrottleInterval].
  void _scheduleSpeedPitchApply() {
    if (_disposed) return;
    final last = _lastSpeedPitchApply;
    final since = last == null
        ? speedPitchThrottleInterval
        : DateTime.now().difference(last);
    if (_speedPitchApplyTimer != null) {
      // A trailing apply is already queued, it will pick up the newest value.
      return;
    }
    if (since >= speedPitchThrottleInterval) {
      _applySpeedPitchThrottled();
      return;
    }
    _speedPitchApplyTimer = Timer(speedPitchThrottleInterval - since, () {
      _speedPitchApplyTimer = null;
      _applySpeedPitchThrottled();
    });
  }

  Future<void> _applySpeedPitchThrottled() async {
    if (_disposed) return;
    _lastSpeedPitchApply = DateTime.now();
    await _applySpeedPitch();
  }

  /// Defer the prefs write so a slider drag never writes to disk more than
  /// once per [speedPitchPersistDelay].
  void _scheduleSpeedPitchPersist() {
    _speedPitchPersistTimer?.cancel();
    _speedPitchPersistTimer = Timer(
        speedPitchPersistDelay, _persistSpeedPitch);
  }

  Future<void> _persistSpeedPitch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefsSpeedKey, _speed);
      await prefs.setDouble(_prefsPitchKey, _pitch);
    } catch (e) {
      debugPrint('Speed/pitch save failed: $e');
    }
  }

  /// Push the current speed and pitch to every player in the service.
  /// Errors are logged only, so a change can never break playback.
  Future<void> _applySpeedPitch() async {
    try {
      await _activePlayer.setSpeed(_speed);
      await _activePlayer.setPitch(_pitch);
      // Mirror on the standby player only when it already exists, so this
      // call never creates it. A player created later copies the values in
      // _ensureCrossfadePlayer.
      await _crossfadePlayer?.setSpeed(_speed);
      await _crossfadePlayer?.setPitch(_pitch);
    } catch (e) {
      debugPrint('Failed to set speed/pitch: $e');
    }
  }

  /// Toggle shuffle WITHOUT changing the currently playing song, only
  /// reorders the songs AFTER it (when ON) or restores the original
  /// order (when OFF).
  void toggleShuffle() {
    setShuffle(!_shuffle);
  }

  /// Set the shuffle state explicitly (not a toggle), used by the
  /// "Shuffle" button so it always TURNS shuffle on instead of turning it off.
  void setShuffle(bool value) {
    // A fade in flight captured the pre-shuffle order; rebuilding the
    // order now would land the fade on a different song.
    if (isCrossfadeActive) _abortCrossfadeForQueueEdit();
    _shuffle = value;
    // Persist so a cold start comes back with the same setup.
    unawaited(_persistShuffleRepeat());
    final song = currentSong;
    if (song == null) {
      notifyListeners();
      return;
    }
    final currentQueueIndex = _playOrder[_posInOrder];

    if (_shuffle) {
      _playOrder = _shuffledTailAfter(currentQueueIndex);
      _posInOrder = 0;
    } else {
      _playOrder = List.generate(_queue.length, (i) => i);
      _posInOrder = currentQueueIndex;
    }
    // The MediaSession queue is republished on queueVersion changes, so
    // shuffling must bump it or the notification keeps the old order.
    queueVersion++;
    // Order changed, so any cached preload is stale.
    notifyListeners();
  }

  /// True when shuffle uses the weighted order (rare and long unplayed first).
  bool get smartShuffle => _smartShuffle;

  /// Enable or disable smart shuffle and persist the choice. Turning it on
  /// refreshes the play statistics, then reorders the songs after the current
  /// one so the change is visible right away.
  Future<void> setSmartShuffle(bool value) async {
    if (_smartShuffle == value) return;
    if (value) _abortCrossfadeForQueueEdit();
    _smartShuffle = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsSmartShuffleKey, value);
    } catch (e) {
      debugPrint('Smart shuffle save failed: $e');
    }
    if (!value) return;
    await refreshSmartShuffleStats();
    // Reorder the tail only when shuffle is active and something is playing,
    // so the current song is never interrupted.
    if (_shuffle && currentSong != null) {
      final currentQueueIndex = _playOrder[_posInOrder];
      _playOrder = _shuffledTailAfter(currentQueueIndex);
      _posInOrder = 0;
      queueVersion++;
      notifyListeners();
    }
  }

  /// Load the play counts used by smart shuffle from the listening history.
  /// The Song model carries no play count or last played field, so the counts
  /// come from DBHelper.getTopSongIds (all time, no date filter).
  ///
  /// The last played stamps are loaded here too. They used to be filled only
  /// by [_markSongPlayed] while the app ran, so every launch started with an
  /// empty map: each song scored the maximum staleness and the staleness half
  /// of the weight did nothing at all. Both maps now come from the database on
  /// the same pass, and [_markSongPlayed] still overwrites an entry the moment
  /// a song starts, so a song played in this session is never stale.
  ///
  /// Fire and forget: on failure the previous (or empty) maps stay in place
  /// and smart shuffle falls back to a plain shuffle.
  Future<void> refreshSmartShuffleStats() async {
    try {
      // DateTime(2000) was "all time", so call the all-time query directly:
      // it drops the per-row julianday() conversion on a full table scan.
      final rows = await DBHelper.instance.getTopSongIds(limit: 500);
      _playCounts = {for (final e in rows) e.key: e.value};
      final stamps = await DBHelper.instance.getLastPlayedStamps(limit: 500);
      // Merge, never replace: a song already played in this session has an in
      // memory stamp from _markSongPlayed that is newer than the row on disk,
      // so only fill a missing entry or one that the database moved forward.
      for (final entry in stamps.entries) {
        final current = _lastPlayTimes[entry.key];
        if (current == null || entry.value.isAfter(current)) {
          _lastPlayTimes[entry.key] = entry.value;
        }
      }
    } catch (e) {
      debugPrint('Smart shuffle stats load failed: $e');
    }
  }

  /// Remember that a song just started, so the next smart shuffle order can
  /// rank it lower. Called from every play path (normal load and crossfade).
  void _markSongPlayed(Song song) {
    _lastPlayTimes[song.id] = DateTime.now();
  }

  void cycleRepeatMode() {
    _repeatMode = SwaraRepeatMode.values[(_repeatMode.index + 1) % SwaraRepeatMode.values.length];
    unawaited(_persistShuffleRepeat());
    notifyListeners();
  }

  // Write shuffle and repeat to their dedicated keys. Called on every change
  // and best effort: a failed write only means the next cold start sees the
  // previous choice, which matches how other prefs behave.
  Future<void> _persistShuffleRepeat() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsShuffleKey, _shuffle);
      await prefs.setInt(_prefsRepeatModeKey, _repeatMode.index);
    } catch (e) {
      debugPrint('Shuffle/repeat persist failed: $e');
    }
  }

  /// Set the A-B repeat segment. Returns false when invalid: A must be
  /// before B, and both must fit inside the current track duration
  /// (when the duration is known).
  bool setABRepeat(Duration a, Duration b) {
    if (a < Duration.zero || a >= b) return false;
    final dur = _activePlayer.duration;
    if (dur != null && (b > dur || a >= dur)) return false;
    // A crossfade in flight would end this track and silently drop the A-B
    // segment a moment later, leaving the UI showing a loop that no longer
    // runs. A deliberate A-B choice wins over a pending automatic fade.
    _abortCrossfadeForQueueEdit();
    _abRepeatA = a;
    _abRepeatB = b;
    notifyListeners();
    return true;
  }

  /// Turn A-B repeat off.
  void clearABRepeat() {
    if (_abRepeatA == null && _abRepeatB == null) return;
    _clearABRepeatSilent();
    notifyListeners();
  }

  /// Drop the A-B segment without notifying. Used on track changes where
  /// the caller notifies anyway.
  void _clearABRepeatSilent() {
    _abRepeatA = null;
    _abRepeatB = null;
  }

  void setCrossfadeEnabled(bool value) {
    crossfadeEnabled = value;
    unawaited(SharedPreferences.getInstance().then((prefs) async {
      await prefs.setBool(_prefsCrossfadeEnabledKey, value);
    }).catchError((Object _) {}));
    if (!value) {
      // Abort instead of a bare cancel: the fade loop returns on the
      // generation mismatch without running its final volume restore, so a
      // disable in the middle of a fade left the audible player stuck at
      // 1-v. The abort also pauses the standby before it is released below.
      // When the standby player is currently audible, the release is
      // deferred to the next track change inside _releaseCrossfadePlayer.
      _abortCrossfadeForQueueEdit();
      _releaseCrossfadePlayer();
    } else {
      // Preload cache is only used when crossfade is off.
      }
    notifyListeners();
  }

  // Set the crossfade overlap, clamped to 0..12 seconds and persisted.
  // 0 keeps crossfade on but switches directly with no overlap.
  Future<void> setCrossfadeDuration(Duration duration) async {
    final clamped = duration.inSeconds
        .clamp(crossfadeMinSeconds, crossfadeMaxSeconds);
    crossfadeDuration = Duration(seconds: clamped);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefsCrossfadeSecondsKey, clamped);
    } catch (e) {
      debugPrint('Crossfade duration save failed: $e');
    }
  }

  // Same as setCrossfadeDuration but takes whole seconds from a slider.
  Future<void> setCrossfadeSeconds(int seconds) {
    return setCrossfadeDuration(Duration(seconds: seconds));
  }

  /// Time-based sleep timer with a countdown.
  /// [finishCurrentSong] true = do not stop right when the time runs out, but
  /// wait until the currently playing song ends before stopping.
  void setSleepTimer(Duration duration, {bool finishCurrentSong = false}) {
    _sleepTimer?.cancel();
    _cancelSleepFadeOut();
    sleepSongsRemaining = null; // time mode and song-count mode are mutually exclusive
    // A pending stop belongs to the timer that armed it. Starting a new
    // timer must clear it, otherwise a stale flag from an earlier session
    // (for example one that ended while the user navigated manually) would
    // stop the next session after a single song.
    _pendingSleepStop = false;
    sleepTimerEndTime = DateTime.now().add(duration);
    _finishCurrentSongOnSleep = finishCurrentSong;
    _sleepTimer = Timer(duration, () async {
      sleepTimerEndTime = null;
      if (_finishCurrentSongOnSleep) {
        _pendingSleepStop = true; // handled in _onTrackFinished()
      } else {
        await _startSleepFadeOut();
        return;
      }
      notifyListeners();
    });
    notifyListeners();
  }

  /// Song-count based sleep timer - stops automatically after N songs
  /// (counted from the currently playing song, inclusive).
  void setSleepTimerBySongs(int songCount) {
    _sleepTimer?.cancel();
    _cancelSleepFadeOut();
    sleepTimerEndTime = null; // time mode and song-count mode are mutually exclusive
    // Song count mode has its own stop decision, so no pending time based
    // stop may survive the switch.
    _pendingSleepStop = false;
    sleepSongsRemaining = songCount;
    notifyListeners();
  }

  /// True while the running time based timer waits for the current song to
  /// finish instead of stopping at once. Lets the UI seed its checkbox from
  /// the service instead of a stale local default.
  bool get finishCurrentSongOnSleep => _finishCurrentSongOnSleep;

  /// Update whether the running time based timer waits for the current
  /// song to finish instead of fading out at once.
  void setFinishCurrentSongOnSleep(bool value) {
    _finishCurrentSongOnSleep = value;
    // Turning the option off must also cancel an already armed pending stop,
    // otherwise the session still ends with the current song.
    if (!value) _pendingSleepStop = false;
    notifyListeners();
  }

  Duration? get sleepTimerRemaining {
    if (sleepTimerEndTime == null) return null;
    final remaining = sleepTimerEndTime!.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// True while the 30 second sleep fade out is running.
  bool get isSleepFadeOutActive => _sleepFadeActive;

  /// Cancel an in flight sleep fade and restore full volume.
  /// Used when the user cancels the timer or resumes playback mid fade.
  void _cancelSleepFadeOut() {
    if (!_sleepFadeActive) return;
    _sleepFadeGeneration++;
    _sleepFadeActive = false;
    // Restore full volume through the chain so a resume starts loud.
    // Errors are only logged because this runs from sync UI handlers.
    _vol(() => _setVol(_player, 1));
    _vol(() => (_crossfadePlayer == null ? Future<void>.value() : _setVol(_crossfadePlayer!, 1)));
  }

  /// Fade the audible output to 0 over [sleepFadeDuration] then pause.
  /// Cancels silently when the generation changes (user cancel or play).
  Future<void> _startSleepFadeOut() async {
    if (_disposed) return;
    _cancelPauseFade();
    // A crossfade in flight writes through the same volume chain and would
    // advance the track after the sleep stop; abort it before fading.
    _abortCrossfadeForQueueEdit();
    final isPlaying =
        _player.playing || (_crossfadePlayer?.playing ?? false);
    if (!isPlaying) {
      _logListening();
      await _unsubscribePosition();
      notifyListeners();
      return;
    }
    _sleepFadeActive = true;
    final generation = ++_sleepFadeGeneration;
    notifyListeners();
    const steps = 30;
    final stepDuration = sleepFadeDuration ~/ steps;
    for (int i = 1; i <= steps; i++) {
      await Future.delayed(stepDuration);
      if (_disposed) return;
      if (!_sleepFadeActive || generation != _sleepFadeGeneration) return;
      final v = (1 - i / steps).clamp(0.0, 1.0);
      await _vol(() => _setVol(_player, v));
      if (!_sleepFadeActive || generation != _sleepFadeGeneration) return;
      await _vol(
          () => (_crossfadePlayer == null ? Future<void>.value() : _setVol(_crossfadePlayer!, v)));
    }
    if (_disposed) return;
    if (!_sleepFadeActive || generation != _sleepFadeGeneration) return;
    _sleepFadeActive = false;
    _logListening();
    // Pause both players so playback really stops even mid crossfade.
    await _vol(() => _player.pause());
    await _vol(
        () => _crossfadePlayer?.pause() ?? Future<void>.value());
    // Reset volume for the next manual play.
    await _vol(() => _setVol(_player, 1));
    await _vol(
        () => (_crossfadePlayer == null ? Future<void>.value() : _setVol(_crossfadePlayer!, 1)));
    // No crossfade trigger needed while paused, save battery.
    await _unsubscribePosition();
    notifyListeners();
  }

  /// Prepare the next song file in the idle player when crossfade is off.
  /// Loads the file only (never plays). Errors are ignored silently
  /// apart from a debug log so preload never breaks playback.
  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepTimerEndTime = null;
    sleepSongsRemaining = null;
    _pendingSleepStop = false;
    _cancelSleepFadeOut();
    notifyListeners();
  }

  // ---------- Daily sleep schedule ----------

  /// Today target time for the configured hour and minute.
  DateTime _sleepScheduleTargetToday([DateTime? now]) {
    final n = now ?? DateTime.now();
    return DateTime(n.year, n.month, n.day, _sleepScheduleHour, _sleepScheduleMinute);
  }

  /// When a schedule is armed (or changed) at a moment when today's target
  /// time has already passed, today is marked as already served so the
  /// automatic session waits for tomorrow instead of firing retroactively.
  void _skipTodayIfAlreadyPast() {
    final now = DateTime.now();
    if (now.isAfter(_sleepScheduleTargetToday(now))) {
      _sleepScheduleFiredDay = _dayStamp(now);
    } else {
      _sleepScheduleFiredDay = null;
    }
  }

  /// True when a daily sleep schedule is armed.
  bool get sleepScheduleEnabled => _sleepScheduleEnabled;

  /// Scheduled hour in 24h format (0..23).
  int get sleepScheduleHour => _sleepScheduleHour;

  /// Scheduled minute (0..59).
  int get sleepScheduleMinute => _sleepScheduleMinute;

  /// Arm or disarm the daily sleep schedule and persist the flag. Enabling
  /// starts the single ticker, disabling cancels it, so no timer ever leaks.
  Future<void> setSleepScheduleEnabled(bool value) async {
    if (_sleepScheduleEnabled == value) return;
    _sleepScheduleEnabled = value;
    if (!value) {
      _stopSleepScheduleTicker();
    } else {
      // A freshly enabled schedule may still fire today, but only when the
      // configured time has not passed yet.
      _skipTodayIfAlreadyPast();
      _startSleepScheduleTicker();
      _checkSleepSchedule();
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsSleepScheduleEnabledKey, value);
    } catch (e) {
      debugPrint('Sleep schedule save failed: $e');
    }
  }

  /// Change the scheduled time. Values outside the valid range are clamped.
  Future<void> setSleepScheduleTime(int hour, int minute) async {
    final h = hour.clamp(0, 23).toInt();
    final m = minute.clamp(0, 59).toInt();
    if (h == _sleepScheduleHour && m == _sleepScheduleMinute) return;
    _sleepScheduleHour = h;
    _sleepScheduleMinute = m;
    // A new time deserves a fresh chance today, unless it already passed.
    _skipTodayIfAlreadyPast();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefsSleepScheduleHourKey, h);
      await prefs.setInt(_prefsSleepScheduleMinuteKey, m);
    } catch (e) {
      debugPrint('Sleep schedule time save failed: $e');
    }
    if (_sleepScheduleEnabled) _checkSleepSchedule();
  }

  /// (Re)start the schedule ticker. Cancels first, so only one timer ever
  /// exists no matter how often this is called.
  void _startSleepScheduleTicker() {
    _stopSleepScheduleTicker();
    if (_disposed || !_sleepScheduleEnabled) return;
    _sleepScheduleTicker =
        Timer.periodic(sleepScheduleTickInterval, (_) => _checkSleepSchedule());
  }

  void _stopSleepScheduleTicker() {
    _sleepScheduleTicker?.cancel();
    _sleepScheduleTicker = null;
  }

  /// Day stamp used to make sure the schedule fires at most once per day.
  static String _dayStamp(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// True while a sleep timer, song countdown or fade out is already running.
  bool get _sleepSessionActive =>
      sleepTimerEndTime != null ||
      sleepSongsRemaining != null ||
      _sleepFadeActive;

  /// Poll callback for the daily schedule. Fires the automatic 30 minute
  /// session only when the configured time has been reached today, nothing is
  /// already scheduled, and the schedule has not run yet on this day.
  void _checkSleepSchedule() {
    if (_disposed || !_sleepScheduleEnabled) return;
    if (_sleepSessionActive) return;
    final now = DateTime.now();
    final today = _dayStamp(now);
    if (_sleepScheduleFiredDay == today) return;
    // Only trigger once the configured time has been reached, so a schedule
    // set for a later hour today never fires early.
    if (now.isBefore(_sleepScheduleTargetToday(now))) return;
    _sleepScheduleFiredDay = today;
    setSleepTimer(sleepScheduleDuration);
  }

  /// Shared natural track end completion used by both the normal completion
  /// listener and the crossfade swap path. Applies the sleep decrement first,
  /// then the pending sleep stop, then the repeat one decision. Stop paths
  /// pause both players, restore full volume on both, stop position updates,
  /// and notify. Returns whether playback should continue to the next song.
  _TrackEndDecision _onNaturalTrackEnd() {
    // Song count mode: decrement by 1, stop when exhausted.
    if (sleepSongsRemaining != null) {
      sleepSongsRemaining = sleepSongsRemaining! - 1;
      if (sleepSongsRemaining! <= 0) {
        sleepSongsRemaining = null;
        _logListening();
        // Fire and forget with an error guard, called from sync listeners.
        _pauseBothForSleep();
        // Stop position updates while paused to save battery.
        _unsubscribePosition();
        notifyListeners();
        return _TrackEndDecision.stop;
      }
    }
    // Time mode with finish last song: the song that just ended was the last one.
    if (_pendingSleepStop) {
      _pendingSleepStop = false;
      _logListening();
      _pauseBothForSleep();
      // Stop position updates while paused to save battery.
      _unsubscribePosition();
      notifyListeners();
      return _TrackEndDecision.stop;
    }
    if (_repeatMode == SwaraRepeatMode.one) {
      return _TrackEndDecision.repeatOne;
    }
    return _TrackEndDecision.advance;
  }

  /// Pause both players for a sleep stop and always restore full volume on
  /// both, so the next manual play starts loud.
  void _pauseBothForSleep() {
    // A fade that is still running must not keep playing or advance the
    // position after the sleep decision, and no A-B loop may re-arm itself
    // on the next manual play.
    _abortCrossfadeForQueueEdit();
    _clearABRepeatSilent();
    unawaited(_vol(() => _player.pause()).then((_) => _vol(() => _setVol(_player, 1))));
    final standby = _crossfadePlayer;
    if (standby == null) return;
    unawaited(_vol(() => standby.pause()).then((_) => _vol(() => _setVol(standby, 1)))
        .catchError((Object e) {
      debugPrint('Failed to pause for sleep timer: $e');
    }));
  }

  void _onTrackFinished() {
    if (_disposed) return;
    final decision = _onNaturalTrackEnd();
    if (decision == _TrackEndDecision.stop) return;

    if (decision == _TrackEndDecision.repeatOne) {
      // Repeat one restarts the same song on the main player. Without bumping
      // the generation and stopping the standby player, a crossfade that was
      // still fading in kept playing at a low volume in the background.
      _playGeneration++;
      _stopStandbyPlayer();
      _usingCrossfadePlayer = false;
      _cancelCrossfade();
      _cancelPauseFade();
      if (!crossfadeEnabled) _releaseCrossfadePlayer();
      _playCurrent().then((_) {}, onError: (Object e) {
        debugPrint('Failed repeat-one: $e');
      });
      return;
    }
    // Nothing follows the last song with repeat off: pause instead of
    // leaving the player completed but reported as still playing.
    if (_computeNextPosition() == null) {
      unawaited(_stopAtQueueEnd());
      return;
    }
    next().then((_) {}, onError: (Object e) {
      debugPrint('Failed next: $e');
    });
  }

  /// The last song finished and nothing follows: pause both players and
  /// rewind, so the UI, the notification and the widget stop claiming
  /// playback and the next Play starts the song from the beginning.
  Future<void> _stopAtQueueEnd() async {
    if (_disposed) return;
    _cancelPauseFade();
    _cancelCrossfade();
    _pendingSleepStop = false;
    _usingCrossfadePlayer = false;
    _completionHandled = true;
    try {
      await _vol(() async {
        await _player.pause();
        await _setVol(_player, 1);
        final standby = _crossfadePlayer;
        if (standby != null) {
          await standby.pause();
          await _setVol(standby, 1);
        }
      });
      await _player.seek(Duration.zero);
    } catch (e) {
      debugPrint('Queue end stop failed: $e');
    }
    await _unsubscribePosition();
    _suspendAutoActions = false;
    unawaited(_saveResumeState());
    notifyListeners();
  }

  void _logListening() {
    if (_disposed) return;
    if (_playStartedAt == null || currentSong == null) return;
    final elapsed = DateTime.now().difference(_playStartedAt!).inMilliseconds;
    _accumulatedListenedMs += elapsed;
    _playStartedAt = null;

    if (_accumulatedListenedMs > 1000) {
      // Do not await here (called from a sync listener) but catch
      // errors so a corrupt DB or full disk cannot become an unhandled async error.
      DBHelper.instance
          .addListeningEntry(ListeningEntry(
        songId: currentSong!.id,
        timestamp: DateTime.now(),
        listenedMs: _accumulatedListenedMs,
      ))
          .then((_) => DBHelper.invalidateDashboardCache())
          .catchError((e) {
        debugPrint('Failed to save listening history: $e');
      });
    }
    _accumulatedListenedMs = 0;
  }

  @override
  void dispose() {
    // NOTE: _disposed is set at the very END of this method on purpose.
    // _logListening() bails out when _disposed is true, so flagging it first
    // would silently drop the final listening history flush.
    _cancelCrossfade();
    _sleepFadeGeneration++;
    _sleepFadeActive = false;
    _pauseFadeGeneration++;
    _pauseFadeOutActive = false;
    _logListening();
    _sleepTimer?.cancel();
    // Fire and forget: dispose is sync, the cancel future still runs.
    _unsubscribePosition();
    _playerStateSub?.cancel();
    _crossfadeStateSub?.cancel();
    _effectStateSub?.cancel();
    _effectCrossfadeSub?.cancel();
    _interruptionSub?.cancel();
    _interruptionSub = null;
    // The periodic resume save must not keep the singleton alive or write
    // preferences forever after the app is torn down.
    _resumeSaveTimer?.cancel();
    _resumeSaveTimer = null;
    _sleepScheduleTicker?.cancel();
    _sleepScheduleTicker = null;
    _speedPitchApplyTimer?.cancel();
    _speedPitchApplyTimer = null;
    // A pending speed/pitch write must still reach disk.
    if (_speedPitchPersistTimer?.isActive ?? false) {
      _speedPitchPersistTimer!.cancel();
      unawaited(_persistSpeedPitch());
    }
    _speedPitchPersistTimer = null;
    // ChangeNotifier.dispose() is sync void, never turn it into a Future.
    // Players are disposed fire and forget because the singleton lives for the whole app run.
    _player.dispose().catchError((e) {
      debugPrint('Failed to dispose player: $e');
    });
    _crossfadePlayer?.dispose().catchError((e) {
      debugPrint('Failed to dispose crossfade player: $e');
    });
    _crossfadePlayer = null;
    _trimByPlayer.clear();
    _songByPlayer.clear();
    _lastEffectEmit.clear();
    lyricsRevision.dispose();
    unawaited(EqualizerService.instance.release());
    unawaited(AudioEnhancementsService.instance.release());
    unawaited(LoudnessService.instance.release());
    // Everything above needed _disposed to be false. Set it last, right
    // before super.dispose(), so no async callback can slip in afterwards.
    _disposed = true;
    super.dispose();
  }
}
