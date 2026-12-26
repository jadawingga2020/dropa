import 'dart:math' as math;

import '../recipes/drip_recipe.dart';

/// โหมดนำดริป (guided drip mode) — pure logic, no Flutter or plugin imports.
///
/// A guided brew never reads a scale and never pretends to: the big moving
/// number is a **target** (เป้า) computed from the recipe timeline, not a
/// measured weight. The session clock is anchored to the wall clock
/// (`DateTime Function()`), so switching apps or pausing never makes time
/// drift.
///
/// Spec: `docs/guided/DROPA_GUIDED_MODE.md` (+ behaviour prototype
/// `docs/guided/dropa_guided_mode.html`).

/// Dose the user can enter / step to in guided mode.
const double kGuidedMinDoseGrams = 8.0;
const double kGuidedMaxDoseGrams = 40.0;

/// Pacing: pour fast enough to cover the step's water at about 5 g/s...
const double kGuidedPourRateGramsPerSecond = 5.0;

/// ...but take at least 5 s for a pour step, and finish pouring at least 3 s
/// before the next step starts.
const double kGuidedMinPourSeconds = 5.0;
const double kGuidedStopBeforeNextStepSeconds = 3.0;

/// "เตรียมตัว" cue lead time before the next step / the end.
const double kGuidedWarningLeadSeconds = 3.0;

/// Shows `"เวลาโดยประมาณ"` for recipes whose timing is estimated.
const String kGuidedEstimatedTimingLabel = 'เวลาโดยประมาณ';

/// Label used for the big moving target so it can never be mistaken for a
/// measured weight.
const String kGuidedScaleTargetLabel = 'เป้าน้ำหนักสะสม';
const String kGuidedScaleTargetCaption = 'ตัวเลขวิ่งคือเป้าตามเวลา ไม่ใช่ค่าน้ำหนักจริงจากตาชั่ง';

/// No-scale (spoon / pitcher mark) wording.
const String kGuidedApproxLabel = 'ค่าประมาณ';
const String kGuidedApproxCaption = 'โหมดตวงช้อน/ขีดเหยือก · ค่าประมาณ ไม่ใช่การชั่งน้ำหนัก';

/// Clamps a dose into the allowed 8–40 g range.
double clampGuidedDose(double doseGrams) {
  if (!doseGrams.isFinite) {
    return 15.0;
  }
  return doseGrams.clamp(kGuidedMinDoseGrams, kGuidedMaxDoseGrams).toDouble();
}

/// Clamps user settings for the no-scale conversions.
double clampGuidedGramsPerSpoon(double value) =>
    value.isFinite ? value.clamp(1.0, 50.0).toDouble() : 5.0;

double clampGuidedMlPerMark(double value) =>
    value.isFinite ? value.clamp(5.0, 500.0).toDouble() : 50.0;

/// Format used for no-scale estimates: at most one decimal, whole numbers when
/// close to an integer (`3`, `2.4`).
String formatGuidedEstimate(double value) {
  if (!value.isFinite) {
    return '0';
  }
  final double rounded = (value * 10).round() / 10;
  return formatDripGrams(rounded);
}

/// `≈ 3 ช้อน` for [grams] of coffee using the user's grams-per-spoon setting.
String guidedSpoonsText(double grams, double gramsPerSpoon) {
  final double perSpoon = gramsPerSpoon > 0 ? gramsPerSpoon : 5.0;
  return '≈ ${formatGuidedEstimate(grams / perSpoon)} ช้อน';
}

/// `≈ 4 ขีด` for [grams] of water (≈ ml) using the user's ml-per-mark setting.
String guidedMarksText(double gramsOrMl, double mlPerMark) {
  final double perMark = mlPerMark > 0 ? mlPerMark : 50.0;
  return '≈ ${formatGuidedEstimate(gramsOrMl / perMark)} ขีด';
}

/// Thai Buddhist-era date like `24/12/2569`.
String formatGuidedThaiDate(DateTime date) {
  final String day = date.day.toString().padLeft(2, '0');
  final String month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year + 543}';
}

/// One step of a scaled guided plan.
///
/// [targetGrams] is the **cumulative** water target (grams) for the end of
/// this step. [pourStartSec]..[pourEndSec] is the paced window in which the
/// target moves from the previous step's target to this step's target; it
/// always ends at least [kGuidedStopBeforeNextStepSeconds] before [nextAtSec]
/// (unless the recipe's next step starts sooner than that).
class GuidedStepPlan {
  const GuidedStepPlan({
    required this.index,
    required this.atSec,
    required this.targetGrams,
    required this.previousTargetGrams,
    required this.action,
    required this.tempC,
    required this.nextAtSec,
    required this.pourStartSec,
    required this.pourEndSec,
  });

  final int index;
  final int atSec;
  final int targetGrams;
  final int previousTargetGrams;
  final String action;
  final int? tempC;

  /// When the next step starts, or the recipe's total time on the last step.
  final int nextAtSec;
  final double pourStartSec;
  final double pourEndSec;

  int get deltaGrams => targetGrams - previousTargetGrams;
  bool get pours => deltaGrams > 0;
  double get pourDurationSec => pourEndSec - pourStartSec;

  /// 0..1 progress of the paced target within this step's pour window.
  double fractionAt(double elapsedSeconds) {
    if (deltaGrams <= 0 || pourDurationSec <= 0) {
      return 1.0;
    }
    return ((elapsedSeconds - pourStartSec) / pourDurationSec)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  /// Running **target** at [elapsedSeconds] (never a measured weight).
  double targetAt(double elapsedSeconds) {
    if (deltaGrams <= 0) {
      return targetGrams.toDouble();
    }
    return (previousTargetGrams + deltaGrams * fractionAt(elapsedSeconds))
        .clamp(previousTargetGrams.toDouble(), targetGrams.toDouble())
        .toDouble();
  }

  /// True while the target is moving (the "ริน" phase of this step).
  bool isPouringAt(double elapsedSeconds) {
    if (deltaGrams <= 0 || pourDurationSec <= 0) {
      return false;
    }
    return elapsedSeconds >= pourStartSec &&
        elapsedSeconds < pourEndSec - 1e-9;
  }

  /// Time progress through this step (0 at [atSec], 1 at [nextAtSec]).
  double stepProgressAt(double elapsedSeconds) {
    final int span = nextAtSec - atSec;
    if (span <= 0) {
      return 1.0;
    }
    return ((elapsedSeconds - atSec) / span).clamp(0.0, 1.0).toDouble();
  }

  /// Seconds until the next step starts / the brew ends.
  double countdownAt(double elapsedSeconds) => nextAtSec - elapsedSeconds;
}

/// A recipe scaled to the chosen dose.
///
/// Every step's cumulative target is scaled by `dose / recipe.dose_g`, rounded
/// to whole grams, so the total water follows the dose while each step keeps
/// its share of the recipe. The total water is never changed by step feedback.
class GuidedPlan {
  GuidedPlan._({
    required this.recipe,
    required this.doseGrams,
    required this.steps,
    required this.totalWaterGrams,
    required this.totalSec,
  });

  factory GuidedPlan.scale(DripRecipe recipe, double doseGrams) {
    final double dose = clampGuidedDose(doseGrams);
    final double factor = dose / recipe.doseG;
    final int count = recipe.steps.length;
    final List<GuidedStepPlan> steps = <GuidedStepPlan>[];
    int previousTarget = 0;
    for (int i = 0; i < count; i++) {
      final DripRecipeStep source = recipe.steps[i];
      int target = (source.pourToG * factor).round();
      // Targets are cumulative and never decrease.
      if (target < previousTarget) {
        target = previousTarget;
      }
      final int nextAt = i + 1 < count
          ? recipe.steps[i + 1].atSec
          : recipe.totalSec;
      final int delta = target - previousTarget;
      final double start = source.atSec.toDouble();
      double end = start;
      if (delta > 0) {
        final double maxDuration = math.max(
          0.0,
          nextAt - source.atSec - kGuidedStopBeforeNextStepSeconds,
        );
        if (maxDuration > 0) {
          final double desired = math.max(
            delta / kGuidedPourRateGramsPerSecond,
            kGuidedMinPourSeconds,
          );
          end = start + math.min(desired, maxDuration);
        }
      }
      steps.add(
        GuidedStepPlan(
          index: i,
          atSec: source.atSec,
          targetGrams: target,
          previousTargetGrams: previousTarget,
          action: source.action,
          tempC: source.tempC,
          nextAtSec: nextAt,
          pourStartSec: start,
          pourEndSec: end,
        ),
      );
      previousTarget = target;
    }
    return GuidedPlan._(
      recipe: recipe,
      doseGrams: dose,
      steps: List<GuidedStepPlan>.unmodifiable(steps),
      totalWaterGrams: steps.isEmpty ? 0 : steps.last.targetGrams,
      totalSec: recipe.totalSec,
    );
  }

  final DripRecipe recipe;
  final double doseGrams;
  final List<GuidedStepPlan> steps;
  final int totalWaterGrams;
  final int totalSec;

  double get scaleFactor => doseGrams / recipe.doseG;
  bool get timingEstimated => recipe.timingEstimated;

  /// Latest step whose start time is at or before [elapsedSeconds].
  int stepIndexAt(double elapsedSeconds) {
    int index = 0;
    for (int i = 0; i < steps.length; i++) {
      if (steps[i].atSec <= elapsedSeconds + 1e-9) {
        index = i;
      } else {
        break;
      }
    }
    return index;
  }

  GuidedStepPlan stepAt(double elapsedSeconds) =>
      steps[stepIndexAt(elapsedSeconds)];

  /// Running **target** at [elapsedSeconds], clamped to the plan duration.
  double targetAt(double elapsedSeconds) {
    final double t = elapsedSeconds.clamp(0.0, totalSec.toDouble()).toDouble();
    return stepAt(t).targetAt(t);
  }

  /// Big target display value (rounded grams, like the prototype).
  int displayTargetAt(double elapsedSeconds) =>
      targetAt(elapsedSeconds).round().clamp(0, totalWaterGrams).toInt();
}

/// Step-end result chosen by the user: less / just right / more than target.
///
/// Feedback is recorded per step only; it never changes the water total.
enum GuidedPourOutcome {
  under('under', 'น้อยไป'),
  justRight('justRight', 'พอดี'),
  over('over', 'เกิน');

  const GuidedPourOutcome(this.code, this.label);

  final String code;
  final String label;

  static GuidedPourOutcome? fromCode(String? code) {
    for (final GuidedPourOutcome outcome in GuidedPourOutcome.values) {
      if (outcome.code == code) {
        return outcome;
      }
    }
    return null;
  }
}

/// Post-brew taste rating. Each choice maps to ONE adjustment for the next cup
/// (one variable at a time).
enum GuidedTaste {
  balanced('balanced', 'พอดี', 'เก็บสูตรนี้ไว้ได้เลย'),
  sour('sour', 'เปรี้ยวไป', 'แก้วหน้าบดละเอียดขึ้น 1 ระดับ'),
  bitter('bitter', 'ขมไป', 'แก้วหน้าบดหยาบขึ้น 1 ระดับ'),
  weak('weak', 'จางไป', 'แก้วหน้าลดน้ำ หรือเพิ่มผงกาแฟ 1 g'),
  strong('strong', 'เข้มไป', 'แก้วหน้าเพิ่มน้ำเล็กน้อย');

  const GuidedTaste(this.code, this.label, this.advice);

  final String code;
  final String label;

  /// A single, one-at-a-time adjustment for the next cup.
  final String advice;

  static GuidedTaste? fromCode(String? code) {
    for (final GuidedTaste taste in GuidedTaste.values) {
      if (taste.code == code) {
        return taste;
      }
    }
    return null;
  }
}

/// Taste label stored when the user did not choose a taste rating.
const String kGuidedNoTasteLabel = 'ไม่ได้ให้คะแนน';

/// Hint shown before a taste is chosen.
const String kGuidedTasteHint = 'เลือกรสที่ตรงที่สุด';

enum GuidedBrewStatus { running, paused, completed, cancelled }

/// Cue kinds that drive the Thai voice + vibration.
enum GuidedCueType { stepStarted, prepareWarning, finished }

/// A cue emitted by [GuidedBrewSession.advance].
class GuidedCueEvent {
  const GuidedCueEvent({
    required this.type,
    required this.text,
    this.stepIndex,
  });

  final GuidedCueType type;

  /// Thai sentence spoken through TTS (when sound is on).
  final String text;
  final int? stepIndex;
}

/// Wall-clock driven guided brew session.
///
/// Time is always derived from the clock (`accumulated + now - segmentStart`),
/// never from counting timer ticks, so switching apps / suspended timers do
/// not make the brew clock drift. [advance] converts the current time into
/// step events (step start, 3-second warning, finished) exactly once each.
class GuidedBrewSession {
  GuidedBrewSession({required this.plan, required this.clock})
    : outcomes = List<GuidedPourOutcome?>.filled(plan.steps.length, null);

  final GuidedPlan plan;
  final DateTime Function() clock;

  /// Per-step result (null = not recorded). Sized to [GuidedPlan.steps].
  final List<GuidedPourOutcome?> outcomes;

  GuidedBrewStatus _status = GuidedBrewStatus.running;
  bool _started = false;
  DateTime? _startedAt;
  DateTime? _segmentStart;
  Duration _accumulated = Duration.zero;
  int _lastStepIndex = -1;
  bool _warnedForBoundary = false;
  bool _finishedEmitted = false;

  GuidedBrewStatus get status => _status;
  bool get isPaused => _status == GuidedBrewStatus.paused;
  bool get isCompleted => _status == GuidedBrewStatus.completed;
  bool get isRunning => _status == GuidedBrewStatus.running;
  DateTime? get startedAt => _startedAt;

  /// Wall-clock instant when the brew will finish if it keeps running.
  DateTime? get expectedEndAt {
    final DateTime? start = _startedAt;
    if (start == null) {
      return null;
    }
    return start.add(Duration(seconds: plan.totalSec));
  }

  void start() {
    if (_started) {
      return;
    }
    final DateTime now = clock();
    _started = true;
    _startedAt = now;
    _segmentStart = now;
    _status = GuidedBrewStatus.running;
  }

  Duration _rawElapsedAt(DateTime now) {
    if (!_started) {
      return Duration.zero;
    }
    if (_status == GuidedBrewStatus.running && _segmentStart != null) {
      return _accumulated + now.difference(_segmentStart!);
    }
    return _accumulated;
  }

  /// Elapsed seconds at [now], clamped to `[0, totalSec]`.
  double elapsedSecondsAt(DateTime now) {
    final double raw =
        _rawElapsedAt(now).inMicroseconds / Duration.microsecondsPerSecond;
    final double total = plan.totalSec.toDouble();
    return raw.clamp(0.0, total).toDouble();
  }

  /// Elapsed seconds at the current clock time.
  double get elapsedSeconds => elapsedSecondsAt(clock());

  /// Raw elapsed seconds (can exceed `totalSec` until [advance] finalizes).
  double get _rawElapsedSeconds =>
      _rawElapsedAt(clock()).inMicroseconds / Duration.microsecondsPerSecond;

  /// Current step index derived from elapsed time (0 before the first step).
  int get currentStepIndex => plan.stepIndexAt(elapsedSeconds);

  /// Pauses the clock at [now] (or the current clock time).
  void pause([DateTime? now]) {
    if (_status != GuidedBrewStatus.running || !_started) {
      return;
    }
    final DateTime at = now ?? clock();
    final DateTime segment = _segmentStart ?? at;
    final Duration delta = at.difference(segment);
    if (!delta.isNegative) {
      _accumulated += delta;
    }
    _segmentStart = null;
    _status = GuidedBrewStatus.paused;
  }

  /// Resumes a paused session from [now] without counting the pause time.
  void resume([DateTime? now]) {
    if (_status != GuidedBrewStatus.paused) {
      return;
    }
    _segmentStart = now ?? clock();
    _status = GuidedBrewStatus.running;
  }

  /// Cancels the session; no further cues are emitted.
  void cancel([DateTime? now]) {
    if (_status == GuidedBrewStatus.completed ||
        _status == GuidedBrewStatus.cancelled) {
      return;
    }
    if (_status == GuidedBrewStatus.running && _started) {
      final DateTime at = now ?? clock();
      final DateTime segment = _segmentStart ?? at;
      final Duration delta = at.difference(segment);
      if (!delta.isNegative) {
        _accumulated += delta;
      }
    }
    _segmentStart = null;
    _status = GuidedBrewStatus.cancelled;
  }

  /// Records (or clears) the result of one step. Does not change any target.
  void setOutcome(int stepIndex, GuidedPourOutcome? outcome) {
    if (stepIndex < 0 || stepIndex >= outcomes.length) {
      return;
    }
    outcomes[stepIndex] = outcome;
  }

  List<GuidedPourOutcome?> snapshotOutcomes() =>
      List<GuidedPourOutcome?>.unmodifiable(outcomes);

  /// Advances the session to [now] and returns the cues that become due.
  ///
  /// Each step start is announced once, "เตรียมตัว" is announced once in the
  /// last 3 seconds before the next step (or the end), and "ชงเสร็จแล้ว" is
  /// announced once when the total time is reached. If the app was in the
  /// background across several steps, only the current step is announced (no
  /// backlog of stale cues).
  List<GuidedCueEvent> advance(DateTime now) {
    final List<GuidedCueEvent> events = <GuidedCueEvent>[];
    if (!_started || _status != GuidedBrewStatus.running) {
      return events;
    }
    final double raw =
        _rawElapsedAt(now).inMicroseconds / Duration.microsecondsPerSecond;
    final double total = plan.totalSec.toDouble();
    if (raw >= total - 1e-9) {
      _accumulated = Duration(microseconds: (total * 1e6).round());
      _segmentStart = null;
      _status = GuidedBrewStatus.completed;
      if (!_finishedEmitted) {
        _finishedEmitted = true;
        events.add(
          const GuidedCueEvent(
            type: GuidedCueType.finished,
            text: 'ชงเสร็จแล้ว',
          ),
        );
      }
      return events;
    }
    final double elapsed = raw < 0 ? 0.0 : raw;
    final int index = plan.stepIndexAt(elapsed);
    if (index != _lastStepIndex) {
      _lastStepIndex = index;
      _warnedForBoundary = false;
      final GuidedStepPlan step = plan.steps[index];
      final String text = step.pours
          ? 'ขั้น ${index + 1} รินถึง ${step.targetGrams} กรัม'
          : 'ขั้น ${index + 1} ${step.action} เป้า ${step.targetGrams} กรัม';
      events.add(
        GuidedCueEvent(
          type: GuidedCueType.stepStarted,
          text: text,
          stepIndex: index,
        ),
      );
    }
    final GuidedStepPlan step = plan.steps[index];
    final double remaining = step.nextAtSec - elapsed;
    if (!_warnedForBoundary && remaining <= kGuidedWarningLeadSeconds + 1e-9) {
      _warnedForBoundary = true;
      events.add(
        GuidedCueEvent(
          type: GuidedCueType.prepareWarning,
          text: 'เตรียมตัว',
          stepIndex: index,
        ),
      );
    }
    return events;
  }

  /// Convenience for tests / UI: advances using the current clock time.
  List<GuidedCueEvent> tick() => advance(clock());

  /// True when the raw elapsed time has already reached the total.
  bool get isPastEnd => _rawElapsedSeconds >= plan.totalSec - 1e-9;
}
