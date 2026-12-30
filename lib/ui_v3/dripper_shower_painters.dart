import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gear/dripper_shower_models.dart';
import 'brew_v3_appearance.dart';

/// Whether a dripper preview shows its side profile or top-down interior view.
enum GearPreviewAngle { side, top }

/// Draws a single customizable dripper (vector or Lampang Rooster PNG) inside
/// any widget slot. Used by horizontal preview cards, the live stage, and
/// thumbnail badges.
class DripperThumbnailWidget extends StatelessWidget {
  const DripperThumbnailWidget({
    super.key,
    required this.config,
    this.angle = GearPreviewAngle.side,
    this.size = 56,
    this.animateFlow = false,
    this.phase = 0.0,
    this.appearance = BrewV3Appearance.dark,
  });

  final BrewGearConfig config;
  final GearPreviewAngle angle;
  final double size;
  final bool animateFlow;
  final double phase;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    if (config.isLampangEdition) {
      final String asset = angle == GearPreviewAngle.top
          ? config.lampangColorway.dripperTopAsset
          : config.lampangColorway.dripperSideAsset;
      return SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          asset,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          errorBuilder: (BuildContext context, Object error, StackTrace? st) {
            return CustomPaint(
              painter: DripperVectorPainter(
                config: config,
                angle: angle,
                appearance: appearance,
              ),
            );
          },
        ),
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: DripperVectorPainter(
          config: config,
          angle: angle,
          appearance: appearance,
          flowPhase: animateFlow ? phase : null,
        ),
      ),
    );
  }
}

/// Draws a single shower head pattern preview (bottom-up disc or side profile).
class ShowerThumbnailWidget extends StatelessWidget {
  const ShowerThumbnailWidget({
    super.key,
    required this.config,
    this.angle = GearPreviewAngle.top,
    this.size = 56,
    this.phase = 0.0,
    this.appearance = BrewV3Appearance.dark,
  });

  final BrewGearConfig config;
  final GearPreviewAngle angle;
  final double size;
  final double phase;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: ShowerVectorPainter(
          style: config.showerStyle,
          holeCount: config.showerHoleCount,
          holeSizeMm: config.showerHoleSizeMm,
          heightMm: config.showerHeightMm,
          angle: angle,
          phase: phase,
          appearance: appearance,
        ),
      ),
    );
  }
}

/// Live animated combined preview stage showing Shower -> Water Spray ->
/// Dripper (side/top) -> Coffee Stream -> Matching Server (+ 2 small cups for
/// Lampang Black Gold).
class GearLivePreviewStage extends StatelessWidget {
  const GearLivePreviewStage({
    super.key,
    required this.config,
    required this.angle,
    required this.phase,
    required this.appearance,
    required this.showShowerTab,
  });

  final BrewGearConfig config;
  final GearPreviewAngle angle;
  final double phase;
  final BrewV3Appearance appearance;
  final bool showShowerTab;

  @override
  Widget build(BuildContext context) {
    final SimulatedFlowEstimate flow = config.estimateSimulatedFlow();
    final bool showTop = angle == GearPreviewAngle.top;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Subtle studio spotlight radial glow behind the hero hardware.
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: RadialGradient(
              center: const Alignment(0, -0.18),
              radius: 0.92,
              colors: appearance.isLight
                  ? <Color>[
                      const Color(0xFFFFFFFF),
                      const Color(0xFFE9E0D3),
                    ]
                  : <Color>[
                      const Color(0xFF23201E),
                      const Color(0xFF101012),
                      const Color(0xFF070709),
                    ],
            ),
          ),
        ),
        if (showTop)
          _buildTopDownPreview(context)
        else
          _buildSidePreview(context, flow),
      ],
    );
  }

  Widget _buildTopDownPreview(BuildContext context) {
    if (showShowerTab) {
      return Center(
        child: SizedBox(
          width: 176,
          height: 176,
          child: CustomPaint(
            painter: ShowerVectorPainter(
              style: config.showerStyle,
              holeCount: config.showerHoleCount,
              holeSizeMm: config.showerHoleSizeMm,
              heightMm: config.showerHeightMm,
              angle: GearPreviewAngle.top,
              phase: phase,
              appearance: appearance,
              showWaterGlow: true,
            ),
          ),
        ),
      );
    }
    return Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          DripperThumbnailWidget(
            config: config,
            angle: GearPreviewAngle.top,
            size: config.isLampangEdition ? 156 : 168,
            appearance: appearance,
          ),
          if (config.isLampangEdition) ...<Widget>[
            const SizedBox(width: 14),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: 82,
                  height: 82,
                  child: Image.asset(
                    config.lampangColorway.serverAsset,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                if (config.lampangColorway.hasCups &&
                    config.lampangColorway.cupAsset != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox(
                        width: 34,
                        height: 34,
                        child: Image.asset(
                          config.lampangColorway.cupAsset!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                      const SizedBox(width: 4),
                      SizedBox(
                        width: 34,
                        height: 34,
                        child: Image.asset(
                          config.lampangColorway.cupAsset!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSidePreview(BuildContext context, SimulatedFlowEstimate flow) {
    final bool showShower = config.showerEnabled || showShowerTab;
    final double heightNorm = ((config.showerHeightMm - 15.0) / 70.0).clamp(0.0, 1.0);

    // Special Edition Lampang Rooster uses one cohesive single-shot studio
    // photograph (carafe + real dark-walnut collar ring + dripper nested flush,
    // plus the 2 matching tasting cups for Black Gold) — zero fake stacking!
    if (config.isLampangEdition) {
      final bool isBlack =
          config.lampangColorway == LampangRoosterColorway.blackGold;
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final double imgTop = showShower ? 42.0 : 18.0;
          final double imgHeight = box.maxHeight - imgTop - 10.0;
          final double cx = box.maxWidth / 2;
          final double showerH = 20.0;
          final double showerTop = 10.0 + (1.0 - heightNorm) * 14.0;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Match pure dark studio backdrop for Black Gold so no edge
              // rectangle ever appears around the velvet charcoal ceramic set.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: isBlack
                      ? null
                      : const RadialGradient(
                          center: Alignment(0, 0.08),
                          radius: 0.78,
                          colors: <Color>[
                            Color(0xFF23170F),
                            Color(0xFF0A0909),
                            Color(0xFF060608),
                          ],
                          stops: <double>[0.0, 0.55, 1.0],
                        ),
                  color: isBlack ? const Color(0xFF060608) : null,
                ),
              ),
              Positioned(
                left: 18,
                right: 18,
                top: imgTop,
                height: imgHeight,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    config.lampangColorway.assembledSideAsset,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
              if (showShower) ...<Widget>[
                CustomPaint(
                  painter: GearStageFlowPainter(
                    showerEnabled: true,
                    showerStyle: config.showerStyle,
                    showerHoleCount: config.showerHoleCount,
                    showerHoleSizeMm: config.showerHoleSizeMm,
                    showerTopY: showerTop + showerH * 0.72,
                    dripperTopY: imgTop + 28.0,
                    dripperBottomY: imgTop + 28.0,
                    serverLiquidY: imgTop + 28.0,
                    flowSpeed: flow.estimatedFlowMlPerSec,
                    phase: phase,
                    appearance: appearance,
                    drawCoffeeStream: false,
                  ),
                ),
                Positioned(
                  left: cx - 50,
                  top: showerTop,
                  width: 100,
                  height: showerH,
                  child: CustomPaint(
                    painter: ShowerVectorPainter(
                      style: config.showerStyle,
                      holeCount: config.showerHoleCount,
                      holeSizeMm: config.showerHoleSizeMm,
                      heightMm: config.showerHeightMm,
                      angle: GearPreviewAngle.side,
                      phase: phase,
                      appearance: appearance,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double cx = box.maxWidth / 2;
        final double serverBottomY = box.maxHeight - 16.0;
        final double serverH = config.isLampangEdition ? 84.0 : 80.0;
        final double serverW = config.isLampangEdition ? 98.0 : 96.0;
        final double serverTop = serverBottomY - serverH;

        final double dripperH =
            (config.isLampangEdition ? 82.0 : 82.0) *
            (config.isLampangEdition ? 1.0 : config.size.scale.clamp(0.92, 1.08));
        final double dripperW = dripperH * 1.28;

        // Round flat walnut/bamboo wooden collar ring resting squarely on the
        // server rim, matching the user's reference photo (no bulky metal tower).
        final double collarW = config.isLampangEdition ? 104.0 : 102.0;
        final double collarH = 16.0;
        final double collarCenterY = serverTop + 4.0;
        // Seat dripper base right down inside/flat on the beveled inner hole of the wood ring.
        final double dripperOverlap = config.isLampangEdition ? 15.0 : 20.0;
        final double dripperTop = collarCenterY - dripperH + dripperOverlap;

        final double showerGap = 5.0 + heightNorm * 20.0;
        final double showerH = 22.0;
        final double showerTop = math.max(8.0, dripperTop - showerGap - showerH * 0.45);
        final double showerCenterY = showerTop + showerH * 0.56;
        final double dripperRimY = dripperTop + (config.isLampangEdition ? 16.0 : 18.0);

        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Back half of the wooden collar ring + subtle shower riser (only when shower is on).
            CustomPaint(
              painter: WoodenCollarStandPainter(
                centerX: cx,
                centerY: collarCenterY,
                width: collarW,
                thickness: collarH,
                drawFrontRim: false,
                showShowerRiser: showShower,
                showerY: showerCenterY - 3.0,
                isLight: appearance.isLight,
              ),
            ),
            // Soft tabletop contact shadow under the server and tasting cups.
            Positioned(
              left: cx - 58,
              top: serverBottomY - 6,
              width: 116,
              height: 12,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.72,
                    colors: <Color>[Color(0x99000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
            // Matching server seated on the surface right under the wooden collar ring.
            Positioned(
              left: cx - serverW / 2,
              top: serverTop,
              width: serverW,
              height: serverH,
              child: config.isLampangEdition
                  ? Image.asset(
                      config.lampangColorway.serverAsset,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    )
                  : CustomPaint(
                      painter: PreviewGlassServerPainter(
                        appearance: appearance,
                        phase: phase,
                        flowSpeed: flow.estimatedFlowMlPerSec,
                      ),
                    ),
            ),
            // Two small matching tasting cups resting along the same tabletop line for Black Gold.
            if (config.isLampangEdition &&
                config.lampangColorway.hasCups &&
                config.lampangColorway.cupAsset != null) ...<Widget>[
              Positioned(
                left: cx + 52,
                top: serverBottomY - 36,
                width: 34,
                height: 36,
                child: Image.asset(
                  config.lampangColorway.cupAsset!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              Positioned(
                left: cx + 82,
                top: serverBottomY - 33,
                width: 31,
                height: 33,
                child: Image.asset(
                  config.lampangColorway.cupAsset!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ],
            // Front lip & wood-grain rim of the walnut collar stand resting on the server mouth.
            CustomPaint(
              painter: WoodenCollarStandPainter(
                centerX: cx,
                centerY: collarCenterY,
                width: collarW,
                thickness: collarH,
                drawFrontRim: true,
                showShowerRiser: false,
                showerY: showerCenterY - 3.0,
                isLight: appearance.isLight,
              ),
            ),
            // Shower spray streams into the dripper rim.
            if (showShower)
              CustomPaint(
                painter: GearStageFlowPainter(
                  showerEnabled: true,
                  showerStyle: config.showerStyle,
                  showerHoleCount: config.showerHoleCount,
                  showerHoleSizeMm: config.showerHoleSizeMm,
                  showerTopY: showerTop + showerH * 0.72,
                  dripperTopY: dripperRimY + 6.0,
                  dripperBottomY: serverTop,
                  serverLiquidY: serverTop,
                  flowSpeed: flow.estimatedFlowMlPerSec,
                  phase: phase,
                  appearance: appearance,
                  drawCoffeeStream: false,
                ),
              ),
            // Dripper seated directly inside the dark-walnut wooden collar ring.
            Positioned(
              left: cx - dripperW / 2,
              top: dripperTop,
              width: dripperW,
              height: dripperH,
              child: DripperThumbnailWidget(
                config: config,
                angle: GearPreviewAngle.side,
                size: dripperH,
                appearance: appearance,
              ),
            ),
            // Optional shower head hovering right above the dripper rim on its slim riser.
            if (showShower)
              Positioned(
                left: cx - 50,
                top: showerTop,
                width: 100,
                height: showerH,
                child: CustomPaint(
                  painter: ShowerVectorPainter(
                    style: config.showerStyle,
                    holeCount: config.showerHoleCount,
                    holeSizeMm: config.showerHoleSizeMm,
                    heightMm: config.showerHeightMm,
                    angle: GearPreviewAngle.side,
                    phase: phase,
                    appearance: appearance,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Vector renderer for all 10 original dripper silhouettes (side & top views)
/// supporting material sheen, color swatches, sizes, rib styles, and bottom holes.
class DripperVectorPainter extends CustomPainter {
  DripperVectorPainter({
    required this.config,
    this.angle = GearPreviewAngle.side,
    this.appearance = BrewV3Appearance.dark,
    this.flowPhase,
    this.compactForScene = false,
  });

  final BrewGearConfig config;
  final GearPreviewAngle angle;
  final BrewV3Appearance appearance;
  final double? flowPhase;
  final bool compactForScene;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    if (angle == GearPreviewAngle.top) {
      _paintTopView(canvas, size);
    } else {
      _paintSideView(canvas, size);
    }
    canvas.restore();
  }

  void _paintSideView(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double cx = w * 0.5;
    final double topY = h * 0.16;
    final double bottomY = h * 0.80;
    final Color baseColor = config.color;
    final double matOpacity = config.material.opacity;
    final Color bodyFill = baseColor.withValues(alpha: matOpacity);
    final Color edgeStroke = config.material == DripperMaterial.glass
        ? Color.lerp(baseColor, Colors.white, 0.45)!
        : Color.lerp(baseColor, Colors.black, 0.35)!;

    // Shape widths per silhouette.
    double topHalf = w * 0.34;
    double botHalf = w * 0.095;
    double localTopY = topY;
    double localBotY = bottomY;

    switch (config.dripperStyle) {
      case DripperStyle.cone60Spiral:
      case DripperStyle.cone60Straight:
      case DripperStyle.immersionValve:
        topHalf = w * 0.34;
        botHalf = w * 0.095;
      case DripperStyle.coneNarrowDeep:
        topHalf = w * 0.25;
        botHalf = w * 0.07;
        localTopY = h * 0.10;
        localBotY = h * 0.84;
      case DripperStyle.coneWideShallow:
        topHalf = w * 0.41;
        botHalf = w * 0.12;
        localTopY = h * 0.28;
        localBotY = h * 0.78;
      case DripperStyle.flat3Hole:
      case DripperStyle.flat1LargeHole:
      case DripperStyle.meshFastFlow:
        topHalf = w * 0.33;
        botHalf = w * 0.21;
        localTopY = h * 0.22;
        localBotY = h * 0.78;
      case DripperStyle.wavePleated:
        topHalf = w * 0.35;
        botHalf = w * 0.18;
        localTopY = h * 0.20;
        localBotY = h * 0.78;
      case DripperStyle.wedge2Hole:
        topHalf = w * 0.33;
        botHalf = w * 0.15;
        localTopY = h * 0.18;
        localBotY = h * 0.79;
    }

    final Path body = Path();
    if (config.dripperStyle == DripperStyle.wavePleated) {
      body.moveTo(cx - topHalf, localTopY);
      const int pleats = 6;
      for (int i = 0; i <= pleats; i++) {
        final double t = i / pleats;
        final double y = localTopY + (localBotY - localTopY) * t;
        final double hw = topHalf + (botHalf - topHalf) * t;
        final double wave = (i.isEven ? 1 : -1) * w * 0.018;
        body.lineTo(cx - hw + wave, y);
      }
      body.lineTo(cx + botHalf, localBotY);
      for (int i = pleats; i >= 0; i--) {
        final double t = i / pleats;
        final double y = localTopY + (localBotY - localTopY) * t;
        final double hw = topHalf + (botHalf - topHalf) * t;
        final double wave = (i.isEven ? -1 : 1) * w * 0.018;
        body.lineTo(cx + hw + wave, y);
      }
      body.close();
    } else if (config.dripperStyle == DripperStyle.wedge2Hole) {
      body
        ..moveTo(cx - topHalf, localTopY)
        ..quadraticBezierTo(cx - topHalf * 0.92, (localTopY + localBotY) * 0.58, cx - botHalf, localBotY)
        ..lineTo(cx + botHalf, localBotY)
        ..quadraticBezierTo(cx + topHalf * 0.92, (localTopY + localBotY) * 0.58, cx + topHalf, localTopY)
        ..close();
    } else {
      body
        ..moveTo(cx - topHalf, localTopY)
        ..lineTo(cx - botHalf, localBotY)
        ..lineTo(cx + botHalf, localBotY)
        ..lineTo(cx + topHalf, localTopY)
        ..close();
    }

    // Coffee bed peeking inside for glass/resin transparency.
    if (config.material == DripperMaterial.glass ||
        config.material == DripperMaterial.resin) {
      canvas.save();
      canvas.clipPath(body);
      final double bedY = localTopY + (localBotY - localTopY) * 0.52;
      canvas.drawRect(
        Rect.fromLTRB(cx - topHalf, bedY, cx + topHalf, localBotY + 2),
        Paint()..color = const Color(0xFF3E200F).withValues(alpha: 0.72),
      );
      canvas.restore();
    }

    // Body shading (material-aware gradient).
    final List<Color> gradColors = switch (config.material) {
      DripperMaterial.metal => <Color>[
        Color.lerp(baseColor, Colors.white, 0.38)!.withValues(alpha: matOpacity),
        bodyFill,
        Color.lerp(baseColor, Colors.black, 0.42)!.withValues(alpha: matOpacity),
      ],
      DripperMaterial.clay => <Color>[
        Color.lerp(baseColor, const Color(0xFFDFB49A), 0.25)!.withValues(alpha: matOpacity),
        bodyFill,
        Color.lerp(baseColor, const Color(0xFF422218), 0.45)!.withValues(alpha: matOpacity),
      ],
      DripperMaterial.ceramic => <Color>[
        Color.lerp(baseColor, Colors.white, 0.22)!.withValues(alpha: matOpacity),
        bodyFill,
        Color.lerp(baseColor, Colors.black, 0.20)!.withValues(alpha: matOpacity),
      ],
      DripperMaterial.glass || DripperMaterial.resin => <Color>[
        Color.lerp(baseColor, Colors.white, 0.35)!.withValues(alpha: matOpacity * 0.85),
        bodyFill,
        Color.lerp(baseColor, Colors.white, 0.10)!.withValues(alpha: matOpacity * 0.70),
      ],
    };

    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: gradColors,
          stops: const <double>[0.0, 0.42, 1.0],
        ).createShader(Rect.fromLTRB(cx - topHalf, localTopY, cx + topHalf, localBotY)),
    );

    // Internal/external ribs.
    if (config.ribStyle != DripperRibStyle.smooth) {
      final Paint ribPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, w * 0.017)
        ..strokeCap = StrokeCap.round
        ..color = config.material == DripperMaterial.glass
            ? Colors.white.withValues(alpha: 0.62)
            : Colors.white.withValues(alpha: 0.28);
      canvas.save();
      canvas.clipPath(body);
      for (int i = -2; i <= 2; i++) {
        final double sx = cx + i * topHalf * 0.34;
        final double ex = cx + i * botHalf * 0.56;
        if (config.ribStyle == DripperRibStyle.spiral) {
          final Path p = Path()
            ..moveTo(sx - w * 0.04, localTopY)
            ..quadraticBezierTo(
              (sx + ex) * 0.5 + w * 0.08,
              (localTopY + localBotY) * 0.5,
              ex,
              localBotY,
            );
          canvas.drawPath(p, ribPaint);
        } else if (config.ribStyle == DripperRibStyle.wave) {
          final Path p = Path()..moveTo(sx, localTopY);
          const int segs = 6;
          for (int k = 1; k <= segs; k++) {
            final double t = k / segs;
            final double px = sx + (ex - sx) * t + (k.isOdd ? 1 : -1) * w * 0.024;
            final double py = localTopY + (localBotY - localTopY) * t;
            p.lineTo(px, py);
          }
          canvas.drawPath(p, ribPaint);
        } else {
          canvas.drawLine(Offset(sx, localTopY), Offset(ex, localBotY), ribPaint);
        }
      }
      canvas.restore();
    }

    // Mesh basket highlight for fast-flow style or mesh hole type.
    if (config.dripperStyle == DripperStyle.meshFastFlow ||
        config.holeType == DripperHoleType.mesh) {
      final Rect meshBand = Rect.fromCenter(
        center: Offset(cx, localBotY + h * 0.025),
        width: botHalf * 1.9,
        height: h * 0.07,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(meshBand, Radius.circular(h * 0.02)),
        Paint()..color = const Color(0xFFB5BAC2).withValues(alpha: 0.72),
      );
      final Paint grid = Paint()
        ..color = const Color(0xFF2B2D33)
        ..strokeWidth = 0.8;
      for (double x = meshBand.left + 3; x < meshBand.right; x += 4) {
        canvas.drawLine(Offset(x, meshBand.top), Offset(x, meshBand.bottom), grid);
      }
    }

    // Body crisp outline.
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, w * 0.022)
        ..color = edgeStroke,
    );

    // Top rim ellipse.
    final Rect rimRect = Rect.fromCenter(
      center: Offset(cx, localTopY),
      width: topHalf * 2.0,
      height: h * 0.10,
    );
    canvas.drawOval(
      rimRect,
      Paint()..color = Color.lerp(baseColor, Colors.black, 0.28)!.withValues(alpha: 0.72),
    );
    canvas.drawOval(
      rimRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.6, w * 0.028)
        ..color = config.material == DripperMaterial.glass
            ? Color.lerp(baseColor, Colors.white, 0.30)!
            : edgeStroke,
    );

    // Curved handle on the right side.
    final Path handle = Path()
      ..moveTo(cx + topHalf * 0.94, localTopY + h * 0.07)
      ..cubicTo(
        cx + topHalf * 1.38,
        localTopY + h * 0.06,
        cx + topHalf * 1.38,
        localTopY + h * 0.38,
        cx + topHalf * 0.68,
        localTopY + h * 0.44,
      );
    canvas.drawPath(
      handle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.6, w * 0.055)
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(baseColor, Colors.white, 0.08)!,
    );

    // Round base flange (or valve collar for immersion dripper).
    final double baseWidth =
        (config.dripperStyle == DripperStyle.immersionValve ? botHalf * 3.1 : math.max(botHalf * 2.5, w * 0.42));
    final RRect basePlate = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, localBotY + h * 0.03),
        width: baseWidth,
        height: h * 0.075,
      ),
      Radius.circular(h * 0.035),
    );
    canvas.drawRRect(
      basePlate,
      Paint()..color = Color.lerp(baseColor, Colors.black, 0.14)!,
    );
    canvas.drawRRect(
      basePlate,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = edgeStroke,
    );

    // Immersion valve toggle lever.
    if (config.dripperStyle == DripperStyle.immersionValve ||
        config.holeType == DripperHoleType.valve) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx + baseWidth * 0.25, localBotY + h * 0.015, w * 0.15, h * 0.042),
          Radius.circular(h * 0.02),
        ),
        Paint()..color = const Color(0xFFFF5A1F),
      );
      canvas.drawCircle(
        Offset(cx, localBotY + h * 0.03),
        math.max(2.4, w * 0.032),
        Paint()..color = const Color(0xFF2B2D33),
      );
    }

    // Bottom spout indicator matching hole count.
    if (config.holeType == DripperHoleType.dual) {
      for (final double dx in <double>[-botHalf * 0.42, botHalf * 0.42]) {
        canvas.drawCircle(
          Offset(cx + dx, localBotY + h * 0.075),
          math.max(1.8, w * 0.022),
          Paint()..color = const Color(0xFF3E200F),
        );
      }
    } else if (config.holeType == DripperHoleType.triple) {
      for (final double dx in <double>[-botHalf * 0.55, 0, botHalf * 0.55]) {
        canvas.drawCircle(
          Offset(cx + dx, localBotY + h * 0.075),
          math.max(1.6, w * 0.02),
          Paint()..color = const Color(0xFF3E200F),
        );
      }
    }

    // Optional mini animated droplet below the spout in thumbnail mode.
    if (flowPhase != null) {
      final double dropY = localBotY + h * 0.09 + ((flowPhase! * 1.4) % 1.0) * h * 0.10;
      canvas.drawCircle(
        Offset(cx, dropY),
        math.max(1.5, w * 0.022),
        Paint()..color = const Color(0xFFC4773C),
      );
    }
  }

  void _paintTopView(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final double r = math.min(size.width, size.height) * 0.42;
    final Color baseColor = config.color;
    final Color rimDark = Color.lerp(baseColor, Colors.black, 0.35)!;

    // Right handle protruding in top view.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(c.dx + r * 1.05, c.dy),
          width: r * 0.42,
          height: r * 0.24,
        ),
        Radius.circular(r * 0.1),
      ),
      Paint()..color = baseColor,
    );

    // Outer ceramic/glass cone interior radial gradient.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            Color.lerp(baseColor, Colors.black, 0.52)!,
            baseColor.withValues(alpha: config.material.opacity.clamp(0.45, 1.0)),
            Color.lerp(baseColor, Colors.white, 0.22)!,
          ],
          stops: const <double>[0.18, 0.72, 1.0],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    // Ribs seen from above.
    final int ribCount = config.dripperStyle == DripperStyle.wavePleated ? 20 : 12;
    if (config.ribStyle != DripperRibStyle.smooth) {
      final Paint rib = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, r * 0.04)
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.42);
      for (int i = 0; i < ribCount; i++) {
        final double a = (i / ribCount) * math.pi * 2;
        if (config.ribStyle == DripperRibStyle.spiral) {
          final Path p = Path()
            ..moveTo(c.dx + math.cos(a) * r * 0.26, c.dy + math.sin(a) * r * 0.26)
            ..quadraticBezierTo(
              c.dx + math.cos(a + 0.42) * r * 0.62,
              c.dy + math.sin(a + 0.42) * r * 0.62,
              c.dx + math.cos(a + 0.65) * r * 0.94,
              c.dy + math.sin(a + 0.65) * r * 0.94,
            );
          canvas.drawPath(p, rib);
        } else {
          canvas.drawLine(
            Offset(c.dx + math.cos(a) * r * 0.28, c.dy + math.sin(a) * r * 0.28),
            Offset(c.dx + math.cos(a) * r * 0.94, c.dy + math.sin(a) * r * 0.94),
            rib,
          );
        }
      }
    }

    // Bottom drainage hole geometry.
    final Paint holePaint = Paint()..color = const Color(0xFF0A0A0D);
    switch (config.holeType) {
      case DripperHoleType.singleSmall:
        canvas.drawCircle(c, r * 0.14, holePaint);
      case DripperHoleType.singleLarge:
      case DripperHoleType.valve:
        canvas.drawCircle(c, r * 0.23, holePaint);
        if (config.holeType == DripperHoleType.valve) {
          canvas.drawCircle(
            c,
            r * 0.12,
            Paint()..color = const Color(0xFFFF5A1F),
          );
        }
      case DripperHoleType.dual:
        canvas.drawCircle(Offset(c.dx - r * 0.14, c.dy), r * 0.10, holePaint);
        canvas.drawCircle(Offset(c.dx + r * 0.14, c.dy), r * 0.10, holePaint);
      case DripperHoleType.triple:
        for (int i = 0; i < 3; i++) {
          final double a = (i / 3) * math.pi * 2 - math.pi / 2;
          canvas.drawCircle(
            Offset(c.dx + math.cos(a) * r * 0.18, c.dy + math.sin(a) * r * 0.18),
            r * 0.085,
            holePaint,
          );
        }
      case DripperHoleType.mesh:
        canvas.drawCircle(c, r * 0.28, Paint()..color = const Color(0xFF282B30));
        final Paint mesh = Paint()
          ..color = const Color(0xFFD0D4DB)
          ..strokeWidth = 0.8;
        for (double o = -r * 0.24; o <= r * 0.24; o += r * 0.09) {
          canvas.drawLine(Offset(c.dx + o, c.dy - r * 0.22), Offset(c.dx + o, c.dy + r * 0.22), mesh);
          canvas.drawLine(Offset(c.dx - r * 0.22, c.dy + o), Offset(c.dx + r * 0.22, c.dy + o), mesh);
        }
    }

    // Outer rim ring.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.8, r * 0.06)
        ..color = rimDark,
    );
  }

  @override
  bool shouldRepaint(covariant DripperVectorPainter oldDelegate) =>
      oldDelegate.config != config ||
      oldDelegate.angle != angle ||
      oldDelegate.appearance != appearance ||
      oldDelegate.flowPhase != flowPhase;
}

/// Vector renderer for all 10 shower head dispersion patterns (top/bottom disc
/// or sleek side-profile bar).
class ShowerVectorPainter extends CustomPainter {
  ShowerVectorPainter({
    required this.style,
    required this.holeCount,
    required this.holeSizeMm,
    required this.heightMm,
    this.angle = GearPreviewAngle.top,
    this.phase = 0.0,
    this.appearance = BrewV3Appearance.dark,
    this.showWaterGlow = false,
  });

  final ShowerStyle style;
  final int holeCount;
  final double holeSizeMm;
  final double heightMm;
  final GearPreviewAngle angle;
  final double phase;
  final BrewV3Appearance appearance;
  final bool showWaterGlow;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (angle == GearPreviewAngle.side) {
      _paintSideBar(canvas, size);
    } else {
      _paintBottomDisc(canvas, size);
    }
  }

  void _paintSideBar(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double cy = h * 0.56;
    final double barW = w * 0.86;
    final Rect bar = Rect.fromCenter(
      center: Offset(w / 2, cy),
      width: barW,
      height: h * 0.36,
    );
    // Top feed stem.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w / 2, h * 0.22), width: w * 0.14, height: h * 0.44),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF45484F),
    );
    // Brushed metallic shower bar.
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, Radius.circular(h * 0.18)),
      Paint()
        ..shader = const LinearGradient(
          colors: <Color>[
            Color(0xFF5A5D64),
            Color(0xFFB8BDC4),
            Color(0xFF404248),
          ],
          stops: <double>[0.0, 0.35, 1.0],
        ).createShader(bar),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, Radius.circular(h * 0.18)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = Colors.white.withValues(alpha: 0.28),
    );
    // Glowing nozzle dots along bottom face matching active pattern.
    final int visibleDots = math.min(12, math.max(1, holeCount));
    final double dotR = (1.1 + (holeSizeMm - 0.6) * 0.55).clamp(1.0, 2.8);
    final Paint dotPaint = Paint()..color = const Color(0xFF3DDC97);
    for (int i = 0; i < visibleDots; i++) {
      final double frac = visibleDots == 1 ? 0.5 : i / (visibleDots - 1);
      final double x = bar.left + 8 + (bar.width - 16) * frac;
      canvas.drawCircle(Offset(x, bar.bottom - 1), dotR * 0.75, dotPaint);
    }
    if (style == ShowerStyle.rotating) {
      final double spinX = w / 2 + math.sin(phase * math.pi * 2) * (barW * 0.32);
      canvas.drawCircle(
        Offset(spinX, cy),
        3.0,
        Paint()..color = const Color(0xFFFF5A1F),
      );
    }
  }

  void _paintBottomDisc(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final double r = math.min(size.width, size.height) * 0.43;

    if (showWaterGlow) {
      canvas.drawCircle(
        c,
        r * 1.12,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              const Color(0xFF3DDC97).withValues(alpha: 0.18),
              const Color(0xFF3DDC97).withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r * 1.12)),
      );
    }

    // Disc metallic plate.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.25, -0.25),
          colors: <Color>[
            Color(0xFF6B6F78),
            Color(0xFF282A2F),
            Color(0xFF15161A),
          ],
          stops: <double>[0.0, 0.72, 1.0],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, r * 0.055)
        ..color = Colors.white.withValues(alpha: 0.25),
    );

    final double holeRadius =
        (r * (0.045 + ((holeSizeMm - 0.6) / 2.9) * 0.065)).clamp(1.3, r * 0.14);
    final Paint holePaint = Paint()..color = const Color(0xFF3DDC97);
    final Paint slotPaint = Paint()
      ..color = const Color(0xFF3DDC97)
      ..strokeWidth = holeRadius * 1.35
      ..strokeCap = StrokeCap.round;

    final int n = holeCount.clamp(1, 40);
    switch (style) {
      case ShowerStyle.singleCenter:
        canvas.drawCircle(c, holeRadius * 1.5, holePaint);
      case ShowerStyle.triangle3:
        for (int i = 0; i < math.max(3, math.min(n, 9)); i++) {
          final double a = (i / 3) * math.pi * 2 - math.pi / 2;
          canvas.drawCircle(
            Offset(c.dx + math.cos(a) * r * 0.36, c.dy + math.sin(a) * r * 0.36),
            holeRadius,
            holePaint,
          );
        }
      case ShowerStyle.cross5:
        canvas.drawCircle(c, holeRadius, holePaint);
        for (int i = 0; i < 4; i++) {
          final double a = (i / 4) * math.pi * 2;
          canvas.drawCircle(
            Offset(c.dx + math.cos(a) * r * 0.48, c.dy + math.sin(a) * r * 0.48),
            holeRadius,
            holePaint,
          );
        }
      case ShowerStyle.singleRing:
        final int count = math.max(4, n);
        for (int i = 0; i < count; i++) {
          final double a = (i / count) * math.pi * 2;
          canvas.drawCircle(
            Offset(c.dx + math.cos(a) * r * 0.56, c.dy + math.sin(a) * r * 0.56),
            holeRadius * 0.85,
            holePaint,
          );
        }
      case ShowerStyle.doubleRing:
        final int inner = math.max(3, n ~/ 3);
        final int outer = math.max(6, n - inner);
        for (int i = 0; i < inner; i++) {
          final double a = (i / inner) * math.pi * 2;
          canvas.drawCircle(
            Offset(c.dx + math.cos(a) * r * 0.32, c.dy + math.sin(a) * r * 0.32),
            holeRadius * 0.80,
            holePaint,
          );
        }
        for (int i = 0; i < outer; i++) {
          final double a = (i / outer) * math.pi * 2;
          canvas.drawCircle(
            Offset(c.dx + math.cos(a) * r * 0.66, c.dy + math.sin(a) * r * 0.66),
            holeRadius * 0.80,
            holePaint,
          );
        }
      case ShowerStyle.spiral:
        for (int i = 0; i < n; i++) {
          final double t = (i + 0.5) / n;
          final double a = t * math.pi * 4.5 + phase * math.pi * 0.25;
          final double rr = r * (0.14 + t * 0.68);
          canvas.drawCircle(
            Offset(c.dx + math.cos(a) * rr, c.dy + math.sin(a) * rr),
            holeRadius * 0.72,
            holePaint,
          );
        }
      case ShowerStyle.denseSpray:
        // Golden-angle sunflower lattice for uniform dense shower spray.
        const double golden = 2.399963229728653;
        final int count = math.max(12, n);
        for (int i = 0; i < count; i++) {
          final double rr = r * 0.78 * math.sqrt((i + 0.5) / count);
          final double a = i * golden;
          canvas.drawCircle(
            Offset(c.dx + math.cos(a) * rr, c.dy + math.sin(a) * rr),
            holeRadius * 0.58,
            holePaint,
          );
        }
      case ShowerStyle.perimeterRing:
        final int count = math.max(6, n);
        for (int i = 0; i < count; i++) {
          final double a = (i / count) * math.pi * 2;
          canvas.drawCircle(
            Offset(c.dx + math.cos(a) * r * 0.79, c.dy + math.sin(a) * r * 0.79),
            holeRadius * 0.82,
            holePaint,
          );
        }
      case ShowerStyle.radialSlots:
        final int count = math.max(4, math.min(n, 16));
        for (int i = 0; i < count; i++) {
          final double a = (i / count) * math.pi * 2;
          canvas.drawLine(
            Offset(c.dx + math.cos(a) * r * 0.22, c.dy + math.sin(a) * r * 0.22),
            Offset(c.dx + math.cos(a) * r * 0.76, c.dy + math.sin(a) * r * 0.76),
            slotPaint,
          );
        }
      case ShowerStyle.rotating:
        final double rot = phase * math.pi * 2;
        final Paint armPaint = Paint()
          ..color = const Color(0xFFFF5A1F)
          ..strokeWidth = r * 0.11
          ..strokeCap = StrokeCap.round;
        for (int arm = 0; arm < 2; arm++) {
          final double a = rot + arm * math.pi;
          canvas.drawLine(
            c,
            Offset(c.dx + math.cos(a) * r * 0.78, c.dy + math.sin(a) * r * 0.78),
            armPaint,
          );
          for (int k = 1; k <= 3; k++) {
            final double rr = r * (0.26 * k);
            canvas.drawCircle(
              Offset(c.dx + math.cos(a) * rr, c.dy + math.sin(a) * rr),
              holeRadius * 0.85,
              holePaint,
            );
          }
        }
        canvas.drawCircle(c, r * 0.12, Paint()..color = const Color(0xFF1F2024));
    }
  }

  @override
  bool shouldRepaint(covariant ShowerVectorPainter oldDelegate) =>
      oldDelegate.style != style ||
      oldDelegate.holeCount != holeCount ||
      oldDelegate.holeSizeMm != holeSizeMm ||
      oldDelegate.heightMm != heightMm ||
      oldDelegate.angle != angle ||
      (oldDelegate.phase - phase).abs() > 0.01 ||
      oldDelegate.appearance != appearance;
}

/// Animated water spray lines (from shower head into dripper) and amber coffee
/// stream (from dripper bottom into server) inside the customizer live stage.
class GearStageFlowPainter extends CustomPainter {
  GearStageFlowPainter({
    required this.showerEnabled,
    required this.showerStyle,
    required this.showerHoleCount,
    required this.showerHoleSizeMm,
    required this.showerTopY,
    required this.dripperTopY,
    required this.dripperBottomY,
    required this.serverLiquidY,
    required this.flowSpeed,
    required this.phase,
    required this.appearance,
    this.drawCoffeeStream = true,
  });

  final bool showerEnabled;
  final ShowerStyle showerStyle;
  final int showerHoleCount;
  final double showerHoleSizeMm;
  final double showerTopY;
  final double dripperTopY;
  final double dripperBottomY;
  final double serverLiquidY;
  final double flowSpeed;
  final double phase;
  final BrewV3Appearance appearance;
  final bool drawCoffeeStream;

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;

    if (showerEnabled) {
      final int streams = switch (showerStyle) {
        ShowerStyle.singleCenter => 1,
        ShowerStyle.triangle3 => 3,
        ShowerStyle.cross5 => 5,
        _ => math.min(9, math.max(3, (showerHoleCount / 3).round())),
      };
      final double spread = 44.0 * showerStyle.spreadFactor.clamp(0.25, 1.0);
      final double strokeW = (1.1 + (showerHoleSizeMm - 0.6) * 0.45).clamp(1.0, 2.6);
      final Paint waterPaint = Paint()
        ..color = const Color(0xFF7FDFFF).withValues(alpha: 0.72)
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round;

      final double len = math.max(12.0, dripperTopY - showerTopY);
      const double period = 18.0;
      const double dash = 10.0;
      final double scroll = (phase * flowSpeed * 18.0) % period;

      for (int i = 0; i < streams; i++) {
        double frac = streams == 1 ? 0.0 : (i / (streams - 1)) * 2.0 - 1.0;
        if (showerStyle == ShowerStyle.rotating) {
          frac = math.sin(phase * math.pi * 2 + i * 1.2) * 0.85;
        }
        final double sx = cx + frac * spread;
        for (double s = scroll - period; s < len; s += period) {
          final double a = math.max(0.0, s);
          final double b = math.min(len, s + dash);
          if (b > a) {
            canvas.drawLine(
              Offset(sx, showerTopY + a),
              Offset(sx, showerTopY + b),
              waterPaint,
            );
          }
        }
      }
    }

    // Coffee stream draining into server (hidden when dripper seats flush on carafe).
    if (drawCoffeeStream) {
      final double coffeeLen = math.max(8.0, serverLiquidY - dripperBottomY);
      final Paint coffeePaint = Paint()
        ..color = const Color(0xFFC4773C).withValues(alpha: 0.88)
        ..strokeWidth = (1.8 + flowSpeed * 0.35).clamp(1.6, 4.0)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(cx, dripperBottomY),
        Offset(cx, dripperBottomY + coffeeLen),
        coffeePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant GearStageFlowPainter oldDelegate) =>
      oldDelegate.showerEnabled != showerEnabled ||
      oldDelegate.showerStyle != showerStyle ||
      oldDelegate.showerHoleCount != showerHoleCount ||
      oldDelegate.showerHoleSizeMm != showerHoleSizeMm ||
      oldDelegate.showerTopY != showerTopY ||
      oldDelegate.dripperTopY != dripperTopY ||
      oldDelegate.dripperBottomY != dripperBottomY ||
      (oldDelegate.flowSpeed - flowSpeed).abs() > 0.05 ||
      (oldDelegate.phase - phase).abs() > 0.01 ||
      oldDelegate.drawCoffeeStream != drawCoffeeStream;
}

/// Round flat walnut/bamboo wooden collar stand resting directly on top of
/// the server mouth so the dripper seats snugly inside its beveled inner rim
/// (inspired by universal dark-brown wooden dripper bases).
class WoodenCollarStandPainter extends CustomPainter {
  const WoodenCollarStandPainter({
    required this.centerX,
    required this.centerY,
    required this.width,
    required this.thickness,
    required this.drawFrontRim,
    this.showShowerRiser = false,
    this.showerY = 0.0,
    this.isLight = false,
  });

  final double centerX;
  final double centerY;
  final double width;
  final double thickness;
  final bool drawFrontRim;
  final bool showShowerRiser;
  final double showerY;
  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    final double rx = width / 2;
    final double ry = thickness * 0.42;
    final double rimDepth = thickness * 0.44;
    final Rect topOval = Rect.fromCenter(
      center: Offset(centerX, centerY - rimDepth * 0.35),
      width: width,
      height: ry * 2.0,
    );
    final Rect bottomOval = Rect.fromCenter(
      center: Offset(centerX, centerY + rimDepth * 0.65),
      width: width * 0.985,
      height: ry * 1.95,
    );

    if (!drawFrontRim) {
      // Optional slim curved brass/matte-black riser only when shower head is active.
      if (showShowerRiser) {
        final double riserX = centerX - rx + 6.0;
        final double armY = showerY - 7.0;
        final Paint riserPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = isLight ? const Color(0xFF4A3D33) : const Color(0xFF565A64);
        final Path riser = Path()
          ..moveTo(riserX, centerY - 2.0)
          ..lineTo(riserX, armY + 6.0)
          ..quadraticBezierTo(riserX, armY, riserX + 8.0, armY)
          ..lineTo(centerX, armY)
          ..lineTo(centerX, showerY + 1.0);
        canvas.drawPath(riser, riserPaint);
        canvas.drawCircle(
          Offset(riserX, centerY - 2.0),
          3.4,
          Paint()..color = const Color(0xFF2E221A),
        );
      }
      // Subtle cast shadow under the wooden collar lip onto the server neck.
      canvas.drawOval(
        bottomOval.shift(const Offset(0, 3.0)),
        Paint()..color = const Color(0x8A000000),
      );
      return;
    }

    // Thick curved outer front edge of the dark walnut disc.
    final Path sideBand = Path()
      ..moveTo(topOval.left, topOval.center.dy)
      ..lineTo(bottomOval.left, bottomOval.center.dy)
      ..arcTo(bottomOval, math.pi, -math.pi, false)
      ..lineTo(topOval.right, topOval.center.dy)
      ..arcTo(topOval, 0, math.pi, false)
      ..close();
    canvas.drawPath(
      sideBand,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            Color(0xFF3E2414),
            Color(0xFF6B3E23),
            Color(0xFF8C5633),
            Color(0xFF532F1A),
            Color(0xFF2D190D),
          ],
          stops: <double>[0.0, 0.25, 0.50, 0.80, 1.0],
        ).createShader(Rect.fromLTRB(topOval.left, topOval.top, topOval.right, bottomOval.bottom)),
    );

    // Flat top walnut surface with clear-coated sheen.
    canvas.drawOval(
      topOval,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF9C623B),
            Color(0xFF7B492A),
            Color(0xFF56311B),
            Color(0xFF3F2312),
          ],
          stops: <double>[0.0, 0.35, 0.72, 1.0],
        ).createShader(topOval),
    );

    // Delicate dark wood-grain arcs across the top surface.
    canvas.save();
    canvas.clipPath(Path()..addOval(topOval));
    final Paint grainPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = const Color(0xFF2B160B).withValues(alpha: 0.32);
    for (int i = -3; i <= 3; i++) {
      final double yOff = i * (ry * 0.26);
      canvas.drawLine(
        Offset(topOval.left, topOval.center.dy + yOff),
        Offset(topOval.right, topOval.center.dy + yOff + (i.isEven ? 1.0 : -1.0)),
        grainPaint,
      );
    }
    canvas.restore();

    // Recessed beveled inner opening where the dripper cone seats snugly.
    final Rect innerHole = Rect.fromCenter(
      center: Offset(centerX, topOval.center.dy + 0.4),
      width: width * 0.52,
      height: ry * 1.18,
    );
    canvas.drawOval(
      innerHole,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF1F1108), Color(0xFF3D2212)],
        ).createShader(innerHole),
    );
    canvas.drawOval(
      innerHole,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = const Color(0xFFAD744A).withValues(alpha: 0.55),
    );

    // Crisp rim highlight along the outer top edge.
    canvas.drawOval(
      topOval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0xFFC99266).withValues(alpha: 0.42),
    );
  }

  @override
  bool shouldRepaint(covariant WoodenCollarStandPainter oldDelegate) =>
      oldDelegate.centerX != centerX ||
      oldDelegate.centerY != centerY ||
      oldDelegate.width != width ||
      oldDelegate.thickness != thickness ||
      oldDelegate.drawFrontRim != drawFrontRim ||
      oldDelegate.showShowerRiser != showShowerRiser ||
      oldDelegate.showerY != showerY ||
      oldDelegate.isLight != isLight;
}

class PreviewGlassServerPainter extends CustomPainter {
  const PreviewGlassServerPainter({
    required this.appearance,
    required this.phase,
    required this.flowSpeed,
    this.fillFraction = 0.48,
  });

  final BrewV3Appearance appearance;
  final double phase;
  final double flowSpeed;

  /// Normalized fill height `0.0..1.0` inside the carafe body. Defaults to
  /// `0.48` for the customizer preview card; the main Brew screen drives it
  /// from actual live/demo weight so empty `0.0 g` shows honestly empty.
  final double fillFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Path body = Path()
      ..moveTo(w * 0.25, h * 0.08)
      ..lineTo(w * 0.14, h * 0.72)
      ..quadraticBezierTo(w * 0.12, h * 0.94, w * 0.30, h * 0.94)
      ..lineTo(w * 0.70, h * 0.94)
      ..quadraticBezierTo(w * 0.88, h * 0.94, w * 0.86, h * 0.72)
      ..lineTo(w * 0.75, h * 0.08)
      ..close();

    // Amber brewed coffee inside carafe (skipped when empty).
    final double clampedFill = fillFraction.clamp(0.0, 0.88);
    if (clampedFill > 0.01) {
      canvas.save();
      canvas.clipPath(body);
      final double maxLiqH = h * 0.80;
      final double baseLine = h * 0.94;
      final double waveAmp = flowSpeed > 0.2 ? 1.4 : 0.3;
      final double liqY =
          baseLine - maxLiqH * clampedFill + math.sin(phase * math.pi * 2) * waveAmp;
      canvas.drawRect(
        Rect.fromLTRB(0, liqY, w, h),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFB55D26), Color(0xFF421A07)],
          ).createShader(Rect.fromLTRB(0, liqY, w, h)),
      );
      canvas.restore();
    }

    canvas.drawPath(body, Paint()..color = appearance.device.glassTint);
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = appearance.device.glassOutline,
    );
    // Handle on right.
    final Path handle = Path()
      ..moveTo(w * 0.78, h * 0.24)
      ..cubicTo(w * 1.02, h * 0.22, w * 1.02, h * 0.74, w * 0.84, h * 0.72);
    canvas.drawPath(
      handle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = appearance.device.handle,
    );
  }

  @override
  bool shouldRepaint(covariant PreviewGlassServerPainter oldDelegate) =>
      (oldDelegate.phase - phase).abs() > 0.02 ||
      (oldDelegate.fillFraction - fillFraction).abs() > 0.005 ||
      (oldDelegate.flowSpeed - flowSpeed).abs() > 0.2 ||
      oldDelegate.appearance != appearance;
}
