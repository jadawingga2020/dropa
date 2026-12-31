import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'brew_studio_painter.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_state.dart';
import 'brew_v3_tokens.dart';

// ---------------------------------------------------------------------------
// SVG-compatible text helpers
// ---------------------------------------------------------------------------

enum _TextAnchor { start, middle, end }

/// Paints [text] like an SVG `<text>` element: [x] is the anchor position and
/// [baselineY] is the alphabetic baseline (`y` attribute in the reference).
void _paintSvgText(
  Canvas canvas,
  String text,
  TextStyle style, {
  required double x,
  required double baselineY,
  _TextAnchor anchor = _TextAnchor.start,
}) {
  final TextPainter tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final double dx = switch (anchor) {
    _TextAnchor.start => x,
    _TextAnchor.middle => x - tp.width / 2,
    _TextAnchor.end => x - tp.width,
  };
  final double baseline = tp.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  tp.paint(canvas, Offset(dx, baselineY - baseline));
  tp.dispose();
}

// ---------------------------------------------------------------------------
// 1. Light: two beams + floor light pool (hidden when the lamp is off)
// ---------------------------------------------------------------------------

/// Paints the light group of the reference:
/// outer beam `M166 24H194L338 432H22Z` at 60% opacity, inner beam
/// `M172 24H188L282 432H78Z`, and the floor pool ellipse at (180,425).
///
/// Dark themes use the reference warm cream; light themes use a slightly
/// deeper golden tint so switching the lamp on/off stays visible on bright
/// backgrounds too.
class BackgroundLightPainter extends CustomPainter {
  const BackgroundLightPainter({
    required this.lightOn,
    this.isLight = false,
    this.studioPhoto = false,
  });

  final bool lightOn;
  final bool isLight;
  final bool studioPhoto;

  Color _lightColor([double alpha = 1.0]) {
    final Color base = isLight
        ? const Color(0xFFFFDFA0)
        : BrewV3Colors.cream;
    return base.withValues(alpha: base.a * alpha);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (studioPhoto) {
      // Option C photo already carries studio backlight and overhead glow.
      // When lamp is turned off, gently dim the photo so the toggle stays alive.
      if (!lightOn) {
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0x94050506),
        );
        return;
      }
      // Subtle top radial kiss matching the studio overhead light.
      canvas.save();
      canvas.scale(size.width / 360.0, size.height / 450.0);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 360, 450),
        Paint()
          ..blendMode = BlendMode.screen
          ..shader = const RadialGradient(
            center: Alignment(0.0, -0.05),
            radius: 0.72,
            colors: <Color>[Color(0x18FFA84D), Color(0x00FFA84D)],
          ).createShader(const Rect.fromLTWH(0, 0, 360, 450)),
      );
      canvas.restore();
      return;
    }
    if (!lightOn) {
      return;
    }
    canvas.save();
    canvas.scale(size.width / 360.0, size.height / 450.0);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 360, 450));
    _paintBeam(canvas, outer: true);
    _paintBeam(canvas, outer: false);
    _paintPool(canvas);
    canvas.restore();
  }

  void _paintBeam(Canvas canvas, {required bool outer}) {
    final Path path = Path()
      ..moveTo(outer ? 166 : 172, 24)
      ..lineTo(outer ? 194 : 188, 24)
      ..lineTo(outer ? 338 : 282, 432)
      ..lineTo(outer ? 22 : 78, 432)
      ..close();
    final double factor = outer ? 0.6 : 1.0;
    final Rect bounds = path.getBounds();
    final Paint paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          _lightColor((isLight ? 0.5 : 0.34) * factor),
          _lightColor((isLight ? 0.2 : 0.13) * factor),
          _lightColor(0.0),
        ],
        stops: const <double>[0.0, 0.55, 1.0],
      ).createShader(
        Rect.fromLTWH(bounds.left, bounds.top, bounds.width, bounds.height),
      );
    canvas.drawPath(path, paint);
  }

  void _paintPool(Canvas canvas) {
    const double cx = 180.0;
    const double cy = 425.0;
    const double rx = 170.0;
    const double ry = 26.0;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(rx, ry);
    final Paint paint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          _lightColor(isLight ? 0.65 : 0.55),
          _lightColor(0.0),
        ],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1));
    canvas.drawCircle(Offset.zero, 1, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant BackgroundLightPainter oldDelegate) =>
      oldDelegate.lightOn != lightOn ||
      oldDelegate.isLight != isLight ||
      oldDelegate.studioPhoto != studioPhoto;
}

// ---------------------------------------------------------------------------
// 2. Lamp fixture (drawn on top of everything; bulb colour follows lightOn)
// ---------------------------------------------------------------------------

/// Paints the `#lamp` group: tube `M177 0H183V8H177Z`, shade
/// `M164 8H196L201 22H159Z` in `#4A4A50`, and the bulb ellipse at (180,23).
class LampPainter extends CustomPainter {
  const LampPainter({required this.lightOn, this.studioPhoto = false});

  final bool lightOn;
  final bool studioPhoto;

  @override
  void paint(Canvas canvas, Size size) {
    if (studioPhoto) {
      // Option C photo has natural studio lighting without a cartoon fixture.
      return;
    }
    canvas.save();
    canvas.scale(size.width / 360.0, size.height / 450.0);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 360, 450));

    final Paint body = Paint()..color = const Color(0xFF4A4A50);
    canvas.drawRect(const Rect.fromLTWH(177, 0, 6, 8), body);
    final Path shade = Path()
      ..moveTo(164, 8)
      ..lineTo(196, 8)
      ..lineTo(201, 22)
      ..lineTo(159, 22)
      ..close();
    canvas.drawPath(shade, body);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(180, 23), width: 38, height: 7),
      Paint()
        ..color = lightOn ? BrewV3Colors.bulbOn : BrewV3Colors.bulbOff,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant LampPainter oldDelegate) =>
      oldDelegate.lightOn != lightOn ||
      oldDelegate.studioPhoto != studioPhoto;
}

// ---------------------------------------------------------------------------
// 3. Gauge arc + headline numbers (SVG group after `translate(0,34)`)
// ---------------------------------------------------------------------------

Listenable? _mergeRepaint(List<Listenable?> listenables) {
  final List<Listenable> items = <Listenable>[
    for (final Listenable? item in listenables) ?item,
  ];
  if (items.isEmpty) {
    return null;
  }
  if (items.length == 1) {
    return items.first;
  }
  return Listenable.merge(items);
}

/// Splits [GaugePainter] so the smooth 60/120 fps arc repaints independently
/// from the numeric text (which only changes on BLE packets or timer ticks),
/// avoiding redundant [TextPainter] layouts every animation frame.
enum GaugePaintMode { all, arc, text }

/// Paints the single-arc gauge and the headline texts:
/// track `M34.3 223A155 155 0 1 1 325.7 223`, active arc
/// `M34.3 223A155 155 0 lf 1 ex ey` with the reference's angle formula
/// `a = (200 - 220*f)°`, `f = min(1, w/target)`; stroke `#FF5A1F`, or
/// `#FF2D3D` when `w > target + 5 g`.
///
/// Text and the arc track follow [appearance]: light themes use `#2A1D14`
/// for every number and label and as the translucent arc track.
///
/// When [liveState] / [visuals] are supplied the painter repaints itself from
/// those notifiers without rebuilding the page: numeric text follows every
/// packet while the arc chases the ticker-interpolated [BrewVisualState].
class GaugePainter extends CustomPainter {
  GaugePainter({
    required this.state,
    this.appearance = BrewV3Appearance.dark,
    this.liveState,
    this.visuals,
    this.studioPhoto = false,
    this.mode = GaugePaintMode.all,
  }) : super(
         repaint: switch (mode) {
           GaugePaintMode.arc => _mergeRepaint(<Listenable?>[visuals]),
           GaugePaintMode.text => _mergeRepaint(<Listenable?>[liveState]),
           GaugePaintMode.all => _mergeRepaint(<Listenable?>[liveState, visuals]),
         },
       );

  final BrewViewState state;
  final BrewV3Appearance appearance;
  final ValueListenable<BrewViewState>? liveState;
  final ValueListenable<BrewVisualState>? visuals;
  final bool studioPhoto;
  final GaugePaintMode mode;

  static const double _startAngleDeg = 160.0; // 180 - atan(53 / 145.7)
  static const double _sweepDeg = 220.0;

  @override
  void paint(Canvas canvas, Size size) {
    final BrewViewState s = liveState?.value ?? state;
    final BrewVisualState? visual = visuals?.value;
    final BrewVisualState v = visual ?? BrewVisualState.fromState(s);
    canvas.save();
    canvas.scale(size.width / 360.0, size.height / 450.0);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 360, 450));
    canvas.translate(0, studioPhoto ? 14 : 34);

    if (mode == GaugePaintMode.all || mode == GaugePaintMode.arc) {
      _paintArc(canvas, v, s);
    }
    if (mode == GaugePaintMode.all || mode == GaugePaintMode.text) {
      _paintTexts(canvas, s);
    }

    canvas.restore();
  }

  void _paintArc(Canvas canvas, BrewVisualState v, BrewViewState s) {
    final Rect rect = Rect.fromCircle(
      center: const Offset(180, 170),
      radius: 155,
    );
    final Paint track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = appearance.arcTrack;
    canvas.drawArc(
      rect,
      _startAngleDeg * math.pi / 180.0,
      _sweepDeg * math.pi / 180.0,
      false,
      track,
    );

    if (v.showArc) {
      final Color arcColor = s.isTargetMode
          ? (appearance.isLight
                ? const Color(0xFF16794F)
                : appearance.targetGreen)
          : (v.isOverTarget ? appearance.overTarget : appearance.accent);
      final Paint active = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..color = arcColor;
      canvas.drawArc(
        rect,
        _startAngleDeg * math.pi / 180.0,
        _sweepDeg * v.arcFraction * math.pi / 180.0,
        false,
        active,
      );
    }
  }

  void _paintTexts(Canvas canvas, BrewViewState s) {
    final Color targetInk = appearance.isLight
        ? const Color(0xFF16794F)
        : appearance.targetGreen;
    final bool decoding = s.showsDecodePlaceholder;
    final String? badge = s.targetBadgeText;
    if (s.isTargetMode && badge != null && badge.isNotEmpty) {
      _paintSvgText(
        canvas,
        badge,
        BrewV3Typography.sans(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: targetInk,
        ),
        x: 180,
        baselineY: 46,
        anchor: _TextAnchor.middle,
      );
    }

    final bool longHeadline = s.noScaleHeadlineOverride != null &&
        s.noScaleHeadlineOverride!.length > 6;
    _paintSvgText(
      canvas,
      s.weightHeadlineText,
      BrewV3Typography.sans(
        fontSize: decoding ? 16 : (longHeadline ? 38 : 56),
        fontWeight: decoding ? FontWeight.w600 : FontWeight.w700,
        color: s.isTargetMode ? targetInk : appearance.textPrimary,
      ),
      x: 180,
      baselineY: decoding ? 88 : (longHeadline ? 92 : 96),
      anchor: _TextAnchor.middle,
    );

    // <text id="sub" x="180" y="120" font-size="13" fill="#C4C4CA">
    _paintSvgText(
      canvas,
      s.subtitle,
      BrewV3Typography.sans(fontSize: 13, color: appearance.textSub),
      x: 180,
      baselineY: 120,
      anchor: _TextAnchor.middle,
    );

    // Left: ratio label + value.
    _paintSvgText(
      canvas,
      'อัตราส่วน',
      BrewV3Typography.sans(fontSize: 12, color: appearance.textLabel),
      x: 44,
      baselineY: 262,
      anchor: _TextAnchor.middle,
    );
    _paintSvgText(
      canvas,
      s.ratioText,
      BrewV3Typography.sans(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        color: appearance.textPrimary,
      ),
      x: 44,
      baselineY: 288,
      anchor: _TextAnchor.middle,
    );

    // Right: flow label (or "ความเร็วแนะนำ" in target mode) + value.
    _paintSvgText(
      canvas,
      s.rightLabel,
      BrewV3Typography.sans(
        fontSize: s.isTargetMode ? 10.5 : 12,
        color: appearance.textLabel,
      ),
      x: 316,
      baselineY: 262,
      anchor: _TextAnchor.middle,
    );
    _paintSvgText(
      canvas,
      s.flowText,
      BrewV3Typography.sans(
        fontSize: s.isTargetMode && s.flowText.length > 5 ? 16 : 21,
        fontWeight: FontWeight.w700,
        color: s.isTargetMode ? targetInk : appearance.textPrimary,
      ),
      x: 316,
      baselineY: 288,
      anchor: _TextAnchor.middle,
    );
  }

  @override
  bool shouldRepaint(covariant GaugePainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.appearance != appearance ||
      oldDelegate.liveState != liveState ||
      oldDelegate.visuals != visuals ||
      oldDelegate.studioPhoto != studioPhoto ||
      oldDelegate.mode != mode;
}

// ---------------------------------------------------------------------------
// 4. Device: stand, dripper, server, scale, liquid, stream, target line, ticks
// ---------------------------------------------------------------------------

/// Paints everything inside the reference's device group
/// `translate(62.2,142.4) scale(0.62)` with the same element order, shapes,
/// coordinates and colours as `docs/ui_v3/dropa_brew_ui_v3.html`.
///
/// White strokes (handle, glass outline, ribs, dripper cone, ticks and label
/// halo) follow [appearance] so the device stays clearly visible on light
/// themes; dark themes use the exact reference colours.
///
/// Round A splits the drawing into layers so expensive static parts stay
/// isolated in their own [RepaintBoundary]:
///  * [DevicePaintMode.staticBack] — base, scale body, stand, bowl, handle and
///    glass tint;
///  * [DevicePaintMode.moving] — liquid, stream and the scale's live digits
///    (kept for standalone callers/tests);
///  * [DevicePaintMode.movingLiquid] — liquid and stream only (60/120 fps,
///    zero text layout);
///  * [DevicePaintMode.display] — scale live digits / OLED only (repaints
///    only when [liveState] changes on packets or timer ticks);
///  * [DevicePaintMode.staticFront] — glass outline, target line, ticks,
///    dripper and stand top.
enum DevicePaintMode { all, staticBack, moving, movingLiquid, display, staticFront }

class DevicePainter extends CustomPainter {
  DevicePainter({
    required this.state,
    required this.phaseTurns,
    this.appearance = BrewV3Appearance.dark,
    this.liveState,
    this.visuals,
    this.mode = DevicePaintMode.all,
    this.studioPhoto = false,
    this.hideDefaultDripper = false,
    this.hideServerLiquid = false,
  }) : super(
         repaint: switch (mode) {
           DevicePaintMode.movingLiquid =>
             _mergeRepaint(<Listenable?>[phaseTurns, visuals]),
           DevicePaintMode.display => _mergeRepaint(<Listenable?>[liveState]),
           DevicePaintMode.moving || DevicePaintMode.all =>
             _mergeRepaint(<Listenable?>[phaseTurns, liveState, visuals]),
           DevicePaintMode.staticBack || DevicePaintMode.staticFront => null,
         },
       );

  final BrewViewState state;

  /// Animation position in turns (0..1); radians = value * 2π. While pouring
  /// one turn takes 2π/3 s, matching the reference's `phase += dt*3`.
  final Animation<double> phaseTurns;
  final BrewV3Appearance appearance;
  final ValueListenable<BrewViewState>? liveState;
  final ValueListenable<BrewVisualState>? visuals;
  final DevicePaintMode mode;
  final bool studioPhoto;

  /// True when a custom dripper or Special Edition Lampang Rooster cutout is
  /// overlaid on top of the stand in place of the default orange V60 cone.
  final bool hideDefaultDripper;

  /// True when an opaque Special Edition ceramic server replaces the glass
  /// carafe so the amber glass liquid and ticks do not show behind it.
  final bool hideServerLiquid;

  static const Color _base = Color(0xFF4A2116);
  static const Color _baseTop = Color(0xFFB0673F);
  static const Color _steel = Color(0xFF55585E);
  static const Color _scaleBody = Color(0xFF1C1C1F);
  static const Color _scaleStroke = Color(0xFF8D8A84);
  static const Color _screen = Color(0xFF07110C);
  static const Color _rod = Color(0xFF3E4147);
  static const Color _rodHighlight = Color(0xFFE9E2D2);
  static const Color _foot = Color(0xFF5A5E65);
  static const Color _bowl = Color(0xFF5A5E65);
  static const Color _coffee = Color(0xFF5A2A0E);
  static const Color _coffeeBed = Color(0xFF3A1C0C);
  static const Color _dripperOrange = Color(0xFFE08A4E);
  static const Color _standRing = Color(0xFF777C85);

  @override
  void paint(Canvas canvas, Size size) {
    final BrewViewState s = liveState?.value ?? state;
    final BrewVisualState v =
        visuals?.value ??
        BrewVisualState.fromState(s, wavePhase: phaseTurns.value);
    final double phase =
        (visuals != null ? visuals!.value.wavePhase : phaseTurns.value) *
        2 *
        math.pi;

    canvas.save();
    canvas.scale(size.width / 360.0, size.height / 450.0);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 360, 450));

    if (studioPhoto) {
      switch (mode) {
        case DevicePaintMode.all:
          StudioOverlayPainter.paintMoving(
            canvas,
            state: s,
            visual: v,
            phaseRad: phase,
            appearance: appearance,
          );
          StudioOverlayPainter.paintStaticFront(
            canvas,
            state: s,
            appearance: appearance,
          );
        case DevicePaintMode.staticBack:
          break;
        case DevicePaintMode.moving:
          StudioOverlayPainter.paintMoving(
            canvas,
            state: s,
            visual: v,
            phaseRad: phase,
            appearance: appearance,
          );
        case DevicePaintMode.movingLiquid:
          if (!hideServerLiquid) {
            StudioOverlayPainter.paintMovingLiquid(
              canvas,
              visual: v,
              phaseRad: phase,
            );
          }
        case DevicePaintMode.display:
          StudioOverlayPainter.paintDisplay(
            canvas,
            state: s,
            appearance: appearance,
          );
        case DevicePaintMode.staticFront:
          if (!hideServerLiquid) {
            StudioOverlayPainter.paintStaticFront(
              canvas,
              state: s,
              appearance: appearance,
            );
          }
      }
      canvas.restore();
      return;
    }

    canvas.translate(0, 34); // main group
    canvas.translate(62.2, 142.4); // device group
    canvas.scale(0.62);

    switch (mode) {
      case DevicePaintMode.all:
        _paintBaseAndScale(canvas, drawDisplay: false);
        if (!hideServerLiquid) {
          _paintStand(canvas);
          _paintBowl(canvas);
          _paintHandle(canvas);
          _paintGlassTint(canvas);
          _paintLiquid(canvas, phase, v);
          _paintGlassBottomBand(canvas);
          _paintGlassOutline(canvas);
          _paintStream(canvas, phase, v);
          _paintTargetLine(canvas);
          _paintVolumeTicks(canvas);
        }
        _paintScaleDisplay(canvas, s);
        if (!hideDefaultDripper) _paintDripper(canvas);
        if (!hideServerLiquid) _paintStandTop(canvas);
      case DevicePaintMode.staticBack:
        _paintBaseAndScale(canvas, drawDisplay: false);
        if (!hideServerLiquid) {
          _paintStand(canvas);
          _paintBowl(canvas);
          _paintHandle(canvas);
          _paintGlassTint(canvas);
        }
      case DevicePaintMode.moving:
        if (!hideServerLiquid) {
          _paintLiquid(canvas, phase, v);
          _paintGlassBottomBand(canvas);
          _paintStream(canvas, phase, v);
        }
        _paintScaleDisplay(canvas, s);
      case DevicePaintMode.movingLiquid:
        if (!hideServerLiquid) {
          _paintLiquid(canvas, phase, v);
          _paintGlassBottomBand(canvas);
          _paintStream(canvas, phase, v);
        }
      case DevicePaintMode.display:
        _paintScaleDisplay(canvas, s);
      case DevicePaintMode.staticFront:
        if (!hideServerLiquid) {
          _paintGlassOutline(canvas);
          _paintTargetLine(canvas);
          _paintVolumeTicks(canvas);
          if (!hideDefaultDripper) _paintDripper(canvas);
          _paintStandTop(canvas);
        } else if (!hideDefaultDripper) {
          _paintDripper(canvas);
        }
    }

    canvas.restore();
  }

  // ---- base + scale -------------------------------------------------------

  void _paintBaseAndScale(Canvas canvas, {required bool drawDisplay}) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(42, 384, 296, 24),
        const Radius.circular(5),
      ),
      Paint()..color = _base,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(42, 384, 296, 7),
        const Radius.circular(3),
      ),
      Paint()..color = _baseTop,
    );

    // Scale lip <rect x="112" y="334" width="156" height="10" rx="2">.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(112, 334, 156, 10),
        const Radius.circular(2),
      ),
      Paint()..color = _steel,
    );

    // Scale body <rect x="88" y="341" width="204" height="38" rx="13">.
    final RRect body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(88, 341, 204, 38),
      const Radius.circular(13),
    );
    canvas.drawRRect(body, Paint()..color = _scaleBody);
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _scaleStroke,
    );

    // Display recess <rect x="192" y="350" width="82" height="22" rx="5">.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(192, 350, 82, 22),
        const Radius.circular(5),
      ),
      Paint()..color = _screen,
    );

    if (drawDisplay) {
      _paintScaleDisplay(canvas, state);
    }

    // Two buttons <circle cx="112|140" cy="361" r="8" fill="#2A2A2E" stroke="#999">.
    for (final double cx in <double>[112, 140]) {
      final Offset center = Offset(cx, 361);
      canvas.drawCircle(center, 8, Paint()..color = const Color(0xFF2A2A2E));
      canvas.drawCircle(
        center,
        8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFF999999),
      );
    }
  }

  // ---- stand --------------------------------------------------------------

  void _paintStand(Canvas canvas) {
    // Rod <rect x="58" y="52" width="9" height="330" rx="4" fill="#3E4147">.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(58, 52, 9, 330),
        const Radius.circular(4),
      ),
      Paint()..color = _rod,
    );
    // Highlight <rect x="65" y="56" width="1.5" height="320" fill="#E9E2D2">.
    canvas.drawRect(
      const Rect.fromLTWH(65, 56, 1.5, 320),
      Paint()..color = _rodHighlight,
    );
    // Foot <rect x="49" y="376" width="27" height="10" rx="3" fill="#5A5E65">.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(49, 376, 27, 10),
        const Radius.circular(3),
      ),
      Paint()..color = _foot,
    );
  }

  void _paintBowl(Canvas canvas) {
    // <path d="M142 74A48 7 0 0 1 238 74" stroke="#5A5E65" stroke-width="5">.
    final Path path = Path()
      ..arcTo(
        Rect.fromCenter(center: const Offset(190, 74), width: 96, height: 14),
        math.pi,
        math.pi,
        false,
      );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = _bowl,
    );
  }

  void _paintStandTop(Canvas canvas) {
    // <path d="M142 74A48 7 0 0 0 238 74M72 74H142" stroke="#777C85"
    //       stroke-width="6">.
    final Path ring = Path()
      ..arcTo(
        Rect.fromCenter(center: const Offset(190, 74), width: 96, height: 14),
        math.pi,
        -math.pi,
        true,
      )
      ..moveTo(72, 74)
      ..lineTo(142, 74);
    canvas.drawPath(
      ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = _standRing,
    );
    // Clamp <rect x="38" y="64" width="38" height="20" rx="4" fill="#5A5E65">.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(38, 64, 38, 20),
        const Radius.circular(4),
      ),
      Paint()..color = _foot,
    );
  }

  // ---- pitcher handle + flask --------------------------------------------

  void _paintHandle(Canvas canvas) {
    // <path d="M252 180H287Q300 180 299 193L294 240Q293 249 286 254L266 270"
    //       fill="none" stroke="#EDF3F6" stroke-width="10">.
    final Path path = Path()
      ..moveTo(252, 180)
      ..lineTo(287, 180)
      ..quadraticBezierTo(300, 180, 299, 193)
      ..lineTo(294, 240)
      ..quadraticBezierTo(293, 249, 286, 254)
      ..lineTo(266, 270);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = appearance.device.handle,
    );
  }

  static Path _flaskPath() {
    return Path()
      ..moveTo(116, 164)
      ..lineTo(128, 173)
      ..cubicTo(131, 181, 131, 190, 129, 200)
      ..lineTo(108, 300)
      ..quadraticBezierTo(105, 312, 112, 320)
      ..lineTo(123, 331)
      ..quadraticBezierTo(126, 334, 132, 334)
      ..lineTo(248, 334)
      ..quadraticBezierTo(254, 334, 257, 331)
      ..lineTo(268, 320)
      ..quadraticBezierTo(275, 312, 272, 300)
      ..lineTo(251, 200)
      ..cubicTo(249, 188, 250, 176, 254, 165)
      ..close();
  }

  // ---- flask pieces (static tint / moving liquid / static outline) --------

  void _paintGlassTint(Canvas canvas) {
    // <rect x="90" y="160" width="200" height="180" fill="#FFF4DE" fill-opacity=".14">
    canvas.save();
    canvas.clipPath(_flaskPath());
    canvas.drawRect(
      const Rect.fromLTWH(90, 160, 200, 180),
      Paint()..color = appearance.device.glassTint,
    );
    canvas.restore();
  }

  void _paintLiquid(Canvas canvas, double phase, BrewVisualState v) {
    if (!v.hasLiquid) {
      return;
    }
    // Wave amplitude scales subtly with live flow so heavy pours look lively.
    final double y = v.liquidY;
    final double flowFactor = (v.flowGramsPerSecond / 6.0).clamp(0.0, 1.0);
    final double amplitude = v.isPouring ? (1.2 + flowFactor * 2.2) : 0.6;
    final Path liquid = Path()..moveTo(80, y);
    for (double x = 80; x <= 300.0 + 1e-9; x += 10) {
      // Extra gentle ripple centered around the dripper spout (x = 190).
      final double dist = (x - 190.0).abs();
      final double ripple = v.isPouring
          ? math.sin(dist / 7.0 - phase * 2.2) *
                math.exp(-dist / 48.0) *
                (0.9 + flowFactor * 1.4)
          : 0.0;
      liquid.lineTo(x, y + math.sin(x / 18 + phase) * amplitude + ripple);
    }
    liquid
      ..lineTo(300, 360)
      ..lineTo(80, 360)
      ..close();
    canvas.save();
    canvas.clipPath(_flaskPath());
    canvas.drawPath(liquid, Paint()..color = _coffee);
    // Bright surface highlight + impact ripple ring when coffee hits the pool.
    if (v.isPouring) {
      final double ringProgress = (v.wavePhase * 1.5) % 1.0;
      final double rx = 8.0 + ringProgress * (24.0 + flowFactor * 18.0);
      final double ry = 2.0 + ringProgress * 3.5;
      final double alpha = (1.0 - ringProgress) * (0.28 + flowFactor * 0.25);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(190, y + 0.5), width: rx * 2, height: ry * 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = const Color(0xFFFFD8A8).withValues(alpha: alpha),
      );
    }
    canvas.restore();
  }

  void _paintGlassBottomBand(Canvas canvas) {
    // <rect x="90" y="325" width="200" height="10" fill="#FFF1D6" fill-opacity=".35">
    canvas.save();
    canvas.clipPath(_flaskPath());
    canvas.drawRect(
      const Rect.fromLTWH(90, 325, 200, 10),
      Paint()..color = appearance.device.glassBottomBand,
    );
    canvas.restore();
  }

  void _paintGlassOutline(Canvas canvas) {
    // <use href="#fp" fill="none" stroke="#DCE6EC" stroke-width="3">
    canvas.drawPath(
      _flaskPath(),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = appearance.device.glassOutline,
    );
  }

  void _paintScaleDisplay(Canvas canvas, BrewViewState s) {
    // <text id="sd" x="233" y="367" text-anchor="middle" font-family="monospace"
    //       font-size="17" fill="#3DDC97">
    _paintSvgText(
      canvas,
      s.displayText,
      BrewV3Typography.mono(fontSize: 17, color: appearance.device.display),
      x: 233,
      baselineY: 367,
      anchor: _TextAnchor.middle,
    );
  }

  // ---- stream + target line ----------------------------------------------

  void _paintStream(Canvas canvas, double phase, BrewVisualState v) {
    if (!v.isPouring) {
      return;
    }
    const double x = 190;
    const double y1 = 129;
    final double y2 = v.liquidY;
    final double length = y2 - y1;
    if (length <= 0) {
      return;
    }

    final double flow = v.flowGramsPerSecond.clamp(0.0, 12.0);
    final Color streamColor = appearance.device.stream;
    final double turns = v.wavePhase;

    // Gentle drip (< 1.5 g/s): distinct falling teardrops accelerating down.
    if (flow < 1.5) {
      final int dropCount = flow < 0.6 ? 2 : 3;
      final Paint dropPaint = Paint()..color = streamColor;
      for (int i = 0; i < dropCount; i++) {
        final double t = (turns * (0.85 + flow * 0.45) + i / dropCount) % 1.0;
        // Gravity curve (t^1.65) so drops visibly speed up as they fall.
        final double dy = y1 + length * math.pow(t, 1.65).toDouble();
        final double rx = 2.0 + (flow / 1.5) * 0.9;
        final double ry = 3.2 + t * 2.4;
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, dy), width: rx * 2, height: ry * 2),
          dropPaint,
        );
      }
      // Small hanging bead right beneath the dripper tip.
      final double beadScale = 0.7 + 0.35 * math.sin(phase * 1.5);
      canvas.drawCircle(
        const Offset(x, y1 + 2),
        2.1 * beadScale,
        dropPaint,
      );
      return;
    }

    // Medium / heavy flow (>= 1.5 g/s): continuous/semi-continuous coffee
    // stream whose width scales with flow rate, plus trailing droplets.
    final double strength = ((flow - 1.5) / 6.5).clamp(0.0, 1.0);
    final double strokeWidth = 2.2 + strength * 3.4;
    if (flow >= 3.8) {
      // Solid core stream for strong pours.
      canvas.drawLine(
        Offset(x, y1),
        Offset(x, y2),
        Paint()
          ..color = streamColor.withValues(alpha: 0.78 + strength * 0.2)
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
      // Warm specular highlight streaks sliding down the stream.
      const double streakDash = 9;
      const double streakPeriod = 18;
      final double offset = (20 * phase) % streakPeriod;
      final Paint highlight = Paint()
        ..color = const Color(0xFFFFD8A8).withValues(alpha: 0.45)
        ..strokeWidth = math.max(1.0, strokeWidth * 0.28);
      for (double s = offset - streakPeriod; s < length; s += streakPeriod) {
        final double a = math.max(0.0, s);
        final double b = math.min(length, s + streakDash);
        if (b > a) {
          canvas.drawLine(Offset(x - 0.5, y1 + a), Offset(x - 0.5, y1 + b), highlight);
        }
      }
    } else {
      // Medium pour (1.5..3.8 g/s): broken flowing segments.
      const double dash = 11;
      const double period = 16;
      final double offset = (16 * phase) % period;
      final Paint paint = Paint()
        ..color = streamColor
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      for (double s = offset - period; s < length; s += period) {
        final double a = math.max(0.0, s);
        final double b = math.min(length, s + dash);
        if (b > a) {
          canvas.drawLine(Offset(x, y1 + a), Offset(x, y1 + b), paint);
        }
      }
    }

    // Small splash droplets near the surface when pouring steadily.
    final Paint splashPaint = Paint()
      ..color = streamColor.withValues(alpha: 0.65);
    for (int i = -1; i <= 1; i += 2) {
      final double s = (turns * 2.2 + (i > 0 ? 0.35 : 0.0)) % 1.0;
      final double sx = x + i * (4.0 + s * (7.0 + strength * 6.0));
      final double sy = y2 - math.sin(s * math.pi) * (3.5 + strength * 4.5);
      canvas.drawCircle(Offset(sx, sy), 1.3 + strength * 0.6, splashPaint);
    }
  }

  void _paintTargetLine(Canvas canvas) {
    if (!state.showTargetLine) {
      return;
    }
    // <line x1="126" y1="229.2" x2="208" y2="229.2" stroke="#3DDC97"
    //       stroke-width="2.5" stroke-dasharray="6 5">
    const double y = 229.2;
    const double dash = 6;
    const double period = 11;
    const double maxX = 208;
    final Paint paint = Paint()
      ..color = appearance.targetGreen
      ..strokeWidth = 2.5;
    for (double x = 126; x < maxX; x += period) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dash, maxX), y),
        paint,
      );
    }
  }

  // ---- printed volume ticks + labels -------------------------------------

  void _paintVolumeTicks(Canvas canvas) {
    // <path d="M236 305.8H248M246 286.7H265M236 267.5H248M240 248.3H256
    //          M232 229.2H244M232 210H247" stroke="#fff" stroke-width="2.5">
    final Paint paint = Paint()
      ..color = appearance.textPrimary
      ..strokeWidth = 2.5;
    const List<List<double>> ticks = <List<double>>[
      <double>[236, 305.8, 248, 305.8],
      <double>[246, 286.7, 265, 286.7],
      <double>[236, 267.5, 248, 267.5],
      <double>[240, 248.3, 256, 248.3],
      <double>[232, 229.2, 244, 229.2],
      <double>[232, 210, 247, 210],
    ];
    for (final List<double> t in ticks) {
      canvas.drawLine(Offset(t[0], t[1]), Offset(t[2], t[3]), paint);
    }

    // Labels: font-size 17, weight 700, white fill with a 3 px #1A0C05
    // stroke painted first (paint-order: stroke), text-anchor: end.
    const List<List<double>> labels = <List<double>>[
      <double>[240, 292.7, 100],
      <double>[234, 254.3, 200],
      <double>[226, 216, 300],
    ];
    for (final List<double> l in labels) {
      final String text = l[2] == 300 ? '300 g' : l[2].toStringAsFixed(0);
      final double x = l[0];
      final double baselineY = l[1];

      final Paint strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = appearance.device.labelHalo;
      _paintSvgText(
        canvas,
        text,
        BrewV3Typography.sans(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          foreground: strokePaint,
        ),
        x: x,
        baselineY: baselineY,
        anchor: _TextAnchor.end,
      );
      _paintSvgText(
        canvas,
        text,
        BrewV3Typography.sans(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: appearance.textPrimary,
        ),
        x: x,
        baselineY: baselineY,
        anchor: _TextAnchor.end,
      );
    }
  }

  // ---- dripper (SVG group translate(0,-36)) ------------------------------

  void _paintDripper(Canvas canvas) {
    canvas.save();
    canvas.translate(0, -36);

    // Cone path: M114 54L172 156H208L266 54Z.
    final Path cone = Path()
      ..moveTo(114, 54)
      ..lineTo(172, 156)
      ..lineTo(208, 156)
      ..lineTo(266, 54)
      ..close();

    // Coffee bed: <g clip-path="url(#cone)"><rect x="100" y="108" width="180"
    // height="60" fill="#3A1C0C"/></g>.
    canvas.save();
    canvas.clipPath(cone);
    canvas.drawRect(
      const Rect.fromLTWH(100, 108, 180, 60),
      Paint()..color = _coffeeBed,
    );
    canvas.restore();

    // Cone: <path d="..." fill="#FFF0D7" fill-opacity=".45"
    //        stroke="#FFE9C4" stroke-width="2">.
    canvas.drawPath(cone, Paint()..color = appearance.device.coneFill);
    canvas.drawPath(
      cone,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = appearance.device.coneStroke,
    );

    // Ribs: M130 62L176 150M152 62L182 152M178 62L190 152M204 62L198 152
    //       M228 62L206 152, stroke #fff at .7, width 2.
    final Paint ribPaint = Paint()
      ..color = appearance.device.ribs
      ..strokeWidth = 2;
    const List<List<double>> ribs = <List<double>>[
      <double>[130, 62, 176, 150],
      <double>[152, 62, 182, 152],
      <double>[178, 62, 190, 152],
      <double>[204, 62, 198, 152],
      <double>[228, 62, 206, 152],
    ];
    for (final List<double> r in ribs) {
      canvas.drawLine(Offset(r[0], r[1]), Offset(r[2], r[3]), ribPaint);
    }

    // Orange ring + handle: <g fill="none" stroke="#E08A4E" stroke-width="6">
    //   <ellipse cx="190" cy="54" rx="78" ry="9"/><circle cx="272" cy="78" r="11"/>
    final Paint orangeStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..color = _dripperOrange;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(190, 54), width: 156, height: 18),
      orangeStroke,
    );
    canvas.drawCircle(const Offset(272, 78), 11, orangeStroke);

    // Base: <rect x="152" y="155" width="76" height="10" rx="5" fill="#E08A4E">.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(152, 155, 76, 10),
        const Radius.circular(5),
      ),
      Paint()..color = _dripperOrange,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DevicePainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.phaseTurns != phaseTurns ||
      oldDelegate.appearance != appearance ||
      oldDelegate.mode != mode ||
      oldDelegate.liveState != liveState ||
      oldDelegate.visuals != visuals ||
      oldDelegate.studioPhoto != studioPhoto ||
      oldDelegate.hideDefaultDripper != hideDefaultDripper ||
      oldDelegate.hideServerLiquid != hideServerLiquid;
}
