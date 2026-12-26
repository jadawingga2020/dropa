import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brew_v3_appearance.dart';
import 'brew_v3_tokens.dart';

/// Sampling interval of the brew history recorded by the Brew screen.
const Duration kBrewV3ChartSampleInterval = Duration(milliseconds: 250);

/// One history point recorded while brewing (weight and flow at a time).
@immutable
class BrewChartSample {
  const BrewChartSample({
    required this.elapsed,
    required this.weightGrams,
    required this.flowGramsPerSecond,
  });

  final Duration elapsed;
  final double weightGrams;
  final double flowGramsPerSecond;
}

/// One cumulative step target of an active drip recipe: a horizontal target
/// line at [grams] starting at [atSeconds] (the step's `at_sec` in the recipe).
@immutable
class BrewChartStepTarget {
  const BrewChartStepTarget({required this.atSeconds, required this.grams});

  final double atSeconds;
  final double grams;
}

/// Everything the Brew history graph needs: the samples in chronological order
/// and the target weight (null when no target is known, e.g. Real Scale Mode
/// without a brewing engine or scale).
///
/// When a drip recipe is active, [stepTargets] adds one target line per pour
/// step (cumulative weight over time) and [plannedSeconds] keeps the time axis
/// long enough to show the whole recipe even before/without samples.
@immutable
class BrewChartData {
  const BrewChartData({
    this.samples = const <BrewChartSample>[],
    this.targetGrams,
    this.stepTargets = const <BrewChartStepTarget>[],
    this.plannedSeconds,
    this.isPlanMode = false,
    this.planSamples = const <BrewChartSample>[],
    this.playheadSeconds,
  });

  static const BrewChartData empty = BrewChartData();

  final List<BrewChartSample> samples;
  final double? targetGrams;
  final List<BrewChartStepTarget> stepTargets;
  final double? plannedSeconds;

  /// True in "ตาชั่งธรรมดา" / "ไม่มีตาชั่ง" modes: draws the recipe's
  /// **แผนการริน** curve and a vertical playhead line instead of real weights.
  final bool isPlanMode;
  final List<BrewChartSample> planSamples;
  final double? playheadSeconds;

  bool get hasData => isPlanMode ? planSamples.isNotEmpty : samples.isNotEmpty;
}

/// A "nice" linear axis: 0..[max] with ticks every [step].
@immutable
class BrewChartAxis {
  const BrewChartAxis({required this.max, required this.step});

  final double max;
  final double step;

  List<double> get ticks {
    final int count = (max / step).round();
    return <double>[for (int i = 0; i <= count; i++) i * step];
  }

  double fractionOf(double value) {
    if (max <= 0 || !value.isFinite) {
      return 0;
    }
    return (value / max).clamp(0.0, 1.0);
  }

  /// Picks the smallest [steps] entry that keeps the axis at <= 3 intervals
  /// and rounds the top up to a whole multiple of that step.
  static BrewChartAxis nice(double value, List<double> steps) {
    final double safe = value.isFinite && value > 0 ? value : steps.first;
    for (final double step in steps) {
      if (safe / step <= 3.0 + 1e-9) {
        final double top = (safe / step - 1e-9).ceil() * step;
        return BrewChartAxis(max: top <= 0 ? step : top, step: step);
      }
    }
    final double step = steps.last;
    return BrewChartAxis(
      max: (safe / step - 1e-9).ceil() * step,
      step: step,
    );
  }
}

const List<double> _kWeightAxisSteps = <double>[
  1,
  2,
  5,
  10,
  20,
  25,
  50,
  100,
  200,
  250,
  500,
  1000,
  2000,
  5000,
];
const List<double> _kFlowAxisSteps = <double>[0.5, 1, 2, 2.5, 5, 10, 20];
const List<double> _kTimeAxisSteps = <double>[
  15,
  30,
  60,
  90,
  120,
  180,
  240,
  300,
  420,
  600,
  900,
  1200,
  1800,
];

/// Default empty-state scales: the prototype's 300 g ceiling and 4 g/s.
const BrewChartAxis kDefaultWeightAxis = BrewChartAxis(max: 300, step: 100);
const BrewChartAxis kDefaultFlowAxis = BrewChartAxis(max: 4, step: 2);

/// Weight axis (left, grams) for the observed weight and the target.
BrewChartAxis weightAxisFor({
  required double maxWeight,
  double? targetGrams,
}) {
  final double top = math.max(maxWeight, targetGrams ?? 0.0);
  if (!top.isFinite || top <= 0) {
    return kDefaultWeightAxis;
  }
  return BrewChartAxis.nice(top * 1.05, _kWeightAxisSteps);
}

/// Flow axis (right, g/s) for the observed flow.
BrewChartAxis flowAxisFor(double maxFlow) {
  if (!maxFlow.isFinite || maxFlow <= 0) {
    return kDefaultFlowAxis;
  }
  return BrewChartAxis.nice(
    math.max(maxFlow * 1.05, 1.0),
    _kFlowAxisSteps,
  );
}

/// Time axis ceiling in seconds for the observed elapsed time.
double timeAxisMaxSeconds(double maxElapsedSeconds, {double emptyMax = 60}) {
  if (!maxElapsedSeconds.isFinite || maxElapsedSeconds <= 0) {
    return emptyMax;
  }
  for (final double value in _kTimeAxisSteps) {
    if (maxElapsedSeconds <= value) {
      return value;
    }
  }
  return (maxElapsedSeconds / 600).ceil() * 600;
}

/// `mm:ss` used by the chart axis and the history readout.
String formatChartTime(Duration elapsed) {
  final int seconds = elapsed.inSeconds < 0 ? 0 : elapsed.inSeconds;
  final String minutes = (seconds ~/ 60).toString().padLeft(2, '0');
  final String rest = (seconds % 60).toString().padLeft(2, '0');
  return '$minutes:$rest';
}

/// Downsamples [samples] to at most [maxPoints] while preserving the first
/// point, last point and the min/max weight envelope of every bucket in
/// chronological order (Round A item 3). Returns [samples] unchanged when it
/// already fits within [maxPoints].
List<BrewChartSample> downsampleBrewChartSamples(
  List<BrewChartSample> samples,
  int maxPoints,
) {
  final int length = samples.length;
  if (maxPoints < 2 || length <= maxPoints) {
    return samples;
  }
  if (maxPoints == 2) {
    return <BrewChartSample>[samples.first, samples.last];
  }
  final List<BrewChartSample> out = <BrewChartSample>[samples.first];
  final int interiorCount = length - 2;
  final int interiorBudget = maxPoints - 2;
  final int bucketCount = math.max(1, interiorBudget ~/ 2);
  for (int b = 0; b < bucketCount; b++) {
    final int start = 1 + (b * interiorCount) ~/ bucketCount;
    final int end = 1 + ((b + 1) * interiorCount) ~/ bucketCount;
    if (start >= end) {
      continue;
    }
    int minIdx = start;
    int maxIdx = start;
    double minW = samples[start].weightGrams;
    double maxW = minW;
    for (int i = start + 1; i < end; i++) {
      final double w = samples[i].weightGrams;
      if (w < minW) {
        minW = w;
        minIdx = i;
      }
      if (w > maxW) {
        maxW = w;
        maxIdx = i;
      }
    }
    if (minIdx == maxIdx) {
      out.add(samples[minIdx]);
    } else if (minIdx < maxIdx) {
      out.add(samples[minIdx]);
      out.add(samples[maxIdx]);
    } else {
      out.add(samples[maxIdx]);
      out.add(samples[minIdx]);
    }
  }
  out.add(samples.last);
  return out;
}

/// Maps data values to pixel coordinates inside the chart body. Shared by the
/// painter and the tap/drag hit-testing so both agree on the plot rectangle.
@immutable
class BrewChartGeometry {
  const BrewChartGeometry._({
    required this.size,
    required this.plot,
    required this.weightAxis,
    required this.flowAxis,
    required this.timeMaxSeconds,
    required this.data,
  });

  static const double leftPad = 36.0;
  static const double rightPad = 36.0;
  static const double topPad = 22.0;
  static const double bottomPad = 20.0;
  static const double plotHeight = 132.0;
  static const double bodyHeight = topPad + plotHeight + bottomPad;

  factory BrewChartGeometry.resolve(Size size, BrewChartData data) {
    double maxWeight = 0;
    double maxFlow = 0;
    double maxSeconds = 0;
    for (final BrewChartSample sample
        in data.isPlanMode ? data.planSamples : data.samples) {
      if (sample.weightGrams.isFinite) {
        maxWeight = math.max(maxWeight, sample.weightGrams);
      }
      if (!data.isPlanMode && sample.flowGramsPerSecond.isFinite) {
        maxFlow = math.max(maxFlow, sample.flowGramsPerSecond);
      }
      final double seconds =
          sample.elapsed.inMicroseconds / Duration.microsecondsPerSecond;
      if (seconds.isFinite) {
        maxSeconds = math.max(maxSeconds, seconds);
      }
    }
    // Recipe guidance: keep the whole recipe on the time axis and make sure
    // every step target fits the weight axis, even with no samples yet.
    double maxStepGrams = 0;
    if (data.plannedSeconds != null && data.plannedSeconds!.isFinite) {
      maxSeconds = math.max(maxSeconds, data.plannedSeconds!);
    }
    for (final BrewChartStepTarget step in data.stepTargets) {
      if (step.atSeconds.isFinite) {
        maxSeconds = math.max(maxSeconds, step.atSeconds);
      }
      if (step.grams.isFinite && step.grams > 0) {
        maxStepGrams = math.max(maxStepGrams, step.grams);
      }
    }
    final double? axisTargetGrams =
        data.targetGrams != null || maxStepGrams > 0
        ? math.max(data.targetGrams ?? 0, maxStepGrams)
        : null;
    final Rect plot = Rect.fromLTRB(
      leftPad,
      topPad,
      math.max(leftPad + 1, size.width - rightPad),
      math.max(topPad + 1, size.height - bottomPad),
    );
    return BrewChartGeometry._(
      size: size,
      plot: plot,
      weightAxis: weightAxisFor(
        maxWeight: maxWeight,
        targetGrams: axisTargetGrams,
      ),
      flowAxis: flowAxisFor(maxFlow),
      timeMaxSeconds: timeAxisMaxSeconds(maxSeconds),
      data: data,
    );
  }

  final Size size;
  final Rect plot;
  final BrewChartAxis weightAxis;
  final BrewChartAxis flowAxis;
  final double timeMaxSeconds;
  final BrewChartData data;

  double xForSeconds(double seconds) {
    if (timeMaxSeconds <= 0) {
      return plot.left;
    }
    final double clamped = seconds.clamp(0.0, timeMaxSeconds);
    return plot.left + clamped / timeMaxSeconds * plot.width;
  }

  double xForSample(int index) {
    final double seconds =
        data.samples[index].elapsed.inMicroseconds /
        Duration.microsecondsPerSecond;
    return xForSeconds(seconds);
  }

  double yForWeight(double grams) =>
      plot.bottom - weightAxis.fractionOf(grams) * plot.height;

  double yForFlow(double flow) =>
      plot.bottom - flowAxis.fractionOf(flow) * plot.height;

  /// Index of the sample closest to [dx] (pixels from the chart's left edge).
  /// Ties pick the later sample so a stop/resume at the same time shows the
  /// newest state.
  int? nearestIndex(double dx) {
    final List<BrewChartSample> samples = data.samples;
    if (samples.isEmpty) {
      return null;
    }
    int best = 0;
    double bestDistance = double.infinity;
    for (int i = 0; i < samples.length; i++) {
      final double distance = (xForSample(i) - dx).abs();
      if (distance <= bestDistance) {
        best = i;
        bestDistance = distance;
      }
    }
    return best;
  }
}

enum _ChartTextAnchor { start, middle, end }

void _paintChartText(
  Canvas canvas,
  String text,
  TextStyle style, {
  required double x,
  required double baselineY,
  _ChartTextAnchor anchor = _ChartTextAnchor.start,
}) {
  final TextPainter tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final double dx = switch (anchor) {
    _ChartTextAnchor.start => x,
    _ChartTextAnchor.middle => x - tp.width / 2,
    _ChartTextAnchor.end => x - tp.width,
  };
  final double baseline = tp.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  tp.paint(canvas, Offset(dx, baselineY - baseline));
  tp.dispose();
}

String _tickLabel(double value, double step) {
  if (step >= 1) {
    return value.toStringAsFixed(0);
  }
  return value.toStringAsFixed(1);
}

String _gramsLabel(double grams) {
  return (grams - grams.round()).abs() < 0.05
      ? grams.round().toString()
      : grams.toStringAsFixed(1);
}

/// Paints the history graph: left axis in g (weight, orange line + gradient
/// fill), right axis in g/s (flow, green line), dashed target line, time axis
/// and the optional selected sample crosshair.
///
/// Tick labels, axis units, grid/axis lines, target line/label and selection
/// colours follow [appearance] (on light themes they use `#2A1D14`).
class BrewChartPainter extends CustomPainter {
  const BrewChartPainter({
    required this.data,
    this.selectedIndex,
    this.appearance = BrewV3Appearance.dark,
  });

  final BrewChartData data;
  final int? selectedIndex;
  final BrewV3Appearance appearance;

  @override
  void paint(Canvas canvas, Size size) {
    final BrewChartGeometry geometry = BrewChartGeometry.resolve(size, data);
    _paintAxisUnits(canvas, geometry);
    _paintGridAndAxes(canvas, geometry);
    _paintSeries(canvas, geometry);
    _paintTargets(canvas, geometry);
    _paintSelection(canvas, geometry);
  }

  TextStyle _tickStyle() => BrewV3Typography.sans(
    fontSize: 10,
    color: appearance.textLabel,
    height: 1.0,
  );

  void _paintAxisUnits(Canvas canvas, BrewChartGeometry g) {
    // Left axis unit "g" and right axis unit "g/s" sit above each axis.
    final TextStyle style = BrewV3Typography.sans(
      fontSize: 10,
      fontWeight: FontWeight.w700,
      color: appearance.textLabel,
      height: 1.0,
    );
    _paintChartText(
      canvas,
      'g',
      style,
      x: g.plot.left - 6,
      baselineY: 14,
      anchor: _ChartTextAnchor.end,
    );
    _paintChartText(
      canvas,
      'g/s',
      style,
      x: g.plot.right + 6,
      baselineY: 14,
    );
  }

  void _paintGridAndAxes(Canvas canvas, BrewChartGeometry g) {
    final Paint gridPaint = Paint()
      ..color = appearance.chartGrid
      ..strokeWidth = 1;
    final Paint axisPaint = Paint()
      ..color = appearance.chartAxis
      ..strokeWidth = 1;

    // Horizontal grid + left (g) tick labels + right (g/s) tick labels.
    for (final double tick in g.weightAxis.ticks) {
      final double y = g.yForWeight(tick);
      canvas.drawLine(Offset(g.plot.left, y), Offset(g.plot.right, y), gridPaint);
      _paintChartText(
        canvas,
        _tickLabel(tick, g.weightAxis.step),
        _tickStyle(),
        x: g.plot.left - 6,
        baselineY: y + 3.5,
        anchor: _ChartTextAnchor.end,
      );
    }
    for (final double tick in g.flowAxis.ticks) {
      final double y = g.yForFlow(tick);
      _paintChartText(
        canvas,
        _tickLabel(tick, g.flowAxis.step),
        _tickStyle(),
        x: g.plot.right + 6,
        baselineY: y + 3.5,
      );
    }

    // Side axis lines and bottom (time) axis line.
    canvas.drawLine(
      Offset(g.plot.left, g.plot.top),
      Offset(g.plot.left, g.plot.bottom),
      axisPaint,
    );
    canvas.drawLine(
      Offset(g.plot.right, g.plot.top),
      Offset(g.plot.right, g.plot.bottom),
      axisPaint,
    );
    canvas.drawLine(
      Offset(g.plot.left, g.plot.bottom),
      Offset(g.plot.right, g.plot.bottom),
      axisPaint,
    );

    // Time labels: 0:00, half, ceiling (mm:ss).
    final double baselineY = g.plot.bottom + 14.5;
    _paintChartText(
      canvas,
      '0:00',
      _tickStyle(),
      x: g.plot.left,
      baselineY: baselineY,
    );
    _paintChartText(
      canvas,
      formatChartTime(
        Duration(milliseconds: (g.timeMaxSeconds * 500).round()),
      ),
      _tickStyle(),
      x: g.plot.center.dx,
      baselineY: baselineY,
      anchor: _ChartTextAnchor.middle,
    );
    _paintChartText(
      canvas,
      formatChartTime(Duration(seconds: g.timeMaxSeconds.round())),
      _tickStyle(),
      x: g.plot.right,
      baselineY: baselineY,
      anchor: _ChartTextAnchor.end,
    );
  }

  void _paintSeries(Canvas canvas, BrewChartGeometry g) {
    if (data.isPlanMode) {
      _paintPlanSeries(canvas, g);
      return;
    }
    final List<BrewChartSample> rawSamples = data.samples;
    if (rawSamples.isEmpty) {
      return;
    }
    // Keep at most ~1.5 points per horizontal plot pixel so long real brews
    // stay cheap to rasterize while preserving min/max shape and endpoints.
    final int maxPoints = math.max(60, (g.plot.width * 1.5).round());
    final List<BrewChartSample> samples = downsampleBrewChartSamples(
      rawSamples,
      maxPoints,
    );

    final Path weightPath = Path();
    final Path flowPath = Path();
    for (int i = 0; i < samples.length; i++) {
      final double seconds =
          samples[i].elapsed.inMicroseconds / Duration.microsecondsPerSecond;
      final double x = g.xForSeconds(seconds);
      final Offset weightPoint = Offset(x, g.yForWeight(samples[i].weightGrams));
      final Offset flowPoint = Offset(
        x,
        g.yForFlow(samples[i].flowGramsPerSecond),
      );
      if (i == 0) {
        weightPath.moveTo(weightPoint.dx, weightPoint.dy);
        flowPath.moveTo(flowPoint.dx, flowPoint.dy);
      } else {
        weightPath.lineTo(weightPoint.dx, weightPoint.dy);
        flowPath.lineTo(flowPoint.dx, flowPoint.dy);
      }
    }
    final double firstX = g.xForSeconds(
      samples.first.elapsed.inMicroseconds / Duration.microsecondsPerSecond,
    );
    final double lastX = g.xForSeconds(
      samples.last.elapsed.inMicroseconds / Duration.microsecondsPerSecond,
    );

    canvas.save();
    canvas.clipRect(g.plot);

    // Weight: orange line with a vertical orange -> transparent fill.
    final Path area = Path.from(weightPath)
      ..lineTo(lastX, g.plot.bottom)
      ..lineTo(firstX, g.plot.bottom)
      ..close();
    final Paint fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          appearance.accent.withValues(alpha: 0.36),
          appearance.accent.withValues(alpha: 0.02),
        ],
      ).createShader(g.plot);
    canvas.drawPath(area, fill);

    canvas.drawPath(
      weightPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = appearance.accent,
    );

    // Flow: green line, same time axis, right-hand g/s scale.
    canvas.drawPath(
      flowPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = appearance.targetGreen,
    );

    // Latest sample markers when nothing is selected.
    if (selectedIndex == null || selectedIndex! >= rawSamples.length) {
      final BrewChartSample last = samples.last;
      _paintDot(
        canvas,
        Offset(lastX, g.yForWeight(last.weightGrams)),
        radius: 2.6,
        color: appearance.accent,
      );
      _paintDot(
        canvas,
        Offset(lastX, g.yForFlow(last.flowGramsPerSecond)),
        radius: 2.2,
        color: appearance.targetGreen,
      );
    }

    canvas.restore();
  }

  /// Draws **แผนการริน** (planned target ramp) plus a vertical playhead for
  /// plain-scale / no-scale modes. Never uses real-weight orange styling.
  void _paintPlanSeries(Canvas canvas, BrewChartGeometry g) {
    final List<BrewChartSample> plan = data.planSamples;
    if (plan.isEmpty) {
      return;
    }
    final Path path = Path();
    for (int i = 0; i < plan.length; i++) {
      final double sec =
          plan[i].elapsed.inMicroseconds / Duration.microsecondsPerSecond;
      final Offset p = Offset(g.xForSeconds(sec), g.yForWeight(plan[i].weightGrams));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    final double firstX = g.xForSeconds(
      plan.first.elapsed.inMicroseconds / Duration.microsecondsPerSecond,
    );
    final double lastX = g.xForSeconds(
      plan.last.elapsed.inMicroseconds / Duration.microsecondsPerSecond,
    );
    canvas.save();
    canvas.clipRect(g.plot);

    final Color planColor = appearance.isLight
        ? const Color(0xFF16794F)
        : appearance.targetGreen;
    final Path area = Path.from(path)
      ..lineTo(lastX, g.plot.bottom)
      ..lineTo(firstX, g.plot.bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            planColor.withValues(alpha: 0.25),
            planColor.withValues(alpha: 0.02),
          ],
        ).createShader(g.plot),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = planColor,
    );

    final double? head = data.playheadSeconds;
    if (head != null && head.isFinite) {
      final double hx = g.xForSeconds(head);
      final Paint headPaint = Paint()
        ..color = appearance.accent
        ..strokeWidth = 2.0;
      canvas.drawLine(
        Offset(hx, g.plot.top),
        Offset(hx, g.plot.bottom),
        headPaint,
      );
      // Marker dot showing target on the plan curve at the playhead.
      double yAt = g.plot.bottom;
      for (int i = 1; i < plan.length; i++) {
        final double s0 =
            plan[i - 1].elapsed.inMicroseconds / Duration.microsecondsPerSecond;
        final double s1 =
            plan[i].elapsed.inMicroseconds / Duration.microsecondsPerSecond;
        if (head <= s1 || i == plan.length - 1) {
          final double span = math.max(1e-6, s1 - s0);
          final double f = ((head - s0) / span).clamp(0.0, 1.0);
          final double w =
              plan[i - 1].weightGrams +
              (plan[i].weightGrams - plan[i - 1].weightGrams) * f;
          yAt = g.yForWeight(w);
          break;
        }
      }
      _paintDot(canvas, Offset(hx, yAt), radius: 4.0, color: appearance.accent);
    }

    canvas.restore();
  }

  /// Dashed target lines (left-axis grams), drawn above the weight fill so
  /// they stay visible.
  ///
  /// With an active recipe every pour step gets a line at its cumulative
  /// target weight from its start time until the next step; the last step's
  /// line is the final target and runs to the right edge. Without a recipe the
  /// single [BrewChartData.targetGrams] line spans the whole plot as before.
  void _paintTargets(Canvas canvas, BrewChartGeometry g) {
    final TextStyle labelStyle = BrewV3Typography.sans(
      fontSize: 9.5,
      fontWeight: FontWeight.w600,
      color: appearance.chartTargetLabel,
      height: 1.0,
    );
    final List<BrewChartStepTarget> steps = data.stepTargets;
    if (steps.isNotEmpty) {
      canvas.save();
      canvas.clipRect(g.plot);
      for (int i = 0; i < steps.length; i++) {
        final BrewChartStepTarget step = steps[i];
        if (!step.grams.isFinite || step.grams <= 0) {
          continue;
        }
        final bool isLast = i == steps.length - 1;
        final double x0 = g.xForSeconds(step.atSeconds);
        final double x1 = isLast
            ? g.plot.right
            : g.xForSeconds(steps[i + 1].atSeconds);
        if (x1 <= x0 + 0.5) {
          continue;
        }
        final double y = g.yForWeight(step.grams);
        _paintDashedHorizontal(
          canvas,
          x0,
          x1,
          y,
          color: appearance.chartTargetDash,
          strokeWidth: 1.2,
        );
        double baselineY = y - 5;
        if (baselineY - 10 < g.plot.top) {
          baselineY = y + 13;
        }
        if (isLast) {
          _paintChartText(
            canvas,
            'target ${_gramsLabel(step.grams)} g',
            labelStyle,
            x: g.plot.right - 4,
            baselineY: baselineY,
            anchor: _ChartTextAnchor.end,
          );
        } else if (x1 - x0 >= 30) {
          _paintChartText(
            canvas,
            '${_gramsLabel(step.grams)} g',
            labelStyle,
            x: x0 + 4,
            baselineY: baselineY,
          );
        }
      }
      canvas.restore();
      return;
    }

    final double? target = data.targetGrams;
    if (target != null && target > 0) {
      final double y = g.yForWeight(target);
      _paintDashedHorizontal(
        canvas,
        g.plot.left,
        g.plot.right,
        y,
        color: appearance.chartTargetDash,
        strokeWidth: 1.2,
      );
      double baselineY = y - 5;
      if (baselineY - 10 < g.plot.top) {
        baselineY = y + 13;
      }
      _paintChartText(
        canvas,
        'target ${_gramsLabel(target)} g',
        labelStyle,
        x: g.plot.right - 4,
        baselineY: baselineY,
        anchor: _ChartTextAnchor.end,
      );
    }
  }

  void _paintDashedHorizontal(
    Canvas canvas,
    double x0,
    double x1,
    double y, {
    required Color color,
    required double strokeWidth,
  }) {
    final Paint dashPaint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth;
    const double dash = 5;
    const double period = 9;
    for (double x = x0; x < x1; x += period) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dash, x1), y),
        dashPaint,
      );
    }
  }

  void _paintDot(
    Canvas canvas,
    Offset center, {
    required double radius,
    required Color color,
  }) {
    canvas.drawCircle(center, radius, Paint()..color = color);
  }

  void _paintSelection(Canvas canvas, BrewChartGeometry g) {
    final int? index = selectedIndex;
    final List<BrewChartSample> samples = data.samples;
    if (index == null || index < 0 || index >= samples.length) {
      return;
    }
    final BrewChartSample sample = samples[index];
    final double x = g.xForSample(index);
    canvas.drawLine(
      Offset(x, g.plot.top),
      Offset(x, g.plot.bottom),
      Paint()
        ..color = appearance.chartCrosshair
        ..strokeWidth = 1,
    );

    final Offset weightPoint = Offset(x, g.yForWeight(sample.weightGrams));
    canvas.drawCircle(
      weightPoint,
      5.5,
      Paint()..color = appearance.chartMarkerRing,
    );
    _paintDot(
      canvas,
      weightPoint,
      radius: 4.0,
      color: appearance.accent,
    );

    final Offset flowPoint = Offset(x, g.yForFlow(sample.flowGramsPerSecond));
    canvas.drawCircle(
      flowPoint,
      4.8,
      Paint()..color = appearance.chartMarkerRing,
    );
    _paintDot(
      canvas,
      flowPoint,
      radius: 3.3,
      color: appearance.targetGreen,
    );
  }

  @override
  bool shouldRepaint(covariant BrewChartPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.appearance != appearance;
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// Dashed swatch for the recipe step-target lines (matches the dashed target
/// lines on the plot).
class _LegendDash extends StatelessWidget {
  const _LegendDash({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < 3; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 1.5),
          Container(width: 4, height: 2, color: color),
        ],
      ],
    );
  }
}

/// History graph card shown below the Brew controls.
///
///  * weight: orange line with gradient fill, read against the left g axis;
///  * flow: green line, read against the right g/s axis;
///  * target: dashed horizontal line at the target weight;
///  * tap (or drag horizontally) on the plot to inspect the recorded values at
///    that moment; the readout above the plot shows time, weight and flow.
class BrewV3ChartCard extends StatefulWidget {
  const BrewV3ChartCard({
    super.key,
    required this.data,
    required this.demoMode,
    this.initialSelectedIndex,
    this.appearance = BrewV3Appearance.dark,
  });

  final BrewChartData data;

  /// Selects the empty-state hint ("Start" hint in Demo Mode vs. honest
  /// "no data yet" in Real Scale Mode).
  final bool demoMode;

  /// Optional pre-selected sample (used by screenshots/tests); otherwise the
  /// selection starts empty and is driven by tapping the plot.
  final int? initialSelectedIndex;

  /// Theme-derived colours (card fill/border and text colours).
  final BrewV3Appearance appearance;

  @override
  State<BrewV3ChartCard> createState() => _BrewV3ChartCardState();
}

class _BrewV3ChartCardState extends State<BrewV3ChartCard> {
  int? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialSelectedIndex;
  }

  @override
  void didUpdateWidget(covariant BrewV3ChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int? selected = _selected;
    if (selected != null && (selected < 0 || selected >= widget.data.samples.length)) {
      _selected = null;
    }
  }

  void _selectAt(double dx, double width) {
    if (!widget.data.hasData) {
      return;
    }
    final BrewChartGeometry geometry = BrewChartGeometry.resolve(
      Size(width, BrewChartGeometry.bodyHeight),
      widget.data,
    );
    final int? index = geometry.nearestIndex(dx);
    if (index != null && index != _selected) {
      setState(() => _selected = index);
    }
  }

  String _readout(BrewChartSample? selected) {
    if (widget.data.isPlanMode) {
      return 'แผนการริน (ไม่ใช่ค่าน้ำหนักจริง)';
    }
    if (selected != null) {
      return 'ที่ ${formatChartTime(selected.elapsed)} · '
          'น้ำหนัก ${selected.weightGrams.toStringAsFixed(1)} g · '
          'flow ${selected.flowGramsPerSecond.toStringAsFixed(1)} g/s';
    }
    if (!widget.demoMode) {
      return widget.data.hasData
          ? 'แตะกราฟเพื่อดูค่าย้อนหลัง'
          : 'ยังไม่มีข้อมูลการชง';
    }
    if (!widget.data.hasData) {
      return 'กด Start เพื่อเริ่มบันทึกกราฟ';
    }
    return 'แตะกราฟเพื่อดูค่าย้อนหลัง';
  }

  @override
  Widget build(BuildContext context) {
    final List<BrewChartSample> samples = widget.data.samples;
    final int? selectedIndex =
        (_selected != null && _selected! >= 0 && _selected! < samples.length)
        ? _selected
        : null;
    final BrewChartSample? selected = selectedIndex == null
        ? null
        : samples[selectedIndex];
    final String readout = _readout(selected);

    return Container(
      key: const Key('brew-chart-card'),
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 14),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: BoxDecoration(
        color: widget.appearance.chartCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: widget.appearance.chartBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: widget.data.isPlanMode
                ? <Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          _LegendDot(
                            color: widget.appearance.isLight
                                ? const Color(0xFF16794F)
                                : widget.appearance.targetGreen,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              'แผนการริน',
                              key: const Key('brew-chart-plan-legend'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: BrewV3Typography.sans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: widget.appearance.textSub,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 2.5,
                          height: 11,
                          color: widget.appearance.accent,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'ตำแหน่งเวลา',
                          style: BrewV3Typography.sans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: widget.appearance.textSub,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ]
                : <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    _LegendDot(color: widget.appearance.accent),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'น้ำหนัก (g)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BrewV3Typography.sans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: widget.appearance.textSub,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!widget.data.isPlanMode) ...<Widget>[
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    _LegendDot(color: widget.appearance.targetGreen),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'flow (g/s)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BrewV3Typography.sans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: widget.appearance.textSub,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.data.stepTargets.isNotEmpty) ...<Widget>[
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      _LegendDash(color: widget.appearance.chartTargetDash),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'เป้าสะสม',
                          key: const Key('brew-chart-step-legend'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BrewV3Typography.sans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: widget.appearance.textSub,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            readout,
            key: const Key('brew-chart-readout'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: selected != null
                ? BrewV3Typography.sans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: widget.appearance.textPrimary,
                    height: 1.25,
                  )
                : BrewV3Typography.sans(
                    fontSize: 11.5,
                    color: widget.appearance.textLabel,
                    height: 1.25,
                  ),
          ),
          const SizedBox(height: 2),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth;
              return Semantics(
                label: 'กราฟน้ำหนักและ flow',
                value: readout,
                child: GestureDetector(
                  key: const Key('brew-chart-plot'),
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (TapDownDetails details) =>
                      _selectAt(details.localPosition.dx, width),
                  onHorizontalDragStart: (DragStartDetails details) =>
                      _selectAt(details.localPosition.dx, width),
                  onHorizontalDragUpdate: (DragUpdateDetails details) =>
                      _selectAt(details.localPosition.dx, width),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      key: const Key('brew-chart-canvas'),
                      size: Size(width, BrewChartGeometry.bodyHeight),
                      painter: BrewChartPainter(
                        data: widget.data,
                        selectedIndex: selectedIndex,
                        appearance: widget.appearance,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
