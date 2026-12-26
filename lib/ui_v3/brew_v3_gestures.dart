import 'package:flutter/gestures.dart' show LongPressGestureRecognizer;

/// Hold duration for opening the "เลือกพื้นหลัง" bottom sheet
/// (`docs/DROPA_THEMES.md`).
const Duration kBrewV3BackgroundHold = Duration(milliseconds: 600);

/// Maximum movement allowed before the hold is cancelled: moving more than
/// 12 logical pixels before the deadline rejects the long press.
const double kBrewV3BackgroundHoldSlop = 12.0;

/// Long-press recognizer for the Brew background.
///
/// Flutter's stock [LongPressGestureRecognizer] uses the platform touch slop
/// (18 logical pixels) before the deadline; the theme specification requires
/// the gesture to cancel as soon as the finger moves more than 12 px, so the
/// pre-accept tolerance is overridden here (no other behaviour changes).
class BrewBackgroundLongPressRecognizer extends LongPressGestureRecognizer {
  BrewBackgroundLongPressRecognizer({super.debugOwner})
    : super(duration: kBrewV3BackgroundHold);

  @override
  double? get preAcceptSlopTolerance => kBrewV3BackgroundHoldSlop;
}
