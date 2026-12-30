import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:material_ui/material_ui.dart';

import '../ble/ble_connect_controller.dart';
import '../ble/ble_device_store.dart';
import '../ble/ble_export.dart';
import '../ble/ble_gateway.dart';
import '../ble/ble_models.dart';
import '../ble/scale_packet.dart';
import '../ble/universal_ble_gateway.dart';
import '../brew/brew_history_store.dart';
import '../brew/brew_voice_coach.dart';
import '../brew/real_brew_engine.dart';
import '../brew/scale_mode.dart';
import '../guided/guided_brew_engine.dart';
import '../guided/guided_log.dart';
import '../gear/dripper_shower_models.dart';
import '../gear/dripper_shower_store.dart';
import '../guided/guided_services.dart';
import '../journal/brew_journal_models.dart';
import '../models/brew_status.dart';
import '../recipes/custom_profile_store.dart';
import '../recipes/drip_recipe.dart';
import '../state/demo_brew_controller.dart';
import '../updates/update_controller.dart';
import 'ble_connect_page.dart';
import 'brew_share_card_page.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_background_sheet.dart';
import 'brew_v3_background_store.dart';
import 'brew_v3_chart.dart';
import 'brew_v3_state.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';
import 'brew_v3_view.dart';
import 'drip_profiles_page.dart';
import 'dripper_shower_customizer_page.dart';
import 'guided_logbook_page.dart';
import 'scale_mode_pages.dart';

/// Connected v3 Brew screen.
///
/// Real Scale Mode is the default and honest. Until a scale is connected and
/// the first valid `FFB0/FFB2` frame is decoded, [BrewViewState.realOffline]
/// shows placeholders and the Start/Reset controls are disabled. Once valid
/// frames arrive, the screen shows the real decoded weight, flow, ratio,
/// elapsed time and graph samples from the app-level [BleConnectController]
/// (real data only, completely separate from Demo Mode). Tapping the mode chip
/// switches to the clearly labelled Demo Mode, whose values come from the
/// existing, unmodified [DemoBrewController] (simulated data only).
///
/// Interactions required by the v3 specification and `docs/DROPA_THEMES.md`:
///  * tap the lamp (>= 48dp target) toggles the light; state is persisted;
///  * holding the background anywhere for 600 ms (moving more than 12 px
///    cancels) opens the "เลือกพื้นหลัง" bottom sheet with a 5×2 grid of the
///    10 painted themes, "รูปจากคลัง" (gallery photo, BoxFit.cover + 55%
///    black shade), "สีเอง" (custom colour; `0.3R+0.59G+0.11B > 140` switches
///    to dark `#2A1D14` text) and a close button;
///  * the chosen background and lamp state are restored on the next launch;
///  * buttons, lamp and graph gestures work as before; the old "พื้นดำ"
///    button is replaced by the "สตูดิโอดำ" theme;
///  * the "เชื่อมต่อ" button (Real Scale Mode, top-left) opens the Phase 3
///    Bluetooth diagnostics page. The BLE controller lives at app level (one
///    instance, owned by `DropaApp` in production or by this screen's state
///    when it is the root widget), so leaving the connect page keeps the
///    connection alive; only an explicit user disconnect ends it. While
///    connected, Real Scale Mode shows `เชื่อมต่อแล้ว · <device>` and
///    `รอถอดรหัสข้อมูล` until the first valid `FFB2` frame is decoded; after
///    that it shows the real decoded weight/flow/ratio/elapsed and graph.
///    Nothing is written to the scale (the BLE boundary has no write API).
///  * the "โปรไฟล์ดริป" button opens the recipe page; choosing a recipe sets
///    the dose, target water weight and pour steps for the brew. While the Demo
///    timer runs, the recipe panel shows the current step, cumulative target,
///    temperature and countdown to the next step, and the graph draws the step
///    target lines. Recipe guidance still sends no write command to the scale.
class BrewV3Screen extends StatefulWidget {
  const BrewV3Screen({
    super.key,
    this.backgroundStore,
    this.sceneStyleStore,
    this.bleController,
    this.bleGateway,
    this.bleExportStore,
    this.bleRememberedDeviceStore,
    this.bleReconnectDelays = kBleDefaultReconnectDelays,
    this.recipeBook,
    this.recipeLoader,
    this.customProfileStore,
    this.brewHistoryStore,
    this.voiceSpeaker,
    this.brewClock,
    this.scaleModeStore,
    this.initialScaleMode,
    this.onScaleModeChanged,
    this.guidedStore,
    this.guidedServices,
    this.guidedClock,
    this.updateController,
    this.gearStore,
    this.onBackgroundChanged,
    this.demoMode = false,
  });

  /// Injectable scale-mode persistence and initial mode override for tests.
  final ScaleModeStore? scaleModeStore;
  final ScaleMode? initialScaleMode;
  final ValueChanged<ScaleMode>? onScaleModeChanged;

  /// Injectable persistence boundary; defaults to the on-device store.
  final BrewBackgroundStore? backgroundStore;

  /// Optional persistence for the "สมจริง" / "ดั้งเดิม" brew scene toggle.
  final BrewSceneStyleStore? sceneStyleStore;

  /// App-level BLE session controller (owned by `DropaApp`). When provided the
  /// screen uses it and never disposes it, so the connection survives leaving
  /// the connect page. When null (tests / standalone root) the screen creates
  /// one controller for its own lifetime and disposes it with the screen.
  final BleConnectController? bleController;

  /// Injectable BLE boundary for tests; defaults to the universal_ble gateway.
  /// Ignored when [bleController] is provided.
  final BleGateway? bleGateway;

  /// Injectable export boundary for tests; defaults to the device + share sheet.
  final BleExportStore? bleExportStore;

  /// Injectable remembered-device store for tests (used when this screen
  /// creates its own BLE controller).
  final BleRememberedDeviceStore? bleRememberedDeviceStore;

  /// Automatic reconnect delays used when this screen creates its own
  /// controller (ignored when [bleController] is provided).
  final List<Duration> bleReconnectDelays;

  /// Pre-loaded recipe book for tests and the render harness; when null the
  /// "โปรไฟล์ดริป" page loads the bundled asset via [recipeLoader].
  final DripRecipeBook? recipeBook;
  final DripRecipeBookLoader? recipeLoader;

  /// Injectable custom-profile store, brew history store, Thai TTS speaker and
  /// clock for the Round B real-scale brew engine.
  final CustomProfileStore? customProfileStore;
  final BrewHistoryStore? brewHistoryStore;
  final GuidedSpeaker? voiceSpeaker;
  final DateTime Function()? brewClock;

  /// Guided drip mode boundaries. Production defaults to the on-device
  /// shared_preferences store and real Thai TTS/haptics/wakelock services;
  /// tests inject in-memory fakes and a controllable clock.
  final GuidedStore? guidedStore;
  final GuidedServices? guidedServices;
  final DateTime Function()? guidedClock;

  /// In-app update controller. When provided, the mode sheet shows the
  /// "อัปเดตแอป" entry that runs a manual GitHub Releases check; the app-level
  /// prompt host then displays the update dialog.
  final UpdateController? updateController;

  /// Notifies the app shell when the Brew screen's background changes so the
  /// update dialog uses the same theme as the rest of the app.
  final ValueChanged<BrewBackgroundSelection>? onBackgroundChanged;

  /// Offline persistence boundary for the active dripper + shower setup.
  final BrewGearStore? gearStore;

  /// Initial mode. Real Scale Mode (false) is the default.
  final bool demoMode;

  @override
  State<BrewV3Screen> createState() => _BrewV3ScreenState();
}

class _BrewV3ScreenState extends State<BrewV3Screen>
    with SingleTickerProviderStateMixin {
  /// Exponential smoothing time constant for gauge arc / liquid interpolation.
  /// Reaches ~95% of target within ~66 ms for snappy visual response.
  static const double _kVisualSmoothTauSeconds = 0.022;

  /// Minimum positive real flow (g/s) that drives the pouring/drip visual.
  static const double _kRealPouringFlowThreshold = 0.1;

  late final BrewBackgroundStore _store;
  late final BrewSceneStyleStore _sceneStyleStore;
  late final BleConnectController _bleController;
  late final bool _ownsBleController;
  late final RealBrewEngine _realEngine;
  late final BrewVoiceCoach _voiceCoach;
  late final BrewHistoryStore _historyStore;
  late final ScaleModeStore _modeStore;
  late final BrewGearStore _gearStore;
  BrewGearConfig _gearConfig = BrewGearConfig.defaults;
  final DemoBrewController _demo = DemoBrewController();
  late final Ticker _ticker;
  Timer? _realBrewTimer;
  Timer? _guidedTimer;
  late bool _demoMode;

  ScaleMode _scaleMode = ScaleMode.bluetooth;
  GuidedSettings _guidedSettings = const GuidedSettings();
  GuidedPlan? _guidedPlan;
  GuidedBrewSession? _guidedSession;
  bool _guidedCountdownActive = false;
  DateTime? _guidedCountdownStartedAt;
  int _guidedLastCountdownSpoken = 0;
  bool _guidedPaused = false;
  bool _guidedFinished = false;
  List<BrewChartSample> _guidedPlanSamples = const <BrewChartSample>[];

  late final ValueNotifier<BrewViewState> _liveState;
  late final ValueNotifier<BrewVisualState> _visuals;
  late final ValueNotifier<BrewChartData> _chartDataNotifier;
  late final ValueNotifier<DripBrewProgress?> _recipeProgressNotifier;

  BrewVisualState _targetVisual = BrewVisualState.initial;
  Duration? _lastTickElapsed;

  // Cached structural values so high-frequency packets never trigger setState.
  late BrewConnectionBadgeStatus _lastBadgeStatus;
  late bool _lastScaleConnected;
  String? _lastScaleStatusText;
  late RealBrewPhase _lastRealBrewPhase;
  late bool _lastRealCanReset;
  late String _lastRealPrimaryLabel;
  late bool _lastDemoIsBrewing;
  late bool _lastDemoCanReset;
  late String _lastDemoPrimaryLabel;
  int _lastRealSampleCount = -1;
  int _lastDemoSampleCount = -1;
  BrewChartSample? _lastDemoSample;
  String? _lastRecipeKey;
  int _lastRealPacketCount = 0;

  bool _lightOn = true;
  BrewBackgroundSelection _background = BrewBackgroundSelection.studioBlack;
  bool? _useStudioStyle;

  /// Drip recipe applied from the "โปรไฟล์ดริป" page together with its
  /// attribution disclaimer. Null means the default (no recipe) behaviour.
  DripRecipeSelection? _recipeSelection;

  /// Demo-mode brew history for the graph below the controls. Recorded from
  /// the unchanged [DemoBrewController] only; Real Scale Mode never receives
  /// these samples so simulated data can never leak.
  final List<BrewChartSample> _chartSamples = <BrewChartSample>[];

  /// Lazily created guided-mode boundaries (only when guided mode is opened).
  GuidedStore? _guidedStore;
  GuidedServices? _guidedServices;
  final bool _ownsGuidedServices = false;

  @override
  void initState() {
    super.initState();
    _store = widget.backgroundStore ?? DeviceBrewBackgroundStore();
    _sceneStyleStore =
        widget.sceneStyleStore ?? const SharedPreferencesBrewSceneStyleStore();
    final BleConnectController? injected = widget.bleController;
    if (injected != null) {
      _bleController = injected;
      _ownsBleController = false;
    } else {
      _bleController = BleConnectController(
        gateway: widget.bleGateway ?? UniversalBleGateway(),
        exportStore: widget.bleExportStore ?? const DeviceBleExportStore(),
        rememberedDeviceStore: widget.bleRememberedDeviceStore,
        reconnectDelays: widget.bleReconnectDelays,
      );
      _ownsBleController = true;
    }
    _historyStore =
        widget.brewHistoryStore ?? const SharedPreferencesBrewHistoryStore();
    _modeStore =
        widget.scaleModeStore ?? const SharedPreferencesScaleModeStore();
    _gearStore = widget.gearStore ?? const SharedPreferencesBrewGearStore();
    _scaleMode = widget.initialScaleMode ?? ScaleMode.bluetooth;
    _realEngine = RealBrewEngine(clock: widget.brewClock);
    _voiceCoach = BrewVoiceCoach(
      speaker: widget.voiceSpeaker,
      clock: widget.brewClock,
    );
    _realEngine.updateConnection(
      connected: _bleController.phase == BleConnectPhase.connected,
    );
    _lastRealPacketCount = _bleController.validPackets;

    _demoMode = widget.demoMode;
    final BrewViewState initialState = _currentState();
    _lastBadgeStatus = initialState.connectionStatus;
    _lastScaleConnected = initialState.scaleConnected;
    _lastScaleStatusText = initialState.scaleStatusText;
    _lastRealBrewPhase = _realEngine.phase;
    _lastRealCanReset = _realEngine.canReset;
    _lastRealPrimaryLabel = initialState.primaryLabel;
    _lastDemoIsBrewing = _demo.isBrewing;
    _lastDemoCanReset = _demo.canReset;
    _lastDemoPrimaryLabel = initialState.primaryLabel;

    _liveState = ValueNotifier<BrewViewState>(initialState);
    final BrewVisualState initialVisual = BrewVisualState.fromState(
      initialState,
      realPouring:
          !initialState.demoMode &&
          initialState.flowGramsPerSecond != null &&
          initialState.flowGramsPerSecond! > _kRealPouringFlowThreshold,
    );
    _targetVisual = initialVisual;
    _visuals = ValueNotifier<BrewVisualState>(initialVisual);
    _chartDataNotifier = ValueNotifier<BrewChartData>(_chartData(_demoMode));
    _lastRealSampleCount = _demoMode ? -1 : _realEngine.samples.length;
    _lastDemoSampleCount = _demoMode ? _chartSamples.length : -1;
    final DripBrewProgress? initialRecipe = _recipeProgress();
    _recipeProgressNotifier = ValueNotifier<DripBrewProgress?>(initialRecipe);
    _lastRecipeKey = _recipeSignature(initialRecipe);

    _ticker = createTicker(_onTicker);
    _demo.addListener(_handleDemoChanged);
    _realEngine.addListener(_handleRealEngineChanged);
    _bleController.statusListenable.addListener(_handleBleStatusChanged);
    _bleController.addListener(_handleScaleValueChanged);
    unawaited(_loadSaved());
  }

  @override
  void dispose() {
    _realBrewTimer?.cancel();
    _realBrewTimer = null;
    _guidedTimer?.cancel();
    _guidedTimer = null;
    _bleController.removeListener(_handleScaleValueChanged);
    _bleController.statusListenable.removeListener(_handleBleStatusChanged);
    _realEngine.removeListener(_handleRealEngineChanged);
    _realEngine.dispose();
    _voiceCoach.dispose();
    _demo.removeListener(_handleDemoChanged);
    _demo.dispose();
    _ticker.dispose();
    _liveState.dispose();
    _visuals.dispose();
    _chartDataNotifier.dispose();
    _recipeProgressNotifier.dispose();
    if (_ownsBleController) {
      _bleController.dispose();
    }
    if (_ownsGuidedServices) {
      unawaited(_guidedServices?.stopSpeech() ?? Future<void>.value());
    }
    super.dispose();
  }

  DateTime _now() => (widget.guidedClock ?? widget.brewClock ?? DateTime.now)();

  GuidedStore _ensureGuidedStore() =>
      widget.guidedStore ??
      (_guidedStore ??= const SharedPreferencesGuidedStore());

  BrewViewState _currentState() {
    if (_demoMode) {
      return _demoState();
    }
    if (_scaleMode.isGuided) {
      return _guidedState();
    }
    return _realState();
  }

  void _syncVisuals(BrewViewState state, {required bool snap}) {
    final bool realPouring =
        !state.demoMode &&
        !state.isTargetMode &&
        state.flowGramsPerSecond != null &&
        state.flowGramsPerSecond! > _kRealPouringFlowThreshold;
    final BrewVisualState current = _visuals.value;
    final BrewVisualState target = BrewVisualState.fromState(
      state,
      realPouring: realPouring,
      wavePhase: current.wavePhase,
    );
    _targetVisual = target;

    // Snap immediately when clearing/disconnecting/switching mode or jumping
    // from "no reading yet" to the first reading so no stale visual animates.
    final bool mustSnap =
        snap ||
        target.hasLiquid != current.hasLiquid ||
        !target.hasLiquid;
    if (mustSnap) {
      _visuals.value = target;
    } else if ((target.arcFraction - current.arcFraction).abs() < 0.0005 &&
        (target.liquidY - current.liquidY).abs() < 0.05) {
      _visuals.value = BrewVisualState(
        showArc: target.showArc,
        arcFraction: target.arcFraction,
        isOverTarget: target.isOverTarget,
        hasLiquid: target.hasLiquid,
        liquidY: target.liquidY,
        isPouring: target.isPouring,
        wavePhase: current.wavePhase,
      );
    }

    final bool needsTicker =
        target.isPouring ||
        (_visuals.value.arcFraction - target.arcFraction).abs() >= 0.0005 ||
        (_visuals.value.liquidY - target.liquidY).abs() >= 0.05;
    if (needsTicker) {
      if (!_ticker.isActive) {
        _lastTickElapsed = null;
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
      _lastTickElapsed = null;
    }
  }

  void _onTicker(Duration elapsed) {
    final Duration? prev = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    final double dt = prev == null
        ? 0.0
        : ((elapsed - prev).inMicroseconds / Duration.microsecondsPerSecond)
              .clamp(0.0, 0.05);

    final BrewVisualState current = _visuals.value;
    final BrewVisualState target = _targetVisual;

    final double k = dt <= 0
        ? 0.0
        : 1.0 - math.exp(-dt / _kVisualSmoothTauSeconds);
    double nextArc =
        current.arcFraction + (target.arcFraction - current.arcFraction) * k;
    double nextLiquidY =
        current.liquidY + (target.liquidY - current.liquidY) * k;

    final bool arcSettled = (target.arcFraction - nextArc).abs() < 0.0005;
    final bool liquidSettled = (target.liquidY - nextLiquidY).abs() < 0.05;
    if (arcSettled) {
      nextArc = target.arcFraction;
    }
    if (liquidSettled) {
      nextLiquidY = target.liquidY;
    }

    final double nextFlow =
        current.flowGramsPerSecond +
        (target.flowGramsPerSecond - current.flowGramsPerSecond) * k;

    // Speed scales with flow so gentle drips fall slowly and strong pours rush.
    double nextPhase = current.wavePhase;
    if (target.isPouring && dt > 0) {
      final double speedFactor = (0.55 + nextFlow * 0.25).clamp(0.55, 2.2);
      nextPhase = (nextPhase + dt * (3.0 * speedFactor) / (2.0 * math.pi)) % 1.0;
    }

    _visuals.value = BrewVisualState(
      showArc: target.showArc || nextArc > 0.003,
      arcFraction: nextArc,
      isOverTarget: target.isOverTarget,
      hasLiquid: target.hasLiquid,
      liquidY: nextLiquidY,
      isPouring: target.isPouring,
      wavePhase: nextPhase,
      flowGramsPerSecond: nextFlow,
    );

    if (arcSettled && liquidSettled && !target.isPouring && _ticker.isActive) {
      _ticker.stop();
      _lastTickElapsed = null;
    }
  }

  String? _recipeSignature(DripBrewProgress? progress) {
    if (progress == null) {
      return null;
    }
    final int elapsedSec = progress.elapsedSeconds?.floor() ?? -1;
    return '${progress.recipe.id}|${progress.phase.name}|$elapsedSec|'
        '${progress.currentStepIndex}|${progress.isCompleted}';
  }

  void _updateRecipeNotifier({bool force = false}) {
    final DripBrewProgress? next = _recipeProgress();
    final String? sig = _recipeSignature(next);
    if (force || sig != _lastRecipeKey) {
      _lastRecipeKey = sig;
      _recipeProgressNotifier.value = next;
    }
  }

  void _updateChartNotifier({bool force = false}) {
    if (_demoMode) {
      final int count = _chartSamples.length;
      final BrewChartSample? last = _chartSamples.isEmpty
          ? null
          : _chartSamples.last;
      if (force || count != _lastDemoSampleCount || !identical(last, _lastDemoSample)) {
        _lastDemoSampleCount = count;
        _lastDemoSample = last;
        _chartDataNotifier.value = _chartData(true);
      }
      return;
    }
    final int count = _realEngine.samples.length;
    if (force || count != _lastRealSampleCount) {
      _lastRealSampleCount = count;
      _chartDataNotifier.value = _chartData(false);
    }
  }

  void _syncAll({required bool snap, bool forceChart = false, bool forceRecipe = false}) {
    final BrewViewState next = _currentState();
    _liveState.value = next;
    _syncVisuals(next, snap: snap);
    _updateChartNotifier(force: forceChart);
    _updateRecipeNotifier(force: forceRecipe);
    _lastBadgeStatus = next.connectionStatus;
    _lastScaleConnected = next.scaleConnected;
    _lastScaleStatusText = next.scaleStatusText;
    _lastRealBrewPhase = _realEngine.phase;
    _lastRealCanReset = _realEngine.canReset;
    _lastRealPrimaryLabel = _realPrimaryLabel();
    _lastDemoIsBrewing = _demo.isBrewing;
    _lastDemoCanReset = _demo.canReset;
    _lastDemoPrimaryLabel = next.primaryLabel;
  }

  void _syncRealBrewTimer() {
    if (!_demoMode && _realEngine.isActive) {
      _realBrewTimer ??= Timer.periodic(
        const Duration(milliseconds: 200),
        (_) => _realEngine.tick(),
      );
    } else {
      _realBrewTimer?.cancel();
      _realBrewTimer = null;
    }
  }

  void _drainVoiceCues() {
    final List<BrewVoiceCue> cues = _realEngine.takePendingCues();
    for (final BrewVoiceCue cue in cues) {
      _voiceCoach.enqueue(cue);
    }
  }

  String _realPrimaryLabel() =>
      _realEngine.isActive ? kBrewV3StopLabel : kBrewV3StartLabel;

  void _handleRealEngineChanged() {
    if (_demoMode || _scaleMode.isGuided || !mounted) {
      return;
    }
    _drainVoiceCues();
    _syncRealBrewTimer();

    final RealBrewPhase previousPhase = _lastRealBrewPhase;
    final RealBrewPhase nextPhase = _realEngine.phase;
    final bool structuralChanged =
        nextPhase != previousPhase ||
        _realEngine.canReset != _lastRealCanReset ||
        _realPrimaryLabel() != _lastRealPrimaryLabel;

    final BrewViewState next = _realState();
    _liveState.value = next;
    _syncVisuals(next, snap: !next.scaleConnected);
    _updateChartNotifier(force: structuralChanged);
    _updateRecipeNotifier(force: structuralChanged);

    _lastRealBrewPhase = nextPhase;
    _lastRealCanReset = _realEngine.canReset;
    _lastRealPrimaryLabel = _realPrimaryLabel();

    if (structuralChanged) {
      setState(() {});
    }

    if ((nextPhase == RealBrewPhase.completed &&
            previousPhase != RealBrewPhase.completed) ||
        (nextPhase == RealBrewPhase.stopped &&
            previousPhase == RealBrewPhase.brewing)) {
      unawaited(_finishAndShowSummary(completed: nextPhase == RealBrewPhase.completed));
    }
  }

  Future<void> _finishAndShowSummary({required bool completed}) async {
    final DripRecipe? recipe = _recipeSelection?.recipe;
    final Duration elapsed = _realEngine.elapsed ?? Duration.zero;
    final double finalWeight =
        _realEngine.weightGrams ??
        (_realEngine.samples.isEmpty ? 0.0 : _realEngine.samples.last.weightGrams);
    final BrewHistoryRecord record = BrewHistoryRecord(
      id: 'brew_${(widget.brewClock ?? DateTime.now)().microsecondsSinceEpoch}',
      finishedAt: (widget.brewClock ?? DateTime.now)(),
      recipeId: recipe?.id,
      recipeName: recipe?.brewerName ?? 'ชงอิสระ',
      doseGrams: recipe?.doseG,
      targetGrams: recipe?.waterG,
      finalWeightGrams: finalWeight,
      elapsed: elapsed,
      completed: completed,
      hadDisconnect: _realEngine.hadDisconnect,
      samples: _realEngine.samples,
    );
    try {
      await _historyStore.saveRecord(record);
    } catch (_) {
      // Best-effort history persistence.
    }
    final GuidedBrewEntry journalEntry = buildEntryFromRealBrewRecord(
      record: record,
      recipe: recipe,
      settings: _guidedSettings,
      brewGear: _gearConfig,
    );
    // Persist to unified journal asynchronously so slow/unavailable storage
    // never delays displaying the brew summary dialog.
    unawaited(_appendRealBrewToJournal(journalEntry));
    if (!mounted) {
      return;
    }
    final bool? openShare = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        key: const Key('brew-summary-dialog'),
        title: Text(completed ? 'ชงเสร็จแล้ว' : 'หยุดการชงแล้ว'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('สูตร: ${record.recipeName}'),
            const SizedBox(height: 4),
            Text('น้ำหนักที่ได้: ${finalWeight.toStringAsFixed(1)} g'),
            if (recipe != null)
              Text('เป้าหมาย: ${formatDripGrams(recipe.waterG)} g'),
            Text('เวลา: ${formatChartTime(elapsed)}'),
            if (record.hadDisconnect) ...<Widget>[
              const SizedBox(height: 6),
              const Text('หมายเหตุ: มีช่วงตาชั่งหลุดระหว่างชง'),
            ],
            const SizedBox(height: 6),
            Text('บันทึกกราฟและสมุดบันทึกแล้ว (${record.samples.length} จุด)'),
          ],
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('brew-summary-share-jpg'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('แชร์ JPG'),
          ),
          TextButton(
            key: const Key('brew-summary-close'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('ปิด'),
          ),
        ],
      ),
    );
    if (!mounted || openShare != true) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => BrewShareCardPage(
          entry: journalEntry,
          background: _background,
        ),
      ),
    );
  }

  Future<void> _appendRealBrewToJournal(GuidedBrewEntry entry) async {
    try {
      final GuidedStore store = _ensureGuidedStore();
      final List<GuidedBrewEntry> existing = await store.loadEntries();
      await store.saveEntries(<GuidedBrewEntry>[
        ...existing.where((GuidedBrewEntry e) => e.id != entry.id),
        entry,
      ]);
    } catch (_) {
      // Best-effort unified journal persistence.
    }
  }

  void _handleRealPrimary() {
    if (_realEngine.isActive) {
      _realEngine.stop();
      return;
    }
    _voiceCoach.resetSession();
    _realEngine.setRecipe(_recipeSelection?.recipe);
    _realEngine.start();
  }

  void _handleRealReset() {
    _voiceCoach.resetSession();
    _realEngine.reset();
  }

  void _toggleVoice() {
    setState(() {
      _voiceCoach.setMuted(!_voiceCoach.isMuted);
    });
  }

  void _handleDemoChanged() {
    if (!_demoMode) {
      return;
    }
    _recordChartSample();
    final BrewViewState next = _demoState();
    final bool structuralChanged =
        _demo.isBrewing != _lastDemoIsBrewing ||
        _demo.canReset != _lastDemoCanReset ||
        next.primaryLabel != _lastDemoPrimaryLabel;
    _liveState.value = next;
    _syncVisuals(next, snap: false);
    _updateChartNotifier();
    _updateRecipeNotifier();
    _lastDemoIsBrewing = _demo.isBrewing;
    _lastDemoCanReset = _demo.canReset;
    _lastDemoPrimaryLabel = next.primaryLabel;
    if (structuralChanged && mounted) {
      setState(() {});
    }
  }

  void _handleBleStatusChanged() {
    final bool connected = _bleController.phase == BleConnectPhase.connected;
    _realEngine.updateConnection(connected: connected);
    if (!connected) {
      _lastRealPacketCount = 0;
    }
    if (_demoMode || _scaleMode.isGuided || !mounted) {
      return;
    }
    final BrewViewState next = _realState();
    final bool structuralChanged =
        next.connectionStatus != _lastBadgeStatus ||
        next.scaleConnected != _lastScaleConnected ||
        next.scaleStatusText != _lastScaleStatusText;
    final bool snap = !next.scaleConnected;
    _syncAll(snap: snap, forceChart: structuralChanged, forceRecipe: structuralChanged);
    if (structuralChanged) {
      setState(() {});
    }
  }

  /// High-frequency value update from decoded `FFB2` packets. Never throttled
  /// and never calls [setState] so the Brew screen does not rebuild per packet.
  void _handleScaleValueChanged() {
    if (_scaleMode.isGuided) {
      return;
    }
    final BleConnectController c = _bleController;
    final ScaleFfb2Reading? reading = c.reading;
    if (c.phase == BleConnectPhase.connected && reading != null) {
      if (c.validPackets != _lastRealPacketCount) {
        _lastRealPacketCount = c.validPackets;
        _realEngine.onReading(
          grams: reading.grams,
          flowGramsPerSecond: c.flowGramsPerSecond,
          stable: reading.stable,
        );
      }
      // RealBrewEngine.onReading() notifies _handleRealEngineChanged(), which
      // already syncs _liveState, _visuals and the chart once per valid packet;
      // invalid/keep-alive frames leave the reading unchanged so skip repaint.
      if (!_demoMode) {
        return;
      }
    }
    if (_demoMode || !mounted) {
      return;
    }
    final BrewViewState next = _realState();
    _liveState.value = next;
    _syncVisuals(next, snap: !next.scaleConnected);
    _updateChartNotifier();
  }

  /// Appends at most one graph sample every [kBrewV3ChartSampleInterval] while
  /// the demo brew runs, plus explicit points on stop/finish/resume so the
  /// flow line honestly drops to 0 when pouring stops. A reset (or a fresh
  /// Start after completion) restarts the history from 00:00 / 0 g.
  void _recordChartSample() {
    if (!_demoMode) {
      return;
    }
    final DemoBrewController c = _demo;
    final bool brewing = c.isBrewing;
    // Setting a recipe's target/flow notifies the controller before any brew
    // has started; never create chart history from those idle notifications.
    if (_chartSamples.isEmpty && !brewing) {
      return;
    }
    final BrewChartSample sample = BrewChartSample(
      elapsed: c.elapsed,
      weightGrams: c.extractedGrams,
      flowGramsPerSecond: brewing ? c.flowGramsPerSecond : 0.0,
    );
    if (_chartSamples.isNotEmpty &&
        sample.elapsed < _chartSamples.last.elapsed) {
      _chartSamples.clear();
    }
    if (_chartSamples.isEmpty) {
      _chartSamples.add(sample);
      return;
    }
    final BrewChartSample last = _chartSamples.last;
    final bool timeDue =
        sample.elapsed - last.elapsed >= kBrewV3ChartSampleInterval;
    final bool stopped =
        last.flowGramsPerSecond > 0 && sample.flowGramsPerSecond == 0;
    final bool resumed =
        last.flowGramsPerSecond == 0 &&
        sample.flowGramsPerSecond > 0 &&
        sample.elapsed > last.elapsed;
    if (timeDue || stopped || resumed) {
      _chartSamples.add(sample);
    }
  }

  void _resetDemo() {
    _demo.reset();
    _chartSamples.clear();
    _syncAll(snap: true, forceChart: true, forceRecipe: true);
    if (mounted) {
      setState(() {});
    }
  }

  /// Opens the "โปรไฟล์ดริป" page. Returns the chosen recipe (with its
  /// attribution fields) or null when the user backs out without choosing.
  Future<void> _openRecipes() async {
    final bool locked = _scaleMode.isGuided
        ? _isGuidedActive
        : _realEngine.isActive;
    final DripRecipeSelection? selection =
        await Navigator.of(context).push<DripRecipeSelection>(
          MaterialPageRoute<DripRecipeSelection>(
            builder: (BuildContext context) => DripProfilesPage(
              initialBook: widget.recipeBook,
              loader: widget.recipeLoader,
              customProfileStore: widget.customProfileStore,
              selectedRecipeId: _recipeSelection?.recipe.id,
              doseLocked: locked,
              background: _background,
            ),
          ),
        );
    if (!mounted || selection == null) {
      return;
    }
    _applyRecipe(selection);
  }

  /// Applies a recipe: dose and target come from the recipe, the pour steps
  /// drive the guidance panel/chart, and the clearly-labelled Demo simulation
  /// is reset and set to the recipe's target and average flow. Nothing is
  /// written to any scale.
  void _applyRecipe(DripRecipeSelection selection) {
    final DripRecipe recipe = selection.recipe;
    _stopGuidedTimers();
    final GuidedPlan plan = GuidedPlan.scale(recipe, recipe.doseG);
    setState(() {
      _recipeSelection = selection;
      _guidedPlan = plan;
      _guidedSession = null;
      _guidedCountdownActive = false;
      _guidedPaused = false;
      _guidedFinished = false;
      _guidedPlanSamples = _buildPlanSamples(plan);
    });
    _realEngine.setRecipe(recipe);
    _demo.reset();
    _chartSamples.clear();
    _demo.setTarget(recipe.waterG);
    _demo.setFlow(recipe.demoFlowGramsPerSecond);
    _syncAll(snap: true, forceChart: true, forceRecipe: true);
  }

  /// Removes the active recipe and restores the Demo defaults (target 250 g,
  /// flow 3.5 g/s) with progress reset. No values are written to the scale.
  void _clearRecipe() {
    if (_recipeSelection == null) {
      return;
    }
    _stopGuidedTimers();
    setState(() {
      _recipeSelection = null;
      _guidedPlan = null;
      _guidedSession = null;
      _guidedCountdownActive = false;
      _guidedPaused = false;
      _guidedFinished = false;
      _guidedPlanSamples = const <BrewChartSample>[];
    });
    _realEngine.setRecipe(null);
    _demo.reset();
    _chartSamples.clear();
    _demo.setTarget(DemoBrewController.defaultTarget);
    _demo.setFlow(DemoBrewController.defaultFlow);
    _syncAll(snap: true, forceChart: true, forceRecipe: true);
  }

  Future<void> _loadSaved() async {
    bool? savedLight;
    BrewBackgroundSelection? savedBackground;
    try {
      savedLight = await _store.loadLightOn();
    } catch (_) {
      // Persistence is best-effort; defaults stay in place.
    }
    try {
      savedBackground = await _store.loadBackground();
    } catch (_) {
      // Same as above.
    }
    if (!mounted) {
      return;
    }
    setState(() {
      if (savedLight != null) {
        _lightOn = savedLight;
      }
      if (savedBackground != null) {
        _background = savedBackground;
      }
    });
    if (savedBackground != null) {
      widget.onBackgroundChanged?.call(savedBackground);
    }
    _liveState.value = _currentState();
    unawaited(_loadSceneStyle());
    unawaited(_loadGuidedSettings());
    unawaited(_loadGearConfig());
  }

  Future<void> _loadGearConfig() async {
    try {
      final BrewGearConfig loaded = await _gearStore.loadActive();
      if (!mounted) return;
      setState(() => _gearConfig = loaded);
    } catch (_) {
      // Best-effort offline gear persistence.
    }
  }

  Future<void> _loadSceneStyle() async {
    try {
      final bool? saved = await _sceneStyleStore.loadUseStudioStyle();
      if (!mounted || saved == null || _useStudioStyle != null) {
        return;
      }
      setState(() => _useStudioStyle = saved);
    } catch (_) {
      // Best-effort persistence.
    }
  }

  Future<void> _loadGuidedSettings() async {
    try {
      final GuidedSettings loaded = await _ensureGuidedStore().loadSettings();
      if (!mounted) {
        return;
      }
      setState(() => _guidedSettings = loaded);
      _liveState.value = _currentState();
    } catch (_) {
      // Best-effort settings load.
    }
  }

  void _toggleLamp() {
    final bool next = !_lightOn;
    setState(() => _lightOn = next);
    _liveState.value = _currentState();
    unawaited(_persistLight(next));
  }

  Future<void> _persistLight(bool value) async {
    try {
      await _store.saveLightOn(value);
    } catch (_) {
      // Best-effort persistence.
    }
  }

  void _toggleMode() {
    if (_demoMode) {
      _demo.pause();
      setState(() => _demoMode = false);
    } else {
      // Never switch into Demo Mode while connected to a real scale.
      if (_bleController.phase == BleConnectPhase.connected) {
        return;
      }
      setState(() => _demoMode = true);
    }
    _syncAll(snap: true, forceChart: true, forceRecipe: true);
  }

  bool get _isGuidedActive =>
      _guidedCountdownActive || (_guidedSession != null && !_guidedFinished);

  void _stopGuidedTimers() {
    _guidedTimer?.cancel();
    _guidedTimer = null;
  }

  List<BrewChartSample> _buildPlanSamples(GuidedPlan plan) {
    final List<BrewChartSample> out = <BrewChartSample>[
      const BrewChartSample(
        elapsed: Duration.zero,
        weightGrams: 0,
        flowGramsPerSecond: 0,
      ),
    ];
    for (final GuidedStepPlan step in plan.steps) {
      out.add(
        BrewChartSample(
          elapsed: Duration(milliseconds: (step.pourStartSec * 1000).round()),
          weightGrams: step.previousTargetGrams.toDouble(),
          flowGramsPerSecond: 0,
        ),
      );
      if (step.pours && step.pourEndSec > step.pourStartSec) {
        final double rate = step.deltaGrams / step.pourDurationSec;
        out.add(
          BrewChartSample(
            elapsed: Duration(milliseconds: (step.pourEndSec * 1000).round()),
            weightGrams: step.targetGrams.toDouble(),
            flowGramsPerSecond: rate,
          ),
        );
      }
    }
    out.add(
      BrewChartSample(
        elapsed: Duration(seconds: plan.totalSec),
        weightGrams: plan.totalWaterGrams.toDouble(),
        flowGramsPerSecond: 0,
      ),
    );
    return out;
  }

  /// Opens the mode / logbook / no-scale estimate bottom sheet from the
  /// top-left pill on the main screen.
  Future<void> _openModeSheet() async {
    final String? btStatus = _bleController.phase == BleConnectPhase.connected
        ? 'เชื่อมต่อแล้ว'
        : (_bleController.phase == BleConnectPhase.scanning
              ? 'กำลังหา'
              : null);
    final ScaleModeSheetResult? result =
        await showModalBottomSheet<ScaleModeSheetResult>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (BuildContext sheetContext) => ScaleModeSheet(
            currentMode: _scaleMode,
            settings: _guidedSettings,
            appearance: BrewV3Appearance.of(_background),
            bluetoothStatusText: btStatus,
            showUpdates: widget.updateController != null,
            currentVersionLabel: widget.updateController?.currentDisplayVersion,
            activeGearSummary: _gearConfig.shortSummary,
          ),
        );
    if (!mounted || result == null) {
      return;
    }
    switch (result) {
      case ScaleModeSheetPicked(:final ScaleMode mode):
        await _switchScaleMode(mode);
      case ScaleModeSheetOpenLogbook():
        await _openLogbook();
      case ScaleModeSheetOpenGear():
        await _openGearCustomizer();
      case ScaleModeSheetOpenBluetooth():
        await _openBleConnect();
      case ScaleModeSheetOpenUpdates():
        // The app-level prompt host observes the controller and shows the
        // dialog for "update available", "up to date", and error outcomes.
        await widget.updateController?.checkForUpdate();
      case ScaleModeSheetSaveEstimates(
        :final double gramsPerSpoon,
        :final double mlPerMark,
      ):
        final GuidedSettings next = _guidedSettings.copyWith(
          gramsPerSpoon: gramsPerSpoon,
          mlPerMark: mlPerMark,
        );
        setState(() => _guidedSettings = next);
        unawaited(_ensureGuidedStore().saveSettings(next));
        _syncAll(snap: true, forceChart: true, forceRecipe: true);
    }
  }

  Future<void> _switchScaleMode(ScaleMode mode) async {
    if (_scaleMode == mode) {
      return;
    }
    _stopGuidedTimers();
    _voiceCoach.resetSession();
    setState(() {
      _scaleMode = mode;
      _guidedCountdownActive = false;
      _guidedSession = null;
      _guidedPaused = false;
      _guidedFinished = false;
    });
    widget.onScaleModeChanged?.call(mode);
    unawaited(_modeStore.saveMode(mode));
    if (mode == ScaleMode.bluetooth) {
      unawaited(_bleController.autoConnectIfRemembered());
    } else {
      _bleController.pauseAutoSearch();
    }
    _syncAll(snap: true, forceChart: true, forceRecipe: true);
  }

  Future<void> _openLogbook() async {
    final GuidedBrewAgainRequest? req =
        await Navigator.of(context).push<GuidedBrewAgainRequest>(
          MaterialPageRoute<GuidedBrewAgainRequest>(
            builder: (BuildContext context) => GuidedLogbookPage(
              background: _background,
              store: _ensureGuidedStore(),
            ),
          ),
        );
    if (!mounted || req == null) {
      return;
    }
    await _applyBrewAgain(req);
  }

  Future<void> _openGearCustomizer() async {
    final BrewGearConfig? chosen =
        await Navigator.of(context).push<BrewGearConfig>(
          MaterialPageRoute<BrewGearConfig>(
            builder: (BuildContext context) => DripperShowerCustomizerPage(
              initialConfig: _gearConfig,
              store: _gearStore,
              background: _background,
            ),
          ),
        );
    if (!mounted || chosen == null) {
      return;
    }
    setState(() => _gearConfig = chosen);
  }

  Future<void> _applyBrewAgain(GuidedBrewAgainRequest req) async {
    final DripRecipeBook book =
        widget.recipeBook ??
        await (widget.recipeLoader ?? loadDripRecipeBookFromAsset)().catchError(
          (_) => const DripRecipeBook(
            version: 1,
            checked: '',
            disclaimerTh: '',
            recipes: <DripRecipe>[],
          ),
        );
    final DripRecipe? base = book.byId(req.recipeId);
    if (!mounted || base == null) {
      return;
    }
    final ScaleMode targetMode =
        req.noScale ? ScaleMode.noScale : ScaleMode.plainScale;
    final GuidedSettings nextSettings = _guidedSettings.copyWith(
      gramsPerSpoon: req.gramsPerSpoon,
      mlPerMark: req.mlPerMark,
    );
    final GuidedPlan plan = GuidedPlan.scale(base, req.doseGrams);
    final DripRecipe scaledRecipe = base.copyAsCustom(
      newId: base.id,
      brewerName: base.brewerName,
      event: base.event,
      doseG: plan.doseGrams,
      waterG: plan.totalWaterGrams.toDouble(),
      steps: <DripRecipeStep>[
        for (final GuidedStepPlan s in plan.steps)
          DripRecipeStep(
            atSec: s.atSec,
            pourToG: s.targetGrams.toDouble(),
            tempC: s.tempC,
            action: s.action,
          ),
      ],
    );
    setState(() {
      _scaleMode = targetMode;
      _guidedSettings = nextSettings;
      _recipeSelection = book.selectionFor(scaledRecipe);
      _guidedPlan = plan;
      _guidedSession = null;
      _guidedCountdownActive = false;
      _guidedPaused = false;
      _guidedFinished = false;
      _guidedPlanSamples = _buildPlanSamples(plan);
    });
    widget.onScaleModeChanged?.call(targetMode);
    unawaited(_modeStore.saveMode(targetMode));
    unawaited(_ensureGuidedStore().saveSettings(nextSettings));
    _syncAll(snap: true, forceChart: true, forceRecipe: true);
  }

  void _handleGuidedPrimary() {
    final GuidedPlan? plan = _guidedPlan;
    if (plan == null) {
      return;
    }
    if (_isGuidedActive) {
      unawaited(_showGuidedStopMenu());
      return;
    }
    // Start 3-second countdown directly on the main screen.
    _voiceCoach.resetSession();
    setState(() {
      _guidedCountdownActive = true;
      _guidedCountdownStartedAt = _now();
      _guidedLastCountdownSpoken = 3;
      _guidedSession = null;
      _guidedPaused = false;
      _guidedFinished = false;
    });
    _voiceCoach.enqueue(const BrewVoiceCue(text: '3'));
    _guidedTimer?.cancel();
    _guidedTimer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _onGuidedTick(),
    );
    _syncAll(snap: true, forceChart: true, forceRecipe: true);
  }

  Future<void> _showGuidedStopMenu() async {
    final GuidedBrewSession? session = _guidedSession;
    if (session != null && !_guidedPaused && !_guidedFinished) {
      session.pause(_now());
      setState(() => _guidedPaused = true);
      _syncAll(snap: false, forceChart: true, forceRecipe: true);
    }
    final String? action = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        key: const Key('guided-stop-dialog'),
        title: const Text('หยุดชั่วคราว'),
        content: const Text('ต้องการชงต่อ หรือยกเลิกการชงนี้?'),
        actions: <Widget>[
          TextButton(
            key: const Key('guided-stop-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop('cancel'),
            child: const Text('ยกเลิกการชง'),
          ),
          TextButton(
            key: const Key('guided-stop-resume'),
            onPressed: () => Navigator.of(dialogContext).pop('resume'),
            child: const Text('ชงต่อ'),
          ),
        ],
      ),
    );
    if (!mounted) {
      return;
    }
    if (action == 'cancel') {
      _handleGuidedReset();
    } else if (session != null && _guidedPaused) {
      session.resume(_now());
      setState(() => _guidedPaused = false);
      _syncAll(snap: false, forceChart: true, forceRecipe: true);
    }
  }

  void _handleGuidedReset() {
    _stopGuidedTimers();
    _voiceCoach.resetSession();
    setState(() {
      _guidedCountdownActive = false;
      _guidedCountdownStartedAt = null;
      _guidedSession = null;
      _guidedPaused = false;
      _guidedFinished = false;
    });
    _syncAll(snap: true, forceChart: true, forceRecipe: true);
  }

  void _onGuidedTick() {
    if (!mounted || !_scaleMode.isGuided) {
      _stopGuidedTimers();
      return;
    }
    final DateTime now = _now();
    if (_guidedCountdownActive) {
      final DateTime? start = _guidedCountdownStartedAt;
      if (start == null) {
        return;
      }
      final double passed =
          now.difference(start).inMicroseconds / Duration.microsecondsPerSecond;
      final int rem = math.max(0, (3 - passed).ceil());
      if (rem > 0 && rem < _guidedLastCountdownSpoken) {
        _guidedLastCountdownSpoken = rem;
        _voiceCoach.enqueue(BrewVoiceCue(text: '$rem'));
      }
      if (passed >= 3.0) {
        final GuidedPlan? plan = _guidedPlan;
        if (plan == null) {
          _handleGuidedReset();
          return;
        }
        final GuidedBrewSession session = GuidedBrewSession(
          plan: plan,
          clock: _now,
        );
        session.start();
        final List<GuidedCueEvent> initialCues = session.advance(now);
        setState(() {
          _guidedCountdownActive = false;
          _guidedCountdownStartedAt = null;
          _guidedSession = session;
          _guidedPaused = false;
          _guidedFinished = false;
        });
        _voiceCoach.enqueue(
          const BrewVoiceCue(
            text: 'เริ่มรินได้',
            priority: BrewCuePriority.high,
          ),
        );
        for (final GuidedCueEvent cue in initialCues) {
          _voiceCoach.enqueue(BrewVoiceCue(text: cue.text));
        }
      }
      _syncAll(snap: false, forceChart: false, forceRecipe: false);
      return;
    }

    final GuidedBrewSession? session = _guidedSession;
    if (session == null || _guidedPaused || _guidedFinished) {
      return;
    }
    final List<GuidedCueEvent> cues = session.advance(now);
    for (final GuidedCueEvent cue in cues) {
      _voiceCoach.enqueue(
        BrewVoiceCue(
          text: cue.text,
          priority: cue.type == GuidedCueType.finished
              ? BrewCuePriority.high
              : BrewCuePriority.normal,
        ),
      );
    }
    if (session.isCompleted) {
      _stopGuidedTimers();
      setState(() => _guidedFinished = true);
      _syncAll(snap: false, forceChart: true, forceRecipe: true);
      unawaited(_showGuidedFinishSheet(session));
      return;
    }
    final BrewViewState next = _guidedState();
    _liveState.value = next;
    _syncVisuals(next, snap: false);
    _updateChartNotifier(force: true);
    _updateRecipeNotifier();
  }

  Future<void> _showGuidedFinishSheet(GuidedBrewSession session) async {
    final GuidedPlan plan = session.plan;
    final int elapsedSec = session.elapsedSecondsAt(_now()).round();
    final GuidedFinishSheetResult? result =
        await showModalBottomSheet<GuidedFinishSheetResult>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (BuildContext sheetContext) => GuidedFinishSheet(
            recipeName: plan.recipe.brewerName,
            doseGrams: plan.doseGrams,
            totalWaterGrams: plan.totalWaterGrams,
            elapsedSeconds: elapsedSec,
            noScale: _scaleMode.isNoScale,
            settings: _guidedSettings,
            appearance: BrewV3Appearance.of(_background),
            initialMethod: BrewMethod.inferFromDripper(plan.recipe.dripper),
          ),
        );
    if (!mounted || result == null) {
      return;
    }
    final GuidedStore store = _ensureGuidedStore();
    try {
      final List<GuidedBrewEntry> existing = await store.loadEntries();
      final GuidedBrewEntry entry = buildGuidedBrewEntry(
        id: 'guided_${_now().microsecondsSinceEpoch}',
        createdAt: _now(),
        plan: plan,
        // Per-step "น้อยไป/พอดี/เกิน" removed per DROPA_ONE_SCREEN_MODE.md.
        outcomes: List<GuidedPourOutcome?>.filled(plan.steps.length, null),
        elapsedSeconds: elapsedSec,
        settings: _guidedSettings,
        noScale: _scaleMode.isNoScale,
        taste: result.taste,
        note: result.note,
        rating: result.rating,
        brewMethodId: result.brewMethodId,
        equipment: result.equipment,
        bean: result.bean,
        flavor: result.flavor,
        brewGear: _gearConfig,
      );
      await store.saveEntries(<GuidedBrewEntry>[...existing, entry]);
      if ((result.equipment != null && result.equipment!.isNotEmpty) ||
          result.brewMethodId != null) {
        final GuidedSettings updatedSettings = _guidedSettings.copyWith(
          lastEquipment: result.equipment,
          lastBrewMethodId: result.brewMethodId,
        );
        if (mounted) {
          setState(() => _guidedSettings = updatedSettings);
        }
        await store.saveSettings(updatedSettings);
      }
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('บันทึกลงสมุดแล้ว')),
        );
        if (result.shareAfterSave) {
          await Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (BuildContext context) => BrewShareCardPage(
                entry: entry,
                background: _background,
              ),
            ),
          );
        }
      }
    } catch (_) {
      // Best-effort log save.
    }
  }

  /// Opens the Phase 3 BLE device list / packet log page.
  Future<void> _openBleConnect() async {
    if (_demoMode) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => BleConnectPage(
          controller: _bleController,
          background: _background,
        ),
      ),
    );
  }

  bool get _effectiveUseStudioStyle =>
      _useStudioStyle ?? (_background == BrewBackgroundSelection.studioBlack);

  void _toggleSceneStyle() {
    final bool next = !_effectiveUseStudioStyle;
    setState(() => _useStudioStyle = next);
    unawaited(_persistSceneStyle(next));
  }

  Future<void> _persistSceneStyle(bool value) async {
    try {
      await _sceneStyleStore.saveUseStudioStyle(value);
    } catch (_) {
      // Best-effort persistence.
    }
  }

  void _applyBackground(BrewBackgroundSelection selection) {
    if (!mounted) {
      return;
    }
    final bool nextStudio = selection == BrewBackgroundSelection.studioBlack;
    setState(() {
      _background = selection;
      _useStudioStyle = nextStudio;
    });
    widget.onBackgroundChanged?.call(selection);
    unawaited(_persistBackground(selection));
    unawaited(_persistSceneStyle(nextStudio));
  }

  Future<void> _persistBackground(BrewBackgroundSelection selection) async {
    try {
      await _store.saveBackground(selection);
    } catch (_) {
      // Best-effort persistence; the chosen background stays visible.
    }
  }

  /// Opens the "เลือกพื้นหลัง" bottom sheet (long-press on the background).
  Future<void> _openBackgroundSheet() async {
    final BrewBackgroundSelection current = _background;
    final BrewBackgroundSheetResult? result =
        await showModalBottomSheet<BrewBackgroundSheetResult>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          barrierColor: const Color(0x99000000),
          builder: (BuildContext sheetContext) =>
              BrewBackgroundSheet(selection: current),
        );
    if (!mounted || result == null) {
      return;
    }
    switch (result) {
      case BrewThemeSelected(:final int themeId):
        _applyBackground(BrewBackgroundSelection.theme(themeId));
      case BrewCustomColorSelected(:final Color color):
        _applyBackground(BrewBackgroundSelection.custom(color));
      case BrewGalleryRequested():
        await _pickBackgroundImage();
    }
  }

  Future<void> _pickBackgroundImage() async {
    try {
      final BrewBackgroundSelection? selection = await _store
          .pickAndSaveBackgroundImage();
      if (!mounted || selection == null) {
        return;
      }
      setState(() {
        _background = selection;
        _useStudioStyle = false;
      });
      widget.onBackgroundChanged?.call(selection);
      unawaited(_persistSceneStyle(false));
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('เลือกรูปพื้นหลังไม่สำเร็จ')),
      );
    }
  }

  BrewViewState _demoState() {
    final DemoBrewController c = _demo;
    final bool brewing = c.isBrewing;
    final DripRecipe? recipe = _recipeSelection?.recipe;
    return BrewViewState(
      demoMode: true,
      lightOn: _lightOn,
      weightGrams: c.extractedGrams,
      elapsed: c.elapsed,
      // The reference shows the live flow while pouring and 0.0 at rest.
      flowGramsPerSecond: brewing ? c.flowGramsPerSecond : 0.0,
      targetGrams: c.targetGrams,
      // A selected recipe sets the dose; without one the v3 prototype dose
      // (16 g) stays as before.
      doseGrams: recipe?.doseG ?? kBrewV3PrototypeDoseGrams,
      isBrewing: brewing,
      primaryLabel: brewing ? kBrewV3StopLabel : kBrewV3StartLabel,
      canReset: c.canReset,
    );
  }

  /// Real Scale Mode: the recipe only contributes its planned dose/target
  /// (recipe values, not readings). Live weight, flow and elapsed time come
  /// from the app-level BLE session's decoded `FFB2` frames and stay null
  /// (honest placeholders) until a valid reading exists in this session.
  BrewConnectionBadgeStatus _badgeStatus(BleConnectController c) =>
      switch (c.phase) {
        BleConnectPhase.connected => BrewConnectionBadgeStatus.connected,
        BleConnectPhase.requestingPermission ||
        BleConnectPhase.scanning ||
        BleConnectPhase.connecting ||
        BleConnectPhase.reconnecting => BrewConnectionBadgeStatus.searching,
        BleConnectPhase.idle ||
        BleConnectPhase.permissionDenied ||
        BleConnectPhase.bluetoothOff ||
        BleConnectPhase.unsupported ||
        BleConnectPhase.scanFinished ||
        BleConnectPhase.linkLost ||
        BleConnectPhase.failed => BrewConnectionBadgeStatus.disconnected,
      };

  BrewCompactHudState? _realHud(BleConnectController c, DripRecipe? recipe) {
    final RealBrewPhase phase = _realEngine.phase;
    String? banner;
    bool warning = false;
    if (_realEngine.disconnectedDuringBrew) {
      banner = 'ตาชั่งหลุด — เวลาเดินต่อ (ไม่สร้างน้ำหนักจำลอง)';
      warning = true;
    } else {
      switch (phase) {
        case RealBrewPhase.countdown:
          banner = 'เริ่มใน ${_realEngine.countdownRemainingSeconds}…';
        case RealBrewPhase.needsTare:
          banner = 'กด Tare ที่ตาชั่ง (ต้องใกล้ 0 ±0.5 g)';
          warning = true;
        case RealBrewPhase.readyToPour:
          banner = 'พร้อมริน — เริ่มรินเพื่อจับเวลา';
        case RealBrewPhase.completed:
          banner = 'ชงเสร็จแล้ว';
        case RealBrewPhase.stopped:
          banner = 'หยุดการชงแล้ว';
        case RealBrewPhase.idle:
        case RealBrewPhase.brewing:
          break;
      }
    }

    if (recipe == null && banner == null) {
      return null;
    }
    final double? target = _realEngine.currentCumulativeTargetG;
    final double? remaining = _realEngine.remainingToStepTargetG;
    final int? countdown = _realEngine.nextStepCountdownSeconds;
    return BrewCompactHudState(
      stepLabel: recipe == null
          ? null
          : '${_realEngine.currentStepIndex + 1}/${recipe.steps.length}',
      targetLabel: target == null ? null : '${formatDripGrams(target)} g',
      remainingLabel: remaining == null
          ? '—'
          : '${formatDripGrams(remaining)} g',
      countdownLabel: phase == RealBrewPhase.completed
          ? 'เสร็จ'
          : (countdown == null ? '—' : formatDripClock(countdown)),
      bannerText: banner,
      bannerIsWarning: warning,
    );
  }

  BrewViewState _guidedState() {
    final GuidedPlan? plan = _guidedPlan;
    final GuidedBrewSession? session = _guidedSession;
    final bool noScale = _scaleMode.isNoScale;
    final String badgeLabel = noScale ? 'ไม่มีตาชั่ง' : 'ตาชั่งธรรมดา';
    final Color badgeDot = noScale
        ? const Color(0xFF5BC0EB)
        : BrewV3Colors.targetGreen;

    if (plan == null) {
      return BrewViewState(
        demoMode: false,
        lightOn: _lightOn,
        weightGrams: null,
        elapsed: null,
        flowGramsPerSecond: 0,
        targetGrams: null,
        doseGrams: null,
        isBrewing: false,
        primaryLabel: kBrewV3StartLabel,
        canReset: false,
        isTargetMode: true,
        isNoScale: noScale,
        targetBadgeText: noScale ? 'เป้า · ค่าประมาณ' : 'เป้า',
        rightSlotLabel: 'ความเร็วแนะนำ',
        rightSlotValue: '--',
        targetRatioText: '--',
        targetSubtitleText: 'เลือกโปรไฟล์ดริปเพื่อเริ่ม',
        modeBadgeLabel: badgeLabel,
        modeBadgeDotColor: badgeDot,
        hud: const BrewCompactHudState(
          bannerText: 'กด “โปรไฟล์ดริป” เพื่อเลือกสูตรก่อนกด Start',
        ),
      );
    }

    final double elapsedSec = session?.elapsedSecondsAt(_now()) ?? 0.0;
    final double targetNow = session != null
        ? plan.targetAt(elapsedSec)
        : 0.0;
    final GuidedStepPlan step = plan.stepAt(elapsedSec);
    final bool isPouringNow = session != null &&
        !_guidedPaused &&
        !_guidedFinished &&
        step.isPouringAt(elapsedSec);
    final double recFlow = (step.pours && step.pourDurationSec > 0)
        ? step.deltaGrams / step.pourDurationSec
        : 0.0;

    String? banner;
    if (_guidedCountdownActive && _guidedCountdownStartedAt != null) {
      final double passed =
          _now().difference(_guidedCountdownStartedAt!).inMicroseconds /
          Duration.microsecondsPerSecond;
      final int rem = math.max(1, (3 - passed).ceil());
      banner = 'เริ่มใน $rem…';
    } else if (_guidedPaused) {
      banner = 'พักชั่วคราว';
    } else if (_guidedFinished) {
      banner = 'ชงเสร็จแล้ว';
    }

    final String subtitle = noScale
        ? '${guidedSpoonsText(plan.doseGrams, _guidedSettings.gramsPerSpoon)} · '
              '${guidedMarksText(plan.totalWaterGrams.toDouble(), _guidedSettings.mlPerMark)} · '
              '${formatDripClock(elapsedSec.floor())}'
        : 'เป้าจาก ${plan.totalWaterGrams} g · ${formatDripClock(elapsedSec.floor())}';

    final String? headlineOverride = noScale
        ? guidedMarksText(targetNow, _guidedSettings.mlPerMark)
        : null;
    final String tempText = step.tempC != null
        ? '${step.tempC} °C'
        : plan.recipe.tempLabel;
    final int nextCountdown = session == null
        ? step.nextAtSec
        : math.max(0, (step.nextAtSec - elapsedSec).ceil());
    final double stepRemainingG = math.max(0.0, step.targetGrams - targetNow);

    return BrewViewState(
      demoMode: false,
      lightOn: _lightOn,
      weightGrams: targetNow,
      elapsed: Duration(milliseconds: (elapsedSec * 1000).round()),
      flowGramsPerSecond: isPouringNow ? recFlow : 0.0,
      targetGrams: plan.totalWaterGrams.toDouble(),
      doseGrams: plan.doseGrams,
      isBrewing: isPouringNow,
      primaryLabel: _isGuidedActive ? kBrewV3StopLabel : kBrewV3StartLabel,
      canReset: _guidedFinished || _guidedPaused,
      isTargetMode: true,
      isNoScale: noScale,
      targetBadgeText: noScale ? 'เป้า · ค่าประมาณ' : 'เป้า',
      rightSlotLabel: 'ความเร็วแนะนำ',
      rightSlotValue: isPouringNow
          ? '${recFlow.toStringAsFixed(1)} g/s'
          : (session != null && !_guidedFinished ? 'หยุดริน' : '${recFlow.toStringAsFixed(1)} g/s'),
      targetRatioText: plan.recipe.ratioText,
      targetSubtitleText: subtitle,
      noScaleHeadlineOverride: headlineOverride,
      modeBadgeLabel: badgeLabel,
      modeBadgeDotColor: badgeDot,
      hud: BrewCompactHudState(
        stepLabel: '${step.index + 1}/${plan.steps.length}',
        targetLabel: noScale
            ? guidedMarksText(step.targetGrams.toDouble(), _guidedSettings.mlPerMark)
            : '${step.targetGrams} g',
        tempLabel: tempText,
        remainingLabel: noScale
            ? guidedMarksText(stepRemainingG, _guidedSettings.mlPerMark)
            : '${formatDripGrams(stepRemainingG)} g',
        countdownLabel: _guidedFinished ? 'เสร็จ' : formatDripClock(nextCountdown),
        actionLabel: step.action,
        bannerText: banner,
      ),
    );
  }

  BrewViewState _realState() {
    final DripRecipe? recipe = _recipeSelection?.recipe;
    final BleConnectController c = _bleController;
    final BleDeviceInfo? device = c.selectedDevice;
    final bool connected = c.phase == BleConnectPhase.connected;
    final String? status = device == null
        ? (c.phase == BleConnectPhase.scanning ? 'กำลังค้นหาตาชั่ง…' : null)
        : switch (c.phase) {
            BleConnectPhase.connected =>
              'เชื่อมต่อแล้ว · ${device.displayName}',
            BleConnectPhase.connecting =>
              'กำลังเชื่อมต่อ · ${device.displayName}',
            BleConnectPhase.reconnecting =>
              'กำลังเชื่อมต่อใหม่ · ${device.displayName}',
            BleConnectPhase.linkLost =>
              'การเชื่อมต่อหลุด · ${device.displayName}',
            _ => null,
          };
    return BrewViewState.realLive(
      lightOn: _lightOn,
      plannedDoseGrams: recipe?.doseG,
      plannedTargetGrams: recipe?.waterG,
      weightGrams: connected ? c.weightGrams : null,
      elapsed: _realEngine.elapsed,
      flowGramsPerSecond: connected ? c.flowGramsPerSecond : null,
      isBrewing: _realEngine.isBrewing,
      primaryLabel: _realPrimaryLabel(),
      canReset: _realEngine.canReset,
      scaleConnected: connected,
      scaleStatusText: status,
      connectionStatus: _badgeStatus(c),
      hud: _realHud(c, recipe),
    );
  }

  /// Graph data. Demo history only ever enters via the Demo branch; Real Scale
  /// Mode maps the controller's real decoded samples ([ScaleSample]) and never
  /// mixes in simulated data. With an active recipe both modes get its step
  /// target lines and plan duration.
  BrewChartData _chartData(bool demoMode) {
    final DripRecipe? recipe = _recipeSelection?.recipe;
    final List<BrewChartStepTarget> stepTargets = recipe == null
        ? const <BrewChartStepTarget>[]
        : <BrewChartStepTarget>[
            for (final DripRecipeStep step in recipe.steps)
              BrewChartStepTarget(
                atSeconds: step.atSec.toDouble(),
                grams: step.pourToG,
              ),
          ];
    final double? plannedSeconds = recipe?.totalSec.toDouble();
    if (demoMode) {
      return BrewChartData(
        samples: List<BrewChartSample>.unmodifiable(_chartSamples),
        targetGrams: _demo.targetGrams,
        stepTargets: stepTargets,
        plannedSeconds: plannedSeconds,
      );
    }
    if (_scaleMode.isGuided) {
      final GuidedPlan? plan = _guidedPlan;
      final double? head = _guidedSession?.elapsedSecondsAt(_now());
      return BrewChartData(
        isPlanMode: true,
        planSamples: _guidedPlanSamples,
        playheadSeconds: head,
        targetGrams: plan?.totalWaterGrams.toDouble(),
        stepTargets: stepTargets,
        plannedSeconds: plan?.totalSec.toDouble() ?? plannedSeconds,
      );
    }
    final List<BrewChartSample> realSamples = _realEngine.samples;
    if (recipe == null && realSamples.isEmpty) {
      return BrewChartData.empty;
    }
    // Real Scale Mode: engine-recorded real samples plus recipe plan lines.
    return BrewChartData(
      samples: List<BrewChartSample>.unmodifiable(realSamples),
      targetGrams: recipe?.waterG,
      stepTargets: stepTargets,
      plannedSeconds: plannedSeconds,
    );
  }

  /// Recipe guidance for the panel. Elapsed time comes from Demo in Demo Mode
  /// and from [RealBrewEngine] in Real Scale Mode (null until pouring begins).
  DripBrewProgress? _recipeProgress() {
    final DripRecipeSelection? selection = _recipeSelection;
    if (selection == null) {
      return null;
    }
    if (_demoMode) {
      final bool completed = _demo.status == BrewStatus.completed;
      return DripBrewProgress(
        recipe: selection.recipe,
        disclaimerTh: selection.disclaimerTh,
        elapsedSeconds:
            _demo.elapsed.inMicroseconds / Duration.microsecondsPerSecond,
        isBrewing: _demo.isBrewing,
        isCompleted: completed,
      );
    }
    if (_scaleMode.isGuided) {
      final GuidedBrewSession? session = _guidedSession;
      final double elapsedSec = session?.elapsedSecondsAt(_now()) ?? 0.0;
      return DripBrewProgress(
        recipe: selection.recipe,
        disclaimerTh: selection.disclaimerTh,
        elapsedSeconds: elapsedSec,
        isBrewing: session != null && !_guidedPaused && !_guidedFinished,
        isCompleted: _guidedFinished,
      );
    }
    final Duration? realElapsed = _realEngine.elapsed;
    return DripBrewProgress(
      recipe: selection.recipe,
      disclaimerTh: selection.disclaimerTh,
      elapsedSeconds: realElapsed == null
          ? null
          : realElapsed.inMicroseconds / Duration.microsecondsPerSecond,
      isBrewing: _realEngine.isBrewing,
      isCompleted: _realEngine.phase == RealBrewPhase.completed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool demoMode = _demoMode;
    final BrewViewState state = _liveState.value;
    final bool realConnected =
        _bleController.phase == BleConnectPhase.connected;
    final VoidCallback? onPrimary;
    final VoidCallback? onReset;
    if (demoMode) {
      onPrimary = _demo.primaryAction;
      onReset = _demo.canReset ? _resetDemo : null;
    } else if (_scaleMode.isGuided) {
      onPrimary = _guidedPlan != null ? _handleGuidedPrimary : null;
      onReset = (_guidedFinished || _guidedPaused) ? _handleGuidedReset : null;
    } else {
      onPrimary = (realConnected || _realEngine.isActive)
          ? _handleRealPrimary
          : null;
      onReset = _realEngine.canReset ? _handleRealReset : null;
    }
    return BrewV3View(
      state: state,
      phaseTurns: const AlwaysStoppedAnimation<double>(0),
      liveState: _liveState,
      visuals: _visuals,
      chart: _chartDataNotifier.value,
      chartListenable: _chartDataNotifier,
      recipeProgress: _recipeProgressNotifier.value,
      recipeProgressListenable: _recipeProgressNotifier,
      background: _background,
      useStudioPhoto: _effectiveUseStudioStyle,
      onToggleSceneStyle: _toggleSceneStyle,
      gearConfig: _gearConfig,
      onLampTap: _toggleLamp,
      onConnect: _openModeSheet,
      onOpenBluetooth: _scaleMode == ScaleMode.bluetooth && !_demoMode
          ? _openBleConnect
          : null,
      onToggleMode: _toggleMode,
      onPrimary: onPrimary,
      onReset: onReset,
      onOpenRecipes: _openRecipes,
      voiceMuted: _voiceCoach.isMuted,
      onToggleVoice: _toggleVoice,
      onClearRecipe: _recipeSelection == null ? null : _clearRecipe,
      onBackgroundLongPress: _openBackgroundSheet,
    );
  }
}
