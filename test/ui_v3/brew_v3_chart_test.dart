import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/ui_v3/brew_v3_appearance.dart';
import 'package:dropa/ui_v3/brew_v3_chart.dart';

void main() {
  test('empty chart data carries no samples and no target', () {
    expect(BrewChartData.empty.hasData, isFalse);
    expect(BrewChartData.empty.samples, isEmpty);
    expect(BrewChartData.empty.targetGrams, isNull);
  });

  test('nice axes pick readable steps and tick lists', () {
    final BrewChartAxis weight = weightAxisFor(
      maxWeight: 250,
      targetGrams: 250,
    );
    // 250 * 1.05 = 262.5 -> top 300 with step 100 (<= 3 intervals).
    expect(weight.max, 300);
    expect(weight.step, 100);
    expect(weight.ticks, <double>[0, 100, 200, 300]);

    final BrewChartAxis flow = flowAxisFor(3.5);
    // 3.5 * 1.05 = 3.675 -> top 4 with step 2.
    expect(flow.max, 4);
    expect(flow.step, 2);
    expect(flow.ticks, <double>[0, 2, 4]);

    expect(weightAxisFor(maxWeight: 0).max, 300);
    final BrewChartAxis targetOnly = weightAxisFor(
      maxWeight: 0,
      targetGrams: 40,
    );
    expect(targetOnly.max, 60);
    expect(targetOnly.step, 20);
    expect(weightAxisFor(maxWeight: double.nan).max, 300);
    expect(flowAxisFor(0).max, 4);
    final BrewChartAxis highFlow = flowAxisFor(12);
    expect(highFlow.max, 15);
    expect(highFlow.ticks, <double>[0, 5, 10, 15]);

    expect(weight.fractionOf(150), closeTo(0.5, 1e-9));
    expect(weight.fractionOf(600), 1.0);
    expect(weight.fractionOf(-10), 0.0);
    expect(const BrewChartAxis(max: 0, step: 1).fractionOf(5), 0.0);
  });

  test('time axis ceiling grows in readable steps', () {
    expect(timeAxisMaxSeconds(0), 60);
    expect(timeAxisMaxSeconds(2), 15);
    expect(timeAxisMaxSeconds(15), 15);
    expect(timeAxisMaxSeconds(16), 30);
    expect(timeAxisMaxSeconds(61), 90);
    expect(timeAxisMaxSeconds(2000), 2400);
    expect(timeAxisMaxSeconds(double.nan), 60);
  });

  test('formatChartTime uses mm:ss and clamps negatives', () {
    expect(formatChartTime(Duration.zero), '00:00');
    expect(formatChartTime(const Duration(seconds: 65)), '01:05');
    expect(formatChartTime(const Duration(seconds: -3)), '00:00');
  });

  test('geometry maps values to pixels and picks the nearest sample', () {
    const BrewChartData data = BrewChartData(
      samples: <BrewChartSample>[
        BrewChartSample(elapsed: Duration.zero, weightGrams: 0, flowGramsPerSecond: 3.5),
        BrewChartSample(
          elapsed: Duration(seconds: 15),
          weightGrams: 150,
          flowGramsPerSecond: 3.5,
        ),
        // Two samples at the same time (stop and resume): the later wins ties.
        BrewChartSample(
          elapsed: Duration(seconds: 30),
          weightGrams: 250,
          flowGramsPerSecond: 3.5,
        ),
        BrewChartSample(
          elapsed: Duration(seconds: 30),
          weightGrams: 250,
          flowGramsPerSecond: 0.0,
        ),
      ],
      targetGrams: 250,
    );
    final BrewChartGeometry g = BrewChartGeometry.resolve(
      const Size(386, BrewChartGeometry.bodyHeight),
      data,
    );

    expect(g.plot.left, BrewChartGeometry.leftPad);
    expect(g.plot.right, 386 - BrewChartGeometry.rightPad);
    expect(g.plot.top, BrewChartGeometry.topPad);
    expect(g.plot.bottom, BrewChartGeometry.bodyHeight - BrewChartGeometry.bottomPad);
    expect(g.timeMaxSeconds, 30);
    expect(g.weightAxis.max, 300);
    expect(g.flowAxis.max, 4);

    // x: start, middle, end of the time axis.
    expect(g.xForSeconds(0), g.plot.left);
    expect(g.xForSeconds(15), closeTo(g.plot.center.dx, 1e-9));
    expect(g.xForSeconds(30), g.plot.right);
    expect(g.xForSeconds(1000), g.plot.right);

    // y: 0 g sits on the bottom, the axis max at the top.
    expect(g.yForWeight(0), g.plot.bottom);
    expect(g.yForWeight(300), g.plot.top);
    expect(g.yForWeight(150), closeTo(g.plot.center.dy, 1e-9));
    expect(g.yForFlow(0), g.plot.bottom);
    expect(g.yForFlow(4), g.plot.top);

    expect(g.nearestIndex(g.plot.left - 5), 0);
    expect(g.nearestIndex(g.plot.center.dx), 1);
    expect(g.nearestIndex(g.plot.right + 5), 3);

    const BrewChartData empty = BrewChartData.empty;
    final BrewChartGeometry emptyGeometry = BrewChartGeometry.resolve(
      const Size(386, BrewChartGeometry.bodyHeight),
      empty,
    );
    expect(emptyGeometry.nearestIndex(100), isNull);
    // Empty charts still use the 60 s default time axis.
    expect(emptyGeometry.timeMaxSeconds, 60);
    expect(emptyGeometry.xForSeconds(0), emptyGeometry.plot.left);
    expect(emptyGeometry.xForSeconds(60), emptyGeometry.plot.right);
  });

  test('recipe step targets extend both axes even without samples', () {
    const BrewChartData kasuya = BrewChartData(
      targetGrams: 300,
      plannedSeconds: 210,
      stepTargets: <BrewChartStepTarget>[
        BrewChartStepTarget(atSeconds: 0, grams: 60),
        BrewChartStepTarget(atSeconds: 45, grams: 120),
        BrewChartStepTarget(atSeconds: 90, grams: 180),
        BrewChartStepTarget(atSeconds: 135, grams: 240),
        BrewChartStepTarget(atSeconds: 180, grams: 300),
      ],
    );
    expect(kasuya.hasData, isFalse);
    final BrewChartGeometry g = BrewChartGeometry.resolve(
      const Size(386, BrewChartGeometry.bodyHeight),
      kasuya,
    );
    // Planned 210 s -> next readable ceiling 240 s; no samples needed.
    expect(g.timeMaxSeconds, 240);
    // 300 g * 1.05 = 315 -> 0..400 step 200; the final target fits the axis.
    expect(g.weightAxis.max, 400);
    expect(g.weightAxis.step, 200);
    expect(g.weightAxis.fractionOf(300), closeTo(0.75, 1e-9));
    // Every step's start time and cumulative target maps inside the plot.
    for (final BrewChartStepTarget step in kasuya.stepTargets) {
      final double x = g.xForSeconds(step.atSeconds);
      final double y = g.yForWeight(step.grams);
      expect(x, inInclusiveRange(g.plot.left, g.plot.right));
      expect(y, inInclusiveRange(g.plot.top, g.plot.bottom));
    }
    expect(g.xForSeconds(180), lessThan(g.plot.right));
    expect(g.nearestIndex(100), isNull);

    // Without targetGrams/plannedSeconds the step targets alone size the axes.
    const BrewChartData stepsOnly = BrewChartData(
      stepTargets: <BrewChartStepTarget>[
        BrewChartStepTarget(atSeconds: 0, grams: 60),
        BrewChartStepTarget(atSeconds: 90, grams: 120),
      ],
    );
    final BrewChartGeometry stepsOnlyGeometry = BrewChartGeometry.resolve(
      const Size(386, BrewChartGeometry.bodyHeight),
      stepsOnly,
    );
    expect(stepsOnlyGeometry.timeMaxSeconds, 90);
    // 120 g * 1.05 = 126 -> 0..150 step 50.
    expect(stepsOnlyGeometry.weightAxis.max, 150);
    expect(stepsOnlyGeometry.weightAxis.fractionOf(120), closeTo(0.8, 1e-9));

    // Planned time keeps the axis open even when samples stop earlier.
    final BrewChartGeometry plannedWithSample = BrewChartGeometry.resolve(
      const Size(386, BrewChartGeometry.bodyHeight),
      const BrewChartData(
        samples: <BrewChartSample>[
          BrewChartSample(
            elapsed: Duration(seconds: 20),
            weightGrams: 30,
            flowGramsPerSecond: 1.5,
          ),
        ],
        plannedSeconds: 210,
      ),
    );
    expect(plannedWithSample.timeMaxSeconds, 240);
    // 30 g * 1.05 = 31.5 -> 0..40 step 20.
    expect(plannedWithSample.weightAxis.max, 40);

    // Non-finite/negative step targets are ignored by the axis calculation.
    final BrewChartGeometry ignored = BrewChartGeometry.resolve(
      const Size(386, BrewChartGeometry.bodyHeight),
      const BrewChartData(
        stepTargets: <BrewChartStepTarget>[
          BrewChartStepTarget(atSeconds: double.nan, grams: double.nan),
          BrewChartStepTarget(atSeconds: 30, grams: -5),
        ],
      ),
    );
    // The valid 30 s timestamp still opens the time axis to 30 s; the negative
    // grams value does not shrink or grow the default weight axis.
    expect(ignored.timeMaxSeconds, 30);
    expect(ignored.weightAxis.max, 300);
  });

  test('painter draws step target lines with and without samples', () {
    const List<BrewChartStepTarget> steps = <BrewChartStepTarget>[
      BrewChartStepTarget(atSeconds: 0, grams: 100),
      BrewChartStepTarget(atSeconds: 58, grams: 100),
      BrewChartStepTarget(atSeconds: 60, grams: 200),
      BrewChartStepTarget(atSeconds: 120, grams: 200),
    ];
    final BrewChartPainter emptyPlan = BrewChartPainter(
      appearance: BrewV3Appearance.dark,
      data: const BrewChartData(
        targetGrams: 200,
        plannedSeconds: 130,
        stepTargets: steps,
      ),
    );
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    emptyPlan.paint(canvas, const Size(386, BrewChartGeometry.bodyHeight));
    recorder.endRecording().dispose();

    final BrewChartPainter withSamples = BrewChartPainter(
      appearance: BrewV3Appearance.light,
      data: const BrewChartData(
        samples: <BrewChartSample>[
          BrewChartSample(
            elapsed: Duration.zero,
            weightGrams: 0,
            flowGramsPerSecond: 1.5,
          ),
          BrewChartSample(
            elapsed: Duration(seconds: 60),
            weightGrams: 92,
            flowGramsPerSecond: 1.5,
          ),
        ],
        targetGrams: 200,
        plannedSeconds: 130,
        stepTargets: steps,
      ),
    );
    final ui.PictureRecorder recorder2 = ui.PictureRecorder();
    withSamples.paint(Canvas(recorder2), const Size(386, BrewChartGeometry.bodyHeight));
    recorder2.endRecording().dispose();
  });

  test('downsampleBrewChartSamples keeps endpoints and min/max peaks', () {
    final List<BrewChartSample> small = <BrewChartSample>[
      for (int i = 0; i < 10; i++)
        BrewChartSample(
          elapsed: Duration(seconds: i),
          weightGrams: i * 10.0,
          flowGramsPerSecond: 1.0,
        ),
    ];
    expect(identical(downsampleBrewChartSamples(small, 20), small), isTrue);

    final List<BrewChartSample> large = <BrewChartSample>[
      for (int i = 0; i < 1000; i++)
        BrewChartSample(
          elapsed: Duration(milliseconds: i * 100),
          weightGrams: i == 333 ? 999.0 : (i == 666 ? 1.0 : i * 0.2),
          flowGramsPerSecond: 2.0,
        ),
    ];
    final List<BrewChartSample> reduced = downsampleBrewChartSamples(large, 100);
    expect(reduced.length, lessThanOrEqualTo(100));
    expect(reduced.first.elapsed, large.first.elapsed);
    expect(reduced.last.elapsed, large.last.elapsed);
    expect(reduced.any((BrewChartSample s) => s.weightGrams == 999.0), isTrue);
    expect(reduced.any((BrewChartSample s) => s.weightGrams == 1.0), isTrue);
    for (int i = 1; i < reduced.length; i++) {
      expect(
        reduced[i].elapsed >= reduced[i - 1].elapsed,
        isTrue,
        reason: 'must stay chronological',
      );
    }
  });
}
