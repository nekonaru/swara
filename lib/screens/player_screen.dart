import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import '../utils/motion.dart';
import 'package:flutter/material.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import '../models/song.dart';
import '../services/player_service.dart';
import '../services/metadata_service.dart';
import '../services/db_helper.dart';
import '../services/art_palette_service.dart';
import '../utils/lrc.dart';
import '../utils/row_layout.dart';
import '../utils/format.dart';
import '../providers/library_provider.dart';
import '../providers/playlist_provider.dart';
import '../utils/song_options.dart';
import '../theme/app_theme.dart';
import '../widgets/marquee_text.dart';
import '../widgets/song_art_image.dart';
import '../widgets/sleep_timer_sheet.dart';
import '../widgets/eq_controls.dart';
import '../widgets/playback_settings_sheet.dart';
import 'edit_lyrics_screen.dart';
import 'queue_screen.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with TickerProviderStateMixin {
  final _player = PlayerService.instance;
  bool _showLyrics = false;
  bool _karaokeMode = false;
  bool _isFetchingLyrics = false;
  // Drag distance for the dismiss swipe, as a notifier so pointer events
  // repaint only the translate/opacity wrapper, never the whole scaffold.
  final ValueNotifier<double> _dragOffset = ValueNotifier(0);
  // True only when the vertical swipe started in the top art zone.
  // Keeps lyric scroll gestures below that zone from dismissing the screen.
  bool _verticalDismissArmed = false;

  // Synced (LRC) lyrics state. Lines load once per song from the DB,
  // then a positionStream listener highlights the active line.
  final ScrollController _lrcScrollController = ScrollController();
  StreamSubscription<Duration>? _lrcPositionSub;
  List<LrcLine> _lrcLines = [];
  // Active synced line. A ValueNotifier so the per-line highlight repaints
  // only the lyric list, not the whole player scaffold.
  final ValueNotifier<int> _lrcIndex = ValueNotifier<int>(-1);
  int? _lrcSongId;
  bool _lrcLoading = false;
  bool _syncedMode = true;
  // Timing shift declared by the LRC file itself, in milliseconds.
  int _lrcFileOffsetMs = 0;
  // User correction applied on top of the file offset, in milliseconds.
  // Reset to 0 whenever the song changes, because a correction that fits
  // one song never fits the next one.
  int _lrcManualOffsetMs = 0;
  // Debounced save: nudges can arrive faster than a DB write per tap.
  Timer? _lrcOffsetSaveTimer;
  int? _pendingOffsetSongId;
  int _pendingOffsetMs = 0;
  // Generations make an older lyric load harmless when lyrics are edited
  // while that load is still in flight.
  int _lrcLoadGeneration = 0;
  // Serialize offset writes so a slow nudge cannot land after a reset.
  Future<void> _offsetWrite = Future<void>.value();
  // Re-point the lyric follower when the audible player changes (repeat-one
  // crossfades keep the same song id but swap the AudioPlayer instance).
  int _lrcFlipCount = -1;
  bool _lyricsSyncScheduled = false;
  // Plain lyrics are loaded on demand: list paths keep Song.lyrics null,
  // so the player fills the current song once from the DB.
  int? _plainLyricsSongId;
  DateTime? _lastSeekCommit;
  // just_audio hands out a new wrapper object on every stream access, so a
  // StreamBuilder that receives `activePlayer.positionStream` directly
  // resubscribes on every parent rebuild. Cache per audible player.
  AudioPlayer? _streamCachePlayer;
  Stream<Duration>? _cachedPositionStream;
  Stream<PlayerState>? _cachedPlayerStateStream;

  // Ambient colour extracted from the current cover, used to tint the
  // background wash and the cover glow. Null until a cover yields one, which
  // keeps the theme accent as the fallback.
  Color? _ambientColor;
  int _ambientSongId = -1;
  int _ambientRequest = 0;

  Stream<Duration> get _positionStream {
    _refreshStreamCache();
    return _cachedPositionStream!;
  }

  Stream<PlayerState> get _playerStateStream {
    _refreshStreamCache();
    return _cachedPlayerStateStream!;
  }

  void _refreshStreamCache() {
    final active = _player.activePlayer;
    if (identical(active, _streamCachePlayer)) return;
    _streamCachePlayer = active;
    _cachedPositionStream = active.positionStream;
    _cachedPlayerStateStream = active.playerStateStream;
  }

  // Value shown by the seek slider while the finger is down. Null means the
  // slider follows the position stream.
  double? _dragMs;

  /// Fixed height of a single synced lyric row. The list uses this as its
  /// itemExtent, so the scroll estimate below is always exact.
  static const double _kLrcLineHeight = 44;
  /// Vertical target of the active row inside the viewport (0 top, 1 bottom).
  static const double _kLrcTargetAlignment = 0.4;
  static const int _kLrcOffsetStepMs = 100;

  // Smooth return when a dismiss drag does not cross the threshold.
  late final AnimationController _returnController;
  double _returnStart = 0;

  @override
  void initState() {
    super.initState();
    _player.addListener(_onPlayerForLyrics);
    _player.lyricsRevision.addListener(_onLyricsRevision);
    // Load the lyrics of the song that is already playing: waiting for the
    // next player notification would leave the plain view empty on open.
    final song = _player.currentSong;
    if (song != null) {
      _scheduleLyricsSync(song);
      _loadAmbientColor(song);
    }
    _returnController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 200))
      ..addListener(() {
        if (mounted) {
          _dragOffset.value = _returnStart * (1 - _returnController.value);
        }
      });
  }

  void _onPlayerForLyrics() {
    final song = _player.currentSong;
    if (song == null) return;
    _loadAmbientColor(song);
    final flipped = _lrcFlipCount != _player.playbackFlipCount;
    if (song.id != _lrcSongId ||
        flipped ||
        (_showLyrics && _lrcPositionSub == null)) {
      _lrcFlipCount = _player.playbackFlipCount;
      if (flipped) {
        // Repeat-one crossfade can flip players while the song id stays the
        // same. Force a reload so the follower rebinds to the new player.
        _lrcSongId = -1;
      }
      _scheduleLyricsSync(song);
    }
  }

  // Loads the cover colour once per song. The request counter makes a late
  // answer from a previous song harmless, and null is a valid answer (the
  // theme accent is used instead).
  void _loadAmbientColor(Song song) {
    if (_ambientSongId == song.id) return;
    _ambientSongId = song.id;
    final request = ++_ambientRequest;
    ArtPaletteService.instance.colorFor(song).then((color) {
      if (!mounted || request != _ambientRequest) return;
      setState(() => _ambientColor = color);
    });
  }

  Future<void> _onLyricsRevision() async {
    final song = _player.currentSong;
    if (song == null || !mounted) return;
    // A nudge right before the edit must reach the DB before the reload
    // reads the saved offset back.
    await _flushPendingLrcOffset();
    _lrcLoadGeneration++;
    _lrcLoading = false;
    _lrcSongId = -1;
    // Force the plain text to be re-read too: the editor may have just
    // cleared or replaced it.
    _plainLyricsSongId = null;
    _scheduleLyricsSync(song);
  }

  void _scheduleLyricsSync(Song song) {
    if (_lyricsSyncScheduled) return;
    _lyricsSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _lyricsSyncScheduled = false;
      if (!mounted) return;
      unawaited(_maybeLoadSyncedLyrics(song));
      unawaited(_maybeLoadPlainLyrics(song));
      if (_lrcLines.isNotEmpty && _syncedMode && _showLyrics) {
        _startLrcFollow();
      }
    });
  }

  /// Fill [song]'s plain lyrics from the DB once per song. The synced lines
  /// have their own loader; this only feeds the plain text view, the fetch
  /// hint and the editor entry point.
  Future<void> _maybeLoadPlainLyrics(Song song) async {
    if (_plainLyricsSongId == song.id) return;
    _plainLyricsSongId = song.id;
    if (song.lyrics != null) return;
    final lyrics = await DBHelper.instance.getLyrics(song.id);
    if (!mounted || _player.currentSong?.id != song.id) return;
    if (lyrics == null) return;
    song.lyrics = lyrics;
    _player.syncQueueSong(song);
    setState(() {});
  }

  /// throttle native seeks during a slider drag; the final value is always
  /// applied when the drag ends.
  void _commitSeek(double milliseconds) {
    final now = DateTime.now();
    if (_lastSeekCommit != null &&
        now.difference(_lastSeekCommit!).inMilliseconds < 120) {
      return;
    }
    _lastSeekCommit = now;
    // Intermediate drag seeks only log: the final seek on drag end is the
    // one that tells the user if seeking failed.
    _player.activePlayer.seek(Duration(milliseconds: milliseconds.toInt())).catchError((Object e) {
      debugPrint('Throttled seek failed: $e');
    });
  }

  @override
  void dispose() {
    _player.removeListener(_onPlayerForLyrics);
    _player.lyricsRevision.removeListener(_onLyricsRevision);
    _lrcOffsetSaveTimer?.cancel();
    unawaited(_flushPendingLrcOffset());
    _returnController.dispose();
    // If the slider is disposed mid-drag, release the seek guard so A-B
    // repeat and crossfade triggers are not suppressed for the rest of the
    // session.
    _player.setUserSeeking(false);
    _stopLrcFollow();
    _lrcScrollController.dispose();
    _dragOffset.dispose();
    _lrcIndex.dispose();
    super.dispose();
  }

  void _onPreviousPressed() => _player.smartPrevious();

  Future<void> _pickSleepTimer() async {
    // The timer is set directly inside SleepTimerSheet._start()
    // so there is no return value to handle here.
    await showSleepTimerSheet(context);
  }

  Future<void> _showSessionHistory() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListenableBuilder(
        listenable: _player,
        builder: (context, _) {
        // Rebuild from the live list when playback changes, so a song played
        // while the sheet is open appears without closing it.
        final history = _player.sessionHistory.reversed.toList();
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (history.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(AppLocalizations.of(context)!.sessionHistoryEmpty),
                ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: history.length,
                  itemBuilder: (context, i) {
                    final song = history[i];
                    return ListTile(
                      title: Text(song.title),
                      subtitle: Text(song.artist),
                      onTap: () async {
                        Navigator.pop(ctx);
                        await _player.playSongAgain(song);
                      },
                    );
                  },
                ),
              ),
              if (history.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: Text(AppLocalizations.of(context)!.clearHistory),
                  onTap: () {
                    _player.clearSessionHistory();
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        );
        },
      ),
    );
  }

  Future<void> _pickPlaybackSpeed() async {
    final l10n = AppLocalizations.of(context)!;
    // Mutable locals so the StatefulBuilder readouts follow the sliders.
    var speed = _player.playbackSpeed
        .clamp(PlayerService.speedMin, PlayerService.speedMax)
        .toDouble();
    var pitch = _player.playbackPitch
        .clamp(PlayerService.pitchMin, PlayerService.pitchMax)
        .toDouble();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        // StatefulBuilder keeps the numeric readouts live while dragging.
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.playerPlaybackSpeed,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final preset in const [0.75, 1.0, 1.25, 1.5, 2.0])
                            FilterChip(
                              label: Text('${preset.toStringAsFixed(2).replaceFirst('.00', '.0')}x'),
                              selected: (speed - preset).abs() < 0.01,
                              onSelected: (_) async {
                                speed = preset;
                                await _player.setPlaybackSpeed(preset);
                                if (!ctx.mounted) return;
                                setSheetState(() {});
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          SizedBox(
                            width: 56,
                            child: Text(l10n.playerSpeed,
                                style: const TextStyle(fontSize: 13)),
                          ),
                          Expanded(
                            child: Slider(
                              value: speed,
                              min: PlayerService.speedMin,
                              max: PlayerService.speedMax,
                              divisions: 15,
                              label: '${speed.toStringAsFixed(2)}x',
                              // While dragging only the local readout
                              // changes, so a drag never rebuilds the whole
                              // player screen (art, lyrics, buttons) per frame.
                              onChanged: (v) {
                                speed = v;
                                setSheetState(() {});
                              },
                              // The final value is committed once, when the
                              // finger is released.
                              onChangeEnd: (v) => _player.setPlaybackSpeed(v),
                            ),
                          ),
                          SizedBox(
                            width: 56,
                            child: Text(
                              '${speed.toStringAsFixed(2)}x',
                              textAlign: TextAlign.end,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(l10n.playerPitch,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          SizedBox(
                            width: 56,
                            child: Text(l10n.playerPitch,
                                style: const TextStyle(fontSize: 13)),
                          ),
                          Expanded(
                            child: Slider(
                              value: pitch,
                              min: PlayerService.pitchMin,
                              max: PlayerService.pitchMax,
                              divisions: 15,
                              label: pitch.toStringAsFixed(2),
                              // Same as the speed slider: local readout while
                              // dragging, one commit on release.
                              onChanged: (v) {
                                pitch = v;
                                setSheetState(() {});
                              },
                              onChangeEnd: (v) => _player.setPlaybackPitch(v),
                            ),
                          ),
                          SizedBox(
                            width: 56,
                            child: Text(
                              pitch.toStringAsFixed(2),
                              textAlign: TextAlign.end,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      FilledButton.tonal(
                        onPressed: () {
                          speed = 1.0;
                          pitch = 1.0;
                          _player.resetSpeedAndPitch();
                          Navigator.pop(ctx);
                        },
                        child: Text(l10n.playerSpeedPitchReset),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Small A-B repeat dialog: capture A and B from the current position,
  /// apply the loop when both are valid, or clear it.
  Future<void> _showABRepeatDialog() async {
    final l10n = AppLocalizations.of(context)!;
    Duration? a = _player.abRepeatA;
    Duration? b = _player.abRepeatB;
    String? hint;
    bool changed = false;
    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final dl10n = AppLocalizations.of(ctx)!;
          void tryApply() {
            if (a != null && b != null) {
              if (_player.setABRepeat(a!, b!)) {
                hint = null;
                changed = true;
              } else {
                hint = dl10n.abHintInvalid;
              }
            }
          }

          return AlertDialog(
            title: Text(dl10n.abTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('A: ${a == null ? '-' : _fmt(a!)}'),
                Text('B: ${b == null ? '-' : _fmt(b!)}'),
                if (hint != null) ...[
                  const SizedBox(height: 8),
                  Text(hint!,
                      style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error)),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  _player.clearABRepeat();
                  Navigator.pop(ctx, true);
                },
                child: Text(dl10n.abClear),
              ),
              TextButton(
                onPressed: () {
                  final pos = _player.activePlayer.position;
                  setDialogState(() {
                    a = pos;
                    if (b != null && a! >= b!) {
                      b = null;
                      hint = dl10n.abHintSetB;
                    } else {
                      hint = null;
                      tryApply();
                    }
                  });
                },
                child: Text(dl10n.abSetA),
              ),
              TextButton(
                onPressed: () {
                  final pos = _player.activePlayer.position;
                  setDialogState(() {
                    b = pos;
                    if (a == null) {
                      hint = dl10n.abHintSetA;
                    } else if (a! >= b!) {
                      hint = dl10n.abHintBAfterA;
                    } else {
                      hint = null;
                      tryApply();
                    }
                  });
                },
                child: Text(dl10n.abSetB),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, changed),
                child: Text(dl10n.abDone),
              ),
            ],
          );
        },
      ),
    );
    if (!mounted || applied != true) return;
    ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
      SnackBar(
        content: Text(_player.hasABRepeat
            ? l10n.abOn(
                _fmt(_player.abRepeatA!), _fmt(_player.abRepeatB!))
            : l10n.abOff),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _searchLyricsOnGoogle(Song song) async {
    final query = Uri.encodeComponent('${song.artist} ${song.title} lyrics lirik');
    final url = Uri.parse('https://www.google.com/search?q=$query');
    // No canLaunchUrl gate here: on Android 11+ the http/https check is always
    // false without a <queries> manifest entry, which blocked the browser
    // completely. Launching directly works, failures are reported by the
    // thrown exception or the false return value instead.
    try {
      final launched =
          await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(duration: const Duration(seconds: 2),content: Text(AppLocalizations.of(context)!.playerCannotOpenBrowser)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(duration: const Duration(seconds: 2),content: Text(AppLocalizations.of(context)!.playerSearchOpenFailed)),
        );
      }
    }
  }

  Future<void> _autoFetchLyrics(Song song) async {
    if (_isFetchingLyrics) return;
    setState(() => _isFetchingLyrics = true);
    var found = false;
    try {
      // Plain lyrics load lazily; make sure stored text is present so a
      // failed network lookup does not hide it.
      song.lyrics ??= await DBHelper.instance.getLyrics(song.id);
      // fetchLyricsOnly does NOT overwrite title/artist/album (unlike enrichSong),
      // so manual user edits are safe; it only fills song.lyrics.
      found = await MetadataService.instance.fetchLyricsOnly(song);
      if (found && mounted) {
        await context.read<LibraryProvider>().updateMetadata(song);
        found = song.lyrics?.trim().isNotEmpty ?? false;
      }
    } catch (_) {
      found = song.lyrics?.trim().isNotEmpty ?? false;
    }
    if (!mounted) return;
    setState(() => _isFetchingLyrics = false);
    // fetchLyricsOnly also refreshes the synced store, so reload the lines.
    _lrcSongId = null;
    await _maybeLoadSyncedLyrics(song);
    if (!mounted) return;
    // A lookup can succeed with only synced LRC lines and leave plain
    // lyrics empty, so the "not found" message must consider both views.
    if (_lrcLines.isNotEmpty) found = true;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
      SnackBar(
        content: Text(found ? l10n.playerLyricsFound : l10n.playerLyricsNotFoundHint),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        margin: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).size.height * 0.55),
      ),
    );
  }

  /// Show or hide the lyrics view, starting or stopping the synced
  /// line follower so no position updates arrive while it is hidden.
  void _setShowLyrics(bool value) {
    if (_showLyrics == value) return;
    setState(() => _showLyrics = value);
    if (value) {
      if (_lrcLines.isNotEmpty && _syncedMode) _startLrcFollow();
    } else {
      _stopLrcFollow();
    }
  }

  /// Load synced lyrics for [song] once per song from the DB and parse
  /// them into display lines. Safe to call from build: guarded by song id.
  Future<void> _maybeLoadSyncedLyrics(Song song) async {
    // Leaving a song before the debounce fires must not lose the correction.
    if (_pendingOffsetSongId != null && _pendingOffsetSongId != song.id) {
      await _flushPendingLrcOffset();
    }
    // If a different song asks for lyrics while an older load is in flight,
    // invalidate that load before the early return. Otherwise the stale load
    // keeps the current generation and wins when it finishes.
    if (_lrcLoading && _lrcSongId != song.id) {
      _lrcLoadGeneration++;
      _lrcLoading = false;
      _lrcSongId = -1;
    }
    if (_lrcSongId == song.id || _lrcLoading) return;
    final generation = ++_lrcLoadGeneration;
    _lrcSongId = song.id;
    _lrcLoading = true;
    _lrcLines = [];
    _lrcIndex.value = -1;
    _lrcFileOffsetMs = 0;
    _stopLrcFollow();
    try {
      // A manual correction belongs to one song, so reload the saved value
      // whenever the song changes. A DB error must still release _lrcLoading.
      // One query returns both the text and the offset: the player needs
      // both and two reads of the same row were two round trips.
      final synced = await DBHelper.instance.getSyncedLyricsWithOffset(song.id);
      _lrcManualOffsetMs = synced.offsetMs;
      if (generation != _lrcLoadGeneration) return;
      final lrc = synced.lrc;
      if (!mounted || generation != _lrcLoadGeneration) return;
      final hasLrc = lrc != null && lrc.isNotEmpty;
      final lines = hasLrc ? parseLrc(lrc) : <LrcLine>[];
      // Split once and reuse the lines for the offset scan instead of
      // scanning the file content twice.
      final lrcLinesRaw = hasLrc ? lrc.split('\n') : const <String>[];
      setState(() {
        _lrcLoading = false;
        _lrcLines = lines;
        _lrcIndex.value = -1;
        // parseLrc already folded this into the timestamps; keep the value
        // for display and for the manual offset readout.
        _lrcFileOffsetMs =
            lrcLinesRaw.isEmpty ? 0 : (parseLrcOffsetMs(lrcLinesRaw) ?? 0);
        // Default to synced view when lines exist, plain text otherwise.
        _syncedMode = lines.isNotEmpty;
      });
      if (lines.isNotEmpty && _showLyrics && _syncedMode) _startLrcFollow();
    } catch (_) {
      if (!mounted || generation != _lrcLoadGeneration) return;
      setState(() {
        _lrcLoading = false;
        _lrcLines = const <LrcLine>[];
        _syncedMode = false;
      });
    }
  }

  /// Follow the player position and highlight the active synced line.
  /// Rebuilds only when the active line index actually changes.
  void _startLrcFollow() {
    _stopLrcFollow();
    if (!_syncedMode || _lrcLines.isEmpty) return;
    _lrcPositionSub = _player.activePlayer.positionStream.listen((pos) {
      if (!mounted) return;
      final idx = _lrcIndexFor(pos.inMilliseconds);
      if (idx == _lrcIndex.value) return;
      _lrcIndex.value = idx;
      _scrollToLrcLine(idx);
    });
  }

  void _stopLrcFollow() {
    _lrcPositionSub?.cancel();
    _lrcPositionSub = null;
  }

  /// Switch between the synced and plain lyric views.
  void _setSyncedMode(bool value) {
    if (_syncedMode == value) return;
    setState(() {
      _syncedMode = value;
    });
    _lrcIndex.value = -1;
    if (value) {
      _startLrcFollow();
    } else {
      _stopLrcFollow();
    }
  }

  /// Total timing shift in effect: file offset plus the manual correction.
  int get _lrcTotalOffsetMs => _lrcFileOffsetMs + _lrcManualOffsetMs;

  /// Index of the last line whose timestamp is at or before [positionMs].
  ///
  /// The file offset is already baked into [_lrcLines], so only the manual
  /// correction has to be applied here: it is equivalent to adding it to
  /// every timestamp, so we subtract it from the playback position.
  int _lrcIndexFor(int positionMs) {
    final effectiveMs = positionMs - _lrcManualOffsetMs;
    // _lrcLines is sorted by timeMs, so binary search instead of scanning
    // from the top on every position tick.
    var lo = 0, hi = _lrcLines.length - 1, ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (_lrcLines[mid].timeMs <= effectiveMs) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans;
  }

  /// Scroll so that line [idx] sits near the upper third of the viewport.
  ///
  /// Uses the controller and the fixed row height instead of
  /// Scrollable.ensureVisible with a GlobalKey: with ListView.builder the
  /// far off-screen rows are never built, so their context is null and the
  /// ensureVisible call silently does nothing on long lyrics.
  void _scrollToLrcLine(int idx) {
    if (idx < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_lrcScrollController.hasClients) return;
      if (!_syncedMode || _lrcLines.isEmpty) return;
      final position = _lrcScrollController.position;
      final viewport = position.viewportDimension;
      final maxScroll = position.maxScrollExtent;
      if (!viewport.isFinite || viewport <= 0) return;
      // Same scaled extent the list uses, so the offset math stays exact
      // at a large text scale.
      final rowExtent = scaledRowHeight(context, _kLrcLineHeight);
      final target = (idx * rowExtent - viewport * _kLrcTargetAlignment)
          .clamp(0.0, maxScroll.isFinite ? maxScroll : 0.0);
      if ((position.pixels - target).abs() < 1) return;
      _lrcScrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// Nudge the manual timing correction by [deltaMs] and re-evaluate the
  /// active line immediately so the highlight and the list stay in sync.
  void _nudgeLrcOffset(int deltaMs) {
    if (!_syncedMode || _lrcLines.isEmpty) return;
    setState(() => _lrcManualOffsetMs += deltaMs);
    final songId = _player.currentSong?.id;
    if (songId != null) {
      _lrcOffsetSaveTimer?.cancel();
      final value = _lrcManualOffsetMs;
      _pendingOffsetSongId = songId;
      _pendingOffsetMs = value;
      _lrcOffsetSaveTimer = Timer(const Duration(milliseconds: 500), () {
        _flushPendingLrcOffset();
      });
    }
    final idx = _lrcIndexFor(_player.activePlayer.position.inMilliseconds);
    _lrcIndex.value = idx;
    _scrollToLrcLine(idx);
  }

  /// Write a pending timing correction immediately. Safe to call more than
  /// once. On failure the pending state is restored so a later reload or exit
  /// can retry instead of silently losing the correction.
  Future<void> _writeLrcOffset(int songId, int value) {
    final next = _offsetWrite
        .then((_) => DBHelper.instance.setSyncedLyricOffset(songId, value));
    // Keep the chain alive even when one write fails.
    _offsetWrite = next.catchError((Object _) {});
    return next;
  }

  Future<void> _flushPendingLrcOffset() async {
    final songId = _pendingOffsetSongId;
    if (songId == null) return;
    final value = _pendingOffsetMs;
    _pendingOffsetSongId = null;
    try {
      await _writeLrcOffset(songId, value);
    } catch (e) {
      debugPrint('Lyric offset save failed: $e');
      // A nudge made while the write was in flight is newer than this one.
      if (_pendingOffsetSongId == null) {
        _pendingOffsetSongId = songId;
        _pendingOffsetMs = value;
      }
    }
  }

  /// Clear the saved correction and return to the file offset.
  Future<void> _resetLrcOffset() async {
    final songId = _player.currentSong?.id;
    if (songId == null) return;
    _lrcOffsetSaveTimer?.cancel();
    _pendingOffsetSongId = null;
    try {
      await _offsetWrite;
      await _writeLrcOffset(songId, 0);
    } catch (e) {
      debugPrint('Lyric offset reset failed: $e');
      return;
    }
    if (!mounted ||
        _player.currentSong?.id != songId ||
        _pendingOffsetSongId != null) {
      return;
    }
    setState(() => _lrcManualOffsetMs = 0);
    final idx = _lrcIndexFor(_player.activePlayer.position.inMilliseconds);
    _lrcIndex.value = idx;
    _scrollToLrcLine(idx);
  }

  Future<void> _openBookmarks(Song song) async {
    final l10n = AppLocalizations.of(context)!;
    // The sheet can stay open while a notification changes the track.
    // Bookmarks always belong to the song that opened it.
    final bookmarkSongId = song.id;
    // Keep one future per generation so a save or delete refreshes the list
    // without flashing the empty state for a frame.
    var bookmarks = DBHelper.instance.getBookmarks(bookmarkSongId);
    List<Map<String, Object?>> lastRows = const <Map<String, Object?>>[];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: StatefulBuilder(
          builder: (ctx, setSheetState) => FutureBuilder<List<Map<String, Object?>>>(
            future: bookmarks,
            builder: (ctx, snapshot) {
              final data = snapshot.data;
              if (data != null) lastRows = data;
              final rows = data ?? lastRows;
              return ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(l10n.playerBookmarks,
                            style: Theme.of(ctx).textTheme.titleLarge),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          icon: const Icon(Icons.bookmark_add_outlined),
                          label: Text(l10n.playerBookmarkSave),
                          onPressed: () async {
                            if (_player.currentSong?.id != bookmarkSongId) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(duration: const Duration(seconds: 2),
                                    content: Text(
                                        l10n.playerBookmarkSongChanged)));
                              }
                              return;
                            }
                            final pos =
                                _player.activePlayer.position.inMilliseconds;
                            final saved = await DBHelper.instance.addBookmark(
                                bookmarkSongId, pos, formatDuration(pos));
                            if (!ctx.mounted) return;
                            ScaffoldMessenger.of(ctx)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(duration: const Duration(seconds: 2),
                              content: Text(saved
                                  ? l10n.playerBookmarkSaved
                                  : l10n.playerBookmarkLimit),
                            ));
                            bookmarks = DBHelper.instance.getBookmarks(bookmarkSongId);
                            setSheetState(() {});
                          },
                        ),
                        const SizedBox(height: 8),
                        if (rows.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Text(l10n.playerBookmarkEmpty,
                                textAlign: TextAlign.center),
                          ),
                        for (final row in rows)
                          ListTile(
                            title: Text((row['label'] as String?) ?? ''),
                            subtitle: Text(formatDuration(
                                (row['positionMs'] as num?)?.toInt() ?? 0)),
                            onTap: () {
                              if (_player.currentSong?.id != bookmarkSongId) {
                                Navigator.pop(ctx);
                                return;
                              }
                              final pos =
                                  (row['positionMs'] as num?)?.toInt() ?? 0;
                              final messenger =
                                  ScaffoldMessenger.of(context);
                              Navigator.pop(ctx);
                              _player.activePlayer
                                  .seek(Duration(milliseconds: pos))
                                  .catchError((Object e) {
                                debugPrint('Bookmark seek failed: $e');
                                messenger
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(SnackBar(
                                      duration: const Duration(seconds: 2),
                                      content:
                                          Text(l10n.dataFailedGeneric)));
                              });
                            },
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined),
                                  tooltip: l10n.playerBookmarkRename,
                                  onPressed: () async {
                                    final controller = TextEditingController(
                                        text: (row['label'] as String?) ?? '');
                                    final edited = await showDialog<String>(
                                      context: ctx,
                                      builder: (dialogCtx) => AlertDialog(
                                        title: Text(l10n.playerBookmarkRename),
                                        content: TextField(
                                            controller: controller,
                                            maxLines: 1,
                                            autofocus: true),
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(dialogCtx),
                                              child: Text(l10n.cancel)),
                                          TextButton(
                                              onPressed: () => Navigator.pop(
                                                  dialogCtx,
                                                  controller.text.trim()),
                                              child: Text(l10n.save)),
                                        ],
                                      ),
                                    );
                                    controller.dispose();
                                    if (edited == null ||
                                        edited.isEmpty ||
                                        !ctx.mounted) {
                                      return;
                                    }
                                    await DBHelper.instance.updateBookmarkLabel(
                                        (row['id'] as num).toInt(), edited);
                                    if (!ctx.mounted) return;
                                    bookmarks =
                                        DBHelper.instance.getBookmarks(bookmarkSongId);
                                    setSheetState(() {});
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: l10n.delete,
                                  onPressed: () async {
                                    final label =
                                        (row['label'] as String?)?.trim() ?? '';
                                    final ok = await showDialog<bool>(
                                      context: ctx,
                                      builder: (c) => AlertDialog(
                                        title: Text(
                                            l10n.destructiveConfirmTitle),
                                        content: Text(l10n
                                            .destructiveConfirmMessage(
                                                label.isEmpty
                                                    ? l10n.delete
                                                    : label)),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(c, false),
                                            child: Text(l10n.cancel),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(c, true),
                                            child: Text(l10n.delete),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (ok != true || !ctx.mounted) return;
                                    await DBHelper.instance.deleteBookmark(
                                        (row['id'] as num).toInt());
                                    if (!ctx.mounted) return;
                                    bookmarks = DBHelper.instance
                                        .getBookmarks(bookmarkSongId);
                                    setSheetState(() {});
                                  },
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _addLyricsManually(Song song) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => EditLyricsScreen(song: song)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _player,
      builder: (context, _) {
        final song = _player.currentSong;
        if (song == null) {
          return Scaffold(body: Center(child: Text(AppLocalizations.of(context)!.playerEmptyState)));
        }
        // Only the current song id and the favorite flag matter for the
        // scaffold, so it rebuilds on player state and on those two values,
        // never on every library notification (bulk scan ticks included).
        // A record gives value equality, so swapping in a different song
        // always rebuilds even when the favorite flag did not change.
        return Selector<LibraryProvider, (int, bool)>(
          selector: (_, lib) =>
              (song.id, lib.songById(song.id)?.isFavorite ?? song.isFavorite),
          builder: (_, value, __) => _buildScaffold(song, value.$2),
        );
      },
    );
  }

  Widget _buildScaffold(Song song, bool isFavorite) {
    return GestureDetector(
      onVerticalDragStart: (details) {
        // A new drag owns the offset: stop any in-flight return animation so
        // its listener cannot overwrite the user's movement.
        _returnController.stop();
        // Track dismiss swipes only when the drag starts in the top
        // 40 percent of the screen (art zone). Lower starts are ignored
        // for vertical so lyric lists can scroll safely.
        final height = MediaQuery.of(context).size.height;
        _verticalDismissArmed =
            details.globalPosition.dy < height * 0.4;
      },
      onVerticalDragUpdate: (details) {
        if (!_verticalDismissArmed) return;
        if (details.delta.dy > 0) {
          _dragOffset.value += details.delta.dy;
        }
      },
      onVerticalDragEnd: (details) {
        if (!_verticalDismissArmed) return;
        _verticalDismissArmed = false;
        if (_dragOffset.value > 100 || (details.primaryVelocity ?? 0) > 600) {
          Navigator.pop(context);
        } else {
          // Ease back to rest instead of snapping the whole sheet.
          _returnStart = _dragOffset.value;
          _returnController.forward(from: 0);
        }
      },
      onVerticalDragCancel: () {
        _verticalDismissArmed = false;
      },
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -250) {
          _player.next();
        } else if (velocity > 250) {
          _player.previous();
        }
      },
      child: ValueListenableBuilder<double>(
        valueListenable: _dragOffset,
        child: Scaffold(
            body: Stack(
              children: [
                // Ambient wash: the accent colour breathing at the top of the
                // screen and fading out before the controls. It reads the
                // active scheme, so every accent and AMOLED black just work.
                Positioned.fill(
                  child: IgnorePointer(
                    // The wash follows the cover when one yields a colour,
                    // otherwise the theme accent. The tween turns the change
                    // between songs into a slow crossfade instead of a flip.
                    child: TweenAnimationBuilder<Color?>(
                      tween: ColorTween(
                          end: _ambientColor ??
                              Theme.of(context).colorScheme.primary),
                      duration: SwaraMotion.of(context, SwaraMotion.page),
                      curve: SwaraMotion.emphasized,
                      builder: (context, color, _) {
                        final cs = Theme.of(context).colorScheme;
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: const Alignment(0, -0.6),
                              radius: 1.15,
                              colors: [
                                (color ?? cs.primary)
                                    .withValues(alpha: 0.18),
                                cs.surface.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                SafeArea(
              child: Column(
                children: [
                  // Minimal top area: a sheet handle in the middle, the
                  // minimize button on the left and the one overflow menu
                  // on the right. No title, no extra icons.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                    child: SizedBox(
                      height: 48,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          IgnorePointer(
                            child: Container(
                              width: 36,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant
                                    .withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: IconButton(
                              icon: const Icon(Icons.keyboard_arrow_down_rounded),
                              tooltip: AppLocalizations.of(context)!
                                  .playerMinimize,
                              onPressed: () => Navigator.pop(context),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            // Secondary actions moved off the control rows
                            // live in this one menu.
                            child: IconButton(
                              icon: const Icon(Icons.more_horiz_rounded),
                              tooltip: AppLocalizations.of(context)!.more,
                              onPressed: () => _showMoreSheet(song),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: motionDuration(context, const Duration(milliseconds: 200)),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero).animate(anim),
                          child: child,
                        ),
                      ),
                      child: _showLyrics ? _buildLyricsView(song) : _buildArtView(song),
                    ),
                  ),
                  _buildControls(song, isFavorite),
                ],
              ),
            ),
              ],
            ),
          ),
        builder: (context, offset, child) => Transform.translate(
          offset: Offset(0, offset),
          child: Opacity(
            opacity: (1 - (offset / 400)).clamp(0.4, 1.0),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }

  Widget _buildLyricsView(Song song) {
    // Loading and re-subscribing happen in a post-frame callback from the
    // player listener, never from build().
    final hasSynced = _lrcLines.isNotEmpty;
    final Widget body =
        (hasSynced && _syncedMode) ? _buildSyncedLyricsView() : _buildPlainLyricsView(song);
    if (!hasSynced) return body;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                  value: true,
                  label: Text(AppLocalizations.of(context)!.lyricsSynced)),
              ButtonSegment(
                  value: false,
                  label: Text(AppLocalizations.of(context)!.lyricsPlain)),
            ],
            selected: {_syncedMode},
            onSelectionChanged: (s) => _setSyncedMode(s.first),
          ),
        ),
        _buildLrcOffsetControl(),
        if (hasSynced && _syncedMode)
          FilterChip(
            label: Text(AppLocalizations.of(context)!.karaoke),
            avatar: const Icon(Icons.text_fields, size: 14),
            selected: _karaokeMode,
            onSelected: (_) => setState(() => _karaokeMode = !_karaokeMode),
          ),
        Expanded(child: body),
      ],
    );
  }

  /// Small manual timing correction row shown only for synced lyrics.
  ///
  /// Lets the user fix a wrong or missing `[offset:]` tag by 100 ms steps.
  /// The value shown is the file offset plus the manual correction, so the
  /// user can see the total shift currently in effect.
  Widget _buildLrcOffsetControl() {
    if (!_syncedMode || _lrcLines.isEmpty) return const SizedBox.shrink();
    final totalMs = _lrcTotalOffsetMs;
    final totalLabel = '${totalMs >= 0 ? '+' : '-'}${totalMs.abs()} ms';
    final readoutWidth =
        76 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (_lrcManualOffsetMs != 0)
            _buildOffsetButton(
              icon: Icons.restart_alt,
              tooltip: AppLocalizations.of(context)!.playerLyricTimingReset,
              onPressed: _resetLrcOffset,
            ),
          Text(
            AppLocalizations.of(context)!.playerLyricTiming,
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          _buildOffsetButton(
            icon: Icons.remove,
            tooltip: AppLocalizations.of(context)!.playerLyricTimingEarlier,
            onPressed: () => _nudgeLrcOffset(-_kLrcOffsetStepMs),
          ),
          SizedBox(
            width: readoutWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                totalLabel,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
          _buildOffsetButton(
            icon: Icons.add,
            tooltip: AppLocalizations.of(context)!.playerLyricTimingLater,
            onPressed: () => _nudgeLrcOffset(_kLrcOffsetStepMs),
          ),
        ],
      ),
    );
  }

  Widget _buildOffsetButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: 48,
      height: 48,
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, size: 20),
      ),
    );
  }

  /// Synced lyrics list with the active line highlighted and kept visible.
  ///
  /// Every row uses the same scaled [_kLrcLineHeight] and the list sets
  /// itemExtent to match, so the offset math in [_scrollToLrcLine] stays
  /// exact no matter how long the lyrics are.
  Future<void> _stampSyncedLine(int index) async {
    final song = _player.currentSong;
    if (song == null || index < 0 || index >= _lrcLines.length) return;
    final lrc = await DBHelper.instance.getSyncedLyrics(song.id);
    if (lrc == null || lrc.isEmpty) return;
    final lines = parseLrc(lrc);
    if (index >= lines.length) return;
    final offset = await DBHelper.instance.getSyncedLyricOffset(song.id);
    // The awaits above can span a track change. Never stamp another song's
    // lyrics with the new playhead.
    if (_player.currentSong?.id != song.id) return;
    final raw = _player.positionForWidget - offset;
    final ms = raw < 0 ? 0 : raw;
    lines[index] = LrcLine(
        timeMs: ms, text: lines[index].text);
    String two(int n) => n.toString().padLeft(2, '0');
    final buffer = StringBuffer();
    for (final line in lines) {
      final minutes = line.timeMs ~/ 60000;
      final seconds = (line.timeMs ~/ 1000) % 60;
      final centis = (line.timeMs % 1000) ~/ 10;
      buffer.writeln(
          '[${two(minutes)}:${two(seconds)}.${two(centis)}]${line.text}');
    }
    await DBHelper.instance.setSyncedLyrics(song.id, buffer.toString(),
        offsetMs: offset);
    _lrcSongId = -1;
    _maybeLoadSyncedLyrics(song);
  }

  Widget _buildSyncedLyricsView() {
    // Only this list follows the active line, so a line change rebuilds
    // these rows instead of the whole player scaffold.
    return ValueListenableBuilder<int>(
      valueListenable: _lrcIndex,
      builder: (context, lrcIndex, _) => ListView.builder(
        key: ValueKey('synced_$_lrcSongId'),
        controller: _lrcScrollController,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        itemCount: _lrcLines.length,
        // Scaled with the text: a fixed 44dp row clips the second line
        // of a wrapped lyric at a 2.3x scale.
        itemExtent: scaledRowHeight(context,
            _karaokeMode ? _kLrcLineHeight * 1.8 : _kLrcLineHeight),
        itemBuilder: (context, i) {
          final line = _lrcLines[i];
          final active = i == lrcIndex;
          final cs = Theme.of(context).colorScheme;
          return Container(
            alignment: Alignment.center,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _karaokeMode ? () => _stampSyncedLine(i) : null,
              // The active line glides between weight and colour instead of
              // snapping, which keeps the follow calm while scrolling.
              child: AnimatedDefaultTextStyle(
                duration: SwaraMotion.of(context, SwaraMotion.small),
                curve: SwaraMotion.emphasized,
                // Merge over the ambient style so the lyrics keep the app
                // font while only size, weight and colour change.
                style: DefaultTextStyle.of(context).style.merge(TextStyle(
                  // Fixed size so the row height never depends on the
                  // content.
                  fontSize: _karaokeMode ? 26 : 16,
                  height: 1.25,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                  color: active ? cs.primary : cs.onSurfaceVariant,
                )),
                child: Text(
                  line.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPlainLyricsView(Song song) {
    final hasLyrics = song.lyrics != null && song.lyrics.toString().trim().isNotEmpty;
    return SingleChildScrollView(
      key: ValueKey('lyrics_${song.id}'),
      padding: const EdgeInsets.all(20),
      child: hasLyrics
          ? Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setShowLyrics(false),
                  child: Column(
                    children: [
                      Text(song.lyrics ?? '', style: const TextStyle(fontSize: 16, height: 1.6)),
                      const SizedBox(height: 16),
                      Text(AppLocalizations.of(context)!.playerTapToReturnToCover, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                TextButton.icon(
                  onPressed: () => _addLyricsManually(song),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(AppLocalizations.of(context)!.playerEditLyrics),
                ),
              ],
            )
          : Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setShowLyrics(false),
                  child: Column(
                    children: [
                      const SizedBox(height: 40),
                      Icon(Icons.lyrics_outlined, size: 56, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      const SizedBox(height: 12),
                      Text(AppLocalizations.of(context)!.playerLyricsNotFound, style: const TextStyle(fontSize: 16)),
                      const SizedBox(height: 4),
                      Text(AppLocalizations.of(context)!.playerTapHereToReturnToCover, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _searchLyricsOnGoogle(song),
                      icon: const Icon(Icons.search),
                      label: Text(AppLocalizations.of(context)!.playerSearchOnGoogle),
                    ),
                    OutlinedButton.icon(
                      onPressed: _isFetchingLyrics ? null : () => _autoFetchLyrics(song),
                      icon: _isFetchingLyrics
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.cloud_sync_outlined),
                      label: Text(AppLocalizations.of(context)!.playerAutoSearch),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => _addLyricsManually(song),
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(AppLocalizations.of(context)!.playerAddManually),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildArtView(Song song) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      key: ValueKey('art_${song.id}'),
      builder: (context, constraints) {
        // The cover is the hero of the screen, but it must never overflow a
        // short window: it takes the smaller of the width budget and the
        // height left after the two text lines (which grow with the text
        // scale), capped at 300.
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final reserved = 30 + 35 * textScale;
        final side = math
            .max(
                72.0,
                math.min(
                    math.min(constraints.maxWidth - 80,
                        constraints.maxHeight - reserved),
                    300.0))
            .toDouble();
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Semantics(
                button: true,
                label: AppLocalizations.of(context)!.playerViewLyrics,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setShowLyrics(true),
                  child: StreamBuilder(
                    // Key on the active player: after a crossfade flip the
                    // audible player is a different instance; without a key
                    // this keeps the outgoing player's state stream forever.
                    key: ValueKey(
                        'art_state_${_player.activePlayer.hashCode}_${song.id}'),
                    stream: _playerStateStream,
                    builder: (context, snapshot) {
                      final playing = snapshot.data?.playing ?? false;
                      return AnimatedScale(
                        duration:
                            SwaraMotion.of(context, SwaraMotion.small),
                        curve: SwaraMotion.emphasized,
                        scale: playing ? 1.0 : 0.94,
                        // Isolate cover and glow repaints from the rest of
                        // the screen.
                        child: RepaintBoundary(
                          child: AnimatedContainer(
                            duration:
                                SwaraMotion.of(context, SwaraMotion.small),
                            curve: SwaraMotion.emphasized,
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(SwaraRadius.hero),
                              boxShadow: [
                                BoxShadow(
                                  color: (_ambientColor ?? cs.primary)
                                      .withValues(
                                          alpha: playing ? 0.34 : 0.16),
                                  blurRadius: playing ? 36 : 22,
                                  spreadRadius: playing ? 4 : 0,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Hero(
                              // Pairs with the mini player cover: the small
                              // artwork flies up into this big one when the
                              // player opens.
                              tag: 'swara_art_${song.id}',
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(SwaraRadius.hero),
                                child: SongArtImage(
                                  song: song,
                                  width: side,
                                  height: side,
                                  fit: BoxFit.cover,
                                  // Decode near display size to save image
                                  // memory.
                                  cacheWidth: (side * 2).round(),
                                  fallback: Container(
                                    width: side,
                                    height: side,
                                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                    child: Icon(Icons.music_note,
                                        size: side * 0.3,
                                        color: cs.onSurfaceVariant),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: math.min(side + 20, 340),
                child: MarqueeText(
                  song.title,
                  style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                    [
                      song.artist,
                      if (song.album.trim().isNotEmpty &&
                          song.album.trim() != song.title)
                        song.album.trim(),
                    ].join(' \u00B7 '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant)),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Secondary actions that do not need a permanent slot in the control row.
  Future<void> _showMoreSheet(Song song) async {
    final l = AppLocalizations.of(context)!;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.playlist_add),
                  title: Text(l.playerAddToPlaylist),
                  onTap: () {
                    Navigator.pop(ctx);
                    pickPlaylist(context, song, context.read<PlaylistProvider>());
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.bookmark_border),
                  title: Text(l.playerBookmarks),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openBookmarks(song);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.speed),
                  title: Text(l.playerPlaybackSpeed),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickPlaybackSpeed();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.tune_outlined),
                  title: Text(l.playbackSettingsTitle),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openPlaybackSettings(song);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.graphic_eq),
                  title: Text(l.settingsEqualizer),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openEqualizer();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.repeat),
                  title: Text(l.abButton),
                  trailing: _player.hasABRepeat
                      ? Icon(Icons.check,
                          color: Theme.of(ctx).colorScheme.primary)
                      : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    _showABRepeatDialog();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(l.songDetailsTitle),
                  onTap: () {
                    Navigator.pop(ctx);
                    showSongDetails(context, song);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.history),
                  title: Text(AppLocalizations.of(context)!.sessionHistory),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showSessionHistory();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openPlaybackSettings(Song song) async {
    final settings = _player.settingsFor(song);
    await PlaybackSettingsSheet.show(
      context,
      songId: song.id,
      title: song.title,
      durationMs: song.durationMs,
      gainDb: settings.gainDb,
      skipStartMs: settings.skipStartMs,
      skipEndMs: settings.skipEndMs,
    );
  }

  Future<void> _openEqualizer() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: const SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: EqControls(),
          ),
        ),
      ),
    );
  }

  Widget _buildControls(Song song, bool isFavorite) {
    // While dragging, the track thickens and the thumb grows, so the finger
    // gets a bigger target and the seek reads as a deliberate gesture.
    final dragging = _dragMs != null;
    final sliderThemeData = SliderTheme.of(context).copyWith(
      trackHeight: dragging ? 5 : 3,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: dragging ? 9 : 6),
      overlayShape: RoundSliderOverlayShape(overlayRadius: dragging ? 26 : 18),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          StreamBuilder<Duration>(
            // See above: without a key the slider keeps the outgoing
            // player's position stream after a crossfade.
            key: ValueKey('slider_${_player.activePlayer.hashCode}_${song.id}'),
            stream: _positionStream,
            builder: (context, snapshot) {
              final pos = snapshot.data ?? Duration.zero;
              final dur = _player.activePlayer.duration ?? Duration.zero;
              final maxMs = dur.inMilliseconds.toDouble() > 0
                  ? dur.inMilliseconds.toDouble()
                  : 1.0;
              // While dragging, the thumb follows the finger instead of
              // snapping back to the last streamed position between seeks.
              final shownMs = (_dragMs ?? pos.inMilliseconds.toDouble())
                  .clamp(0.0, maxMs);
              return Column(
                children: [
                  SliderTheme(
                    data: sliderThemeData,
                    child: Slider(
                      value: shownMs,
                      max: maxMs,
                      onChanged: (v) {
                        setState(() => _dragMs = v);
                        _commitSeek(v);
                      },
                      onChangeStart: (v) {
                        setState(() => _dragMs = v);
                        _player.setUserSeeking(true);
                      },
                      onChangeEnd: (v) async {
                        HapticFeedback.selectionClick();
                        _player.setUserSeeking(false);
                        final messenger = ScaffoldMessenger.of(context);
                        final failedText =
                            AppLocalizations.of(context)!.dataFailedGeneric;
                        try {
                          await _player.activePlayer
                              .seek(Duration(milliseconds: v.toInt()));
                        } catch (e) {
                          debugPrint('Seek failed: $e');
                          messenger
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(
                                duration: const Duration(seconds: 2),
                                content: Text(failedText)));
                        }
                        if (mounted) setState(() => _dragMs = null);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_fmt(Duration(milliseconds: shownMs.toInt())),
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant)),
                        Text(_fmt(dur),
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          if (_player.hasABRepeat)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                AppLocalizations.of(context)!.abMarker(
                    _fmt(_player.abRepeatA!), _fmt(_player.abRepeatB!)),
                style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.primary),
              ),
            ),
          _buildTransportRow(song),
          const SizedBox(height: 4),
          _buildSecondaryRow(song, isFavorite),
        ],
      ),
    );
  }

  // A failed transport tap (dead player, locked DB) must say so instead
  // of looking ignored. The messenger and text are captured at tap time
  // because the error lands after the tap handler returns.
  void _transportFailed(Object error, String action,
      ScaffoldMessengerState messenger, String failedText) {
    debugPrint('Player $action failed: $error');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 2), content: Text(failedText)));
  }

  /// Main transport: previous, a centered and deliberately larger
  /// play/pause, next. The 10 second skips live in the notification only.
  Widget _buildTransportRow(Song song) {
    final l = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            iconSize: 32,
            constraints: const BoxConstraints.tightFor(width: 56, height: 56),
            icon: const Icon(Icons.skip_previous_rounded),
            tooltip: l.playerPrevious,
            onPressed: _onPreviousPressed,
          ),
          const SizedBox(width: 16),
          StreamBuilder(
            // Same reasoning as the slider: re-subscribe after a crossfade
            // flip instead of keeping the dead player.
            key: ValueKey('pp_${_player.activePlayer.hashCode}_${song.id}'),
            stream: _playerStateStream,
            builder: (context, snapshot) {
              final playing = snapshot.data?.playing ?? false;
              return SwaraPressable(
                pressedScale: 0.9,
                child: SizedBox(
                width: 72,
                height: 72,
                child: IconButton.filledTonal(
                  iconSize: 40,
                  tooltip: l.playerPlayPause,
                  icon: AnimatedSwitcher(
                    duration: motionDuration(
                        context, const Duration(milliseconds: 200)),
                    transitionBuilder: (child, anim) =>
                        ScaleTransition(scale: anim, child: child),
                    child: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      key: ValueKey(playing),
                    ),
                  ),
                  // A locked DB or dead player must not crash the tap
                  // path or surface as an unhandled async error: log
                  // the failure and tell the user, like the seek paths.
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    final messenger = ScaffoldMessenger.of(context);
                    final failedText = l.dataFailedGeneric;
                    _player.togglePlayPause().catchError((Object e) {
                      _transportFailed(
                          e, 'toggle', messenger, failedText);
                    });
                  },
                ),
                ),
              );
            },
          ),
          const SizedBox(width: 16),
          IconButton(
            iconSize: 32,
            constraints: const BoxConstraints.tightFor(width: 56, height: 56),
            icon: const Icon(Icons.skip_next_rounded),
            tooltip: l.playerNext,
            onPressed: () {
              final messenger = ScaffoldMessenger.of(context);
              final failedText = l.dataFailedGeneric;
              _player.next().catchError((Object e) {
                _transportFailed(e, 'next', messenger, failedText);
              });
            },
          ),
        ],
      ),
    );
  }

  /// One horizontal row of stateful toggles: shuffle, repeat, favorite,
  /// sleep timer, queue. Fixed-size icon buttons only, with the label in
  /// the tooltip, so a narrow screen or a 2x text scale can never wrap
  /// the row into a vertical pile or clip a label.
  Widget _buildSecondaryRow(Song song, bool isFavorite) {
    return ListenableBuilder(
      listenable: _player,
      builder: (context, _) {
        final l = AppLocalizations.of(context)!;
        final sleepActive = _player.sleepTimerRemaining != null ||
            _player.sleepSongsRemaining != null;
        final repeatMode = _player.repeatMode;
        final String repeatLabel;
        switch (repeatMode) {
          case SwaraRepeatMode.one:
            repeatLabel = l.playerRepeatOne;
            break;
          case SwaraRepeatMode.all:
            repeatLabel = l.playerRepeatAll;
            break;
          case SwaraRepeatMode.off:
            repeatLabel = l.playerRepeatOff;
            break;
        }
        return PlayerSecondaryControls(
          isShuffle: _player.isShuffle,
          repeatMode: repeatMode,
          isFavorite: isFavorite,
          sleepActive: sleepActive,
          shuffleLabel: l.playerShuffle,
          repeatLabel: repeatLabel,
          favoriteLabel: l.playerFavorite,
          sleepLabel: l.playerSleepTimer,
          queueLabel: l.queueTitle,
          onShuffle: _player.toggleShuffle,
          onRepeat: _player.cycleRepeatMode,
          onFavorite: () => context
              .read<LibraryProvider>()
              .toggleFavorite(song, !isFavorite),
          onSleepTimer: _pickSleepTimer,
          onQueue: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const QueueScreen()),
          ),
        );
      },
    );
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    if (h > 0) return '$h:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
    return '${d.inMinutes}:${two(d.inSeconds % 60)}';
  }
}

/// The five secondary player controls in one horizontal row.
///
/// Each control is a fixed 48 by 48 icon button. The text label lives in
/// the tooltip, not in a laid-out label under the icon, so the row keeps
/// one line at any phone width and any text scale. The sleep countdown
/// rides as a badge on the sleep button, which paints outside the button
/// and never changes the row height.
class PlayerSecondaryControls extends StatelessWidget {
  const PlayerSecondaryControls({
    super.key,
    required this.isShuffle,
    required this.repeatMode,
    required this.isFavorite,
    required this.sleepActive,
    required this.shuffleLabel,
    required this.repeatLabel,
    required this.favoriteLabel,
    required this.sleepLabel,
    required this.queueLabel,
    required this.onShuffle,
    required this.onRepeat,
    required this.onFavorite,
    required this.onSleepTimer,
    required this.onQueue,
  });

  final bool isShuffle;
  final SwaraRepeatMode repeatMode;
  final bool isFavorite;
  final bool sleepActive;
  final String shuffleLabel;
  final String repeatLabel;
  final String favoriteLabel;
  final String sleepLabel;
  final String queueLabel;
  final VoidCallback onShuffle;
  final VoidCallback onRepeat;
  final VoidCallback onFavorite;
  final VoidCallback onSleepTimer;
  final VoidCallback onQueue;

  Widget _button({
    required BuildContext context,
    required Widget icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool active = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    final color = active ? cs.onSecondaryContainer : cs.onSurfaceVariant;
    return SizedBox(
      width: 48,
      height: 48,
      child: IconButton(
        color: color,
        iconSize: 24,
        // An active toggle becomes a filled capsule, so the state reads at
        // a glance instead of relying on the icon colour alone.
        style: ButtonStyle(
          backgroundColor: WidgetStatePropertyAll(
            active ? cs.secondaryContainer : Colors.transparent,
          ),
        ),
        tooltip: tooltip,
        onPressed: onPressed,
        icon: icon,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sleepButton = _button(
      context: context,
      icon: const Icon(Icons.bedtime_outlined),
      tooltip: sleepLabel,
      active: sleepActive,
      onPressed: onSleepTimer,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _button(
            context: context,
            icon: AnimatedSwitcher(
              duration: SwaraMotion.of(context, SwaraMotion.feedback),
              switchInCurve: SwaraMotion.curveOf(context),
              switchOutCurve: SwaraMotion.curveOf(context),
              child: Icon(
                Icons.shuffle_rounded,
                key: ValueKey<bool>(isShuffle),
              ),
            ),
            tooltip: shuffleLabel,
            active: isShuffle,
            onPressed: onShuffle,
          ),
          _button(
            context: context,
            icon: AnimatedSwitcher(
              duration: SwaraMotion.of(context, SwaraMotion.feedback),
              switchInCurve: SwaraMotion.curveOf(context),
              switchOutCurve: SwaraMotion.curveOf(context),
              child: Icon(
                repeatMode == SwaraRepeatMode.one
                    ? Icons.repeat_one_rounded
                    : Icons.repeat_rounded,
                key: ValueKey<SwaraRepeatMode>(repeatMode),
              ),
            ),
            tooltip: repeatLabel,
            active: repeatMode != SwaraRepeatMode.off,
            onPressed: onRepeat,
          ),
          _button(
            context: context,
            icon: AnimatedSwitcher(
              duration: SwaraMotion.of(context, SwaraMotion.feedback),
              switchInCurve: SwaraMotion.curveOf(context),
              switchOutCurve: SwaraMotion.curveOf(context),
              child: Icon(
                isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                key: ValueKey<bool>(isFavorite),
              ),
            ),
            tooltip: favoriteLabel,
            active: isFavorite,
            onPressed: onFavorite,
          ),
          if (sleepActive)
            Badge(
              // Tonal neutral badge anchored to the top-right corner of a
              // slightly wider sleep cell (the button keeps its 48dp size,
              // aligned left, with spare room on its right). The negative
              // dx pulls the label right edge back inside the row instead
              // of painting it over the queue button; the negative dy lifts
              // it above the moon glyph so the icon centre stays clear.
              // The pull-back is constant: the label text scale is capped
              // at 1.25x inside the badge, so its width does not grow past
              // that cap, and a scale threshold here left every scale from
              // 1.0x to 1.45x with the time label painting over the queue
              // button.
              backgroundColor: cs.secondaryContainer,
              textColor: cs.onSecondaryContainer,
              offset: const Offset(-58, -6),
              label: const _SleepCountdownLabel(),
              child: SizedBox(
                width: 64,
                height: 48,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: sleepButton,
                ),
              ),
            )
          else
            sleepButton,
          _button(
            context: context,
            icon: const Icon(Icons.queue_music_outlined),
            tooltip: queueLabel,
            onPressed: onQueue,
          ),
        ],
      ),
    );
  }
}

/// Sleep timer countdown label with its own one second ticker, so the
/// player screen itself never rebuilds every second while the timer runs.
/// The ticker only runs while a time based timer is active and stops
/// as soon as no timer is left. Song count mode needs no ticker because
/// it only changes when the player notifies.
class _SleepCountdownLabel extends StatefulWidget {
  const _SleepCountdownLabel();

  @override
  State<_SleepCountdownLabel> createState() => _SleepCountdownLabelState();
}

class _SleepCountdownLabelState extends State<_SleepCountdownLabel> {
  final _player = PlayerService.instance;
  Timer? _ticker;
  // Whether the last build showed a label. The player notifies often (every
  // position commit, volume step, favourite toggle); with no sleep timer
  // running there is nothing this label could change, so those notifications
  // skip the rebuild entirely.
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    _showing = _hasLabel;
    _player.addListener(_onPlayerChanged);
    _updateTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _player.removeListener(_onPlayerChanged);
    super.dispose();
  }

  bool get _hasLabel =>
      _player.sleepTimerRemaining != null || _player.sleepSongsRemaining != null;

  // Refresh the label on player changes and start or stop the ticker
  // so it only runs while a time based sleep timer is active.
  void _onPlayerChanged() {
    _updateTicker();
    if (!mounted) return;
    final has = _hasLabel;
    if (!has && !_showing) return;
    _showing = has;
    setState(() {});
  }

  void _updateTicker() {
    final hasTimeTimer = _player.sleepTimerEndTime != null;
    if (hasTimeTimer && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_player.sleepTimerEndTime == null) {
          _ticker?.cancel();
          _ticker = null;
          setState(() {});
          return;
        }
        setState(() {});
      });
    } else if (!hasTimeTimer && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _player.sleepTimerRemaining;
    String? label;
    String? semanticsLabel;
    if (remaining != null) {
      final m = remaining.inMinutes;
      final s = remaining.inSeconds % 60;
      // The full minutes:seconds form stays as the spoken label. The
      // painted label switches to hours:minutes at one hour or more:
      // a 12 hour timer as "719:59" is six chars and a bedtime timer
      // near a day is seven, and either paints back over the controls
      // on the left of the sleep button.
      semanticsLabel = '$m:${s.toString().padLeft(2, '0')}';
      label = m < 60
          ? semanticsLabel
          : '${remaining.inHours}:${(m % 60).toString().padLeft(2, '0')}';
    } else {
      final songsLeft = _player.sleepSongsRemaining;
      if (songsLeft != null) {
        // The badge shows only the count: the full localized phrase
        // ("12 more songs") at 2x text is wider than the space beside the
        // sleep button and painted off screen over the queue button. The
        // phrase stays available to screen readers. Counts past 99 are
        // capped on the badge itself, like a Material badge, so a long
        // queue cannot widen the label either.
        semanticsLabel =
            AppLocalizations.of(context)!.playerSongsRemaining(songsLeft);
        label = songsLeft > 99 ? '99+' : '$songsLeft';
      }
    }
    if (label == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    // The digits are capped at 1.25x growth: at a full 2x system scale the
    // label would be wider than the space left beside the sleep button and
    // paint over the queue button. The full phrase stays in the semantics.
    return Semantics(
      container: true,
      label: semanticsLabel,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.25),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          softWrap: false,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSecondaryContainer,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
