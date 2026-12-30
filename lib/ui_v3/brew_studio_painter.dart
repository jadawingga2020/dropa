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

/// Paints all dynamic overlays on top of the Option C studio photograph.
class StudioOverlayPainter {
  const StudioOverlayPainter._();

  static void paintStaticFront(
    Canvas canvas, {
    required BrewViewState state,
    required BrewV3Appearance appearance,
  }) {
    _paintTargetLine(canvas, state, appearance);
    _paintVolumeTicks(canvas, appearance);
  }

  static void paintMoving(
    Canvas canvas, {
    required BrewViewState state,
    required BrewVisualState visual,
    required double phaseRad,
    required BrewV3Appearance appearance,
  }) {
    paintMovingLiquid(canvas, visual: visual, phaseRad: phaseRad);
    paintDisplay(canvas, state: state, appearance: appearance);
  }

  /// Paints only the animated liquid and falling stream (no OLED text layout).
  static void paintMovingLiquid(
    Canvas canvas, {
    required BrewVisualState visual,
    required double phaseRad,
  }) {
    // Convert ticker-interpolated vector `visual.liquidY` (325 @ 0g -> 210 @ 300g)
    // back into smoothed grams without modifying BrewV3State or BrewV3Screen.
    final double smoothWeight = ((325.0 - visual.liquidY) / 115.0 * 300.0)
        .clamp(0.0, 350.0);
    final double surfaceY = BrewStudioGeometry.liquidYForWeight(smoothWeight);

    _paintAmberLiquid(canvas, smoothWeight, surfaceY, phaseRad, visual);
    _paintAmberStream(canvas, surfaceY, phaseRad, visual);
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
  ) {
    if (!v.hasLiquid || smoothWeight <= 0.25) {
      return;
    }
    final double flowFactor = (v.flowGramsPerSecond / 6.0).clamp(0.0, 1.0);
    final double waveAmp = v.isPouring ? (0.85 + flowFactor * 1.45) : 0.35;

    final Path liquidPath = Path()..moveTo(126.0, surfaceY);
    final Path meniscusLine = Path();
    bool first = true;
    for (double x = 126.0; x <= 234.0 + 1e-6; x += 4.0) {
      final double dist = (x - BrewStudioGeometry.spoutX).abs();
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
      ..lineTo(234.0, 380.0)
      ..lineTo(126.0, 380.0)
      ..close();

    final Path clip = BrewStudioGeometry.serverInnerPath();
    canvas.save();
    canvas.clipPath(clip);

    final double depth = math.max(8.0, BrewStudioGeometry.floorY - surfaceY);
    final Rect liquidBounds = Rect.fromLTRB(
      131.0,
      surfaceY - 3.0,
      229.0,
      374.0,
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
      BrewStudioGeometry.spoutX,
      math.min(368.0, surfaceY + depth * 0.78),
    );
    final double glowRadius = math.max(28.0, math.min(48.0, depth * 0.85));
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
    final double leftX = BrewStudioGeometry.innerLeftXAtY(surfaceY);
    final double rightX = BrewStudioGeometry.innerRightXAtY(surfaceY);
    final double surfaceWidth = math.max(30.0, rightX - leftX);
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
            center: Offset(BrewStudioGeometry.spoutX, surfaceY + 0.4),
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
    //    Uses layered translucent strokes instead of MaskFilter.blur to avoid
    //    expensive per-frame Gaussian blur passes on mobile GPUs.
    final Path leftSpecPath = Path()
      ..moveTo(153.0, 294.0)
      ..quadraticBezierTo(145.0, 324.0, 147.0, 353.0);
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
        ..moveTo(212.0, 300.0)
        ..quadraticBezierTo(222.0, 330.0, 222.0, 350.0),
      rightRim,
    );

    canvas.restore();
  }

  // ---- glowing amber drip stream / droplets -------------------------------

  static void _paintAmberStream(
    Canvas canvas,
    double surfaceY,
    double phaseRad,
    BrewVisualState v,
  ) {
    if (!v.isPouring) {
      return;
    }
    const double x = BrewStudioGeometry.spoutX;
    const double y1 = BrewStudioGeometry.spoutY;
    final double y2 = v.hasLiquid
        ? math.max(y1 + 2.0, surfaceY)
        : BrewStudioGeometry.floorY - 2.0;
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
        const Offset(x, y1 + 1.5),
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
  ) {
    if (!state.showTargetLine || state.targetGrams == null) {
      return;
    }
    final double y = BrewStudioGeometry.liquidYForWeight(state.targetGrams!);
    final double minX = BrewStudioGeometry.innerLeftXAtY(y) + 2.0;
    final double maxX = BrewStudioGeometry.innerRightXAtY(y) - 11.5;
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
      final double y = BrewStudioGeometry.liquidYForWeight(grams);
      final double rightX = BrewStudioGeometry.innerRightXAtY(y) - 1.5;
      final double leftX = rightX - (isMajor ? 9.5 : 5.5);
      canvas.drawLine(Offset(leftX, y), Offset(rightX, y), halo);
      canvas.drawLine(Offset(leftX, y), Offset(rightX, y), tick);

      if (isMajor) {
        final String label = grams == 300 ? '300 g' : grams.toStringAsFixed(0);
        final double textX = leftX - 3.5;
        final double baselineY = y + 3.6;
        _paintOutlinedText(
          canvas,
          label,
          x: textX,
          baselineY: baselineY,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          fill: Colors.white.withValues(alpha: 0.96),
          stroke: const Color(0xD9120804),
          strokeWidth: 2.8,
          alignEnd: true,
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
