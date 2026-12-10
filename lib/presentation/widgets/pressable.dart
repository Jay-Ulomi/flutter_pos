import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_motion.dart';

/// A surface that answers the moment it is touched.
///
/// Everything on a counter is tapped by someone who is not looking at the screen —
/// they are looking at the customer, or at the goods. The press has to be visible in
/// the corner of an eye, and it has to happen on touch down rather than on release:
/// feedback that waits for the finger to lift reads as lag.
///
/// The press is tracked with a [Listener], not a gesture recogniser, so it never
/// enters the gesture arena and never competes with the [InkWell] or button inside
/// it. Wrapping is therefore safe anywhere, and the child keeps its own tap, its
/// ripple and its semantics.
///
/// Wrap the thing itself rather than a parent, so the scale pivots on what was
/// touched.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.scale = AppMotion.pressScale, this.enabled = true});

  final Widget child;
  final double scale;

  /// False for a disabled control: nothing presses in when nothing will happen.
  final bool enabled;

  /// A light tick for a tap that moves money or a count. Call it from the child's
  /// own `onTap`, where the tap is actually accepted — feedback on every surface
  /// trains the hand to ignore all of it.
  static void tick() => HapticFeedback.selectionClick();

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (!widget.enabled || _down == down) return;
    setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final still = AppMotion.reduced(context);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        // Pressing in and coming back take the same short time. The release is the
        // system responding, so it is never the slower of the two.
        scale: _down && !still ? widget.scale : 1,
        duration: AppMotion.press,
        curve: AppMotion.curve,
        child: widget.child,
      ),
    );
  }
}
