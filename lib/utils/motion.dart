import 'package:flutter/widgets.dart';

/// One source of truth for the OS "reduce animations" setting. Every Swara
/// entrance, page change and loader consults this so accessibility preferences
/// are honoured consistently instead of per screen.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeOf(context)?.disableAnimations ?? false;

/// Shared duration helper so every animated widget can honour the OS
/// "remove animations" setting without duplicating the check.
Duration motionDuration(BuildContext context, Duration duration) =>
    reduceMotion(context) ? Duration.zero : duration;

/// Shared motion vocabulary. Durations stay short so the UI answers the
/// finger immediately, and the curves decelerate: nothing in a music player
/// should bounce after the user has already decided.
///
/// The vocabulary has three speeds and three curves:
/// - [feedback] for a tap that must feel instant,
/// - [small] for a state swap inside one widget,
/// - [medium] for a surface that grows or settles,
/// - [page] for a full context switch.
/// [emphasized] is the entrance curve (fast out, gentle landing), [exit] is
/// its mirror for dismissals, and [curve] stays the calm default.
abstract final class SwaraMotion {
  static const Duration feedback = Duration(milliseconds: 120);
  static const Duration small = Duration(milliseconds: 220);
  static const Duration medium = Duration(milliseconds: 320);
  static const Duration page = Duration(milliseconds: 420);
  static const Curve curve = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve emphasized = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Curve exit = Cubic(0.3, 0.0, 1.0, 1.0);

  static Duration of(BuildContext context, Duration duration) =>
      motionDuration(context, duration);

  static Curve curveOf(BuildContext context) =>
      reduceMotion(context) ? Curves.linear : curve;
}

/// A press feedback that scales its child down while a finger is on it and
/// springs back on release. Wraps any tappable surface without stealing the
/// gesture: the child keeps its own tap handling, this only adds the scale.
class SwaraPressable extends StatefulWidget {
  const SwaraPressable({
    super.key,
    required this.child,
    this.pressedScale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final double pressedScale;
  final bool enabled;

  @override
  State<SwaraPressable> createState() => _SwaraPressableState();
}

class _SwaraPressableState extends State<SwaraPressable> {
  bool _pressed = false;
  Offset? _downPosition;

  void _set(bool value) {
    if (!widget.enabled || value == _pressed) return;
    setState(() => _pressed = value);
  }

  // Raw pointer events instead of a tap recognizer: the child keeps its own
  // gesture handling, and this wrapper never competes for the tap. A drag
  // past the slop resets the scale so a scroll never leaves it pressed.
  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    return Listener(
      onPointerDown: (event) {
        _downPosition = event.position;
        _set(true);
      },
      onPointerMove: (event) {
        final start = _downPosition;
        if (start != null && (event.position - start).distance > 18) {
          _set(false);
        }
      },
      onPointerUp: (_) {
        _downPosition = null;
        _set(false);
      },
      onPointerCancel: (_) {
        _downPosition = null;
        _set(false);
      },
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1,
        duration: _pressed ? SwaraMotion.feedback : SwaraMotion.small,
        curve: _pressed ? Curves.easeOut : SwaraMotion.emphasized,
        child: widget.child,
      ),
    );
  }
}
