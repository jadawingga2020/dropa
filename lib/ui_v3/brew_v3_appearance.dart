import 'package:material_ui/material_ui.dart';

import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';

/// Device colours that follow the background theme so the vector device stays
/// clearly visible on light themes while keeping the reference palette on
/// dark themes.
@immutable
class BrewV3DeviceAppearance {
  const BrewV3DeviceAppearance({
    required this.display,
    required this.handle,
    required this.glassTint,
    required this.glassBottomBand,
    required this.glassOutline,
    required this.ribs,
    required this.coneFill,
    required this.coneStroke,
    required this.labelHalo,
    required this.stream,
  });

  /// Green digits on the scale's own dark LCD screen (kept on every theme).
  final Color display;
  final Color handle;
  final Color glassTint;
  final Color glassBottomBand;
  final Color glassOutline;
  final Color ribs;
  final Color coneFill;
  final Color coneStroke;

  /// Halo stroke behind the volume labels (`#1A0C05` on dark themes).
  final Color labelHalo;
  final Color stream;

  static const BrewV3DeviceAppearance dark = BrewV3DeviceAppearance(
    display: BrewV3Colors.targetGreen,
    handle: Color(0xFFEDF3F6),
    glassTint: Color(0x24FFF4DE), // #FFF4DE at 14%
    glassBottomBand: Color(0x59FFF1D6), // #FFF1D6 at 35%
    glassOutline: Color(0xFFDCE6EC),
    ribs: Color(0xB3FFFFFF), // white at 70%
    coneFill: Color(0x73FFF0D7), // #FFF0D7 at 45%
    coneStroke: Color(0xFFFFE9C4),
    labelHalo: Color(0xFF1A0C05),
    stream: Color(0xFFC4773C),
  );

  /// Light-theme variant: white handles/outlines/ribs become warm dark
  /// strokes and the label halo becomes light, so the device reads clearly on
  /// Matcha / Latte / Sakura and bright custom colours.
  static final BrewV3DeviceAppearance light = BrewV3DeviceAppearance(
    display: const Color(0xFF3DDC97),
    handle: const Color(0xFF4A3B30),
    glassTint: const Color(0xFFFFFFFF).withValues(alpha: 0.28),
    glassBottomBand: const Color(0xFFFFFFFF).withValues(alpha: 0.55),
    glassOutline: const Color(0xFF4B3B30),
    ribs: const Color(0xFF2A1D14).withValues(alpha: 0.35),
    coneFill: const Color(0xFFFFFFFF).withValues(alpha: 0.62),
    coneStroke: const Color(0xFF9A7248),
    labelHalo: const Color(0xFFFFF9EF),
    stream: const Color(0xFFA85A24),
  );
}

/// Colours of the Brew screen chrome derived from the active background.
///
/// `docs/DROPA_THEMES.md`: light themes use `#2A1D14` text for every number,
/// label, graph, grid line and the arc track; the vector device stays clearly
/// visible. Dark themes keep the original v3 palette unchanged.
@immutable
class BrewV3Appearance {
  const BrewV3Appearance({
    required this.isLight,
    required this.textPrimary,
    required this.textSub,
    required this.textLabel,
    required this.accent,
    required this.overTarget,
    required this.arcTrack,
    required this.targetGreen,
    required this.chartCard,
    required this.chartBorder,
    required this.chartGrid,
    required this.chartAxis,
    required this.chartTargetDash,
    required this.chartTargetLabel,
    required this.chartCrosshair,
    required this.chartMarkerRing,
    required this.buttonFill,
    required this.buttonBorder,
    required this.buttonText,
    required this.pillFill,
    required this.pillBorder,
    required this.pillText,
    required this.chipFill,
    required this.chipBorder,
    required this.chipText,
    required this.chipActiveText,
    required this.sheetSurface,
    required this.sheetText,
    required this.sheetSubText,
    required this.sheetBorder,
    required this.sheetButtonFill,
    required this.sheetButtonBorder,
    required this.tileBorder,
    required this.tileSelectedBorder,
    required this.device,
  });

  final bool isLight;

  // Text + gauge.
  final Color textPrimary;
  final Color textSub;
  final Color textLabel;
  final Color accent;
  final Color overTarget;
  final Color arcTrack;
  final Color targetGreen;

  // Brew history graph.
  final Color chartCard;
  final Color chartBorder;
  final Color chartGrid;
  final Color chartAxis;
  final Color chartTargetDash;
  final Color chartTargetLabel;
  final Color chartCrosshair;
  final Color chartMarkerRing;

  // Controls and top-left pills.
  final Color buttonFill;
  final Color buttonBorder;
  final Color buttonText;
  final Color pillFill;
  final Color pillBorder;
  final Color pillText;
  final Color chipFill;
  final Color chipBorder;
  final Color chipText;
  final Color chipActiveText;

  // "เลือกพื้นหลัง" bottom sheet.
  final Color sheetSurface;
  final Color sheetText;
  final Color sheetSubText;
  final Color sheetBorder;
  final Color sheetButtonFill;
  final Color sheetButtonBorder;
  final Color tileBorder;
  final Color tileSelectedBorder;

  /// Vector device colours.
  final BrewV3DeviceAppearance device;

  /// Dark themes: the original v3 reference palette.
  static const BrewV3Appearance dark = BrewV3Appearance(
    isLight: false,
    textPrimary: BrewV3Colors.textPrimary,
    textSub: BrewV3Colors.textSub,
    textLabel: BrewV3Colors.textLabel,
    accent: BrewV3Colors.accent,
    overTarget: BrewV3Colors.overTarget,
    arcTrack: BrewV3Colors.arcTrack,
    targetGreen: BrewV3Colors.targetGreen,
    chartCard: Color(0xFF0E0E11),
    chartBorder: Color(0xFF26262B),
    chartGrid: Color(0x12FFFFFF),
    chartAxis: Color(0x1FFFFFFF),
    chartTargetDash: Color(0xA6C4C4CA),
    chartTargetLabel: Color(0xFFD8D8DE),
    chartCrosshair: Color(0x8CFFFFFF),
    chartMarkerRing: Color(0xFF0E0E11),
    buttonFill: BrewV3Colors.buttonFill,
    buttonBorder: BrewV3Colors.buttonBorder,
    buttonText: BrewV3Colors.textPrimary,
    pillFill: Color(0xD11C1C1F),
    pillBorder: BrewV3Colors.buttonBorder,
    pillText: BrewV3Colors.textPrimary,
    chipFill: Color(0xD11C1C1F),
    chipBorder: BrewV3Colors.buttonBorder,
    chipText: BrewV3Colors.textLabel,
    chipActiveText: BrewV3Colors.bg,
    sheetSurface: Color(0xFF17171B),
    sheetText: Color(0xFFFFFFFF),
    sheetSubText: Color(0xFFB0B0B8),
    sheetBorder: Color(0xFF2E2E35),
    sheetButtonFill: Color(0xFF232329),
    sheetButtonBorder: Color(0xFF3A3A42),
    tileBorder: Color(0xFF3A3A42),
    tileSelectedBorder: BrewV3Colors.accent,
    device: BrewV3DeviceAppearance.dark,
  );

  /// Light themes (Matcha, ลาเต้, ซากุระ) and bright custom colours.
  static final BrewV3Appearance light = BrewV3Appearance(
    isLight: true,
    textPrimary: kBrewV3LightTextColor,
    textSub: kBrewV3LightTextColor,
    textLabel: kBrewV3LightTextColor,
    accent: BrewV3Colors.accent,
    overTarget: BrewV3Colors.overTarget,
    arcTrack: kBrewV3LightTextColor.withValues(alpha: 0.16),
    // Darker green so the flow line / target line stay visible on light cards.
    targetGreen: const Color(0xFF0F8A5F),
    chartCard: const Color(0xFFFFFCF6).withValues(alpha: 0.88),
    chartBorder: kBrewV3LightTextColor.withValues(alpha: 0.14),
    chartGrid: kBrewV3LightTextColor.withValues(alpha: 0.14),
    chartAxis: kBrewV3LightTextColor.withValues(alpha: 0.30),
    chartTargetDash: kBrewV3LightTextColor.withValues(alpha: 0.65),
    chartTargetLabel: kBrewV3LightTextColor,
    chartCrosshair: kBrewV3LightTextColor.withValues(alpha: 0.55),
    chartMarkerRing: const Color(0xFFFFFCF6),
    buttonFill: const Color(0xFFFFFCF6).withValues(alpha: 0.82),
    buttonBorder: kBrewV3LightTextColor.withValues(alpha: 0.26),
    buttonText: kBrewV3LightTextColor,
    pillFill: const Color(0xFFFFFCF6).withValues(alpha: 0.88),
    pillBorder: kBrewV3LightTextColor.withValues(alpha: 0.22),
    pillText: kBrewV3LightTextColor,
    chipFill: const Color(0xFFFFFCF6).withValues(alpha: 0.88),
    chipBorder: kBrewV3LightTextColor.withValues(alpha: 0.22),
    chipText: kBrewV3LightTextColor,
    chipActiveText: kBrewV3LightTextColor,
    sheetSurface: const Color(0xFFFFFCF6),
    sheetText: kBrewV3LightTextColor,
    sheetSubText: kBrewV3LightTextColor.withValues(alpha: 0.72),
    sheetBorder: kBrewV3LightTextColor.withValues(alpha: 0.14),
    sheetButtonFill: const Color(0xFFF4EBDD),
    sheetButtonBorder: kBrewV3LightTextColor.withValues(alpha: 0.20),
    tileBorder: kBrewV3LightTextColor.withValues(alpha: 0.18),
    tileSelectedBorder: BrewV3Colors.accent,
    device: BrewV3DeviceAppearance.light,
  );

  static BrewV3Appearance of(BrewBackgroundSelection selection) =>
      selection.isLight ? light : dark;
}
