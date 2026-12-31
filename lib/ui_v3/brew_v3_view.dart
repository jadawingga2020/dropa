import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../gear/dripper_shower_models.dart';
import '../recipes/drip_recipe.dart';
import 'brew_studio_painter.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_chart.dart';
import 'brew_v3_gestures.dart';
import 'brew_v3_painters.dart';
import 'brew_v3_recipe_panel.dart';
import 'brew_v3_state.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';

/// Height of the bottom button row: button 40 + vertical margin 4 + 4.
const double kBrewV3ControlsHeight = 48.0;

/// Which visual layers of the v3 scene to paint. The app always uses
/// [BrewV3Layers.all]; the render harness uses the flags to capture the
/// staged build steps (1 background + light, 2 device, 3 gauge + numbers).
@immutable
class BrewV3Layers {
  const BrewV3Layers({
    this.light = true,
    this.gauge = true,
    this.device = true,
    this.lamp = true,
  });

  const BrewV3Layers.all()
    : light = true,
      gauge = true,
      device = true,
      lamp = true;

  final bool light;
  final bool gauge;
  final bool device;
  final bool lamp;
}

/// Full-bleed Brew background: the selected painted theme or custom colour
/// (`docs/DROPA_THEMES.md`), or a gallery photo with `BoxFit.cover` under a
/// 55% black shade. Painted with Flutter gradients/CustomPainter only — no
/// image files for the themes.
class BrewV3Background extends StatelessWidget {
  const BrewV3Background({super.key, required this.selection});

  final BrewBackgroundSelection selection;

  /// `#000000` at 55% opacity over gallery photos.
  static const Color imageShade = Color(0x8C000000);

  @override
  Widget build(BuildContext context) {
    final String? imagePath =
        selection.mode == BrewBackgroundMode.image
        ? selection.imagePath
        : null;
    final bool showImage = imagePath != null && imagePath.isNotEmpty;
    final MediaQueryData media = MediaQuery.of(context);
    final int cacheWidth = math.max(
      1,
      (media.size.width * media.devicePixelRatio).round(),
    );
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        RepaintBoundary(
          child: CustomPaint(
            key: const Key('brew-theme-background'),
            painter: BrewBackgroundPainter(selection: selection),
          ),
        ),
        if (showImage)
          Positioned.fill(
            child: RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Image.file(
                    File(imagePath),
                    key: const Key('brew-background-image'),
                    fit: BoxFit.cover,
                    cacheWidth: cacheWidth,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                    errorBuilder:
                        (BuildContext context, Object error, StackTrace? stack) {
                          return const SizedBox.shrink();
                        },
                  ),
                  const IgnorePointer(
                    child: ColoredBox(
                      key: Key('brew-background-shade'),
                      color: imageShade,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The 360x450 scene from `docs/ui_v3/dropa_brew_ui_v3.html`.
///
/// Layer order follows the reference: light group (beams + floor pool),
/// gauge + texts, device group, lamp, then interactive overlays (lamp tap
/// target >= 48dp and the mode chip). The page background lives behind the
/// whole Brew screen in [BrewV3View] (`BrewV3Background`), so the theme also
/// colours the controls and graph.
///
/// Colours follow [appearance]: light themes use `#2A1D14` for every number
/// and label and a light-theme device palette so the vector device stays
/// clearly visible.
class BrewV3Scene extends StatelessWidget {
  const BrewV3Scene({
    super.key,
    required this.state,
    required this.phaseTurns,
    this.liveState,
    this.visuals,
    this.layers = const BrewV3Layers.all(),
    this.appearance = BrewV3Appearance.dark,
    this.onLampTap,
    this.onConnect,
    this.onOpenBluetooth,
    this.onToggleMode,
    this.onOpenGuided,
    this.voiceMuted = false,
    this.onToggleVoice,
    this.onBackgroundLongPress,
    this.showModeChip = true,
    this.useStudioPhoto = false,
    this.onToggleSceneStyle,
    this.gearConfig,
  });

  final BrewViewState state;
  final Animation<double> phaseTurns;

  /// Optional high-frequency state notifier: repaints only the gauge text and
  /// the moving device layer without rebuilding the surrounding scene widgets.
  final ValueListenable<BrewViewState>? liveState;

  /// Optional ticker-interpolated visual state (arc, liquid, stream, wave).
  final ValueListenable<BrewVisualState>? visuals;
  final BrewV3Layers layers;
  final BrewV3Appearance appearance;
  final VoidCallback? onLampTap;

  /// Opens the Phase 3 Bluetooth device list ("เชื่อมต่อ" pill). Only shown in
  /// Real Scale Mode; Demo Mode keeps its clearly labelled DEMO chip.
  final VoidCallback? onConnect;

  /// Optional direct shortcut to the BLE connect page when tapping the
  /// searching/disconnected subtitle text in Bluetooth mode.
  final VoidCallback? onOpenBluetooth;
  final VoidCallback? onToggleMode;

  /// Opens "โหมดนำดริป" (guided drip mode, no Bluetooth needed).
  final VoidCallback? onOpenGuided;

  /// Real-scale Thai voice coach toggle (sits neatly under "นำดริป").
  final bool voiceMuted;
  final VoidCallback? onToggleVoice;

  /// Standalone scene hosting only: [BrewV3View] installs a page-wide
  /// long-press recognizer around the whole background instead.
  final VoidCallback? onBackgroundLongPress;
  final bool showModeChip;

  /// When true, renders the photorealistic Option C studio background photo
  /// with Flutter-painted amber coffee, stream, ticks, and OLED scale display.
  final bool useStudioPhoto;

  /// Optional toggle between the photorealistic ("สมจริง") and classic vector
  /// ("ดั้งเดิม") brew scene styles.
  final VoidCallback? onToggleSceneStyle;

  /// Optional custom dripper / server / shower gear overlay. When null or
  /// [BrewGearConfig.defaults], the original V60 scene renders unchanged.
  final BrewGearConfig? gearConfig;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double scale = width / 360.0;

        // The reference hotspot is x 140..220, y 0..48. Keep at least 48dp in
        // both directions so it is a comfortable touch target on any width.
        final double lampWidth = math.max(80.0 * scale, 48.0);
        final double lampHeight = math.max(48.0 * scale, 48.0);

        final BrewGearConfig effectiveGear = gearConfig ?? BrewGearConfig.defaults;
        final bool hasCustomGear = !effectiveGear.isStandardPair;
        final String studioAsset = effectiveGear.studioSceneAsset;

        final Widget scene = Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (useStudioPhoto && layers.device)
              RepaintBoundary(
                child: IgnorePointer(
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      Image.asset(
                        studioAsset,
                        key: const Key('brew-studio-photo'),
                        fit: BoxFit.fill,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.high,
                        errorBuilder:
                            (BuildContext context, Object error, StackTrace? stack) {
                              return const SizedBox.shrink();
                            },
                      ),
                      // Subtle top/bottom/side vignette so the studio photo blends
                      // seamlessly into the dark page chrome without hard seams.
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              Color(0xE6050506),
                              Color(0x00050506),
                              Color(0x00050506),
                              Color(0xEB050506),
                            ],
                            stops: <double>[0.0, 0.14, 0.90, 1.0],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (layers.light)
              RepaintBoundary(
                child: CustomPaint(
                  key: const Key('brew-light-layer'),
                  painter: BackgroundLightPainter(
                    lightOn: state.lightOn,
                    isLight: appearance.isLight,
                    studioPhoto: useStudioPhoto,
                  ),
                ),
              ),
            if (layers.gauge) ...<Widget>[
              RepaintBoundary(
                child: CustomPaint(
                  key: const Key('brew-gauge-arc-layer'),
                  painter: GaugePainter(
                    state: state,
                    appearance: appearance,
                    liveState: liveState,
                    visuals: visuals,
                    studioPhoto: useStudioPhoto,
                    mode: GaugePaintMode.arc,
                  ),
                ),
              ),
              RepaintBoundary(
                child: CustomPaint(
                  key: const Key('brew-gauge-layer'),
                  painter: GaugePainter(
                    state: state,
                    appearance: appearance,
                    liveState: liveState,
                    visuals: visuals,
                    studioPhoto: useStudioPhoto,
                    mode: GaugePaintMode.text,
                  ),
                ),
              ),
            ],
            if (layers.device) ...<Widget>[
              RepaintBoundary(
                child: CustomPaint(
                  key: const Key('brew-device-static-back'),
                  painter: DevicePainter(
                    state: state,
                    phaseTurns: phaseTurns,
                    appearance: appearance,
                    mode: DevicePaintMode.staticBack,
                    studioPhoto: useStudioPhoto,
                    hideDefaultDripper: useStudioPhoto && hasCustomGear,
                    hideServerLiquid: useStudioPhoto && hasCustomGear,
                  ),
                ),
              ),
              RepaintBoundary(
                child: CustomPaint(
                  key: const Key('brew-device-layer'),
                  painter: DevicePainter(
                    state: state,
                    phaseTurns: phaseTurns,
                    appearance: appearance,
                    liveState: liveState,
                    visuals: visuals,
                    mode: DevicePaintMode.movingLiquid,
                    studioPhoto: useStudioPhoto,
                    hideDefaultDripper: useStudioPhoto && hasCustomGear,
                    hideServerLiquid: useStudioPhoto && hasCustomGear,
                  ),
                ),
              ),
              RepaintBoundary(
                child: CustomPaint(
                  key: const Key('brew-device-display-layer'),
                  painter: DevicePainter(
                    state: state,
                    phaseTurns: phaseTurns,
                    appearance: appearance,
                    liveState: liveState,
                    visuals: visuals,
                    mode: DevicePaintMode.display,
                    studioPhoto: useStudioPhoto,
                    hideDefaultDripper: useStudioPhoto && hasCustomGear,
                  ),
                ),
              ),
              RepaintBoundary(
                child: CustomPaint(
                  key: const Key('brew-device-static-front'),
                  painter: DevicePainter(
                    state: state,
                    phaseTurns: phaseTurns,
                    appearance: appearance,
                    mode: DevicePaintMode.staticFront,
                    studioPhoto: useStudioPhoto,
                    hideDefaultDripper: useStudioPhoto && hasCustomGear,
                    hideServerLiquid: useStudioPhoto && hasCustomGear,
                  ),
                ),
              ),
              if (useStudioPhoto && hasCustomGear)
                _BrewSceneGearOverlay(
                  config: effectiveGear,
                  scale: scale,
                  useStudioPhoto: useStudioPhoto,
                  appearance: appearance,
                  phaseTurns: phaseTurns,
                  state: state,
                  liveState: liveState,
                  visuals: visuals,
                )
              else if (useStudioPhoto)
                _BrewStandardSteamOverlay(
                  scale: scale,
                  phaseTurns: phaseTurns,
                  state: state,
                  liveState: liveState,
                  visuals: visuals,
                ),
            ],
            if (layers.lamp)
              IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    key: const Key('brew-lamp-layer'),
                    painter: LampPainter(
                      lightOn: state.lightOn,
                      studioPhoto: useStudioPhoto,
                    ),
                  ),
                ),
              ),
            if (layers.lamp && onLampTap != null)
              Positioned(
                left: 180.0 * scale - lampWidth / 2,
                top: 0,
                width: lampWidth,
                height: lampHeight,
                child: Semantics(
                  button: true,
                  label: state.lightOn
                      ? 'ปิดไฟโคม'
                      : 'เปิดไฟโคม',
                  child: GestureDetector(
                    key: const Key('brew-lamp-hotspot'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onLampTap,
                  ),
                ),
              ),
            if (onOpenBluetooth != null && !state.demoMode)
              _SubtitleBleHotspot(
                scale: scale,
                state: state,
                liveState: liveState,
                onTap: onOpenBluetooth!,
              ),
            if (showModeChip && (onToggleMode != null || onConnect != null))
              Positioned(
                left: 0,
                top: 0,
                child: _TopLeftPills(
                  demoMode: state.demoMode,
                  connectionStatus: state.connectionStatus,
                  modeBadgeLabel: state.modeBadgeLabel,
                  modeBadgeDotColor: state.modeBadgeDotColor,
                  appearance: appearance,
                  onConnect: onConnect,
                  onToggleMode: onToggleMode,
                ),
              ),
            // Top-right holds only the Thai voice coach toggle (the separate
            // "นำดริป" button and page were merged into this single Brew screen
            // per `docs/DROPA_ONE_SCREEN_MODE.md`).
            if (showModeChip && onToggleVoice != null && !state.demoMode)
              Positioned(
                right: 0,
                top: 0,
                child: _TopLeftPill(
                  buttonKey: const Key('brew-voice-toggle'),
                  labelKey: const Key('brew-voice-toggle-label'),
                  label: voiceMuted ? 'เสียงปิด' : 'เสียงเปิด',
                  leadingIcon: voiceMuted
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  semanticsLabel: voiceMuted
                      ? 'เปิดเสียงผู้ช่วยชงกาแฟ'
                      : 'ปิดเสียงผู้ช่วยชงกาแฟ',
                  onTap: onToggleVoice!,
                  padding: const EdgeInsets.only(right: 10, top: 10),
                  tapHeight: 40,
                  alignment: Alignment.topRight,
                  background: voiceMuted
                      ? appearance.chipFill
                      : appearance.pillFill,
                  borderColor: voiceMuted
                      ? appearance.chipBorder
                      : appearance.accent.withValues(alpha: 0.6),
                  textColor: voiceMuted
                      ? appearance.chipText
                      : appearance.pillText,
                ),
              ),
            if (showModeChip && onToggleSceneStyle != null)
              Positioned(
                right: 0,
                top: (onToggleVoice != null && !state.demoMode) ? 34 : 0,
                child: _TopLeftPill(
                  buttonKey: const Key('brew-scene-style-toggle'),
                  labelKey: const Key('brew-scene-style-toggle-label'),
                  iconKey: const Key('brew-scene-style-toggle-icon'),
                  label: useStudioPhoto ? 'สมจริง' : 'ดั้งเดิม',
                  leadingIcon: useStudioPhoto
                      ? Icons.auto_awesome_rounded
                      : Icons.draw_rounded,
                  semanticsLabel: useStudioPhoto
                      ? 'สลับเป็นหน้าชงแบบดั้งเดิม'
                      : 'สลับเป็นหน้าชงแบบสมจริง',
                  onTap: onToggleSceneStyle!,
                  padding: EdgeInsets.only(
                    right: 10,
                    top: (onToggleVoice != null && !state.demoMode) ? 6 : 10,
                  ),
                  tapHeight: 38,
                  alignment: Alignment.topRight,
                  background: useStudioPhoto
                      ? appearance.pillFill
                      : appearance.chipFill,
                  borderColor: useStudioPhoto
                      ? appearance.accent.withValues(alpha: 0.6)
                      : appearance.chipBorder,
                  textColor: useStudioPhoto
                      ? appearance.pillText
                      : appearance.chipText,
                ),
              ),
          ],
        );

        if (onBackgroundLongPress == null) {
          return ClipRect(child: scene);
        }

        return ClipRect(
          child: RawGestureDetector(
            key: const Key('brew-background-gesture'),
            behavior: HitTestBehavior.opaque,
            gestures: <Type, GestureRecognizerFactory>{
              BrewBackgroundLongPressRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    BrewBackgroundLongPressRecognizer
                  >(
                    () => BrewBackgroundLongPressRecognizer(debugOwner: this),
                    (BrewBackgroundLongPressRecognizer instance) {
                      instance.onLongPress = onBackgroundLongPress;
                    },
                  ),
            },
            child: scene,
          ),
        );
      },
    );
  }
}

/// Top-left mode & status pill inside the scene.
///
/// The `DEMO` chip is removed from the main screen in all modes per
/// `docs/DROPA_ONE_SCREEN_MODE.md`. The pill carries a downward chevron so
/// users clearly see it opens the mode picker / logbook / estimate sheet.
class _TopLeftPills extends StatelessWidget {
  const _TopLeftPills({
    required this.demoMode,
    required this.connectionStatus,
    this.modeBadgeLabel,
    this.modeBadgeDotColor,
    required this.appearance,
    required this.onConnect,
    required this.onToggleMode,
  });

  final bool demoMode;
  final BrewConnectionBadgeStatus connectionStatus;
  final String? modeBadgeLabel;
  final Color? modeBadgeDotColor;
  final BrewV3Appearance appearance;
  final VoidCallback? onConnect;
  final VoidCallback? onToggleMode;

  @override
  Widget build(BuildContext context) {
    if (onConnect == null) {
      return const SizedBox.shrink();
    }
    final (String defaultLabel, Color defaultDot, String semantics) =
        switch (connectionStatus) {
          BrewConnectionBadgeStatus.connected => (
            'เชื่อมต่อแล้ว',
            BrewV3Colors.targetGreen,
            'เชื่อมต่อตาชั่งแล้ว แตะเพื่อเปลี่ยนโหมดหรือจัดการการเชื่อมต่อ',
          ),
          BrewConnectionBadgeStatus.searching => (
            'กำลังหา',
            BrewV3Colors.accent,
            'กำลังค้นหาหรือเชื่อมต่อตาชั่ง แตะเพื่อเปลี่ยนโหมด',
          ),
          BrewConnectionBadgeStatus.disconnected => (
            'ไม่เชื่อมต่อ',
            const Color(0xFF8E8E95),
            'ไม่ได้เชื่อมต่อตาชั่ง แตะเพื่อเปลี่ยนโหมดหรือเชื่อมต่อ',
          ),
        };
    final String label = modeBadgeLabel ?? defaultLabel;
    final Color dotColor = modeBadgeDotColor ?? defaultDot;
    final String effectiveSemantics = modeBadgeLabel != null
        ? '$modeBadgeLabel แตะเพื่อเปลี่ยนโหมดหรือเปิดเมนู'
        : semantics;
    return _TopLeftPill(
      buttonKey: const Key('brew-connect-button'),
      labelKey: const Key('brew-connect-button-label'),
      label: label,
      semanticsLabel: effectiveSemantics,
      onTap: onConnect!,
      leadingDot: true,
      dotColor: dotColor,
      trailingChevron: true,
      padding: const EdgeInsets.only(left: 10, top: 10),
      tapHeight: 48,
      background: appearance.pillFill,
      borderColor: appearance.pillBorder,
      textColor: appearance.pillText,
    );
  }
}

class _TopLeftPill extends StatelessWidget {
  const _TopLeftPill({
    required this.buttonKey,
    required this.labelKey,
    this.iconKey,
    required this.label,
    required this.semanticsLabel,
    required this.onTap,
    required this.padding,
    required this.background,
    required this.borderColor,
    required this.textColor,
    this.leadingDot = false,
    this.leadingIcon,
    this.trailingChevron = false,
    this.dotColor = BrewV3Colors.accent,
    this.alignment = Alignment.topLeft,
    this.tapHeight = 48,
  });

  final Key buttonKey;
  final Key labelKey;
  final Key? iconKey;
  final String label;
  final String semanticsLabel;
  final VoidCallback onTap;
  final EdgeInsets padding;
  final Color background;
  final Color borderColor;
  final Color textColor;
  final bool leadingDot;
  final IconData? leadingIcon;
  final bool trailingChevron;
  final Color dotColor;
  final Alignment alignment;
  final double tapHeight;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: GestureDetector(
        key: buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Visual pill is 24 px tall; the outer box adds extra touch area
        // without overlapping neighboring pills or the lamp hotspot.
        child: SizedBox(
          height: tapHeight,
          child: Align(
            alignment: alignment,
            child: Padding(
              padding: padding,
              child: Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (leadingDot) ...<Widget>[
                      Container(
                        key: const Key('brew-connect-status-dot'),
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (leadingIcon != null) ...<Widget>[
                      Icon(
                        leadingIcon,
                        key: iconKey ?? const Key('brew-voice-toggle-icon'),
                        size: 13,
                        color: textColor,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      label,
                      key: labelKey,
                      maxLines: 1,
                      style: BrewV3Typography.sans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: leadingDot ? 0.1 : 0.7,
                        height: 1.1,
                        color: textColor,
                      ),
                    ),
                    if (trailingChevron) ...<Widget>[
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down,
                        key: const Key('brew-mode-chevron'),
                        size: 14,
                        color: textColor,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom action row: Start/Stop (replaces the reference's Play/Pause) and
/// Reset, plus the "โปรไฟล์ดริป" button when [onOpenRecipes] is provided. The
/// old "พื้นดำ" button is replaced by choosing the "สตูดิโอดำ" theme in the
/// "เลือกพื้นหลัง" sheet (`docs/DROPA_THEMES.md`).
class BrewV3Controls extends StatelessWidget {
  const BrewV3Controls({
    super.key,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onReset,
    this.onOpenRecipes,
    this.appearance = BrewV3Appearance.dark,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback? onReset;

  /// Opens the "โปรไฟล์ดริป" recipe page. When null only Start and Reset are
  /// shown (staged render harness captures without the button).
  final VoidCallback? onOpenRecipes;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    final bool showRecipes = onOpenRecipes != null;
    return SizedBox(
      height: kBrewV3ControlsHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: <Widget>[
            Expanded(
              flex: showRecipes ? 3 : 1,
              child: _BrewButton(
                buttonKey: const Key('brew-primary-button'),
                label: primaryLabel,
                onTap: onPrimary,
                appearance: appearance,
              ),
            ),
            Expanded(
              flex: showRecipes ? 2 : 1,
              child: _BrewButton(
                buttonKey: const Key('brew-reset-button'),
                label: 'Reset',
                onTap: onReset,
                appearance: appearance,
              ),
            ),
            if (showRecipes)
              Expanded(
                flex: 3,
                child: _BrewButton(
                  buttonKey: const Key('brew-recipes-button'),
                  label: 'โปรไฟล์ดริป',
                  onTap: onOpenRecipes,
                  appearance: appearance,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BrewButton extends StatelessWidget {
  const _BrewButton({
    required this.buttonKey,
    required this.label,
    required this.onTap,
    required this.appearance,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback? onTap;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: appearance.buttonFill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: enabled
                ? appearance.buttonBorder
                : appearance.buttonBorder.withValues(alpha: 0.45),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          child: SizedBox(
            height: 40,
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                style: BrewV3Typography.sans(
                  fontSize: 13.5,
                  color: enabled
                      ? appearance.buttonText
                      : appearance.buttonText.withValues(alpha: 0.42),
                  height: 1.15,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Complete v3 Brew layout: the 360x450 scene at up to 430 px wide, followed
/// by the control row (Start/Stop, Reset and — in the app — "โปรไฟล์ดริป"),
/// the active recipe panel when a drip recipe is selected and the brew history
/// graph card, all over the chosen full-screen background
/// (`docs/DROPA_THEMES.md`).
///
/// The page always scrolls vertically when the content is taller than the
/// viewport (small screens): the scene's size is derived only from the
/// available width (360:450 aspect ratio) and is never compressed by the
/// viewport height, so the device cannot be squeezed to fit.
///
/// A hold on the background anywhere for 600 ms (cancelled by moving more
/// than 12 logical pixels before then) calls [onBackgroundLongPress]; button
/// taps, the lamp toggle and chart drags keep their own gestures.
class BrewV3View extends StatelessWidget {
  const BrewV3View({
    super.key,
    required this.state,
    required this.phaseTurns,
    this.liveState,
    this.visuals,
    this.chart = BrewChartData.empty,
    this.chartListenable,
    this.recipeProgress,
    this.recipeProgressListenable,
    this.layers = const BrewV3Layers.all(),
    this.background = BrewBackgroundSelection.studioBlack,
    this.onLampTap,
    this.onConnect,
    this.onOpenBluetooth,
    this.onToggleMode,
    this.onPrimary,
    this.onReset,
    this.onOpenRecipes,
    this.onOpenGuided,
    this.voiceMuted = false,
    this.onToggleVoice,
    this.onClearRecipe,
    this.onBackgroundLongPress,
    this.showModeChip = true,
    this.useStudioPhoto,
    this.onToggleSceneStyle,
    this.gearConfig,
  });

  final BrewViewState state;
  final Animation<double> phaseTurns;

  /// Optional high-frequency state stream so packets update only the gauge and
  /// moving device layers without rebuilding this view.
  final ValueListenable<BrewViewState>? liveState;

  /// Optional ticker-interpolated visual state (arc, liquid, stream, wave).
  final ValueListenable<BrewVisualState>? visuals;

  /// Recorded weight/flow history shown in the graph below the controls.
  final BrewChartData chart;

  /// Optional chart data notifier so graph updates stay isolated inside
  /// [BrewV3ChartCard] instead of rebuilding the whole screen.
  final ValueListenable<BrewChartData>? chartListenable;

  /// Active recipe guidance (current step, cumulative target, temperature,
  /// countdown to the next step). Null when no drip recipe is selected.
  final DripBrewProgress? recipeProgress;

  /// Optional recipe progress notifier so timer/step ticks rebuild only the
  /// recipe panel.
  final ValueListenable<DripBrewProgress?>? recipeProgressListenable;
  final BrewV3Layers layers;

  /// Active background: theme, gallery photo or custom colour. Also decides
  /// the text / graph / control palette (light themes use `#2A1D14`).
  final BrewBackgroundSelection background;
  final VoidCallback? onLampTap;

  /// Opens the Phase 3 Bluetooth device list (the "เชื่อมต่อ" button).
  final VoidCallback? onConnect;

  /// Direct shortcut to the BLE connect page from the searching/disconnected
  /// status subtitle in Bluetooth mode.
  final VoidCallback? onOpenBluetooth;
  final VoidCallback? onToggleMode;
  final VoidCallback? onPrimary;
  final VoidCallback? onReset;

  /// Opens the "โปรไฟล์ดริป" page (also shown as the third control button).
  final VoidCallback? onOpenRecipes;

  /// Opens "โหมดนำดริป" (guided drip mode, no Bluetooth needed).
  final VoidCallback? onOpenGuided;

  /// Toggle for the Thai voice coach (shown under "นำดริป" in Real Scale Mode).
  final bool voiceMuted;
  final VoidCallback? onToggleVoice;

  /// Clears the active recipe from the Brew screen (shown in the recipe panel).
  final VoidCallback? onClearRecipe;
  final VoidCallback? onBackgroundLongPress;
  final bool showModeChip;

  /// Explicit override for realistic Option C studio style; when null it
  /// defaults to true only on [BrewBackgroundSelection.studioBlack].
  final bool? useStudioPhoto;

  /// Callback for the compact "สมจริง" / "ดั้งเดิม" switch inside the scene.
  final VoidCallback? onToggleSceneStyle;

  /// Optional custom dripper / server / shower gear rendered in the scene.
  final BrewGearConfig? gearConfig;

  @override
  Widget build(BuildContext context) {
    final bool effectiveStudioPhoto =
        useStudioPhoto ?? (background == BrewBackgroundSelection.studioBlack);
    final BrewBackgroundSelection effectiveBackground = effectiveStudioPhoto
        ? const BrewBackgroundSelection.custom(BrewV3Colors.bg)
        : background;
    final BrewV3Appearance appearance = BrewV3Appearance.of(effectiveBackground);
    final DripBrewProgress? recipeProgress = this.recipeProgress;
    return Scaffold(
      backgroundColor: effectiveBackground.baseColor,
      body: RawGestureDetector(
        key: const Key('brew-background-gesture'),
        behavior: HitTestBehavior.opaque,
        gestures: <Type, GestureRecognizerFactory>{
          BrewBackgroundLongPressRecognizer:
              GestureRecognizerFactoryWithHandlers<
                BrewBackgroundLongPressRecognizer
              >(
                () => BrewBackgroundLongPressRecognizer(debugOwner: this),
                (BrewBackgroundLongPressRecognizer instance) {
                  instance.onLongPress = onBackgroundLongPress;
                },
              ),
        },
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Positioned.fill(
              child: BrewV3Background(selection: effectiveBackground),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double width = math.min(constraints.maxWidth, 430.0);

                  final Widget content = SizedBox(
                    width: width,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        AspectRatio(
                          key: const Key('brew-scene'),
                          aspectRatio: 360.0 / 450.0,
                          child: BrewV3Scene(
                            state: state,
                            phaseTurns: phaseTurns,
                            liveState: liveState,
                            visuals: visuals,
                            layers: layers,
                            appearance: appearance,
                            onLampTap: onLampTap,
                            onConnect: onConnect,
                            onOpenBluetooth: onOpenBluetooth,
                            onToggleMode: onToggleMode,
                            onOpenGuided: onOpenGuided,
                            voiceMuted: voiceMuted,
                            onToggleVoice: onToggleVoice,
                            showModeChip: showModeChip,
                            useStudioPhoto: effectiveStudioPhoto,
                            onToggleSceneStyle: onToggleSceneStyle,
                            gearConfig: gearConfig,
                          ),
                        ),
                        if (liveState != null)
                          ValueListenableBuilder<BrewViewState>(
                            valueListenable: liveState!,
                            builder:
                                (
                                  BuildContext context,
                                  BrewViewState s,
                                  Widget? child,
                                ) {
                                  final BrewCompactHudState? hud = s.hud;
                                  if (hud == null || !hud.isVisible) {
                                    return const SizedBox.shrink();
                                  }
                                  return _CompactBrewHud(
                                    hud: hud,
                                    appearance: appearance,
                                  );
                                },
                          )
                        else if (state.hud != null && state.hud!.isVisible)
                          _CompactBrewHud(
                            hud: state.hud!,
                            appearance: appearance,
                          ),
                        BrewV3Controls(
                          primaryLabel: state.primaryLabel,
                          onPrimary: onPrimary,
                          onReset: onReset,
                          onOpenRecipes: onOpenRecipes,
                          appearance: appearance,
                        ),
                        if (recipeProgressListenable != null)
                          ValueListenableBuilder<DripBrewProgress?>(
                            valueListenable: recipeProgressListenable!,
                            builder:
                                (
                                  BuildContext context,
                                  DripBrewProgress? progress,
                                  Widget? child,
                                ) {
                                  if (progress == null) {
                                    return const SizedBox.shrink();
                                  }
                                  final BrewViewState currentState =
                                      liveState?.value ?? state;
                                  final bool compact =
                                      currentState.isTargetMode &&
                                      (currentState.hud?.hasMetrics ?? false);
                                  return BrewRecipePanel(
                                    progress: progress,
                                    appearance: appearance,
                                    compact: compact,
                                    onChangeRecipe: onOpenRecipes,
                                    onClearRecipe: onClearRecipe,
                                  );
                                },
                          )
                        else if (recipeProgress != null)
                          BrewRecipePanel(
                            progress: recipeProgress,
                            appearance: appearance,
                            compact:
                                state.isTargetMode &&
                                (state.hud?.hasMetrics ?? false),
                            onChangeRecipe: onOpenRecipes,
                            onClearRecipe: onClearRecipe,
                          ),
                        RepaintBoundary(
                          child: chartListenable != null
                              ? ValueListenableBuilder<BrewChartData>(
                                  valueListenable: chartListenable!,
                                  builder:
                                      (
                                        BuildContext context,
                                        BrewChartData liveChart,
                                        Widget? child,
                                      ) {
                                        return BrewV3ChartCard(
                                          data: liveChart,
                                          demoMode: state.demoMode,
                                          appearance: appearance,
                                        );
                                      },
                                )
                              : BrewV3ChartCard(
                                  data: chart,
                                  demoMode: state.demoMode,
                                  appearance: appearance,
                                ),
                        ),
                      ],
                    ),
                  );

                  // Always scrollable: on large screens the content is
                  // shorter than the viewport so nothing moves, while on
                  // small screens the page scrolls down to the controls/graph
                  // instead of shrinking the scene or overflowing.
                  return SingleChildScrollView(
                    key: const Key('brew-scroll-view'),
                    physics: const ClampingScrollPhysics(),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: content,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Transparent tap hotspot positioned over the searching/disconnected status
/// subtitle so users can jump straight to Bluetooth connection without hunting
/// inside the top-left mode menu.
class _SubtitleBleHotspot extends StatelessWidget {
  const _SubtitleBleHotspot({
    required this.scale,
    required this.state,
    required this.liveState,
    required this.onTap,
  });

  final double scale;
  final BrewViewState state;
  final ValueListenable<BrewViewState>? liveState;
  final VoidCallback onTap;

  Widget _buildFor(BrewViewState s) {
    if (s.demoMode || s.isTargetMode || s.scaleConnected) {
      return const SizedBox.shrink();
    }
    return Positioned(
      left: 60.0 * scale,
      top: 78.0 * scale,
      width: 240.0 * scale,
      height: math.max(44.0, 38.0 * scale),
      child: Semantics(
        button: true,
        label: 'เปิดหน้าเชื่อมต่อตาชั่งบลูทูธ',
        child: GestureDetector(
          key: const Key('brew-ble-subtitle-hotspot'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ValueListenable<BrewViewState>? notifier = liveState;
    if (notifier == null) {
      return _buildFor(state);
    }
    return ValueListenableBuilder<BrewViewState>(
      valueListenable: notifier,
      builder: (BuildContext context, BrewViewState s, Widget? child) =>
          _buildFor(s),
    );
  }
}

/// Compact strip rendered directly above the Start/Stop controls so the user
/// sees the current step, cumulative target, remaining grams and countdown (plus
/// Tare / disconnect / countdown prompts) without scrolling (Round B item 9).
class _CompactBrewHud extends StatelessWidget {
  const _CompactBrewHud({required this.hud, required this.appearance});

  final BrewCompactHudState hud;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    final String? banner = hud.bannerText;
    return Padding(
      key: const Key('brew-compact-hud'),
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (banner != null && banner.isNotEmpty)
            Container(
              key: const Key('brew-hud-banner'),
              width: double.infinity,
              margin: EdgeInsets.only(bottom: hud.hasMetrics ? 5 : 0),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: hud.bannerIsWarning
                    ? BrewV3Colors.overTarget.withValues(alpha: 0.2)
                    : appearance.accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: hud.bannerIsWarning
                      ? BrewV3Colors.overTarget.withValues(alpha: 0.7)
                      : appearance.accent.withValues(alpha: 0.65),
                ),
              ),
              child: Text(
                banner,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BrewV3Typography.sans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: hud.bannerIsWarning
                      ? (appearance.isLight
                            ? const Color(0xFF8C1420)
                            : const Color(0xFFFFA5AC))
                      : appearance.textPrimary,
                ),
              ),
            ),
          if (hud.hasMetrics)
            Container(
              key: const Key('brew-hud-metrics'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: appearance.chartCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: appearance.chartBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      if (hud.stepLabel != null)
                        _HudCell(
                          label: 'ขั้น',
                          value: hud.stepLabel!,
                          valueKey: const Key('brew-hud-step'),
                          appearance: appearance,
                        ),
                      if (hud.targetLabel != null)
                        _HudCell(
                          label: 'เป้าสะสม',
                          value: hud.targetLabel!,
                          valueKey: const Key('brew-hud-target'),
                          appearance: appearance,
                        ),
                      if (hud.tempLabel != null)
                        _HudCell(
                          label: 'อุณหภูมิ',
                          value: hud.tempLabel!,
                          valueKey: const Key('brew-hud-temp'),
                          appearance: appearance,
                        ),
                      if (hud.remainingLabel != null)
                        _HudCell(
                          label: 'เหลือ',
                          value: hud.remainingLabel!,
                          valueKey: const Key('brew-hud-remaining'),
                          appearance: appearance,
                        ),
                      if (hud.countdownLabel != null)
                        _HudCell(
                          label: 'ถัดไป',
                          value: hud.countdownLabel!,
                          valueKey: const Key('brew-hud-countdown'),
                          appearance: appearance,
                        ),
                    ],
                  ),
                  if (hud.actionLabel != null && hud.actionLabel!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      hud.actionLabel!,
                      key: const Key('brew-hud-action'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: BrewV3Typography.sans(
                        fontSize: 11,
                        color: appearance.textSub,
                        height: 1.2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HudCell extends StatelessWidget {
  const _HudCell({
    required this.label,
    required this.value,
    required this.valueKey,
    required this.appearance,
  });

  final String label;
  final String value;
  final Key valueKey;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            style: BrewV3Typography.sans(
              fontSize: 9.5,
              color: appearance.textLabel,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            key: valueKey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BrewV3Typography.sans(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: appearance.textPrimary,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft curling warm coffee steam wisps over the default Studio V60 rim
/// whenever brewing or pouring is active (adds subtle life without clutter).
class _BrewStandardSteamOverlay extends StatelessWidget {
  const _BrewStandardSteamOverlay({
    required this.scale,
    required this.phaseTurns,
    required this.state,
    this.liveState,
    this.visuals,
  });

  final double scale;
  final Animation<double> phaseTurns;
  final BrewViewState state;
  final ValueListenable<BrewViewState>? liveState;
  final ValueListenable<BrewVisualState>? visuals;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          key: const Key('brew-standard-steam-layer'),
          painter: _SteamOverlayPainter(
            center: const Offset(180.0, 152.0),
            spreadWidth: 82.0,
            maxRise: 34.0,
            state: state,
            liveState: liveState,
            visuals: visuals,
            phaseTurns: phaseTurns,
          ),
        ),
      ),
    );
  }
}

/// Renders ANY dripper + server combination (`5 × 5 = 25`) with full real-time
/// brewing animations:
///  * **Clear glass servers** (`standardGlass`, `clearGlass`, matched Switch):
///    backlit amber coffee liquid + waves + impact ripples + meniscus + falling
///    glowing amber teardrops/stream + `100/200/300 g` ticks + dashed green
///    target line + curling coffee steam wisps!
///  * **Opaque ceramic Lampang servers** (matched or mixed):
///    sleek smoked-glass vertical amber volume tube gauge (`100/200/300 g`,
///    rising amber column, falling drip pulse, green target marker) tucked
///    neatly on the left of the carafe + curling warm coffee steam wisps!
///
/// Positioned so the scale OLED readout, live weight gauge, `อัตราส่วน`,
/// `ไหล g/s`, and bottom buttons stay completely clear and unobstructed.
class _BrewSceneGearOverlay extends StatelessWidget {
  const _BrewSceneGearOverlay({
    required this.config,
    required this.scale,
    required this.useStudioPhoto,
    required this.appearance,
    required this.phaseTurns,
    required this.state,
    this.liveState,
    this.visuals,
  });

  final BrewGearConfig config;
  final double scale;
  final bool useStudioPhoto;
  final BrewV3Appearance appearance;
  final Animation<double> phaseTurns;
  final BrewViewState state;
  final ValueListenable<BrewViewState>? liveState;
  final ValueListenable<BrewVisualState>? visuals;

  @override
  Widget build(BuildContext context) {
    final bool isLampangMatched = config.isMatchedLampangPair;
    final bool isClearSwitchMatched = config.isClearSwitchPair;
    final double scalePlatformTop = useStudioPhoto ? 381.0 : 374.0;

    // 1. Matched Clear Glass Switch studio photo (paper filter + coffee grounds
    //    baked into brew_studio_clear_switch.jpg) + full live amber liquid,
    //    ripples, stream from beneath the silicone Switch collar, left-side
    //    volume ticks, target line & curling steam wisps.
    if (isClearSwitchMatched && useStudioPhoto) {
      final ServerLiquidProfile profile =
          ServerLiquidProfile.clearSwitchStudio();
      return IgnorePointer(
        child: Stack(
          key: const Key('brew-scene-gear-overlay'),
          fit: StackFit.expand,
          children: <Widget>[
            const SizedBox.shrink(key: Key('brew-scene-clear-glass-set')),
            RepaintBoundary(
              child: CustomPaint(
                key: const Key('brew-scene-clear-liquid-layer'),
                painter: _StudioLiquidLayerPainter(
                  profile: profile,
                  state: state,
                  liveState: liveState,
                  visuals: visuals,
                  phaseTurns: phaseTurns,
                  appearance: appearance,
                  paintLiquid: true,
                  paintStream: true,
                  paintMarkings: true,
                ),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                key: const Key('brew-scene-steam-layer'),
                painter: _SteamOverlayPainter(
                  center: const Offset(180.0, 149.0),
                  spreadWidth: 84.0,
                  maxRise: 34.0,
                  state: state,
                  liveState: liveState,
                  visuals: visuals,
                  phaseTurns: phaseTurns,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // 2. Matched Lampang Rooster studio photo (white / cream / black).
    //    Full-bleed real studio photograph + curling steam wisps + sleek
    //    vertical amber volume tube gauge (`100/200/300 g`) on the left.
    if (isLampangMatched && useStudioPhoto) {
      final double steamY = switch (config.activeDripper) {
        DripperOption.lampangBlack => 166.0,
        _ => 146.0,
      };
      return IgnorePointer(
        child: Stack(
          key: const Key('brew-scene-gear-overlay'),
          fit: StackFit.expand,
          children: <Widget>[
            const SizedBox.shrink(key: Key('brew-scene-lampang-assembled')),
            RepaintBoundary(
              child: CustomPaint(
                key: const Key('brew-scene-ceramic-gauge-layer'),
                painter: _CeramicGaugeOverlayPainter(
                  rect: const Rect.fromLTWH(98.0, 266.0, 9.0, 94.0),
                  state: state,
                  liveState: liveState,
                  visuals: visuals,
                  phaseTurns: phaseTurns,
                  appearance: appearance,
                ),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                key: const Key('brew-scene-steam-layer'),
                painter: _SteamOverlayPainter(
                  center: Offset(180.0, steamY),
                  spreadWidth: 88.0,
                  maxRise: 36.0,
                  state: state,
                  liveState: liveState,
                  visuals: visuals,
                  phaseTurns: phaseTurns,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // 3. Mixed combinations (AND matched non-standard sets in classic vector
    //    mode): compose crisp server cutout + walnut collar (when dripper is
    //    Lampang) + crisp dripper cutout, WITH full live coffee liquid/stream
    //    for glass servers OR vertical amber volume tube for ceramic servers,
    //    plus curling steam wisps!
    final DripperOption dripper = config.activeDripper;
    final ServerOption server = config.activeServer;
    final double cx = 180.0;

    // Exact cutout aspect-ratio geometry in 360x450 logical coordinates.
    final Rect serverRect = switch (server) {
      ServerOption.clearGlass => Rect.fromLTWH(
        cx - 50.0,
        scalePlatformTop - 101.0,
        126.0,
        102.0,
      ),
      ServerOption.standardGlass => Rect.fromLTWH(
        cx - 56.0,
        scalePlatformTop - 112.0,
        134.0,
        116.0,
      ),
      ServerOption.lampangWhite ||
      ServerOption.lampangCream ||
      ServerOption.lampangBlack => Rect.fromLTWH(
        cx - 58.0,
        scalePlatformTop - 116.0,
        138.0,
        120.0,
      ),
    };

    // Approximate horizontal center of the server mouth (slightly left of
    // cutout bbox center because handles extend to the right!).
    final double mouthCenterX = switch (server) {
      ServerOption.clearGlass => serverRect.left + serverRect.width * 0.395,
      ServerOption.standardGlass => serverRect.left + serverRect.width * 0.40,
      ServerOption.lampangWhite => serverRect.left + serverRect.width * 0.40,
      ServerOption.lampangCream => serverRect.left + serverRect.width * 0.41,
      ServerOption.lampangBlack => serverRect.left + serverRect.width * 0.41,
    };
    final double serverMouthY = switch (server) {
      ServerOption.clearGlass => serverRect.top + serverRect.height * 0.13,
      ServerOption.standardGlass => serverRect.top + serverRect.height * 0.12,
      ServerOption.lampangWhite ||
      ServerOption.lampangCream ||
      ServerOption.lampangBlack => serverRect.top + serverRect.height * 0.12,
    };

    // Walnut collar ring sits directly across the server mouth for Lampang cones.
    final bool needsCollar = dripper.needsWalnutCollar;
    final Rect collarRect = Rect.fromCenter(
      center: Offset(mouthCenterX, serverMouthY - 1.0),
      width: 112.0,
      height: 27.0,
    );

    // Dripper cutout positioned neatly right above the server mouth / collar.
    final Rect dripperRect = switch (dripper) {
      DripperOption.clearSwitch => Rect.fromLTWH(
        mouthCenterX - 54.0,
        serverMouthY - 107.0,
        108.0,
        126.0,
      ),
      DripperOption.standardV60 => Rect.fromLTWH(
        mouthCenterX - 54.0,
        serverMouthY - 88.0,
        108.0,
        96.0,
      ),
      DripperOption.lampangWhite ||
      DripperOption.lampangCream ||
      DripperOption.lampangBlack => Rect.fromLTWH(
        mouthCenterX - 56.0,
        serverMouthY - 78.0,
        126.0,
        82.0,
      ),
    };

    final double spoutY = switch (dripper) {
      DripperOption.clearSwitch => dripperRect.bottom - 1.5,
      DripperOption.standardV60 => dripperRect.bottom - 2.0,
      _ => serverMouthY + 6.0,
    };

    final ServerLiquidProfile? glassProfile = server == ServerOption.clearGlass
        ? ServerLiquidProfile.clearGlassCutout(
            serverRect,
            spoutX: mouthCenterX,
            spoutY: math.min(spoutY, serverMouthY + 18.0),
          )
        : (server == ServerOption.standardGlass
              ? ServerLiquidProfile.standardGlassCutout(
                  serverRect,
                  spoutX: mouthCenterX,
                  spoutY: math.min(spoutY, serverMouthY + 16.0),
                )
              : null);

    // Key marker so tests can confirm active gear edition in classic/mixed mode.
    final Key editionMarkerKey = config.activeDripper.isLampang
        ? const Key('brew-scene-lampang-assembled')
        : (config.activeDripper == DripperOption.clearSwitch
              ? const Key('brew-scene-clear-glass-set')
              : const Key('brew-scene-mixed-set'));

    return IgnorePointer(
      child: Stack(
        key: const Key('brew-scene-gear-overlay'),
        fit: StackFit.expand,
        children: <Widget>[
          SizedBox.shrink(key: editionMarkerKey),
          // Soft ambient shadow grounding the server on the scale platform.
          Positioned(
            left: (mouthCenterX - 54.0) * scale,
            top: (scalePlatformTop - 7.0) * scale,
            width: 108.0 * scale,
            height: 12.0 * scale,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: 0.72,
                  colors: <Color>[Color(0x99000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
          // For transparent glass servers: paint glowing amber coffee LIQUID
          // BEHIND the transparent cutout so highlights/markings sit on top!
          if (glassProfile != null)
            RepaintBoundary(
              child: CustomPaint(
                key: const Key('brew-scene-clear-liquid-layer'),
                painter: _StudioLiquidLayerPainter(
                  profile: glassProfile,
                  state: state,
                  liveState: liveState,
                  visuals: visuals,
                  phaseTurns: phaseTurns,
                  appearance: appearance,
                  paintLiquid: true,
                  paintStream: false,
                  paintMarkings: false,
                ),
              ),
            ),
          // Server cutout photograph.
          Positioned(
            left: serverRect.left * scale,
            top: serverRect.top * scale,
            width: serverRect.width * scale,
            height: serverRect.height * scale,
            child: Image.asset(
              server.cutoutAsset,
              key: const Key('brew-scene-server-image'),
              fit: BoxFit.fill,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          // Falling amber stream, ripples, ticks & green target line ON glass.
          if (glassProfile != null)
            RepaintBoundary(
              child: CustomPaint(
                key: const Key('brew-scene-glass-stream-layer'),
                painter: _StudioLiquidLayerPainter(
                  profile: glassProfile,
                  state: state,
                  liveState: liveState,
                  visuals: visuals,
                  phaseTurns: phaseTurns,
                  appearance: appearance,
                  paintLiquid: false,
                  paintStream: true,
                  paintMarkings: true,
                ),
              ),
            )
          else
            // Opaque ceramic server: sleek left-side vertical amber tube gauge.
            RepaintBoundary(
              child: CustomPaint(
                key: const Key('brew-scene-ceramic-gauge-layer'),
                painter: _CeramicGaugeOverlayPainter(
                  rect: const Rect.fromLTWH(94.0, 266.0, 9.0, 94.0),
                  state: state,
                  liveState: liveState,
                  visuals: visuals,
                  phaseTurns: phaseTurns,
                  appearance: appearance,
                ),
              ),
            ),
          // Spotless standalone dark-walnut collar ring under Lampang cones.
          if (needsCollar)
            Positioned(
              left: collarRect.left * scale,
              top: collarRect.top * scale,
              width: collarRect.width * scale,
              height: collarRect.height * scale,
              child: Image.asset(
                kWalnutCollarAsset,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          // Chosen dripper cutout seated snugly on top.
          Positioned(
            left: dripperRect.left * scale,
            top: dripperRect.top * scale,
            width: dripperRect.width * scale,
            height: dripperRect.height * scale,
            child: Image.asset(
              dripper.sideAsset,
              key: const Key('brew-scene-dripper-image'),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          // Curling warm coffee steam wisps rising above every dripper rim!
          RepaintBoundary(
            child: CustomPaint(
              key: const Key('brew-scene-steam-layer'),
              painter: _SteamOverlayPainter(
                center: Offset(mouthCenterX, dripperRect.top + 8.0),
                spreadWidth: 78.0,
                maxRise: 34.0,
                state: state,
                liveState: liveState,
                visuals: visuals,
                phaseTurns: phaseTurns,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudioLiquidLayerPainter extends CustomPainter {
  _StudioLiquidLayerPainter({
    required this.profile,
    required this.state,
    required this.liveState,
    required this.visuals,
    required this.phaseTurns,
    required this.appearance,
    required this.paintLiquid,
    required this.paintStream,
    required this.paintMarkings,
  }) : super(
         repaint: Listenable.merge(<Listenable>[
           phaseTurns,
           ?liveState,
           ?visuals,
         ]),
       );

  final ServerLiquidProfile profile;
  final BrewViewState state;
  final ValueListenable<BrewViewState>? liveState;
  final ValueListenable<BrewVisualState>? visuals;
  final Animation<double> phaseTurns;
  final BrewV3Appearance appearance;
  final bool paintLiquid;
  final bool paintStream;
  final bool paintMarkings;

  @override
  void paint(Canvas canvas, Size size) {
    final BrewViewState s = liveState?.value ?? state;
    final BrewVisualState v =
        visuals?.value ??
        BrewVisualState.fromState(s, wavePhase: phaseTurns.value);
    final double phaseRad =
        (visuals != null ? visuals!.value.wavePhase : phaseTurns.value) *
        2.0 *
        math.pi;

    canvas.save();
    canvas.scale(size.width / 360.0, size.height / 450.0);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 360, 450));

    if (paintLiquid && paintStream) {
      StudioOverlayPainter.paintMovingLiquid(
        canvas,
        visual: v,
        phaseRad: phaseRad,
        profile: profile,
      );
    } else if (paintLiquid) {
      StudioOverlayPainter.paintLiquidOnly(
        canvas,
        visual: v,
        phaseRad: phaseRad,
        profile: profile,
      );
    } else if (paintStream) {
      StudioOverlayPainter.paintStreamOnly(
        canvas,
        visual: v,
        phaseRad: phaseRad,
        profile: profile,
      );
    }
    if (paintMarkings) {
      StudioOverlayPainter.paintStaticFront(
        canvas,
        state: s,
        appearance: appearance,
        profile: profile,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StudioLiquidLayerPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.liveState != liveState ||
      oldDelegate.visuals != visuals ||
      oldDelegate.phaseTurns != phaseTurns ||
      oldDelegate.appearance != appearance ||
      oldDelegate.paintLiquid != paintLiquid ||
      oldDelegate.paintStream != paintStream ||
      oldDelegate.paintMarkings != paintMarkings;
}

class _CeramicGaugeOverlayPainter extends CustomPainter {
  _CeramicGaugeOverlayPainter({
    required this.rect,
    required this.state,
    required this.liveState,
    required this.visuals,
    required this.phaseTurns,
    required this.appearance,
  }) : super(
         repaint: Listenable.merge(<Listenable>[
           phaseTurns,
           ?liveState,
           ?visuals,
         ]),
       );

  final Rect rect;
  final BrewViewState state;
  final ValueListenable<BrewViewState>? liveState;
  final ValueListenable<BrewVisualState>? visuals;
  final Animation<double> phaseTurns;
  final BrewV3Appearance appearance;

  @override
  void paint(Canvas canvas, Size size) {
    final BrewViewState s = liveState?.value ?? state;
    final BrewVisualState v =
        visuals?.value ??
        BrewVisualState.fromState(s, wavePhase: phaseTurns.value);
    final double phaseRad =
        (visuals != null ? visuals!.value.wavePhase : phaseTurns.value) *
        2.0 *
        math.pi;

    canvas.save();
    canvas.scale(size.width / 360.0, size.height / 450.0);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 360, 450));
    StudioOverlayPainter.paintCeramicLevelGauge(
      canvas,
      state: s,
      visual: v,
      phaseRad: phaseRad,
      appearance: appearance,
      rect: rect,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CeramicGaugeOverlayPainter oldDelegate) =>
      oldDelegate.rect != rect ||
      oldDelegate.state != state ||
      oldDelegate.liveState != liveState ||
      oldDelegate.visuals != visuals ||
      oldDelegate.phaseTurns != phaseTurns ||
      oldDelegate.appearance != appearance;
}

class _SteamOverlayPainter extends CustomPainter {
  _SteamOverlayPainter({
    required this.center,
    required this.spreadWidth,
    required this.maxRise,
    required this.state,
    required this.liveState,
    required this.visuals,
    required this.phaseTurns,
  }) : super(
         repaint: Listenable.merge(<Listenable>[
           phaseTurns,
           ?liveState,
           ?visuals,
         ]),
       );

  final Offset center;
  final double spreadWidth;
  final double maxRise;
  final BrewViewState state;
  final ValueListenable<BrewViewState>? liveState;
  final ValueListenable<BrewVisualState>? visuals;
  final Animation<double> phaseTurns;

  @override
  void paint(Canvas canvas, Size size) {
    final BrewViewState s = liveState?.value ?? state;
    final BrewVisualState v =
        visuals?.value ??
        BrewVisualState.fromState(s, wavePhase: phaseTurns.value);
    final double intensity = v.isPouring
        ? 1.0
        : (s.isBrewing ? 0.68 : (v.hasLiquid ? 0.35 : 0.0));
    if (intensity <= 0.02) {
      return;
    }
    final double phaseRad =
        (visuals != null ? visuals!.value.wavePhase : phaseTurns.value) *
        2.0 *
        math.pi;

    canvas.save();
    canvas.scale(size.width / 360.0, size.height / 450.0);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 360, 450));
    StudioOverlayPainter.paintSteamWisps(
      canvas,
      center: center,
      spreadWidth: spreadWidth,
      maxRise: maxRise,
      phaseRad: phaseRad,
      intensity: intensity,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SteamOverlayPainter oldDelegate) =>
      oldDelegate.center != center ||
      oldDelegate.state != state ||
      oldDelegate.liveState != liveState ||
      oldDelegate.visuals != visuals ||
      oldDelegate.phaseTurns != phaseTurns;
}
