import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../recipes/drip_recipe.dart';
import '../ui_v3/brew_v3_chart.dart';
import 'brew_voice_coach.dart';

/// Phase of the real-scale auto-brew state machine (Round B item 8).
enum RealBrewPhase {
  /// Connected or offline, waiting for the user to press Start.
  idle,

  /// 3-second countdown right after pressing Start.
  countdown,

  /// Countdown finished, but scale weight is not near 0 (±0.5 g): prompts
  /// "กด Tare ที่ตาชั่ง" without ever sending a write command to the scale.
  needsTare,

  /// Weight is near 0; waiting for sustained pour (`>= +1.0 g`) to start the
  /// brew timer automatically.
  readyToPour,

  /// Timer is running (continues even if Bluetooth disconnects mid-brew).
  brewing,

  /// Stopped manually by the user before completion.
  stopped,

  /// Finished automatically when recipe time elapsed and the scale stabilized.
  completed,
}

/// Thresholds specified by Round B.
const int kRealBrewCountdownSeconds = 3;
const double kRealBrewTareToleranceGrams = 0.5;
const double kRealBrewPourStartGrams = 1.0;
const int kRealBrewPourConfirmPackets = 2;
const Duration kRealBrewFlowHintCooldown = Duration(seconds: 5);

/// Pure state machine driving real-scale brewing, step pacing, completion
/// detection, chart recording and Thai voice cues.
///
/// Safety guarantees:
///  * **never** talks to BLE or issues any write/tare command;
///  * **never** fabricates weight when the scale disconnects mid-brew;
///  * timer continues on wall-clock during a disconnect so returning to the
///    scale resumes at the real elapsed time.
class RealBrewEngine extends ChangeNotifier {
  RealBrewEngine({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  RealBrewPhase _phase = RealBrewPhase.idle;
  DripRecipe? _recipe;
  bool _connected = false;
  bool _hadDisconnect = false;

  // Live readings from the scale (null while disconnected / before first frame).
  double? _weightGrams;
  double? _flowGramsPerSecond;
  bool _readingStable = false;

  // Timing anchors (wall-clock, never drift).
  DateTime? _countdownStartedAt;
  DateTime? _brewStartedAt;
  Duration _frozenElapsed = Duration.zero;
  double _tareBaselineGrams = 0.0;
  int _pourConfirmCount = 0;

  // Recorded history for this brew (starts only when pouring begins!).
  final List<BrewChartSample> _samples = <BrewChartSample>[];
  final List<BrewVoiceCue> _pendingCues = <BrewVoiceCue>[];

  // One-shot cue flags per step index.
  int _lastAnnouncedStep = -1;
  int _lastNearTargetStep = -1;
  int _lastReachedTargetStep = -1;
  int _lastPrepareNextStep = -1;
  int _lastCountdownSpoken = 0;
  DateTime? _lastFlowHintAt;

  RealBrewPhase get phase => _phase;
  DripRecipe? get recipe => _recipe;
  bool get isConnected => _connected;
  bool get hadDisconnect => _hadDisconnect;
  bool get isActive =>
      _phase == RealBrewPhase.countdown ||
      _phase == RealBrewPhase.needsTare ||
      _phase == RealBrewPhase.readyToPour ||
      _phase == RealBrewPhase.brewing;
  bool get isBrewing => _phase == RealBrewPhase.brewing;
  bool get isRunningOrBrewing => isActive;
  bool get canReset =>
      _phase == RealBrewPhase.stopped || _phase == RealBrewPhase.completed;

  /// True when Bluetooth dropped during an active brew (warning banner shown).
  bool get disconnectedDuringBrew => isActive && !_connected;

  double? get weightGrams => _connected ? _weightGrams : null;
  double? get flowGramsPerSecond => _connected ? _flowGramsPerSecond : null;
  bool get readingStable => _connected && _readingStable;

  /// Elapsed brew duration. Null before pouring actually starts (idle /
  /// countdown / needsTare / readyToPour) so the timer never ticks at 0 g.
  Duration? get elapsed {
    if (_phase == RealBrewPhase.brewing) {
      final DateTime? started = _brewStartedAt;
      if (started == null) {
        return Duration.zero;
      }
      final Duration diff = _clock().difference(started);
      return diff.isNegative ? Duration.zero : diff;
    }
    if (_phase == RealBrewPhase.stopped || _phase == RealBrewPhase.completed) {
      return _frozenElapsed;
    }
    return null;
  }

  double get elapsedSeconds =>
      (elapsed?.inMicroseconds ?? 0) / Duration.microsecondsPerSecond;

  int get countdownRemainingSeconds {
    if (_phase != RealBrewPhase.countdown) {
      return 0;
    }
    final DateTime? start = _countdownStartedAt;
    if (start == null) {
      return kRealBrewCountdownSeconds;
    }
    final double passed =
        _clock().difference(start).inMicroseconds /
        Duration.microsecondsPerSecond;
    return math.max(0, (kRealBrewCountdownSeconds - passed).ceil());
  }

  int get currentStepIndex {
    final DripRecipe? r = _recipe;
    if (r == null || r.steps.isEmpty) {
      return 0;
    }
    return r.stepIndexAt(elapsedSeconds);
  }

  DripRecipeStep? get currentStep {
    final DripRecipe? r = _recipe;
    if (r == null || r.steps.isEmpty) {
      return null;
    }
    return r.steps[currentStepIndex];
  }

  double? get currentCumulativeTargetG {
    final DripRecipeStep? step = currentStep;
    if (step != null) {
      return step.pourToG;
    }
    return _recipe?.waterG;
  }

  double? get remainingToStepTargetG {
    final double? target = currentCumulativeTargetG;
    final double? w = weightGrams;
    if (target == null || w == null) {
      return null;
    }
    return math.max(0.0, target - w);
  }

  int? get nextStepCountdownSeconds {
    final DripRecipe? r = _recipe;
    if (r == null || r.steps.isEmpty || _phase != RealBrewPhase.brewing) {
      return null;
    }
    final double nowSec = elapsedSeconds;
    for (int i = 0; i < r.steps.length; i++) {
      if (r.steps[i].atSec > nowSec + 1e-9) {
        return math.max(0, (r.steps[i].atSec - nowSec).ceil());
      }
    }
    return math.max(0, (r.totalSec - nowSec).ceil());
  }

  String? get nextStepCountdownCaption {
    final DripRecipe? r = _recipe;
    if (r == null || r.steps.isEmpty) {
      return null;
    }
    if (_phase == RealBrewPhase.completed) {
      return 'เสร็จสิ้น';
    }
    if (_phase != RealBrewPhase.brewing) {
      return null;
    }
    final double nowSec = elapsedSeconds;
    for (int i = 0; i < r.steps.length; i++) {
      if (r.steps[i].atSec > nowSec + 1e-9) {
        return 'ขั้น ${i + 1} · ${formatDripClock(r.steps[i].atSec)}';
      }
    }
    return 'จบ · ${formatDripClock(r.totalSec)}';
  }

  List<BrewChartSample> get samples =>
      List<BrewChartSample>.unmodifiable(_samples);

  /// Drains queued voice cues so the UI layer hands them to [BrewVoiceCoach].
  List<BrewVoiceCue> takePendingCues() {
    if (_pendingCues.isEmpty) {
      return const <BrewVoiceCue>[];
    }
    final List<BrewVoiceCue> copy = List<BrewVoiceCue>.of(_pendingCues);
    _pendingCues.clear();
    return copy;
  }

  void setRecipe(DripRecipe? recipe) {
    if (identical(_recipe, recipe)) {
      return;
    }
    _recipe = recipe;
    if (!isActive) {
      reset();
      return;
    }
    notifyListeners();
  }

  /// Called when BLE connection state changes.
  void updateConnection({required bool connected}) {
    if (_connected == connected) {
      return;
    }
    _connected = connected;
    if (!connected) {
      // Never fabricate weights on disconnect; clear live reading only.
      _weightGrams = null;
      _flowGramsPerSecond = null;
      _readingStable = false;
      _pourConfirmCount = 0;
      if (isActive) {
        _hadDisconnect = true;
        _enqueue(
          const BrewVoiceCue(
            text: 'ตาชั่งหลุดการเชื่อมต่อ กรุณารอสักครู่',
            priority: BrewCuePriority.high,
          ),
        );
      }
    }
    notifyListeners();
  }

  /// Starts a brew (only allowed when connected and not already active).
  bool start() {
    if (!_connected || isActive) {
      return false;
    }
    _clearBrewData();
    _phase = RealBrewPhase.countdown;
    _countdownStartedAt = _clock();
    _lastCountdownSpoken = kRealBrewCountdownSeconds;
    _enqueue(
      BrewVoiceCue(
        text: '$kRealBrewCountdownSeconds',
        priority: BrewCuePriority.normal,
      ),
    );
    notifyListeners();
    return true;
  }

  /// Manually stops an active brew and freezes elapsed time + graph samples.
  void stop() {
    if (!isActive) {
      return;
    }
    if (_phase == RealBrewPhase.brewing) {
      _frozenElapsed = elapsed ?? Duration.zero;
      _samples.add(
        BrewChartSample(
          elapsed: _frozenElapsed,
          weightGrams: _weightGrams ?? (_samples.isEmpty ? 0.0 : _samples.last.weightGrams),
          flowGramsPerSecond: 0.0,
        ),
      );
      _phase = RealBrewPhase.stopped;
    } else {
      // Cancelling during countdown / needsTare / readyToPour returns to idle.
      _clearBrewData();
      _phase = RealBrewPhase.idle;
    }
    notifyListeners();
  }

  /// Resets a stopped/completed brew back to idle. Never writes to the scale.
  void reset() {
    if (isActive) {
      return;
    }
    _clearBrewData();
    _phase = RealBrewPhase.idle;
    notifyListeners();
  }

  /// Feeds one decoded real-scale packet into the engine (never throttled).
  void onReading({
    required double grams,
    required double? flowGramsPerSecond,
    required bool stable,
  }) {
    if (!_connected) {
      _connected = true;
    }
    _weightGrams = grams;
    _flowGramsPerSecond = flowGramsPerSecond;
    _readingStable = stable;

    final DateTime now = _clock();
    switch (_phase) {
      case RealBrewPhase.countdown:
        _advanceCountdown(now);
      case RealBrewPhase.needsTare:
        if (grams.abs() <= kRealBrewTareToleranceGrams) {
          _enterReadyToPour(grams);
        }
      case RealBrewPhase.readyToPour:
        if (grams - _tareBaselineGrams >= kRealBrewPourStartGrams) {
          _pourConfirmCount++;
          if (_pourConfirmCount >= kRealBrewPourConfirmPackets) {
            _beginBrewing(now, grams, flowGramsPerSecond ?? 0.0);
          }
        } else {
          _pourConfirmCount = 0;
        }
      case RealBrewPhase.brewing:
        _recordSample(now, grams, flowGramsPerSecond ?? 0.0);
        _evaluateBrewProgress(now, grams, flowGramsPerSecond, stable);
      case RealBrewPhase.idle:
      case RealBrewPhase.stopped:
      case RealBrewPhase.completed:
        break;
    }
    notifyListeners();
  }

  /// Periodic timer tick (wall-clock anchored): advances countdown, steps,
  /// prepare warnings and completion checks even between packets.
  void tick() {
    if (!isActive) {
      return;
    }
    final DateTime now = _clock();
    if (_phase == RealBrewPhase.countdown) {
      final bool changed = _advanceCountdown(now);
      if (changed) {
        notifyListeners();
      }
      return;
    }
    if (_phase == RealBrewPhase.brewing) {
      final bool changed = _evaluateBrewProgress(
        now,
        _weightGrams,
        _flowGramsPerSecond,
        _readingStable,
      );
      if (changed) {
        notifyListeners();
      }
    }
  }

  bool _advanceCountdown(DateTime now) {
    final DateTime? start = _countdownStartedAt;
    if (start == null) {
      return false;
    }
    final double passed =
        now.difference(start).inMicroseconds / Duration.microsecondsPerSecond;
    final int remaining = math.max(0, (kRealBrewCountdownSeconds - passed).ceil());
    if (remaining > 0 && remaining < _lastCountdownSpoken) {
      _lastCountdownSpoken = remaining;
      _enqueue(BrewVoiceCue(text: '$remaining'));
      return true;
    }
    if (passed >= kRealBrewCountdownSeconds) {
      final double? w = _weightGrams;
      if (w == null || w.abs() > kRealBrewTareToleranceGrams) {
        _phase = RealBrewPhase.needsTare;
        _enqueue(
          const BrewVoiceCue(
            text: 'กด Tare ที่ตาชั่ง',
            priority: BrewCuePriority.high,
          ),
        );
      } else {
        _enterReadyToPour(w);
      }
      return true;
    }
    return false;
  }

  void _enterReadyToPour(double baselineGrams) {
    _tareBaselineGrams = baselineGrams;
    _pourConfirmCount = 0;
    _phase = RealBrewPhase.readyToPour;
    _enqueue(
      const BrewVoiceCue(
        text: 'เริ่มรินได้',
        priority: BrewCuePriority.high,
      ),
    );
  }

  void _beginBrewing(DateTime now, double grams, double flow) {
    _phase = RealBrewPhase.brewing;
    _brewStartedAt = now;
    _frozenElapsed = Duration.zero;
    _samples.clear();
    _samples.add(
      BrewChartSample(
        elapsed: Duration.zero,
        weightGrams: grams,
        flowGramsPerSecond: flow,
      ),
    );
    _lastAnnouncedStep = -1;
    _lastNearTargetStep = -1;
    _lastReachedTargetStep = -1;
    _lastPrepareNextStep = -1;
    _lastFlowHintAt = null;
    _announceStepIfNeeded(0);
  }

  void _recordSample(DateTime now, double grams, double flow) {
    final DateTime? started = _brewStartedAt;
    if (started == null) {
      return;
    }
    Duration diff = now.difference(started);
    if (diff.isNegative) {
      diff = Duration.zero;
    }
    if (_samples.isEmpty ||
        diff - _samples.last.elapsed >= kBrewV3ChartSampleInterval) {
      _samples.add(
        BrewChartSample(
          elapsed: diff,
          weightGrams: grams,
          flowGramsPerSecond: flow,
        ),
      );
    }
  }

  bool _evaluateBrewProgress(
    DateTime now,
    double? grams,
    double? flow,
    bool stable,
  ) {
    final DripRecipe? r = _recipe;
    if (r == null || r.steps.isEmpty) {
      return false;
    }
    final double nowSec = elapsedSeconds;
    final int stepIdx = r.stepIndexAt(nowSec);
    bool changed = false;

    if (stepIdx != _lastAnnouncedStep) {
      _announceStepIfNeeded(stepIdx);
      changed = true;
    }

    // Prepare warning ~3 s before the next step.
    if (stepIdx + 1 < r.steps.length && _lastPrepareNextStep != stepIdx) {
      final double remSec = r.steps[stepIdx + 1].atSec - nowSec;
      if (remSec <= 3.0 && remSec > 0.0) {
        _lastPrepareNextStep = stepIdx;
        _enqueue(const BrewVoiceCue(text: 'เตรียมรินรอบต่อไป'));
        changed = true;
      }
    }

    // Weight-based coaching cues only when live data exists.
    if (grams != null) {
      final double target = r.steps[stepIdx].pourToG;
      final double remaining = target - grams;
      if (remaining > 0 && remaining <= 10.0 && _lastNearTargetStep != stepIdx) {
        _lastNearTargetStep = stepIdx;
        _enqueue(const BrewVoiceCue(text: 'อีก 10 กรัม'));
        changed = true;
      }
      if (remaining <= 0.5 && _lastReachedTargetStep != stepIdx) {
        _lastReachedTargetStep = stepIdx;
        _enqueue(
          const BrewVoiceCue(
            text: 'พอแล้ว',
            priority: BrewCuePriority.high,
          ),
        );
        changed = true;
      }

      // Flow hint compared against this step's required average flow rate.
      if (flow != null && remaining > 10.0) {
        final DateTime? lastHint = _lastFlowHintAt;
        if (lastHint == null ||
            now.difference(lastHint) >= kRealBrewFlowHintCooldown) {
          final double stepStart = r.steps[stepIdx].atSec.toDouble();
          final double stepEnd = (stepIdx + 1 < r.steps.length
                  ? r.steps[stepIdx + 1].atSec
                  : r.totalSec)
              .toDouble();
          final double prevTarget = stepIdx > 0 ? r.steps[stepIdx - 1].pourToG : 0.0;
          final double stepDuration = math.max(1.0, stepEnd - stepStart);
          // Most pours finish in ~60% of the step window (allowing drawdown).
          final double expectedFlow = math.max(
            0.5,
            (target - prevTarget) / math.max(3.0, stepDuration * 0.6),
          );
          if (flow > expectedFlow * 1.65) {
            _lastFlowHintAt = now;
            _enqueue(
              const BrewVoiceCue(
                text: 'ช้าลงหน่อย',
                priority: BrewCuePriority.hint,
                isFlowHint: true,
              ),
            );
            changed = true;
          } else if (flow > 0.3 && flow < expectedFlow * 0.5) {
            _lastFlowHintAt = now;
            _enqueue(
              const BrewVoiceCue(
                text: 'เร่งขึ้นหน่อย',
                priority: BrewCuePriority.hint,
                isFlowHint: true,
              ),
            );
            changed = true;
          }
        }
      }
    }

    // Complete automatically once total time is reached AND weight is stable
    // (only while connected so we never fake completion during a drop).
    if (_connected && nowSec >= r.totalSec && stable) {
      _frozenElapsed = elapsed ?? Duration(seconds: r.totalSec);
      _phase = RealBrewPhase.completed;
      _enqueue(
        const BrewVoiceCue(
          text: 'ชงเสร็จแล้ว',
          priority: BrewCuePriority.high,
        ),
      );
      return true;
    }

    return changed;
  }

  void _announceStepIfNeeded(int stepIdx) {
    final DripRecipe? r = _recipe;
    if (r == null || stepIdx < 0 || stepIdx >= r.steps.length) {
      return;
    }
    _lastAnnouncedStep = stepIdx;
    final String target = formatDripGrams(r.steps[stepIdx].pourToG);
    _enqueue(BrewVoiceCue(text: 'รินถึง $target กรัม'));
  }

  void _clearBrewData() {
    _countdownStartedAt = null;
    _brewStartedAt = null;
    _frozenElapsed = Duration.zero;
    _tareBaselineGrams = 0.0;
    _pourConfirmCount = 0;
    _hadDisconnect = false;
    _samples.clear();
    _pendingCues.clear();
    _lastAnnouncedStep = -1;
    _lastNearTargetStep = -1;
    _lastReachedTargetStep = -1;
    _lastPrepareNextStep = -1;
    _lastCountdownSpoken = 0;
    _lastFlowHintAt = null;
  }

  void _enqueue(BrewVoiceCue cue) {
    _pendingCues.add(cue);
  }
}
