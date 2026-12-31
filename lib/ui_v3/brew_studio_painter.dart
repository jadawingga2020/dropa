import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brew_v3_appearance.dart';
import 'brew_v3_state.dart';
import 'brew_v3_tokens.dart';

/// Bundled photorealistic Option C studio background asset (exact 4:5 = 360x450).
const String kBrewStudioOptionCAsset = 'assets/images/brew_studio_option_c.jpg';

/// Geometry & painting helpers for the photorealistic Option C brew scene.
///
/// All coordinates live in the same normalized `360 x 450` logical scene space
/// as `BrewV3Scene`, calibrated directly against `assets/images/brew_studio_option_c.jpg`.
///
/// The background photograph contains ONLY the studio lighting, dark stone
/// table, matte-black stand, glass V60 dripper with grounds, EMPTY glass server,
/// and BLANK matte-black digital scale. Flutter draws every live element on top:
///  * backlit amber coffee liquid + ripples (clipped to the inner glass wall),
///  * flow-rate-driven coffee droplets / continuous stream from the V60 spout,
///  * crisp `100 / 200 / 300 g` markings and green dashed target line,
///  * smoked-glass OLED digital scale display showing BOTH live extraction time
///    and live weight.
abstract final class BrewStudioGeometry {
  static const double width = 360.0;
  static const double height = 450.0;

  /// V60 dripper bottom spout tip (stream/droplet origin).
  static const double spoutX = 180.0;
  static const double spoutY = 250.5;

  /// Inner server vertical anchors (calibrated to curved borosilicate carafe).
  static const double floorY = 371.0;

  /// Anchor pairs `(weightGrams, y)` matching the tapered glass volume so the
  /// liquid surface moves slightly slower in the wide belly and faster near
  /// the narrower upper shoulder. Single source of truth for liquid, ticks,
  /// and target line.
  static const List<(double, double)> _volumeAnchors = <(double, double)>[
    (0.0, 371.0),
    (50.0, 360.0),
    (100.0, 348.5),
    (150.0, 335.5),
    (200.0, 321.5),
    (250.0, 306.0),
    (300.0, 289.5),
    (350.0, 274.0),
  ];

  /// Converts coffee weight in grams to `360x450` canvas Y coordinate.
  static double liquidYForWeight(double weightGrams) {
    final double w = weightGrams.clamp(0.0, 350.0);
    for (int i = 0; i < _volumeAnchors.length - 1; i++) {
      final (double w0, double y0) = _volumeAnchors[i];
      final (double w1, double y1) = _volumeAnchors[i + 1];
      if (w <= w1) {
        final double t = (w - w0) / (w1 - w0);
        return y0 + (y1 - y0) * t;
      }
    }
    return _volumeAnchors.last.$2;
  }

  /// Inner glass right wall X at a given Y (used to place ticks & clip target).
  static double innerRightXAtY(double y) {
    if (y >= 358.0) return 216.0;
    if (y >= 344.0) {
      final double t = (y - 344.0) / 14.0;
      return 226.0 - t * 10.0;
    }
    if (y >= 321.5) {
      final double t = (y - 321.5) / 22.5;
      return 219.0 + t * 7.0;
    }
    if (y >= 289.5) {
      final double t = (y - 289.5) / 32.0;
      return 209.0 + t * 10.0;
    }
    return 209.0;
  }

  /// Inner glass left wall X at a given Y (used to clip target line cleanly).
  static double innerLeftXAtY(double y) {
    if (y >= 358.0) return 143.0;
    if (y >= 344.0) {
      final double t = (y - 344.0) / 14.0;
      return 133.0 + t * 10.0;
    }
    if (y >= 321.5) {
      final double t = (y - 321.5) / 22.5;
      return 140.0 - t * 7.0;
    }
    if (y >= 289.5) {
      final double t = (y - 289.5) / 32.0;
      return 149.0 - t * 9.0;
    }
    return 149.0;
  }

  /// Inner glass contour path of the empty Option C carafe server.
  static Path serverInnerPath() {
    return Path()
      ..moveTo(147.0, 271.0)
      ..cubicTo(149.0, 278.0, 149.5, 286.0, 148.0, 294.0)
      ..cubicTo(145.0, 306.0, 139.0, 322.0, 134.5, 336.0)
      ..cubicTo(131.5, 346.0, 132.5, 355.0, 138.0, 362.5)
      ..cubicTo(143.5, 369.5, 152.5, 372.0, 165.0, 372.5)
      ..lineTo(195.0, 372.5)
      ..cubicTo(207.5, 372.0, 216.5, 369.5, 222.0, 362.5)
      ..cubicTo(227.5, 355.0, 228.5, 346.0, 225.5, 336.0)
      ..cubicTo(221.0, 322.0, 215.0, 306.0, 211.0, 294.0)
      ..cubicTo(209.5, 286.0, 210.0, 278.0, 212.0, 271.0)
      ..close();
  }

  /// Matte-black digital scale front OLED panel rectangle — symmetrically
  /// centered (`x = 116..244`, center `180.0`) inside every studio photo's
  /// front bezel with zero overhang onto the stone countertop.
  static const Rect scaleOledRect = Rect.fromLTWH(116.0, 383.5, 128.0, 18.0);
}

/// Inner glass contour profile so the exact same backlit amber coffee liquid,
/// ripples, meniscus, falling amber stream/droplets, volume ticks, and green
/// dashed target line work authentically on every clear glass server.
class ServerLiquidProfile {
  const ServerLiquidProfile({
    required this.spoutX,
    required this.spoutY,
    required this.floorY,
    required this.topY,
    required this.minX,
    required this.maxX,
    required this.ticksOnLeft,
    required this.drawGlassReflections,
    required this.volumeAnchors,
    required this.leftWallAtY,
    required this.rightWallAtY,
    required this.innerPath,
    this.tickScale = 1.0,
    this.drawLabels = true,
  });

  final double spoutX;
  final double spoutY;
  final double floorY;
  final double topY;
  final double minX;
  final double maxX;
  final bool ticksOnLeft;
  final bool drawGlassReflections;
  final List<(double, double)> volumeAnchors;
  final double Function(double y) leftWallAtY;
  final double Function(double y) rightWallAtY;
  final Path innerPath;
  final double tickScale;
  final bool drawLabels;

  double liquidYForWeight(double weightGrams) {
    final double w = weightGrams.clamp(0.0, 350.0);
    for (int i = 0; i < volumeAnchors.length - 1; i++) {
      final (double w0, double y0) = volumeAnchors[i];
      final (double w1, double y1) = volumeAnchors[i + 1];
      if (w <= w1) {
        final double t = (w - w0) / (w1 - w0);
        return y0 + (y1 - y0) * t;
      }
    }
    return volumeAnchors.last.$2;
  }

  /// Default Option C studio photo (`brew_studio_option_c.jpg`).
  static ServerLiquidProfile optionC() => ServerLiquidProfile(
    spoutX: BrewStudioGeometry.spoutX,
    spoutY: BrewStudioGeometry.spoutY,
    floorY: BrewStudioGeometry.floorY,
    topY: 271.0,
    minX: 126.0,
    maxX: 234.0,
    ticksOnLeft: false,
    drawGlassReflections: true,
    volumeAnchors: BrewStudioGeometry._volumeAnchors,
    leftWallAtY: BrewStudioGeometry.innerLeftXAtY,
    rightWallAtY: BrewStudioGeometry.innerRightXAtY,
    innerPath: BrewStudioGeometry.serverInnerPath(),
  );

  /// Full-bleed Clear Glass Switch studio photo (`brew_studio_clear_switch.jpg`).
  /// Stream emerges straight beneath the matte-black silicone Switch collar at
  /// `y = 286.0` inside the trapezoid carafe (`y_floor = 373.5`). Ticks sit on
  /// the LEFT wall so they never overlap the printed `300/400/500 ml` marks.
  static ServerLiquidProfile clearSwitchStudio() {
    const List<(double, double)> anchors = <(double, double)>[
      (0.0, 373.5),
      (50.0, 362.5),
      (100.0, 350.5),
      (150.0, 338.0),
      (200.0, 325.0),
      (250.0, 311.5),
      (300.0, 297.5),
      (350.0, 286.5),
    ];
    double leftX(double y) {
      if (y >= 361.0) return 137.0 + (y - 361.0) * 0.65;
      if (y >= 344.0) return 128.0 + (y - 344.0) * 0.53;
      if (y >= 325.0) return 131.5 - (y - 325.0) * 0.18;
      if (y >= 297.5) return 137.5 - (y - 297.5) * 0.22;
      return 140.0;
    }

    double rightX(double y) {
      if (y >= 361.0) return 221.0 - (y - 361.0) * 0.65;
      if (y >= 344.0) return 231.0 - (y - 344.0) * 0.59;
      if (y >= 325.0) return 229.0 + (y - 325.0) * 0.11;
      if (y >= 297.5) return 222.5 + (y - 297.5) * 0.24;
      return 219.0;
    }

    final Path inner = Path()
      ..moveTo(141.0, 284.0)
      ..cubicTo(137.5, 297.0, 132.5, 316.0, 128.0, 336.0)
      ..cubicTo(125.0, 349.0, 126.5, 359.0, 132.0, 366.5)
      ..cubicTo(137.5, 372.5, 146.5, 374.5, 160.0, 375.0)
      ..lineTo(199.0, 375.0)
      ..cubicTo(212.5, 374.5, 221.5, 372.5, 227.0, 366.5)
      ..cubicTo(232.5, 359.0, 233.5, 349.0, 230.5, 336.0)
      ..cubicTo(226.0, 316.0, 221.5, 297.0, 217.5, 284.0)
      ..close();

    return ServerLiquidProfile(
      spoutX: 180.0,
      spoutY: 285.5,
      floorY: 373.5,
      topY: 284.0,
      minX: 122.0,
      maxX: 237.0,
      ticksOnLeft: true,
      drawGlassReflections: true,
      volumeAnchors: anchors,
      leftWallAtY: leftX,
      rightWallAtY: rightX,
      innerPath: inner,
    );
  }

  /// Trapezoid clear glass range server cutout (`370×300`, tight crop; body
  /// spans roughly `u = 0.06..0.72` horizontally, handle on the right).
  static ServerLiquidProfile clearGlassCutout(
    Rect rect, {
    required double spoutX,
    required double spoutY,
    bool drawLabels = true,
  }) {
    final double l = rect.left;
    final double t = rect.top;
    final double w = rect.width;
    final double h = rect.height;

    final double neckL = l + w * 0.165;
    final double neckR = l + w * 0.615;
    final double midL = l + w * 0.115;
    final double midR = l + w * 0.665;
    final double bellyL = l + w * 0.065;
    final double bellyR = l + w * 0.715;
    final double baseL = l + w * 0.19;
    final double baseR = l + w * 0.59;
    final double topY = t + h * 0.13;
    final double floorY = t + h * 0.945;

    final Path inner = Path()
      ..moveTo(neckL, topY)
      ..cubicTo(
        midL,
        t + h * 0.36,
        bellyL,
        t + h * 0.62,
        bellyL,
        t + h * 0.78,
      )
      ..quadraticBezierTo(bellyL + w * 0.01, floorY, baseL, floorY)
      ..lineTo(baseR, floorY)
      ..quadraticBezierTo(bellyR - w * 0.01, floorY, bellyR, t + h * 0.78)
      ..cubicTo(
        bellyR,
        t + h * 0.62,
        midR,
        t + h * 0.36,
        neckR,
        topY,
      )
      ..close();

    double leftAt(double y) {
      final double u = ((y - topY) / math.max(1.0, floorY - topY)).clamp(
        0.0,
        1.0,
      );
      if (u > 0.84) return bellyL + (baseL - bellyL) * ((u - 0.84) / 0.16);
      return neckL + (bellyL - neckL) * (u / 0.84);
    }

    double rightAt(double y) {
      final double u = ((y - topY) / math.max(1.0, floorY - topY)).clamp(
        0.0,
        1.0,
      );
      if (u > 0.84) return bellyR + (baseR - bellyR) * ((u - 0.84) / 0.16);
      return neckR + (bellyR - neckR) * (u / 0.84);
    }

    final double usableH = floorY - topY;
    final List<(double, double)> anchors = <(double, double)>[
      (0.0, floorY),
      (50.0, floorY - usableH * 0.11),
      (100.0, floorY - usableH * 0.23),
      (150.0, floorY - usableH * 0.36),
      (200.0, floorY - usableH * 0.49),
      (250.0, floorY - usableH * 0.62),
      (300.0, floorY - usableH * 0.74),
      (350.0, floorY - usableH * 0.85),
    ];

    return ServerLiquidProfile(
      spoutX: spoutX,
      spoutY: spoutY,
      floorY: floorY,
      topY: topY,
      minX: bellyL - w * 0.02,
      maxX: bellyR + w * 0.02,
      ticksOnLeft: true,
      drawGlassReflections: false,
      volumeAnchors: anchors,
      leftWallAtY: leftAt,
      rightWallAtY: rightAt,
      innerPath: inner,
      tickScale: (w / 145.0).clamp(0.7, 1.15),
      drawLabels: drawLabels,
    );
  }

  /// Standard curved V60 glass server cutout (`323×280`, body spans roughly
  /// `u = 0.08..0.72` horizontally, handle on the right).
  static ServerLiquidProfile standardGlassCutout(
    Rect rect, {
    required double spoutX,
    required double spoutY,
    bool drawLabels = true,
  }) {
    final double l = rect.left;
    final double t = rect.top;
    final double w = rect.width;
    final double h = rect.height;

    final double neckL = l + w * 0.17;
    final double neckR = l + w * 0.63;
    final double midL = l + w * 0.12;
    final double midR = l + w * 0.67;
    final double bellyL = l + w * 0.07;
    final double bellyR = l + w * 0.72;
    final double baseL = l + w * 0.18;
    final double baseR = l + w * 0.62;
    final double topY = t + h * 0.13;
    final double floorY = t + h * 0.94;

    final Path inner = Path()
      ..moveTo(neckL, topY)
      ..cubicTo(
        midL,
        t + h * 0.35,
        bellyL,
        t + h * 0.60,
        bellyL,
        t + h * 0.77,
      )
      ..quadraticBezierTo(bellyL + w * 0.02, floorY, baseL, floorY)
      ..lineTo(baseR, floorY)
      ..quadraticBezierTo(bellyR - w * 0.02, floorY, bellyR, t + h * 0.77)
      ..cubicTo(
        bellyR,
        t + h * 0.60,
        midR,
        t + h * 0.35,
        neckR,
        topY,
      )
      ..close();

    double leftAt(double y) {
      final double u = ((y - topY) / math.max(1.0, floorY - topY)).clamp(
        0.0,
        1.0,
      );
      if (u > 0.82) return bellyL + (baseL - bellyL) * ((u - 0.82) / 0.18);
      return neckL + (bellyL - neckL) * (u / 0.82);
    }

    double rightAt(double y) {
      final double u = ((y - topY) / math.max(1.0, floorY - topY)).clamp(
        0.0,
        1.0,
      );
      if (u > 0.82) return bellyR + (baseR - bellyR) * ((u - 0.82) / 0.18);
      return neckR + (bellyR - neckR) * (u / 0.82);
    }

    final double usableH = floorY - topY;
    final List<(double, double)> anchors = <(double, double)>[
      (0.0, floorY),
      (50.0, floorY - usableH * 0.12),
      (100.0, floorY - usableH * 0.25),
      (150.0, floorY - usableH * 0.40),
      (200.0, floorY - usableH * 0.56),
      (250.0, floorY - usableH * 0.72),
      (300.0, floorY - usableH * 0.87),
      (350.0, topY + usableH * 0.03),
    ];

    return ServerLiquidProfile(
      spoutX: spoutX,
      spoutY: spoutY,
      floorY: floorY,
      topY: topY,
      minX: bellyL - w * 0.02,
      maxX: bellyR + w * 0.02,
      ticksOnLeft: false,
      drawGlassReflections: false,
      volumeAnchors: anchors,
      leftWallAtY: leftAt,
      rightWallAtY: rightAt,
      innerPath: inner,
      tickScale: (w / 140.0).clamp(0.7, 1.15),
      drawLabels: drawLabels,
    );
  }
}

/// Paints all dynamic overlays on top of the Option C studio photograph,
/// Clear Glass Switch studio scene, Lampang ceramic sets, and mixed cutouts.
class StudioOverlayPainter {
  const StudioOverlayPainter._();

  static void paintStaticFront(
    Canvas canvas, {
    required BrewViewState state,
    required BrewV3Appearance appearance,
    ServerLiquidProfile? profile,
  }) {
    final ServerLiquidProfile p = profile ?? ServerLiquidProfile.optionC();
    _paintTargetLine(canvas, state, appearance, p);
    _paintVolumeTicks(canvas, appearance, p);
  }

  static void paintMoving(
    Canvas canvas, {
    required BrewViewState state,
    required BrewVisualState visual,
    required double phaseRad,
    required BrewV3Appearance appearance,
    ServerLiquidProfile? profile,
  }) {
    paintMovingLiquid(canvas, visual: visual, phaseRad: phaseRad, profile: profile);
    paintDisplay(canvas, state: state, appearance: appearance);
  }

  /// Paints only the animated liquid and falling stream (no OLED text layout).
  static void paintMovingLiquid(
    Canvas canvas, {
    required BrewVisualState visual,
    required double phaseRad,
    ServerLiquidProfile? profile,
  }) {
    final ServerLiquidProfile p = profile ?? ServerLiquidProfile.optionC();
    // Convert ticker-interpolated vector `visual.liquidY` (325 @ 0g -> 210 @ 300g)
    // back into smoothed grams without modifying BrewV3State or BrewV3Screen.
    final double smoothWeight = ((325.0 - visual.liquidY) / 115.0 * 300.0)
        .clamp(0.0, 350.0);
    final double surfaceY = p.liquidYForWeight(smoothWeight);

    _paintAmberLiquid(canvas, smoothWeight, surfaceY, phaseRad, visual, p);
    _paintAmberStream(canvas, surfaceY, phaseRad, visual, p);
  }

  /// Paints only the liquid body (useful when placing a transparent glass
  /// cutout image BETWEEN the coffee body and the falling stream!).
  static void paintLiquidOnly(
    Canvas canvas, {
    required BrewVisualState visual,
    required double phaseRad,
    required ServerLiquidProfile profile,
  }) {
    final double smoothWeight = ((325.0 - visual.liquidY) / 115.0 * 300.0)
        .clamp(0.0, 350.0);
    final double surfaceY = profile.liquidYForWeight(smoothWeight);
    _paintAmberLiquid(canvas, smoothWeight, surfaceY, phaseRad, visual, profile);
  }

  /// Paints only the falling amber stream / droplets from spout into the pool.
  static void paintStreamOnly(
    Canvas canvas, {
    required BrewVisualState visual,
    required double phaseRad,
    required ServerLiquidProfile profile,
  }) {
    final double smoothWeight = ((325.0 - visual.liquidY) / 115.0 * 300.0)
        .clamp(0.0, 350.0);
    final double surfaceY = profile.liquidYForWeight(smoothWeight);
    _paintAmberStream(canvas, surfaceY, phaseRad, visual, profile);
  }

  /// Paints soft curling warm coffee steam wisps above ANY dripper rim so
  /// every brew feels alive even with opaque ceramic Lampang carafes.
  static void paintSteamWisps(
    Canvas canvas, {
    required Offset center,
    required double spreadWidth,
    required double maxRise,
    required double phaseRad,
    required double intensity,
  }) {
    final double clamped = intensity.clamp(0.0, 1.0);
    if (clamped <= 0.02) {
      return;
    }
    const int strandCount = 3;
    for (int i = 0; i < strandCount; i++) {
      final double norm = (phaseRad / (math.pi * 2.0) * 0.55 + i / strandCount) % 1.0;
      final double alpha = math.sin(norm * math.pi) * (0.28 + 0.14 * clamped);
      if (alpha <= 0.01) continue;

      final double lane = (i - 1) * (spreadWidth * 0.28);
      final double baseX = center.dx + lane;
      final double baseY = center.dy - norm * (maxRise * 0.35);
      final double rise = maxRise * (0.48 + norm * 0.42);
      final double sway = math.sin(phaseRad * 1.15 + i * 2.1) * (5.5 + clamped * 3.5);

      final Path wisp = Path()
        ..moveTo(baseX, baseY)
        ..cubicTo(
          baseX - sway,
          baseY - rise * 0.35,
          baseX + sway * 1.1,
          baseY - rise * 0.70,
          baseX + sway * 0.35,
          baseY - rise,
        );

      // Soft wide halo layer + crisp thin inner vapor curl (no blur pass).
      canvas.drawPath(
        wisp,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.5 + clamped * 2.5
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFF3E4).withValues(alpha: alpha * 0.22),
      );
      canvas.drawPath(
        wisp,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2 + clamped * 1.2
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFF6EB).withValues(alpha: alpha * 0.42),
      );
    }
  }

  /// Paints a sleek smoked-glass vertical amber volume tube alongside an
  /// opaque ceramic Lampang carafe so users still see real-time rising coffee
  /// level, wave meniscus, animated falling drip pulse, `100/200/300 g` ticks,
  /// and the green dashed target marker cleanly on screen.
  static void paintCeramicLevelGauge(
    Canvas canvas, {
    required BrewViewState state,
    required BrewVisualState visual,
    required double phaseRad,
    required BrewV3Appearance appearance,
    required Rect rect,
    bool showLabels = true,
  }) {
    final RRect capsule = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.width * 0.5),
    );
    final double smoothWeight = ((325.0 - visual.liquidY) / 115.0 * 300.0)
        .clamp(0.0, 350.0);
    final double fillFrac = (smoothWeight / 350.0).clamp(0.0, 1.0);

    // Subtle recessed smoked-glass tube backdrop.
    canvas.drawRRect(
      capsule.inflate(0.9),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = Colors.white.withValues(alpha: appearance.isLight ? 0.35 : 0.22),
    );
    canvas.drawRRect(
      capsule,
      Paint()
        ..color = appearance.isLight
            ? const Color(0xFF2B2018).withValues(alpha: 0.22)
            : const Color(0xCC0A0A0D),
    );

    canvas.save();
    canvas.clipRRect(capsule);

    // Animated falling amber droplet inside the empty top zone while pouring.
    if (visual.isPouring) {
      final double surfaceY = rect.bottom - rect.height * fillFrac;
      final double travel = math.max(8.0, surfaceY - rect.top);
      final double flow = visual.flowGramsPerSecond.clamp(0.4, 8.0);
      final int drops = flow < 1.5 ? 2 : 3;
      for (int i = 0; i < drops; i++) {
        final double t = (visual.wavePhase * (0.95 + flow * 0.35) + i / drops) % 1.0;
        final double dy = rect.top + travel * math.pow(t, 1.5).toDouble();
        _drawGlowingDrop(
          canvas,
          Offset(rect.center.dx, dy),
          math.min(2.1, rect.width * 0.26),
          math.min(3.4, rect.width * 0.42),
        );
      }
    }

    // Rising backlit amber coffee column with gentle meniscus wave.
    if (visual.hasLiquid && fillFrac > 0.008) {
      final double surfaceY = rect.bottom - rect.height * fillFrac;
      final double waveAmp = visual.isPouring ? 1.6 : 0.45;
      final Path col = Path()..moveTo(rect.left - 1, surfaceY);
      for (double x = rect.left - 1; x <= rect.right + 1; x += 2.0) {
        col.lineTo(
          x,
          surfaceY + math.sin((x - rect.left) * 0.7 + phaseRad * 1.4) * waveAmp,
        );
      }
      col
        ..lineTo(rect.right + 1, rect.bottom + 1)
        ..lineTo(rect.left - 1, rect.bottom + 1)
        ..close();

      canvas.drawPath(
        col,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const <Color>[
              Color(0xFFFFB85E),
              Color(0xFFD66A12),
              Color(0xFF6B2404),
            ],
            stops: const <double>[0.0, 0.28, 1.0],
          ).createShader(Rect.fromLTRB(rect.left, surfaceY, rect.right, rect.bottom)),
      );
      canvas.drawLine(
        Offset(rect.left, surfaceY),
        Offset(rect.right, surfaceY),
        Paint()
          ..color = const Color(0xFFFFEBC2).withValues(alpha: 0.78)
          ..strokeWidth = 1.2,
      );
    }

    // Faint vertical glass sheen highlight.
    canvas.drawRect(
      Rect.fromLTWH(rect.left + 1.4, rect.top, 1.4, rect.height),
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );
    canvas.restore();

    // Target green dashed marker tick across the tube.
    if (state.showTargetLine && state.targetGrams != null) {
      final double tf = (state.targetGrams! / 350.0).clamp(0.0, 1.0);
      final double ty = rect.bottom - rect.height * tf;
      canvas.drawLine(
        Offset(rect.left - 2.5, ty),
        Offset(rect.right + 2.5, ty),
        Paint()
          ..color = const Color(0xBB050506)
          ..strokeWidth = 3.0,
      );
      canvas.drawLine(
        Offset(rect.left - 2.5, ty),
        Offset(rect.right + 2.5, ty),
        Paint()
          ..color = appearance.targetGreen
          ..strokeWidth = 1.6,
      );
    }

    // Crisp `100 / 200 / 300` micro-ticks on the left of the tube.
    for (final double g in const <double>[100, 200, 300]) {
      final double f = (g / 350.0).clamp(0.0, 1.0);
      final double y = rect.bottom - rect.height * f;
      canvas.drawLine(
        Offset(rect.left - 3.5, y),
        Offset(rect.left + 1.0, y),
        Paint()
          ..color = appearance.textPrimary.withValues(alpha: 0.75)
          ..strokeWidth = 1.0,
      );
      if (showLabels) {
        _paintOutlinedText(
          canvas,
          g.toStringAsFixed(0),
          x: rect.left - 5.0,
          baselineY: y + 2.8,
          fontSize: 7.5,
          fontWeight: FontWeight.w700,
          fill: appearance.textPrimary.withValues(alpha: 0.90),
          stroke: appearance.isLight
              ? const Color(0xCCFFFFFF)
              : const Color(0xCC0A0705),
          strokeWidth: 2.0,
          alignEnd: true,
        );
      }
    }
  }

  /// Paints only the digital scale OLED panel (repaints on packets / ticks).
  static void paintDisplay(
    Canvas canvas, {
    required BrewViewState state,
    required BrewV3Appearance appearance,
  }) {
    _paintScaleOled(canvas, state, appearance);
  }

  // ---- backlit amber coffee liquid ----------------------------------------

  static void _paintAmberLiquid(
    Canvas canvas,
    double smoothWeight,
    double surfaceY,
    double phaseRad,
    BrewVisualState v,
    ServerLiquidProfile p,
  ) {
    if (!v.hasLiquid || smoothWeight <= 0.25) {
      return;
    }
    final double flowFactor = (v.flowGramsPerSecond / 6.0).clamp(0.0, 1.0);
    final double waveAmp = v.isPouring ? (0.85 + flowFactor * 1.45) : 0.35;

    final Path liquidPath = Path()..moveTo(p.minX, surfaceY);
    final Path meniscusLine = Path();
    bool first = true;
    for (double x = p.minX; x <= p.maxX + 1e-6; x += 4.0) {
      final double dist = (x - p.spoutX).abs();
      final double ripple = v.isPouring
          ? math.sin(dist / 5.5 - phaseRad * 2.3) *
                math.exp(-dist / 32.0) *
                (0.7 + flowFactor * 1.05)
          : 0.0;
      final double dy =
          surfaceY + math.sin(x / 14.0 + phaseRad) * waveAmp + ripple;
      liquidPath.lineTo(x, dy);
      if (first) {
        meniscusLine.moveTo(x, dy);
        first = false;
      } else {
        meniscusLine.lineTo(x, dy);
      }
    }
    liquidPath
      ..lineTo(p.maxX, p.floorY + 6.0)
      ..lineTo(p.minX, p.floorY + 6.0)
      ..close();

    canvas.save();
    canvas.clipPath(p.innerPath);

    final double depth = math.max(8.0, p.floorY - surfaceY);
    final Rect liquidBounds = Rect.fromLTRB(
      p.minX,
      surfaceY - 3.0,
      p.maxX,
      p.floorY + 3.0,
    );

    // 1. Base translucent ruby-amber vertical body gradient.
    canvas.drawPath(
      liquidPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xC28A3205), // clear warm amber top layer
            Color(0xD6662203), // deep chestnut mid
            Color(0xEB3B1002), // rich dark coffee near floor
          ],
          stops: <double>[0.0, 0.52, 1.0],
        ).createShader(liquidBounds),
    );

    // 2. Cylindrical side darkening so liquid hugs the curved glass wall.
    canvas.drawPath(
      liquidPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            Color(0xA61A0601),
            Color(0x001A0601),
            Color(0x001A0601),
            Color(0xA61A0601),
          ],
          stops: <double>[0.0, 0.22, 0.78, 1.0],
        ).createShader(liquidBounds),
    );

    // 3. Backlit warm amber core + glass-bottom overhead spotlight transmission.
    final Offset glowCenter = Offset(
      p.spoutX,
      math.min(p.floorY - 3.0, surfaceY + depth * 0.78),
    );
    final double glowRadius = math.max(24.0, math.min(48.0, depth * 0.85));
    canvas.drawCircle(
      glowCenter,
      glowRadius,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFFFF9C2E).withValues(alpha: 0.44),
            const Color(0xFFB84908).withValues(alpha: 0.20),
            const Color(0x00B84908),
          ],
          stops: const <double>[0.0, 0.46, 1.0],
        ).createShader(Rect.fromCircle(center: glowCenter, radius: glowRadius)),
    );

    // 4. Translucent surface oval depth plane (gives realistic glass perspective).
    final double leftX = p.leftWallAtY(surfaceY);
    final double rightX = p.rightWallAtY(surfaceY);
    final double surfaceWidth = math.max(26.0, rightX - leftX);
    final Rect surfaceOval = Rect.fromCenter(
      center: Offset((leftX + rightX) / 2.0, surfaceY + 0.5),
      width: surfaceWidth,
      height: math.min(11.0, surfaceWidth * 0.12),
    );
    canvas.drawOval(
      surfaceOval,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFFFFCB74).withValues(alpha: 0.34),
            const Color(0xFFB54B0A).withValues(alpha: 0.26),
          ],
        ).createShader(surfaceOval),
    );

    // 5. Expanding concentric impact ripples when coffee drips into the pool.
    if (v.isPouring) {
      for (int i = 0; i < 2; i++) {
        final double rp = (v.wavePhase * 1.45 + i * 0.5) % 1.0;
        final double rx = 5.0 + rp * (16.0 + flowFactor * 12.0);
        final double ry = 1.4 + rp * 2.6;
        final double alpha = (1.0 - rp) * (0.42 + flowFactor * 0.24);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(p.spoutX, surfaceY + 0.4),
            width: rx * 2.0,
            height: ry * 2.0,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.05
            ..color = const Color(0xFFFFE2AA).withValues(alpha: alpha),
        );
      }
    }

    // 6. Crisp glowing meniscus highlight line.
    canvas.drawPath(
      meniscusLine,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..shader = LinearGradient(
          colors: <Color>[
            const Color(0xFFFFDFA0).withValues(alpha: 0.15),
            const Color(0xFFFFE6B8).withValues(alpha: 0.72),
            const Color(0xFFFFDFA0).withValues(alpha: 0.15),
          ],
          stops: const <double>[0.0, 0.5, 1.0],
        ).createShader(Rect.fromLTRB(leftX, surfaceY - 4, rightX, surfaceY + 4)),
    );

    // 7. Re-impose subtle soft studio glass reflections OVER the coffee so it
    //    looks unmistakably contained behind curved borosilicate glass.
    if (p.drawGlassReflections) {
      final double midY = (p.topY + p.floorY) * 0.5;
      final Path leftSpecPath = Path()
        ..moveTo(p.leftWallAtY(p.topY + 22) + 8.0, p.topY + 22)
        ..quadraticBezierTo(
          p.leftWallAtY(midY) + 9.0,
          midY,
          p.leftWallAtY(p.floorY - 18) + 8.0,
          p.floorY - 18,
        );
      canvas.drawPath(
        leftSpecPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.5
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.045),
      );
      canvas.drawPath(
        leftSpecPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.085),
      );
      final Paint rightRim = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0xFFFFD099).withValues(alpha: 0.18);
      canvas.drawPath(
        Path()
          ..moveTo(p.rightWallAtY(p.topY + 28) - 2.0, p.topY + 28)
          ..quadraticBezierTo(
            p.rightWallAtY(midY + 6) - 2.0,
            midY + 6,
            p.rightWallAtY(p.floorY - 22) - 2.0,
            p.floorY - 22,
          ),
        rightRim,
      );
    }

    canvas.restore();
  }

  // ---- glowing amber drip stream / droplets -------------------------------

  static void _paintAmberStream(
    Canvas canvas,
    double surfaceY,
    double phaseRad,
    BrewVisualState v,
    ServerLiquidProfile p,
  ) {
    if (!v.isPouring) {
      return;
    }
    final double x = p.spoutX;
    final double y1 = p.spoutY;
    final double y2 = v.hasLiquid
        ? math.max(y1 + 2.0, surfaceY)
        : p.floorY - 2.0;
    final double length = y2 - y1;
    if (length <= 1.0) {
      return;
    }

    final double flow = v.flowGramsPerSecond.clamp(0.0, 12.0);
    final double turns = v.wavePhase;

    // Gentle drip (< 1.5 g/s): glistening accelerating amber teardrops.
    if (flow < 1.5) {
      final int dropCount = flow < 0.6 ? 2 : 3;
      for (int i = 0; i < dropCount; i++) {
        final double t = (turns * (0.88 + flow * 0.48) + i / dropCount) % 1.0;
        final double dy = y1 + length * math.pow(t, 1.65).toDouble();
        final double rx = 1.45 + (flow / 1.5) * 0.55;
        final double ry = 2.25 + t * 2.1;
        _drawGlowingDrop(canvas, Offset(x, dy), rx, ry);
      }
      final double beadScale = 0.72 + 0.32 * math.sin(phaseRad * 1.6);
      _drawGlowingDrop(
        canvas,
        Offset(x, y1 + 1.5),
        1.7 * beadScale,
        2.1 * beadScale,
      );
      return;
    }

    // Medium / heavy pour (>= 1.5 g/s): tapering translucent amber stream.
    final double strength = ((flow - 1.5) / 6.5).clamp(0.0, 1.0);
    final double topW = 2.1 + strength * 2.6;
    final double bottomW = 1.3 + strength * 1.8;

    // Soft outer amber glow halo (widened translucent stroke, no blur pass).
    final Path stream = Path()
      ..moveTo(x - topW / 2.0, y1)
      ..lineTo(x + topW / 2.0, y1)
      ..lineTo(x + bottomW / 2.0, y2)
      ..lineTo(x - bottomW / 2.0, y2)
      ..close();
    final Path streamHalo = Path()
      ..moveTo(x - topW / 2.0 - 1.8, y1)
      ..lineTo(x + topW / 2.0 + 1.8, y1)
      ..lineTo(x + bottomW / 2.0 + 1.6, y2)
      ..lineTo(x - bottomW / 2.0 - 1.6, y2)
      ..close();
    canvas.drawPath(
      streamHalo,
      Paint()
        ..color = const Color(0xFFFF9A32).withValues(alpha: 0.18 + strength * 0.10),
    );

    // Core translucent amber column.
    canvas.drawPath(
      stream,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            const Color(0xFF9C4107).withValues(alpha: 0.85),
            const Color(0xFFFFB85E).withValues(alpha: 0.92),
            const Color(0xFF9C4107).withValues(alpha: 0.85),
          ],
        ).createShader(Rect.fromLTRB(x - topW, y1, x + topW, y2)),
    );

    // Moving bright specular streaks inside the falling stream.
    const double streakDash = 8.0;
    const double streakPeriod = 15.0;
    final double offset = (18.0 * phaseRad) % streakPeriod;
    final Paint highlight = Paint()
      ..color = const Color(0xFFFFF0C8).withValues(alpha: 0.65)
      ..strokeWidth = math.max(0.7, topW * 0.25)
      ..strokeCap = StrokeCap.round;
    for (double s = offset - streakPeriod; s < length; s += streakPeriod) {
      final double a = math.max(0.0, s);
      final double b = math.min(length, s + streakDash);
      if (b > a) {
        canvas.drawLine(
          Offset(x - 0.35, y1 + a),
          Offset(x - 0.35, y1 + b),
          highlight,
        );
      }
    }

    // Broken trailing micro-beads for medium flow (1.5..3.5 g/s).
    if (flow < 3.5) {
      for (int i = 0; i < 2; i++) {
        final double t = (turns * 1.9 + i * 0.5) % 1.0;
        final double dy = y1 + length * t;
        _drawGlowingDrop(canvas, Offset(x, dy), 1.35 + strength * 0.4, 2.5);
      }
    }

    // Tiny golden splash droplets right above the impact ripple.
    final Paint splash = Paint()
      ..color = const Color(0xFFFFD085).withValues(alpha: 0.72);
    for (int i = -1; i <= 1; i += 2) {
      final double s = (turns * 2.4 + (i > 0 ? 0.38 : 0.0)) % 1.0;
      final double sx = x + i * (2.6 + s * (5.2 + strength * 4.5));
      final double sy = y2 - math.sin(s * math.pi) * (2.6 + strength * 3.4);
      canvas.drawCircle(Offset(sx, sy), 0.9 + strength * 0.4, splash);
    }
  }

  static void _drawGlowingDrop(
    Canvas canvas,
    Offset center,
    double rx,
    double ry,
  ) {
    final Rect oval = Rect.fromCenter(
      center: center,
      width: rx * 2.0,
      height: ry * 2.0,
    );
    canvas.drawOval(
      oval.inflate(1.4),
      Paint()..color = const Color(0xFFFF9A32).withValues(alpha: 0.19),
    );
    canvas.drawOval(
      oval,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.25, -0.35),
          colors: <Color>[Color(0xFFFFDF9B), Color(0xFFD86B14), Color(0xFF7D2E05)],
          stops: <double>[0.0, 0.58, 1.0],
        ).createShader(oval),
    );
  }

  // ---- target dashed line + 100/200/300 g markings ------------------------

  static void _paintTargetLine(
    Canvas canvas,
    BrewViewState state,
    BrewV3Appearance appearance,
    ServerLiquidProfile p,
  ) {
    if (!state.showTargetLine || state.targetGrams == null) {
      return;
    }
    final double y = p.liquidYForWeight(state.targetGrams!);
    final double leftPad = p.ticksOnLeft ? 11.5 : 2.0;
    final double rightPad = p.ticksOnLeft ? 2.0 : 11.5;
    final double minX = p.leftWallAtY(y) + leftPad;
    final double maxX = p.rightWallAtY(y) - rightPad;
    const double dash = 5.0;
    const double period = 9.0;

    final Paint halo = Paint()
      ..color = const Color(0x99050506)
      ..strokeWidth = 3.2;
    final Paint line = Paint()
      ..color = appearance.targetGreen
      ..strokeWidth = 1.65;

    for (double x = minX; x < maxX; x += period) {
      final double end = math.min(x + dash, maxX);
      canvas.drawLine(Offset(x, y), Offset(end, y), halo);
      canvas.drawLine(Offset(x, y), Offset(end, y), line);
    }
  }

  static void _paintVolumeTicks(
    Canvas canvas,
    BrewV3Appearance appearance,
    ServerLiquidProfile p,
  ) {
    final Paint halo = Paint()
      ..color = const Color(0xB3140A05)
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    final Paint tick = Paint()
      ..color = Colors.white.withValues(alpha: 0.90)
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round;

    const List<(double, bool)> marks = <(double, bool)>[
      (50, false),
      (100, true),
      (150, false),
      (200, true),
      (250, false),
      (300, true),
    ];

    for (final (double grams, bool isMajor) in marks) {
      final double y = p.liquidYForWeight(grams);
      final double tickLen = (isMajor ? 9.5 : 5.5) * p.tickScale;
      final double leftX;
      final double rightX;
      if (p.ticksOnLeft) {
        leftX = p.leftWallAtY(y) + 1.0;
        rightX = leftX + tickLen;
      } else {
        rightX = p.rightWallAtY(y) - 1.5;
        leftX = rightX - tickLen;
      }
      canvas.drawLine(Offset(leftX, y), Offset(rightX, y), halo);
      canvas.drawLine(Offset(leftX, y), Offset(rightX, y), tick);

      if (isMajor && p.drawLabels) {
        final String label = grams == 300 ? '300 g' : grams.toStringAsFixed(0);
        final double textX = p.ticksOnLeft ? rightX + 2.5 : leftX - 3.5;
        final double baselineY = y + 3.1 * p.tickScale;
        _paintOutlinedText(
          canvas,
          label,
          x: textX,
          baselineY: baselineY,
          fontSize: (p.ticksOnLeft ? 8.6 : 10.2) * p.tickScale,
          fontWeight: FontWeight.w700,
          fill: Colors.white.withValues(alpha: 0.94),
          stroke: const Color(0xCC120804),
          strokeWidth: p.ticksOnLeft ? 2.2 : 2.6,
          alignEnd: !p.ticksOnLeft,
        );
      }
    }
  }

  // ---- realistic digital scale OLED display (time + weight) ---------------

  static void _paintScaleOled(
    Canvas canvas,
    BrewViewState state,
    BrewV3Appearance appearance,
  ) {
    final Rect panel = BrewStudioGeometry.scaleOledRect;
    final RRect outer = RRect.fromRectAndRadius(
      panel,
      const Radius.circular(3.8),
    );

    // Subtle recessed outer rim highlight (machined dark aluminum bevel).
    canvas.drawRRect(
      outer.inflate(0.7),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF3A3D42), Color(0xFF0A0B0D)],
        ).createShader(panel.inflate(0.7)),
    );

    // Smoked obsidian glass display fill.
    canvas.drawRRect(
      outer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF080A0C), Color(0xFF030506)],
        ).createShader(panel),
    );

    canvas.save();
    canvas.clipRRect(outer);

    // Faint diagonal glossy reflection across the top edge of the glass screen.
    canvas.drawRect(
      Rect.fromLTWH(panel.left, panel.top, panel.width, panel.height * 0.42),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.white.withValues(alpha: 0.085),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(
          Rect.fromLTWH(panel.left, panel.top, panel.width, panel.height * 0.42),
        ),
    );

    // Format honest live values: extraction time + weight.
    final String timeText = state.elapsed != null ? state.timeText : '--:--';
    final String weightText = state.displayText;
    final bool hasTime = state.elapsed != null;
    final bool hasWeight = !state.isNoScale && state.weightGrams != null;

    // Hairline vertical divider separating time (left) and weight (right).
    final double dividerX = panel.center.dx;
    canvas.drawLine(
      Offset(dividerX, panel.top + 3.8),
      Offset(dividerX, panel.bottom - 3.8),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..strokeWidth = 0.7,
    );

    // Left zone: subtle dot indicator + extraction time (warm LED white).
    final Color timeColor = hasTime
        ? const Color(0xFFF3EEE5)
        : const Color(0xFF8C9296);
    if (state.isBrewing) {
      // Tiny soft orange active timer dot while brewing (no blur pass).
      canvas.drawCircle(
        Offset(panel.left + 9.5, panel.center.dy),
        3.1,
        Paint()..color = BrewV3Colors.accent.withValues(alpha: 0.28),
      );
      canvas.drawCircle(
        Offset(panel.left + 9.5, panel.center.dy),
        1.25,
        Paint()..color = BrewV3Colors.accent,
      );
    } else {
      canvas.drawCircle(
        Offset(panel.left + 9.5, panel.center.dy),
        1.1,
        Paint()..color = Colors.white.withValues(alpha: 0.28),
      );
    }

    // Extraction time readout.
    _paintGlowingMonoText(
      canvas,
      timeText,
      x: (panel.left + dividerX) * 0.5 + 4.0,
      centerY: panel.center.dy + 0.3,
      fontSize: 10.6,
      fontWeight: FontWeight.w700,
      color: timeColor,
      glowAlpha: hasTime ? 0.35 : 0.0,
      anchorCenter: true,
    );

    // Right zone: live weight (mint green LED) + unit `g`.
    final Color weightColor = hasWeight
        ? appearance.device.display
        : const Color(0xFF3DDC97).withValues(alpha: 0.55);

    _paintGlowingMonoText(
      canvas,
      weightText,
      x: panel.right - 16.5,
      centerY: panel.center.dy + 0.3,
      fontSize: 11.2,
      fontWeight: FontWeight.w700,
      color: weightColor,
      glowAlpha: hasWeight ? 0.45 : 0.0,
      anchorEnd: true,
    );
    _paintGlowingMonoText(
      canvas,
      'g',
      x: panel.right - 14.0,
      centerY: panel.center.dy + 1.1,
      fontSize: 7.4,
      fontWeight: FontWeight.w600,
      color: weightColor.withValues(alpha: hasWeight ? 0.85 : 0.5),
      glowAlpha: 0.0,
    );

    canvas.restore();
  }

  static void _paintGlowingMonoText(
    Canvas canvas,
    String text, {
    required double x,
    required double centerY,
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    double glowAlpha = 0.0,
    bool anchorCenter = false,
    bool anchorEnd = false,
  }) {
    final TextStyle style = BrewV3Typography.mono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
    ).copyWith(
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      shadows: glowAlpha > 0.0
          ? <Shadow>[
              Shadow(
                color: color.withValues(alpha: glowAlpha * 0.85),
                blurRadius: 3.0,
              ),
            ]
          : null,
    );
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final double dx = anchorCenter
        ? x - tp.width / 2.0
        : (anchorEnd ? x - tp.width : x);
    final double dy = centerY - tp.height / 2.0;

    tp.paint(canvas, Offset(dx, dy));
    tp.dispose();
  }

  static void _paintOutlinedText(
    Canvas canvas,
    String text, {
    required double x,
    required double baselineY,
    required double fontSize,
    required FontWeight fontWeight,
    required Color fill,
    required Color stroke,
    required double strokeWidth,
    bool alignEnd = false,
  }) {
    final Paint strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..color = stroke;
    final TextPainter strokeTp = TextPainter(
      text: TextSpan(
        text: text,
        style: BrewV3Typography.sans(
          fontSize: fontSize,
          fontWeight: fontWeight,
          foreground: strokePaint,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final double dx = alignEnd ? x - strokeTp.width : x;
    final double baseline = strokeTp.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    strokeTp.paint(canvas, Offset(dx, baselineY - baseline));
    strokeTp.dispose();

    final TextPainter fillTp = TextPainter(
      text: TextSpan(
        text: text,
        style: BrewV3Typography.sans(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: fill,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    fillTp.paint(canvas, Offset(dx, baselineY - baseline));
    fillTp.dispose();
  }
}
