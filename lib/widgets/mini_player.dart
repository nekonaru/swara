import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import '../theme/app_theme.dart';
import '../utils/motion.dart';
import 'package:provider/provider.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import '../widgets/song_art_image.dart';
import '../services/player_service.dart';
import '../screens/player_screen.dart';
import '../utils/page_transitions.dart';

class MiniPlayer extends StatefulWidget {
  const MiniPlayer({super.key});

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> {
  // just_audio returns a new stream wrapper on every access, so a
  // StreamBuilder fed `activePlayer.positionStream` directly resubscribes on
  // every parent rebuild. Cache the streams per audible player instance.
  AudioPlayer? _streamPlayer;
  Stream<PlayerState>? _stateStream;
  Stream<Duration>? _positionStream;

  void _refreshStreams(AudioPlayer active) {
    if (identical(active, _streamPlayer)) return;
    _streamPlayer = active;
    _stateStream = active.playerStateStream;
    _positionStream = active.positionStream;
  }

  // A failed transport tap (dead player, locked DB) must say so instead
  // of looking ignored. The messenger and text are captured at tap time
  // because the error lands after the tap handler returns.
  void _transportFailed(Object error, String action,
      ScaffoldMessengerState messenger, String failedText) {
    debugPrint('Mini player $action failed: $error');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 2), content: Text(failedText)));
  }

  void _openPlayer() {
    Navigator.push(
      context,
      SlideUpRoute(page: const PlayerScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = PlayerService.instance;
    final cs = Theme.of(context).colorScheme;
    _refreshStreams(player.activePlayer);
    // Rebuild only when the identity or visible fields of the song change,
    // not on every playback notify (volume drag, favourite toggle). The
    // play/pause icon already listens to the state stream by itself.
    return ChangeNotifierProvider.value(
      value: player,
      child: Selector<PlayerService, (int?, String?, String?, String?, int)>(
        selector: (_, ps) => (
          ps.currentSong?.id,
          ps.currentSong?.title,
          ps.currentSong?.artist,
          ps.currentSong?.albumArtPath,
          ps.playbackFlipCount
        ),
        builder: (context, _, __) {
          final song = player.currentSong;
          if (song == null) return const SizedBox.shrink();
          return TweenAnimationBuilder<double>(
            key: ValueKey('mp_${song.id}'),
            tween: Tween(begin: 0.0, end: 1.0),
            duration:
                motionDuration(context, const Duration(milliseconds: 280)),
            curve: SwaraMotion.emphasized,
            builder: (context, value, child) => Transform.translate(
              offset: Offset(0, (1 - value) * 12),
              child: Opacity(opacity: value, child: child),
            ),
            child: Padding(
              // Floats above the navigation bar (or the screen edge on the
              // pages that only show the mini player): one card with air
              // around it instead of a full-bleed strip.
              padding: const EdgeInsets.fromLTRB(
                  SwaraSpace.sm, 0, SwaraSpace.sm, SwaraSpace.sm),
              child: GestureDetector(
                // Swipe up anywhere on the card for the same gesture a
                // bottom sheet has: the player slides in from the bottom.
                onVerticalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) < -180) {
                    _openPlayer();
                  }
                },
                child: Material(
                  color: cs.surfaceContainerHigh,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(SwaraRadius.card),
                    side: BorderSide(
                      color: cs.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _openPlayer,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Minimum height, not a fixed one: at the largest
                        // combined text scale (system 2.0 times the in-app
                        // large factor) the two text lines need about 70 dp,
                        // and a fixed 62 dp box overflows them.
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 62),
                          child: Row(
                            children: [
                              const SizedBox(width: 8),
                              // Same tag as the cover on the player screen, so
                              // opening the player flies this artwork into the
                              // big cover instead of swapping two unrelated
                              // pictures. A target without a matching tag
                              // simply skips the flight, so nothing else can
                              // break.
                              Hero(
                                tag: 'swara_art_${song.id}',
                                child: ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(SwaraRadius.chip),
                                  child: SongArtImage(
                                    song: song,
                                    width: 46,
                                    height: 46,
                                    fit: BoxFit.cover,
                                    // Decode thumbnail size only to save
                                    // image memory.
                                    cacheWidth: 92,
                                    fallback: Container(
                                      width: 46,
                                      height: 46,
                                      color: cs.surfaceContainerHighest,
                                      child: Icon(Icons.music_note,
                                          size: 20, color: cs.onSurfaceVariant),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600)),
                                    Text(song.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: cs.onSurfaceVariant)),
                                  ],
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.skip_previous),
                                tooltip: AppLocalizations.of(context)!
                                    .playerPrevious,
                                onPressed: () {
                                  final messenger =
                                      ScaffoldMessenger.of(context);
                                  final failedText =
                                      AppLocalizations.of(context)!
                                          .dataFailedGeneric;
                                  player.previous().catchError((Object e) {
                                    _transportFailed(
                                        e, 'previous', messenger, failedText);
                                  });
                                },
                              ),
                              StreamBuilder(
                                // Key based on the active player so the
                                // StreamBuilder re-subscribes after a
                                // crossfade (player instance changes).
                                // Without this the play/pause icon gets stuck
                                // on the old state.
                                key: ValueKey(
                                    'mp_state_${player.activePlayer.hashCode}_${song.id}'),
                                stream: _stateStream,
                                builder: (context, snapshot) {
                                  final playing = snapshot.data?.playing ??
                                      player.activePlayer.playing;
                                  return IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: AnimatedSwitcher(
                                      duration: SwaraMotion.of(
                                          context, SwaraMotion.feedback),
                                      switchInCurve:
                                          SwaraMotion.curveOf(context),
                                      switchOutCurve:
                                          SwaraMotion.curveOf(context),
                                      transitionBuilder: (child, animation) =>
                                          ScaleTransition(
                                        scale: animation,
                                        child: child,
                                      ),
                                      child: Icon(
                                        playing
                                            ? Icons.pause
                                            : Icons.play_arrow,
                                        key: ValueKey<bool>(playing),
                                      ),
                                    ),
                                    tooltip: AppLocalizations.of(context)!
                                        .playerPlayPause,
                                    onPressed: () {
                                      HapticFeedback.lightImpact();
                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      final failedText =
                                          AppLocalizations.of(context)!
                                              .dataFailedGeneric;
                                      player
                                          .togglePlayPause()
                                          .catchError((Object e) {
                                        _transportFailed(
                                            e, 'toggle', messenger, failedText);
                                      });
                                    },
                                  );
                                },
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.skip_next),
                                tooltip:
                                    AppLocalizations.of(context)!.playerNext,
                                onPressed: () {
                                  final messenger =
                                      ScaffoldMessenger.of(context);
                                  final failedText =
                                      AppLocalizations.of(context)!
                                          .dataFailedGeneric;
                                  player.next().catchError((Object e) {
                                    _transportFailed(
                                        e, 'next', messenger, failedText);
                                  });
                                },
                              ),
                              const SizedBox(width: 4),
                            ],
                          ),
                        ),
                        // One hairline of progress at the card's edge, eased
                        // between stream ticks so the bar glides instead of
                        // stepping.
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                              SwaraRadius.chip, 0, SwaraRadius.chip, 6),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: StreamBuilder<Duration>(
                              // Key on the audible player instance so the
                              // subscription survives a crossfade flip.
                              key: ValueKey(
                                  'mp_progress_${player.activePlayer.hashCode}_${song.id}'),
                              stream: _positionStream,
                              builder: (context, snapshot) {
                                final pos = snapshot.data ?? Duration.zero;
                                final dur = player.activePlayer.duration ??
                                    Duration.zero;
                                final frac = dur.inMilliseconds > 0
                                    ? (pos.inMilliseconds / dur.inMilliseconds)
                                        .clamp(0.0, 1.0)
                                    : 0.0;
                                return TweenAnimationBuilder<double>(
                                  tween: Tween<double>(begin: 0, end: frac),
                                  duration: motionDuration(context,
                                      const Duration(milliseconds: 280)),
                                  curve: Curves.linear,
                                  builder: (context, value, _) =>
                                      LinearProgressIndicator(
                                    value: value,
                                    minHeight: 2.5,
                                    backgroundColor: cs.surfaceContainerHighest,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
