import 'package:material_ui/material_ui.dart';

/// Palette sampled from `docs/ui_v3/dropa_brew_ui_v3.html` (governing UI v3
/// specification). Geometry in the painters uses the same 360x450 canvas.
abstract final class BrewV3Colors {
  /// Page background (`body{background:#050506}`).
  static const Color bg = Color(0xFF050506);

  /// Lamp / beam warm white (`#FFF1D6`, `#FFF6E2`).
  static const Color cream = Color(0xFFFFF1D6);
  static const Color bulbOn = Color(0xFFFFF6E2);
  static const Color bulbOff = Color(0xFF3A3A3E);

  /// Gauge stroke: in-progress orange, over-target red.
  static const Color accent = Color(0xFFFF5A1F);
  static const Color overTarget = Color(0xFFFF2D3D);

  /// Gauge track: white at 14% opacity.
  static const Color arcTrack = Color(0x24FFFFFF);

  /// Text colours.
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSub = Color(0xFFC4C4CA);
  static const Color textLabel = Color(0xFFB0B0B8);

  /// Target line and scale display green.
  static const Color targetGreen = Color(0xFF3DDC97);

  /// Bottom action buttons.
  static const Color buttonFill = Color(0xFF1C1C1F);
  static const Color buttonBorder = Color(0xFF444444);
}

/// Text styles for v3.
///
/// On devices the platform sans-serif / monospace fonts are used (the HTML
/// asks for `"Noto Sans Thai", system-ui, sans-serif` and `monospace`). The
/// two mutable fields exist only so the headless render harness in `test/` can
/// substitute real font files for Flutter's test font; production code leaves
/// them at their defaults.
abstract final class BrewV3Typography {
  static String? fontFamily;
  static String? monoFontFamily = 'monospace';

  static TextStyle sans({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
    Paint? foreground,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: foreground == null ? color : null,
      foreground: foreground,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle mono({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: monoFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
    );
  }
}
