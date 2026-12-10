import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:swara/l10n/v8_strings.dart';
import 'package:swara/providers/language_provider.dart';
import 'db_helper.dart';
import 'extra_features_service.dart';
import 'player_service.dart';
import 'swara_browse_catalog.dart';

/// Thin adapter over [PlayerService]. Translates state into the Android
/// MediaSession for notifications, the lockscreen, and the foreground service.
///
/// Notification buttons: Shuffle | Previous | Play/Pause | Next | Repeat
/// (using the state aware drawables committed under android/app/src/main/res)
class SwaraAudioHandler extends BaseAudioHandler {
  Timer? _positionTicker;
  // Debounce timer for re-publishing the full MediaSession queue after
  // queue mutations (drag reorder storms).
  Timer? _queueRepublishTimer;
  // Last values seen by _syncState, used by the ticker to decide
  // between a cheap position update and a full state sync.
  int? _lastSongId;
  bool? _lastPlaying;
  String _lastNotifyFingerprint = '';
  // Fingerprint of the last queue pushed to the MediaSession.
  // Used to avoid re-sending a large queue on every tick.
  String? _lastQueueFingerprint;
  // Size of the window actually published to the MediaSession. The player's
  // full queue can be much larger, so the index must be bounded by this.
  int _publishedQueueLength = 0;

  // Notification icon names. The off icons are plain glyphs while the on
  // icons carry a solid marker, so the active state stays clear in the
  // notification shade where colors are stripped to a white mask.
  static const _shuffleOffIcon = 'drawable/ic_notif_shuffle';
  static const _shuffleOnIcon = 'drawable/ic_notif_shuffle_on';
  static const _repeatOffIcon = 'drawable/ic_notif_repeat';
  static const _repeatAllIcon = 'drawable/ic_notif_repeat_on';
  static const _repeatOneIcon = 'drawable/ic_notif_repeat_one';

  /// Shuffle button with an icon that reflects the live shuffle state.
  MediaControl _shuffleControl(bool enabled) {
    return MediaControl(
      androidIcon: enabled ? _shuffleOnIcon : _shuffleOffIcon,
      label: lookupAppLocalizations(LanguageProvider.instance.locale).notificationShuffle,
      action: MediaAction.custom,
      customAction: const CustomMediaAction(name: 'shuffle'),
    );
  }

  /// Repeat button with one icon per repeat mode: off, all, and one.
  MediaControl _repeatControl(SwaraRepeatMode mode) {
    switch (mode) {
      case SwaraRepeatMode.one:
        return MediaControl(
          androidIcon: _repeatOneIcon,
          label: lookupAppLocalizations(LanguageProvider.instance.locale).notificationRepeat,
          action: MediaAction.custom,
          customAction: const CustomMediaAction(name: 'repeat'),
        );
      case SwaraRepeatMode.all:
        return MediaControl(
          androidIcon: _repeatAllIcon,
          label: lookupAppLocalizations(LanguageProvider.instance.locale).notificationRepeat,
          action: MediaAction.custom,
          customAction: const CustomMediaAction(name: 'repeat'),
        );
      case SwaraRepeatMode.off:
        return MediaControl(
          androidIcon: _repeatOffIcon,
          label: lookupAppLocalizations(LanguageProvider.instance.locale).notificationRepeat,
          action: MediaAction.custom,
          customAction: const CustomMediaAction(name: 'repeat'),
        );
    }
  }

  SwaraAudioHandler() {
    PlayerService.instance.addListener(_syncState);
    _positionTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      try {
        final ps = PlayerService.instance;
        // Update the position cheaply while playing. Run a full sync
        // only when the track or the playing state actually changed.
        if (!ps.player.playing) return;
        final songId = ps.currentSong?.id;
        if (songId != _lastSongId || ps.player.playing != _lastPlaying) {
          _syncState();
        } else {
          _updatePosition();
        }
      } catch (e) {
        debugPrint('Failed to sync audio handler: $e');
      }
    });
    _syncState();
  }

  bool _disposed = false;

  /// True once this handler has been torn down. Guarded so a second call is a
  /// no-op instead of touching an already cancelled ticker.
  bool get isHandlerDisposed => _disposed;

  /// Real teardown: drop the PlayerService listener and cancel the ticker.
  ///
  /// Only called from a lifecycle callback that actually destroys the handler,
  /// never from a transport command. audio_service 0.18 exposes no onDestroy
  /// for the handler, and onTaskRemoved cannot be used here either: Android
  /// fires it when the user merely swipes the task away from recents while
  /// playback continues, which is not a teardown. So the listener removal
  /// stays here, idempotent and explicit, for whoever owns the handler
  /// lifetime.
  void disposeHandler() {
    if (_disposed) return;
    _disposed = true;
    _positionTicker?.cancel();
    _positionTicker = null;
    _queueRepublishTimer?.cancel();
    _queueRepublishTimer = null;
    try {
      PlayerService.instance.removeListener(_syncState);
    } catch (_) {}
  }

  // Memo of art path to notification Uri. _syncState runs on every player
  // notification (volume drags, crossfade steps), and an existsSync per call
  // put a synchronous syscall on the UI thread each time. A deleted file
  // after caching is harmless: the notification just shows no art.
  final Map<String, Uri?> _artUriCache = {};

  Uri? _safeArtUri(String? path) {
    if (path == null || path.isEmpty) return null;
    if (_artUriCache.containsKey(path)) return _artUriCache[path];
    Uri? result;
    try {
      final file = File(path);
      // Guard against path traversal / deleted files breaking the notification.
      if (file.existsSync()) {
        result = Uri.file(path);
      }
    } catch (_) {
      result = null;
    }
    // Evict the oldest half of the art cache instead of clearing it all:
    // a full clear re-checks every file on disk at once.
    if (_artUriCache.length >= 256) {
      final keep = _artUriCache.entries
          .toList()
          .sublist(_artUriCache.length ~/ 2)
          .map((e) => e.key)
          .toSet();
      _artUriCache.removeWhere((key, _) => !keep.contains(key));
    }
    _artUriCache[path] = result;
    return result;
  }

  // Number of songs published to the MediaSession around the current one.
  // A 10k library must not be serialized over the platform channel on every
  // track change; the window still covers the next several songs.
  static const int _queueWindowBefore = 5;
  static const int _queueWindowTotal = 40;
  int _queueWindowStart = 0;

  // Build and publish a bounded MediaSession queue window in playback order.
  // Called from the debounced timer, never directly from the notify path.
  void _publishQueue(PlayerService ps) {
    if (_disposed) return;
    // Per-index accessors, not ps.queue/ps.queueSlotIds: those materialize the
    // whole queue (two 10k-element lists) only for 40 entries to be used.
    final current = ps.currentIndex;
    final length = ps.queueOrderLength;
    final start =
        (current - _queueWindowBefore).clamp(0, length == 0 ? 0 : length - 1);
    final end = (start + _queueWindowTotal).clamp(0, length);
    _queueWindowStart = start;
    final items = <MediaItem>[];
    for (var i = start; i < end; i++) {
      final song = ps.songAtOrderIndex(i);
      if (song == null) continue;
      items.add(MediaItem(
        id: 'queue_${ps.queueSlotIdAt(i) ?? i}_${song.filePath}',
        title: song.title,
        artist: song.artist,
        album: song.album,
        duration: Duration(milliseconds: song.durationMs),
        artUri: _safeArtUri(song.albumArtPath),
      ));
    }
    try {
      queue.add(items);
      _publishedQueueLength = items.length;
      queueTitle.add(
          lookupAppLocalizations(LanguageProvider.instance.locale).queueTitle);
      // The active item index is relative to the published window; republish
      // it together with the window so it never points at the wrong song.
      final active = (current - start).clamp(0, items.isEmpty ? 0 : items.length - 1);
      playbackState.add(playbackState.value.copyWith(queueIndex: active));
    } catch (_) {
      // A dead session must never crash a timer callback.
    }
  }

  void _syncState() {
    final ps = PlayerService.instance;
    final song = ps.currentSong;
    final queueVersion = ps.queueVersion;
    // Decide FIRST whether the queue actually changed. Building the MediaItem
    // list allocates one object per queue entry, and _syncState runs on every
    // PlayerService notification (volume drag, favourite toggle, speed change,
    // crossfade steps). queueVersion bumps on every queue mutation and
    // reorder, so it alone is a sufficient invalidation token; building the
    // slot id list here would allocate an O(queue) list per notify.
    // A full republish is debounced: a drag-reorder storm emits many bumps,
    // but the MediaSession only needs a settled queue, not every step.
    // Include the current index: a crossfade flip changes the audible song
    // without a queue mutation, but the MediaSession window must re-center.
    final fingerprint = '$queueVersion:${ps.currentIndex}';
    if (fingerprint != _lastQueueFingerprint) {
      _lastQueueFingerprint = fingerprint;
      _queueRepublishTimer?.cancel();
      _queueRepublishTimer = Timer(const Duration(milliseconds: 200), () {
        _publishQueue(ps);
      });
    }
    final currentIndex = ps.currentIndex;
    final playing = ps.player.playing;
    // Most PlayerService notifications change nothing the notification shows
    // (favourite, speed, trim edits). Skip the whole media item and control
    // republish in that case; the 1 s ticker keeps the clock current.
    final notifyFingerprint = '${song?.id}|$playing|${ps.isShuffle}|'
        '${ps.repeatMode.index}|$currentIndex|${song?.albumArtPath ?? ''}|'
        '${song?.title}|${song?.artist}|${song?.album}|'
        '${song?.durationMs}|${song?.filePath}';
    if (notifyFingerprint == _lastNotifyFingerprint) {
      _lastSongId = song?.id;
      _lastPlaying = playing;
      return;
    }
    _lastNotifyFingerprint = notifyFingerprint;
    // The media item id is built with queueSlotIdAt, an O(1) lookup; the
    // materialized slot id list only exists inside the branch above.
    final currentItem = song == null
        ? null
        : MediaItem(
            id: 'queue_${ps.queueSlotIdAt(currentIndex) ?? 0}_${song.filePath}',
            title: song.title,
            artist: song.artist,
            album: song.album,
            duration: Duration(milliseconds: song.durationMs),
            artUri: _safeArtUri(song.albumArtPath),
          );
    mediaItem.add(currentItem);

    // The window start is owned by the debounced _publishQueue. Until it
    // catches up, clamp the relative index so a wrap or a fast jump cannot
    // point at a negative slot or one beyond the published window.
    final publishedLength = ps.queueOrderLength;
    final windowLength = _publishedQueueLength > 0 &&
            _publishedQueueLength < publishedLength
        ? _publishedQueueLength
        : publishedLength;
    final relativeIndex = currentIndex - _queueWindowStart;
    // Pick each icon from the live PlayerService state, so the notification
    // always shows whether shuffle and repeat are active. Five combinations
    // are possible: shuffle on/off crossed with repeat off/all/one.
    final shuffleControl = _shuffleControl(ps.isShuffle);
    final repeatControl = _repeatControl(ps.repeatMode);
    final l10n =
        lookupAppLocalizations(LanguageProvider.instance.locale);
    final sleepControl = MediaControl(
      androidIcon: 'drawable/ic_notif_sleep',
      label: l10n.notificationSleep15,
      action: MediaAction.custom,
      customAction: const CustomMediaAction(name: 'sleep15'),
    );
    final favoriteControl = MediaControl(
      androidIcon: 'drawable/ic_notif_favorite',
      label: l10n.notificationFavorite,
      action: MediaAction.custom,
      customAction: const CustomMediaAction(name: 'favorite'),
    );
    // Ten second jumps on the current track, also reachable from headset
    // buttons and Android Auto through the rewind/fastForward overrides.
    final rewindControl = MediaControl(
      androidIcon: 'drawable/ic_widget_prev',
      label: V8.notificationRewind,
      action: MediaAction.rewind,
    );
    final forwardControl = MediaControl(
      androidIcon: 'drawable/ic_widget_next',
      label: V8.notificationForward,
      action: MediaAction.fastForward,
    );
    playbackState.add(
      playbackState.value.copyWith(
        controls: NotificationStyleService.compactSync
            ? [
                MediaControl.skipToPrevious,
                playing ? MediaControl.pause : MediaControl.play,
                MediaControl.skipToNext,
              ]
            : [
                shuffleControl,
                rewindControl,
                MediaControl.skipToPrevious,
                playing ? MediaControl.pause : MediaControl.play,
                MediaControl.skipToNext,
                forwardControl,
                sleepControl,
                favoriteControl,
                repeatControl,
              ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.rewind,
          MediaAction.fastForward,
          MediaAction.skipToPrevious,
          MediaAction.skipToNext,
          MediaAction.skipToQueueItem,
          MediaAction.play,
          MediaAction.pause,
          MediaAction.stop,
        },
        // Compact indices point into the list above: the three transport
        // buttons in the full layout, everything in the compact one.
        androidCompactActionIndices:
            NotificationStyleService.compactSync ? const [0, 1, 2] : const [2, 3, 4],
        // No song loaded means nothing can play: say idle instead of
        // advertising a live session the user cannot act on.
        processingState: song == null
            ? AudioProcessingState.idle
            : AudioProcessingState.ready,
        playing: playing,
        updatePosition: ps.player.position,
        speed: ps.player.speed,
        queueIndex:
            (currentIndex >= 0 &&
                    currentIndex < ps.queueOrderLength &&
                    publishedLength > 0)
                ? relativeIndex.clamp(0, windowLength > 0 ? windowLength - 1 : 0)
                : null,
      ),
    );
    _lastSongId = song?.id;
    _lastPlaying = playing;
  }

  /// Lightweight position update for the 1 second ticker. Refreshes only
  /// the playback position without rebuilding the media item, so the
  /// notification costs almost nothing while the song keeps playing.
  void _updatePosition() {
    final ps = PlayerService.instance;
    playbackState.add(
      playbackState.value.copyWith(
        updatePosition: ps.player.position,
        speed: ps.player.speed,
      ),
    );
  }

  @override
  Future<void> play() async {
    if (!PlayerService.instance.player.playing) {
      await PlayerService.instance.togglePlayPause();
    }
  }

  @override
  Future<void> pause() async {
    if (PlayerService.instance.player.playing ||
        PlayerService.instance.isSleepFadeOutActive) {
      await PlayerService.instance.pausePlayback();
    }
  }

  @override
  Future<void> skipToNext() => PlayerService.instance.next();

  @override
  Future<void> skipToPrevious() => PlayerService.instance.smartPrevious();

  @override
  Future<void> skipToQueueItem(int? index) async {
    // Resolve the stable slot id from the published MediaItem instead of
    // adding a cached window offset: the window may have re-centered between
    // the user's tap and this callback.
    try {
      if (index == null) return;
      final published = queue.value;
      if (index < 0 || index >= published.length) return;
      await _playMediaItem(published[index].id);
    } catch (e) {
      debugPrint('skipToQueueItem failed: $e');
    }
  }

  /// Android Auto, Wear and Assistant tap a browse item through
  /// playFromMediaId, with the same `queue_<slotId>_<path>` id we publish.
  @override
  Future<void> playFromMediaId(String mediaId, [Map<String, dynamic>? extras]) async {
    try {
      await _playMediaItem(mediaId);
    } catch (e) {
      debugPrint('playFromMediaId failed: $e');
    }
  }

  Future<void> _playMediaItem(String mediaId) async {
    if (!mediaId.startsWith('queue_')) return;
    final rest = mediaId.substring('queue_'.length);
    final separator = rest.indexOf('_');
    if (separator <= 0) return;
    final slotId = int.tryParse(rest.substring(0, separator));
    final path = rest.substring(separator + 1);
    if (slotId == null || path.isEmpty) return;
    final ps = PlayerService.instance;
    final pos = ps.queuePosForSlot(slotId);
    // Only trust the slot when it still points at the same file. A queue
    // mutation or a cold restore can otherwise remap the id to a new song.
    if (pos != null && pos >= 0 && pos < ps.queueOrderLength) {
      if (ps.songAtOrderIndex(pos)?.filePath == path) {
        await ps.playAtQueueIndex(pos);
        return;
      }
    }
    // Browse leaves from the DB carry slot -1. Never replace the queue here:
    // an Android Auto tap must leave the user's playlist and order intact.
    // Under shuffle the queue index is not a play-order index. Search play
    // order directly so a browse tap plays the song the user selected.
    var inQueue = -1;
    for (var i = 0; i < ps.queueOrderLength; i++) {
      if (ps.songAtOrderIndex(i)?.filePath == path) {
        inQueue = i;
        break;
      }
    }
    if (inQueue >= 0) {
      await ps.playAtQueueIndex(inQueue);
      return;
    }
    final song = await DBHelper.instance.getSongByFilePath(path);
    if (song == null) return;
    await ps.addToQueueEnd(song);
    await ps.playAtQueueIndex(ps.queueOrderLength - 1);
  }

  @override
  Future<List<MediaItem>> getChildren(String parentMediaId,
      [Map<String, dynamic>? options]) =>
      SwaraBrowseCatalog.childrenFor(parentMediaId, options);

  @override
  Future<List<MediaItem>> search(String query,
          [Map<String, dynamic>? extras]) =>
      SwaraBrowseCatalog.search(query);

  @override
  Future<void> playFromSearch(String query,
      [Map<String, dynamic>? extras]) async {
    try {
      await PlayerService.instance.ready
          .timeout(const Duration(seconds: 3))
          .catchError((Object _) {});
      String extra(String key) => extras?[key]?.toString().trim() ?? '';
      final artist = extra('android.media.extra.ARTIST').isNotEmpty
          ? extra('android.media.extra.ARTIST')
          : extra('artist');
      final title = extra('android.media.extra.TITLE').isNotEmpty
          ? extra('android.media.extra.TITLE')
          : extra('title');
      final album = extra('android.media.extra.ALBUM').isNotEmpty
          ? extra('android.media.extra.ALBUM')
          : extra('album');
      // With both fields supplied, require them in the same row. One
      // substring query per column cannot express that.
      if (title.isNotEmpty && artist.isNotEmpty) {
        final combined =
            await SwaraBrowseCatalog.searchByTitleAndArtist(title, artist);
        if (combined.isNotEmpty) {
          await _playMediaItem(combined.first.id);
          return;
        }
      }
      // Offline collection commands. These are unambiguous phrases, so they
      // run before the fuzzy title search.
      final lower = query.trim().toLowerCase();
      final excluded = await DBHelper.instance.getExcludedFolders();
      if (lower == 'unplayed' ||
          lower == 'belum diputar' ||
          lower == 'play unplayed' ||
          lower == 'putar belum diputar') {
        final songs = await DBHelper.instance.getUnplayedSongs(
            limit: 50, offset: 0, excludedFolders: excluded);
        if (songs.isNotEmpty) {
          await PlayerService.instance.setQueueAndPlay(songs, 0);
          return;
        }
      }
      if (lower == 'top rated' ||
          lower == 'rating tertinggi' ||
          lower == 'play top rated') {
        final songs = await DBHelper.instance.getRatedSongs(
            minRating: 4, limit: 50, offset: 0, excludedFolders: excluded);
        if (songs.isNotEmpty) {
          await PlayerService.instance.setQueueAndPlay(songs, 0);
          return;
        }
      }
      final labelMatch = RegExp(r'^(?:play |putar )?(?:label|berlabel)\s+(.+)$')
          .firstMatch(lower);
      if (labelMatch != null) {
        final label = labelMatch.group(1)!.trim();
        final songs = await DBHelper.instance.getSongsByLabel(
            label, limit: 50, offset: 0, excludedFolders: excluded);
        if (songs.isNotEmpty) {
          await PlayerService.instance.setQueueAndPlay(songs, 0);
          return;
        }
      }
      final playlistMatch = RegExp(r'^(?:play |putar )?(?:playlist|daftar putar)\s+(.+)$')
          .firstMatch(lower);
      if (playlistMatch != null) {
        final name = playlistMatch.group(1)!.trim();
        final rows = await DBHelper.instance.getPlaylistsPage(limit: 200, offset: 0);
        final match = rows.firstWhere(
          (p) => (p['name'] as String? ?? '').toLowerCase() == name,
          orElse: () => const <String, Object?>{},
        );
        final id = (match['id'] as num?)?.toInt();
        if (id != null) {
          final songs = await DBHelper.instance.getSongsInPlaylistPage(
              id, limit: 200, offset: 0, excludedFolders: excluded);
          if (songs.isNotEmpty) {
            await PlayerService.instance.setQueueAndPlay(songs, 0);
            return;
          }
        }
      }
      final folderMatch = RegExp(r'^(?:play |putar )?folder\s+(.+)$')
          .firstMatch(lower);
      if (folderMatch != null) {
        final folder = folderMatch.group(1)!.trim();
        final songs = await DBHelper.instance.getSongsByFolderPage(
            folder,
            limit: 200,
            offset: 0,
            excludedFolders: excluded);
        if (songs.isNotEmpty) {
          await PlayerService.instance.setQueueAndPlay(songs, 0);
          return;
        }
      }
      final genreMatch = RegExp(r'^(?:play |putar )?genre\s+(.+)$')
          .firstMatch(lower);
      if (genreMatch != null) {
        final genre = genreMatch.group(1)!.trim();
        final songs = await DBHelper.instance.getSongsByGenre(
            genre, limit: 50, offset: 0, excludedFolders: excluded);
        if (songs.isNotEmpty) {
          await PlayerService.instance.setQueueAndPlay(songs, 0);
          return;
        }
      }
      // Structured metadata wins over a broad spoken query.
      final terms = <String>[
        if (artist.isNotEmpty && title.isNotEmpty) '$artist $title',
        if (title.isNotEmpty) title,
        if (artist.isNotEmpty) artist,
        if (album.isNotEmpty) album,
        query.trim(),
      ];
      for (final term in terms.where((t) => t.isNotEmpty)) {
        final hits = await SwaraBrowseCatalog.search(term, 1);
        if (hits.isEmpty) continue;
        await _playMediaItem(hits.first.id);
        return;
      }
    } catch (e) {
      debugPrint('playFromSearch failed: $e');
    }
  }

  @override
  Future<void> seek(Duration position) =>
      PlayerService.instance.seekFromExternal(position);

  /// Step used by the notification rewind and fast forward buttons.
  static const Duration seekStep = Duration(seconds: 10);

  @override
  Future<void> rewind() => _seekBy(-seekStep);

  @override
  Future<void> fastForward() => _seekBy(seekStep);

  /// Relative seek clamped to the track, shared by the notification buttons
  /// and any external client (headset, Android Auto) that sends the command.
  Future<void> _seekBy(Duration delta) async {
    final ps = PlayerService.instance;
    var target = ps.player.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    final duration = ps.player.duration;
    if (duration != null && target > duration) target = duration;
    await ps.seekFromExternal(target);
  }

  @override
  Future<dynamic> customAction(String name,
      [Map<String, dynamic>? extras]) async {
    switch (name) {
      case 'shuffle':
        // Each action calls notifyListeners, which already invokes
        // _syncState through the PlayerService listener. A second call here
        // republished the whole session twice per tap.
        PlayerService.instance.toggleShuffle();
        break;
      case 'repeat':
        PlayerService.instance.cycleRepeatMode();
        break;
      case 'sleep15':
        PlayerService.instance.setSleepTimer(const Duration(minutes: 15));
        break;
      case 'favorite':
        // A notification tap can arrive before a cold-start resume finishes.
        await PlayerService.instance.ready
            .timeout(const Duration(seconds: 3))
            .catchError((Object _) {});
        final song = PlayerService.instance.currentSong;
        if (song != null) {
          final next = !song.isFavorite;
          await DBHelper.instance.setFavorite(song.id, next);
          song.isFavorite = next;
          PlayerService.instance.syncQueueSong(song);
          // syncQueueSong skips the current (identical) object, so force a
          // notify to refresh favorite icons in the app UI as well.
          // syncUiState notifies the listener that publishes the session.
          PlayerService.instance.syncUiState();
        }
        break;
    }
  }

  /// A MediaSession stop means "stop the music", not "throw this handler away".
  ///
  /// This used to call disposeHandler(), which removed the PlayerService
  /// listener and cancelled the position ticker, and then super.stop(), which
  /// pushes the MediaSession to idle. Android, a headset button, or the Google
  /// Assistant can send a stop at any moment. After that PlayerService kept
  /// calling notifyListeners with nothing listening, so the title, the
  /// position, and the Shuffle and Repeat icons in the notification froze until
  /// the app was restarted.
  ///
  /// Now the listener and the ticker stay attached: stop pauses playback
  /// through PlayerService so its own state stays consistent, then re-syncs
  /// the MediaSession right away instead of waiting for the next event.
  ///
  /// super.stop() is intentionally not called. It sets processingState to idle,
  /// which makes audio_service stop the Android service and hides the
  /// notification, and it awaits a playback state that is idle, which can never
  /// arrive once the sync below pushes processingState back to ready. Pausing
  /// instead keeps the notification alive, showing the play button, so
  /// playback can start again from the notification or from the UI and the
  /// notification keeps moving.
  @override
  Future<void> stop() async {
    if (_disposed) return;
    final ps = PlayerService.instance;
    try {
      // Use the PlayerService pause path (with its fade and its own listener
      // bookkeeping) rather than touching the player directly.
      if (ps.player.playing || ps.isSleepFadeOutActive) {
        await ps.pausePlayback();
      }
    } catch (e) {
      debugPrint('MediaSession stop failed: $e');
    }
    if (_disposed) return;
    // Push the paused state into the notification now, so the button flips to
    // play even if PlayerService did not notify on this path.
    _syncState();
  }
}
