import 'package:material_ui/material_ui.dart';

/// Prototype-only constants from `docs/ui_v3/dropa_brew_ui_v3.html`:
/// dose 16 g and the 300 g ceiling used by the prototype's gauge/liquid maths.
/// The specification states these are mock values only; once a Brewing Engine
/// exists the real values must come from it (Real Scale Mode currently shows
/// placeholders instead of these).
const double kBrewV3PrototypeDoseGrams = 16.0;
const double kBrewV3PrototypeMaxGrams = 300.0;

/// Text used while Real Scale Mode has no verified data source.
const String kBrewV3OfflineText = 'รอเชื่อมต่อตาชั่ง';

/// Placeholder shown in place of the weight while the scale is connected but
/// no valid `FFB2` frame has been decoded yet.
const String kBrewV3WaitingDecodeText = 'รอถอดรหัสข้อมูล';

/// Top-left connection status pill shown in Real Scale Mode (Round A item 6).
enum BrewConnectionBadgeStatus {
  /// No active scale connection and not currently searching.
  disconnected,

  /// Scanning, requesting permission, connecting or auto-reconnecting.
  searching,

  /// Actively connected to the scale.
  connected,
}

/// Compact step-by-step readout displayed on the main Brew screen without
/// scrolling (Round B item 9 & One-Screen Mode).
@immutable
class BrewCompactHudState {
  const BrewCompactHudState({
    this.stepLabel,
    this.targetLabel,
    this.remainingLabel,
    this.countdownLabel,
    this.actionLabel,
    this.tempLabel,
    this.bannerText,
    this.bannerIsWarning = false,
  });

  final String? stepLabel;
  final String? targetLabel;
  final String? remainingLabel;
  final String? countdownLabel;

  /// Short step instruction & water temperature shown without scrolling.
  final String? actionLabel;
  final String? tempLabel;

  /// Optional centered prompt banner (e.g. countdown `3`, "กด Tare ที่ตาชั่ง",
  /// "พร้อมริน — เริ่มรินเพื่อจับเวลา", or "ตาชั่งหลุด — เวลาเดินต่อ").
  final String? bannerText;
  final bool bannerIsWarning;

  bool get hasMetrics =>
      stepLabel != null ||
      targetLabel != null ||
      remainingLabel != null ||
      countdownLabel != null ||
      tempLabel != null;

  bool get isVisible =>
      hasMetrics ||
      (actionLabel != null && actionLabel!.isNotEmpty) ||
      (bannerText != null && bannerText!.isNotEmpty);
}

/// Primary button labels: starts/stops the brew timer (replaces Play/Pause).
const String kBrewV3StartLabel = 'Start';
const String kBrewV3StopLabel = 'Stop';

/// Immutable presentation state of the v3 Brew screen.
///
/// The screen is a pure function of this state, so the Demo Mode simulation
/// ([DemoBrewController]), the future real BLE/engine integration and the
/// render harness all feed the same presentation model.
@immutable
class BrewViewState {
  const BrewViewState({
    required this.demoMode,
    required this.lightOn,
    required this.weightGrams,
    required this.elapsed,
    required this.flowGramsPerSecond,
    required this.targetGrams,
    required this.doseGrams,
    required this.isBrewing,
    required this.primaryLabel,
    required this.canReset,
    this.scaleConnected = false,
    this.scaleStatusText,
    this.connectionStatus = BrewConnectionBadgeStatus.disconnected,
    this.hud,
    this.isTargetMode = false,
    this.isNoScale = false,
    this.targetBadgeText,
    this.rightSlotLabel,
    this.rightSlotValue,
    this.targetRatioText,
    this.targetSubtitleText,
    this.noScaleHeadlineOverride,
    this.modeBadgeLabel,
    this.modeBadgeDotColor,
  });

  /// Real Scale Mode without a connected scale / brewing engine: every live
  /// measurement is null so the UI shows honest placeholders.
  ///
  /// [plannedDoseGrams] / [plannedTargetGrams] are recipe plan values chosen on
  /// the "โปรไฟล์ดริป" page (not measurements): they only fill the dose/target
  /// readouts and target lines while weight, flow and elapsed stay null.
  ///
  /// [scaleConnected] / [scaleStatusText] reflect the app-level BLE session:
  /// when connected the status line names the real device and the weight
  /// placeholder becomes [kBrewV3WaitingDecodeText] until the first valid
  /// decoded frame arrives.
  factory BrewViewState.realOffline({
    required bool lightOn,
    double? plannedDoseGrams,
    double? plannedTargetGrams,
    bool scaleConnected = false,
    String? scaleStatusText,
    BrewConnectionBadgeStatus? connectionStatus,
  }) {
    return BrewViewState.realLive(
      lightOn: lightOn,
      plannedDoseGrams: plannedDoseGrams,
      plannedTargetGrams: plannedTargetGrams,
      scaleConnected: scaleConnected,
      scaleStatusText: scaleStatusText,
      connectionStatus: connectionStatus,
    );
  }

  /// Real Scale Mode fed by real decoded `FFB2` measurements from the scale.
  ///
  /// [weightGrams], [flowGramsPerSecond] and [elapsed] are null until the
  /// controller has a valid decoded reading; [plannedDoseGrams] /
  /// [plannedTargetGrams] stay recipe plan values (never measurements) used
  /// for the dose/target readouts and the ratio denominator.
  factory BrewViewState.realLive({
    required bool lightOn,
    double? weightGrams,
    Duration? elapsed,
    double? flowGramsPerSecond,
    double? plannedDoseGrams,
    double? plannedTargetGrams,
    bool isBrewing = false,
    String primaryLabel = kBrewV3StartLabel,
    bool canReset = false,
    bool scaleConnected = false,
    String? scaleStatusText,
    BrewConnectionBadgeStatus? connectionStatus,
    BrewCompactHudState? hud,
  }) {
    return BrewViewState(
      demoMode: false,
      lightOn: lightOn,
      weightGrams: weightGrams,
      elapsed: elapsed,
      flowGramsPerSecond: flowGramsPerSecond,
      targetGrams: plannedTargetGrams,
      doseGrams: plannedDoseGrams,
      isBrewing: isBrewing,
      primaryLabel: primaryLabel,
      canReset: canReset,
      scaleConnected: scaleConnected,
      scaleStatusText: scaleStatusText,
      connectionStatus:
          connectionStatus ??
          (scaleConnected
              ? BrewConnectionBadgeStatus.connected
              : BrewConnectionBadgeStatus.disconnected),
      hud: hud,
    );
  }

  /// True only for the clearly-labelled Demo / Preview mode.
  final bool demoMode;
  final bool lightOn;

  /// Null when no trustworthy live value exists (offline or no valid decoded
  /// frame in the current session).
  final double? weightGrams;
  final Duration? elapsed;
  final double? flowGramsPerSecond;
  final double? targetGrams;
  final double? doseGrams;

  final bool isBrewing;

  /// Label of the primary action button: "Start" while idle/paused/completed,
  /// "Stop" while brewing (replaces the reference's Play/Pause wording).
  final String primaryLabel;
  final bool canReset;

  /// Real Scale Mode: true only while the BLE controller reports a live
  /// connection to the scale. Never true in Demo Mode.
  final bool scaleConnected;

  /// Real Scale Mode status line from the BLE session, e.g.
  /// `เชื่อมต่อแล้ว · MY_SCALE`. Null while no device is selected.
  final String? scaleStatusText;

  /// High-level status for the top-left connection pill.
  final BrewConnectionBadgeStatus connectionStatus;

  /// Compact HUD shown on the main screen without scrolling (Round B item 9).
  final BrewCompactHudState? hud;

  /// True for "ตาชั่งธรรมดา" / "ไม่มีตาชั่ง" modes: the headline number is a
  /// paced **target** (colored differently from real scale weight) and never
  /// a measured weight.
  final bool isTargetMode;

  /// True for "ไม่มีตาชั่ง" mode (shows spoon/mark units + "ค่าประมาณ").
  final bool isNoScale;

  /// Optional label painted above the headline in target mode (e.g. `"เป้า"`).
  final String? targetBadgeText;

  /// Custom right-hand slot label/value (e.g. `"ความเร็วแนะนำ"` / `"3.5 g/s"`).
  final String? rightSlotLabel;
  final String? rightSlotValue;

  /// Optional recipe ratio readout when running in target mode.
  final String? targetRatioText;

  /// Optional subtitle line override for target mode.
  final String? targetSubtitleText;

  /// Optional headline string override for no-scale mode (e.g. `"≈ 2.4 ขีด"`).
  final String? noScaleHeadlineOverride;

  /// Optional top-left mode pill label & dot color (overrides BLE badge text
  /// in plain-scale / no-scale modes).
  final String? modeBadgeLabel;
  final Color? modeBadgeDotColor;

  double get clampedWeight =>
      (weightGrams ?? 0).clamp(0.0, kBrewV3PrototypeMaxGrams).toDouble();

  /// Gauge fill relative to target, as in the reference: `f = min(1, w/target)`.
  double get arcFraction {
    final double? w = weightGrams;
    final double? t = targetGrams;
    if (w == null || t == null || t <= 0) {
      return 0;
    }
    return (w / t).clamp(0.0, 1.0);
  }

  /// The reference hides the active arc when `f <= 0.003`.
  bool get showArc =>
      weightGrams != null && targetGrams != null && arcFraction > 0.003;

  /// Over-target colour rule from the reference: `w > target + 5 g`.
  bool get isOverTarget {
    final double? w = weightGrams;
    final double? t = targetGrams;
    return w != null && t != null && w > t + 5.0;
  }

  /// Liquid surface in device-local coordinates, from the reference:
  /// `y = 325 - w/300*115` (a visual approximation, clamped to 0..300 g).
  double get liquidY =>
      325.0 - clampedWeight / kBrewV3PrototypeMaxGrams * 115.0;

  bool get showTargetLine => targetGrams != null && targetGrams! > 0;

  /// Stream/wave motion is on while brewing and weight is below the ceiling
  /// (`on = playing && w < 300` in the reference).
  bool get isPouring =>
      isBrewing &&
      weightGrams != null &&
      weightGrams! < kBrewV3PrototypeMaxGrams;

  /// Big weight readout: the reference default is `0.0` when nothing is known.
  String get weightText =>
      weightGrams != null ? weightGrams!.toStringAsFixed(1) : '0.0';

  /// Scale display readout; honest placeholder when no weight exists or when
  /// in "ไม่มีตาชั่ง" mode (no physical digital scale).
  String get displayText {
    if (isNoScale) {
      return '--';
    }
    return weightGrams != null ? weightGrams!.toStringAsFixed(1) : '--.-';
  }

  String get targetText {
    final double? t = targetGrams;
    if (t == null) {
      return '--';
    }
    return (t - t.round()).abs() < 0.05
        ? t.round().toString()
        : t.toStringAsFixed(1);
  }

  String get timeText {
    final Duration? e = elapsed;
    if (e == null) {
      return '00:00';
    }
    final String minutes = e.inMinutes.toString().padLeft(2, '0');
    final String seconds = (e.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Real Scale Mode is connected without a valid `FFB2` frame decoded yet,
  /// so the headline becomes a plain status message instead of "0.0".
  bool get showsDecodePlaceholder =>
      !demoMode && scaleConnected && weightGrams == null;

  /// Headline text painted in place of the big weight number. Offline Real
  /// Scale Mode keeps the reference placeholder (`0.0`); once connected it
  /// reads [kBrewV3WaitingDecodeText] instead of pretending the weight is 0.
  String get weightHeadlineText {
    final String? override = noScaleHeadlineOverride;
    if (override != null && override.isNotEmpty) {
      return override;
    }
    return showsDecodePlaceholder ? kBrewV3WaitingDecodeText : weightText;
  }

  /// Second line under the big number: `g จาก 250 g · 00:00` (or `g · 00:00`
  /// when brewing manually without a selected profile). While no live values
  /// exist it shows the real BLE session status (e.g.
  /// `เชื่อมต่อแล้ว · MY_SCALE`) or [kBrewV3OfflineText] when disconnected.
  String get subtitle {
    final String? override = targetSubtitleText;
    if (override != null && override.isNotEmpty) {
      return override;
    }
    if (weightGrams == null || elapsed == null) {
      final String? status = scaleStatusText;
      if (!demoMode && status != null && status.isNotEmpty) {
        return status;
      }
      return kBrewV3OfflineText;
    }
    if (targetGrams == null) {
      return 'g · $timeText';
    }
    return 'g จาก $targetText g · $timeText';
  }

  /// Ratio readout, reference: `1:+(w/dose).toFixed(1)`.
  String get ratioText {
    final String? targetRatio = targetRatioText;
    if (targetRatio != null && targetRatio.isNotEmpty) {
      return targetRatio;
    }
    final double? w = weightGrams;
    final double? d = doseGrams;
    if (w == null || d == null || d <= 0) {
      return '--';
    }
    return '1:${(w / d).toStringAsFixed(1)}';
  }

  String get flowText {
    final String? override = rightSlotValue;
    if (override != null && override.isNotEmpty) {
      return override;
    }
    return flowGramsPerSecond != null
        ? flowGramsPerSecond!.toStringAsFixed(1)
        : '--';
  }

  String get rightLabel => rightSlotLabel ?? 'ไหล g/s';
}

/// Interpolated visual-only state for the gauge arc, liquid level, stream and
/// wave phase. Numeric text still comes from the latest decoded packet
/// ([BrewViewState]); only the vector animation smoothly chases these targets.
@immutable
class BrewVisualState {
  static const BrewVisualState initial = BrewVisualState(
    showArc: false,
    arcFraction: 0,
    isOverTarget: false,
    hasLiquid: false,
    liquidY: 325.0,
    isPouring: false,
    wavePhase: 0,
    flowGramsPerSecond: 0,
  );

  /// Target pose directly from a presentation state (no interpolation).
  ///
  /// Real Scale Mode also drives the coffee drip/stream directly from the live
  /// decoded flow ([realPouring] / [flowGramsPerSecond]).
  factory BrewVisualState.fromState(
    BrewViewState state, {
    bool realPouring = false,
    double wavePhase = 0,
  }) {
    final double flow = (state.flowGramsPerSecond ?? 0.0).clamp(0.0, 20.0);
    return BrewVisualState(
      showArc: state.showArc,
      arcFraction: state.arcFraction,
      isOverTarget: state.isOverTarget,
      hasLiquid: state.weightGrams != null,
      liquidY: state.liquidY,
      isPouring: state.isPouring || realPouring,
      wavePhase: wavePhase,
      flowGramsPerSecond: flow,
    );
  }

  const BrewVisualState({
    required this.showArc,
    required this.arcFraction,
    required this.isOverTarget,
    required this.hasLiquid,
    required this.liquidY,
    required this.isPouring,
    required this.wavePhase,
    this.flowGramsPerSecond = 0.0,
  });

  final bool showArc;
  final double arcFraction;
  final bool isOverTarget;
  final bool hasLiquid;
  final double liquidY;
  final bool isPouring;

  /// Stream/wave animation position in turns (0..1); one turn = 2π radians
  /// (the reference phase speed of 3 rad/s).
  final double wavePhase;

  /// Smoothed flow rate (g/s) driving drip cadence, drop size, stream width
  /// and surface ripple strength.
  final double flowGramsPerSecond;

  BrewVisualState copyWith({double? wavePhase, double? flowGramsPerSecond}) {
    return BrewVisualState(
      showArc: showArc,
      arcFraction: arcFraction,
      isOverTarget: isOverTarget,
      hasLiquid: hasLiquid,
      liquidY: liquidY,
      isPouring: isPouring,
      wavePhase: wavePhase ?? this.wavePhase,
      flowGramsPerSecond: flowGramsPerSecond ?? this.flowGramsPerSecond,
    );
  }
}
