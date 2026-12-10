import 'package:flutter/material.dart';

/// One motion vocabulary for the whole till.
///
/// The app had almost no motion and what it had was ad hoc — two `Curves.easeOut`
/// and seven unrelated durations. These are the values every animation uses now,
/// so movement reads as one hand rather than several.
///
/// The curve is a strong ease-out: it starts fast, which is what makes a tap feel
/// answered. Never ease-in on an interface — it holds still at the exact moment the
/// eye is watching, and a till that hesitates feels broken rather than careful.
class AppMotion {
  AppMotion._();

  /// A press answering back. Short enough that it never delays the next tap.
  static const Duration press = Duration(milliseconds: 110);

  /// A selection, a colour or a surface changing in place.
  static const Duration state = Duration(milliseconds: 160);

  /// Something arriving: a sheet, a panel, a row.
  static const Duration enter = Duration(milliseconds: 220);

  /// Something leaving. Faster than arriving — once the decision is made, get out
  /// of the way.
  static const Duration exit = Duration(milliseconds: 170);

  /// Scrolling to bring a row into view.
  static const Duration scroll = Duration(milliseconds: 260);

  /// Strong ease-out, for anything entering or answering a touch.
  static const Curve curve = Curves.easeOutCubic;

  /// For something moving across the screen rather than arriving on it.
  static const Curve move = Curves.easeInOutCubic;

  /// How far a pressed surface sinks. Small on purpose: a till is tapped all day
  /// and anything larger turns into a bounce you have to wait out.
  static const double pressScale = 0.97;

  /// True when the operating system has been asked to reduce motion. Scale and
  /// movement go; colour and opacity stay, because those carry meaning.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}
