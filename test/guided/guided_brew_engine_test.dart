import 'package:flutter_test/flutter_test.dart';

import 'package:dropa/guided/guided_brew_engine.dart';
import 'package:dropa/guided/guided_log.dart';

import 'guided_test_support.dart';

void main() {
  final book = loadGuidedRecipeBook();
  final kasuya = book.byId('kasuya2016')!;
  final wolfl = book.byId('wolfl2024')!;
  final peng = book.byId('peng2025')!;
  final medina = book.byId('medina2023')!;
  final jaafar = book.byId('jaafar2026')!;

  group('GuidedPlan scaling (dose 8–40 g)', () {
    test('clamps the dose into 8–40 g', () {
      expect(clampGuidedDose(3), 8);
      expect(clampGuidedDose(8), 8);
      expect(clampGuidedDose(15.5), 15.5);
      expect(clampGuidedDose(40), 40);
      expect(clampGuidedDose(99), 40);
      expect(clampGuidedDose(double.nan), 15);

      expect(GuidedPlan.scale(kasuya, 3).doseGrams, 8);
      expect(GuidedPlan.scale(kasuya, 99).doseGrams, 40);
      expect(GuidedPlan.scale(kasuya, 99).totalWaterGrams, 600);
    });

    test('scales every step cumulative target proportionally to the dose', () {
      final plan = GuidedPlan.scale(kasuya, 10);
      expect(plan.recipe.id, 'kasuya2016');
      expect(plan.doseGrams, 10);
      expect(
        plan.steps.map((GuidedStepPlan s) => s.targetGrams).toList(),
        <int>[30, 60, 90, 120, 150],
      );
      expect(plan.totalWaterGrams, 150);
      expect(
        plan.steps.map((GuidedStepPlan s) => s.deltaGrams).toList(),
        <int>[30, 30, 30, 30, 30],
      );
      // Original recipe values are untouched.
      expect(kasuya.doseG, 20);
      expect(kasuya.waterG, 300);
      expect(plan.steps[0].action, kasuya.steps[0].action);
      expect(plan.steps[0].atSec, 0);
      expect(plan.steps[4].atSec, 180);
      expect(plan.totalSec, 210);
    });

    test('rounds cumulative targets to whole grams for fractional recipes', () {
      // medina2023: 15.5 g -> 250 g (estimated timing recipe).
      final plan = GuidedPlan.scale(medina, 8);
      expect(
        plan.steps.map((GuidedStepPlan s) => s.targetGrams).toList(),
        <int>[26, 52, 77, 103, 129],
      );
      expect(plan.totalWaterGrams, 129);
      expect(plan.timingEstimated, isTrue);
      expect(GuidedPlan.scale(medina, 15.5).totalWaterGrams, 250);
    });
  });

  group('Pacing (≈5 g/s, stop ≥3 s before next step)', () {
    test('pours at about 5 g/s and stops before the next step', () {
      final plan = GuidedPlan.scale(kasuya, 20);
      for (final GuidedStepPlan step in plan.steps) {
        expect(step.pours, isTrue);
        expect(step.pourDurationSec, closeTo(12.0, 1e-9));
        expect(
          step.pourEndSec,
          lessThanOrEqualTo(step.nextAtSec - 3.0 + 1e-9),
        );
      }
      final GuidedStepPlan first = plan.steps.first;
      expect(first.targetAt(0), 0);
      expect(first.targetAt(3), closeTo(15, 1e-9));
      expect(first.targetAt(6), closeTo(30, 1e-9));
      expect(first.targetAt(12), closeTo(60, 1e-9));
      // Target holds after pouring until the next step.
      expect(first.targetAt(30), 60);
      expect(first.isPouringAt(5), isTrue);
      expect(first.isPouringAt(12), isFalse);
      expect(first.isPouringAt(30), isFalse);
    });

    test('shortens the pour so it still ends at least 3 s before the end', () {
      // wolfl2024 last step: 100 g at 120 s, total 140 s -> 17 s available
      // for a 20 s pour at 5 g/s, so it is capped at 17 s.
      final plan = GuidedPlan.scale(wolfl, 17);
      final GuidedStepPlan last = plan.steps.last;
      expect(last.atSec, 120);
      expect(last.nextAtSec, 140);
      expect(last.deltaGrams, 100);
      expect(last.pourDurationSec, closeTo(17.0, 1e-9));
      expect(last.pourEndSec, 137);
      expect(last.pourEndSec, lessThanOrEqualTo(140 - 3));
      expect(last.targetAt(136), lessThan(270));
      expect(last.targetAt(137), 270);
      expect(last.targetAt(139.5), 270);
      for (final GuidedStepPlan step in plan.steps) {
        expect(step.pourEndSec, lessThanOrEqualTo(step.nextAtSec - 3.0 + 1e-9));
      }
    });

    test('uses a minimum 5 s pour for a small step', () {
      // peng2025 scaled to 8 g: first step is 16 g -> 3.2 s at 5 g/s -> 5 s.
      final plan = GuidedPlan.scale(peng, 8);
      final GuidedStepPlan first = plan.steps.first;
      expect(first.deltaGrams, 16);
      expect(first.pourDurationSec, 5.0);
      expect(first.pourEndSec, 5.0);
      expect(first.targetAt(2.5), closeTo(8, 1e-9));
      expect(first.targetAt(5), 16);
    });

    test('non-pour steps (same cumulative target) do not fake a pour', () {
      final plan = GuidedPlan.scale(jaafar, 15);
      final GuidedStepPlan closeValve = plan.steps[1];
      expect(closeValve.atSec, 58);
      expect(closeValve.targetGrams, 100);
      expect(closeValve.deltaGrams, 0);
      expect(closeValve.pours, isFalse);
      expect(closeValve.pourDurationSec, 0);
      expect(closeValve.isPouringAt(59), isFalse);
      expect(closeValve.targetAt(59), 100);
      expect(closeValve.fractionAt(59), 1);
    });

    test('running target never exceeds the step target or the total', () {
      final plan = GuidedPlan.scale(kasuya, 20);
      for (double t = 0; t <= plan.totalSec; t += 0.5) {
        final GuidedStepPlan step = plan.stepAt(t);
        final double target = plan.targetAt(t);
        expect(target, greaterThanOrEqualTo(0));
        expect(target, lessThanOrEqualTo(step.targetGrams.toDouble() + 1e-9));
        expect(target, lessThanOrEqualTo(plan.totalWaterGrams.toDouble()));
        final int shown = plan.displayTargetAt(t);
        expect(shown, inInclusiveRange(0, plan.totalWaterGrams));
      }
      expect(plan.targetAt(-5), 0);
      expect(plan.targetAt(999), 300);
    });
  });

  group('GuidedBrewSession cues + clock', () {
    GuidedBrewSession newSession(GuidedPlan plan, GuidedFakeClock clock) {
      final GuidedBrewSession session = GuidedBrewSession(
        plan: plan,
        clock: clock.call,
      );
      session.start();
      return session;
    }

    test('step start, 3-second warning and finish cues fire once each', () {
      final clock = GuidedFakeClock();
      final plan = GuidedPlan.scale(kasuya, 20);
      final session = newSession(plan, clock);

      List<GuidedCueEvent> at(Duration offset) {
        clock.advance(offset);
        return session.advance(clock.now);
      }

      final first = at(Duration.zero);
      expect(first.map((GuidedCueEvent e) => e.type), <GuidedCueType>[
        GuidedCueType.stepStarted,
      ]);
      expect(first.single.stepIndex, 0);
      expect(first.single.text, 'ขั้น 1 รินถึง 60 กรัม');

      // Steps change every 45 s; \"เตรียมตัว\" is due exactly 3 s before each.
      expect(at(const Duration(milliseconds: 41900)), isEmpty);
      final warning = at(const Duration(milliseconds: 100)); // t = 42.0
      expect(warning.map((GuidedCueEvent e) => e.type), <GuidedCueType>[
        GuidedCueType.prepareWarning,
      ]);
      expect(warning.single.text, 'เตรียมตัว');
      expect(warning.single.stepIndex, 0);
      expect(at(const Duration(milliseconds: 2900)), isEmpty); // t = 44.9
      final step2 = at(const Duration(milliseconds: 100)); // t = 45.0
      expect(step2.map((GuidedCueEvent e) => e.type), <GuidedCueType>[
        GuidedCueType.stepStarted,
      ]);
      expect(step2.single.stepIndex, 1);
      expect(step2.single.text, 'ขั้น 2 รินถึง 120 กรัม');

      // Walk the rest of the brew; every cue must be emitted exactly once.
      final List<String> rest = <String>[];
      for (int i = 0; i < 1700; i++) {
        for (final GuidedCueEvent event in at(
          const Duration(milliseconds: 100),
        )) {
          rest.add('${event.type.name}:${event.stepIndex}');
        }
      }
      expect(rest, <String>[
        'prepareWarning:1',
        'stepStarted:2',
        'prepareWarning:2',
        'stepStarted:3',
        'prepareWarning:3',
        'stepStarted:4',
        'prepareWarning:4',
        'finished:null',
      ]);
      expect(session.isCompleted, isTrue);
    });

    test('last step warns 3 s before the end and finishes at total time', () {
      final clock = GuidedFakeClock();
      final plan = GuidedPlan.scale(kasuya, 20);
      final session = newSession(plan, clock);
      session.advance(clock.now);
      clock.advance(const Duration(seconds: 180));
      final lastStart = session.advance(clock.now);
      expect(lastStart.map((GuidedCueEvent e) => e.type), <GuidedCueType>[
        GuidedCueType.stepStarted,
      ]);
      expect(lastStart.single.stepIndex, 4);
      expect(lastStart.single.text, 'ขั้น 5 รินถึง 300 กรัม');

      clock.advance(const Duration(seconds: 26));
      expect(session.advance(clock.now), isEmpty);
      clock.advance(const Duration(seconds: 1)); // t = 207 -> 3 s left
      final warn = session.advance(clock.now);
      expect(warn.single.type, GuidedCueType.prepareWarning);
      expect(warn.single.text, 'เตรียมตัว');
      clock.advance(const Duration(seconds: 1)); // 208
      expect(session.advance(clock.now), isEmpty);
      clock.advance(const Duration(seconds: 1, milliseconds: 900)); // 209.9
      expect(session.advance(clock.now), isEmpty);
      expect(session.isCompleted, isFalse);
      clock.advance(const Duration(milliseconds: 100)); // 210
      final done = session.advance(clock.now);
      expect(done.map((GuidedCueEvent e) => e.type), <GuidedCueType>[
        GuidedCueType.finished,
      ]);
      expect(done.single.text, 'ชงเสร็จแล้ว');
      expect(session.isCompleted, isTrue);
      expect(session.elapsedSeconds, 210);

      // No duplicate finish cue afterwards.
      clock.advance(const Duration(seconds: 30));
      expect(session.advance(clock.now), isEmpty);
    });

    test('non-pour step cues announce the action instead of a pour', () {
      final clock = GuidedFakeClock();
      final plan = GuidedPlan.scale(jaafar, 15);
      final session = newSession(plan, clock);
      session.advance(clock.now);
      clock.advance(const Duration(seconds: 55)); // 3 s before step 2 at 58
      expect(
        session.advance(clock.now).single.type,
        GuidedCueType.prepareWarning,
      );
      clock.advance(const Duration(seconds: 3)); // 58
      final events = session.advance(clock.now);
      expect(events.map((GuidedCueEvent e) => e.type).toList(), <GuidedCueType>[
        GuidedCueType.stepStarted,
        // 60 - 58 = 2 s < 3 s, so the warning for the next change is due too.
        GuidedCueType.prepareWarning,
      ]);
      expect(events.first.stepIndex, 1);
      expect(events.first.text, 'ขั้น 2 ปิดวาล์ว เป้า 100 กรัม');
      clock.advance(const Duration(seconds: 2)); // 60
      final pour = session.advance(clock.now);
      expect(pour.single.type, GuidedCueType.stepStarted);
      expect(pour.single.stepIndex, 2);
      expect(pour.single.text, 'ขั้น 3 รินถึง 200 กรัม');
    });

    test('pause / resume never drifts and emits no cues while paused', () {
      final clock = GuidedFakeClock();
      final plan = GuidedPlan.scale(kasuya, 20);
      final session = newSession(plan, clock);
      session.advance(clock.now);

      clock.advance(const Duration(seconds: 10));
      session.pause(clock.now);
      expect(session.isPaused, isTrue);
      expect(session.elapsedSeconds, closeTo(10, 1e-9));

      // 90 s pass while paused: clock stays at 10 s and no cues fire.
      clock.advance(const Duration(seconds: 90));
      expect(session.advance(clock.now), isEmpty);
      expect(session.elapsedSeconds, closeTo(10, 1e-9));
      expect(session.status, GuidedBrewStatus.paused);

      session.resume(clock.now);
      // 35 s later: active elapsed = 10 + 35 = 45 s -> step 2 starts.
      clock.advance(const Duration(seconds: 35));
      final events = session.advance(clock.now);
      expect(session.elapsedSeconds, closeTo(45, 1e-9));
      expect(events.single.type, GuidedCueType.stepStarted);
      expect(events.single.stepIndex, 1);

      // Completes 165 s of active time after that (45 + 165 = 210).
      clock.advance(const Duration(seconds: 164));
      expect(session.isCompleted, isFalse);
      clock.advance(const Duration(seconds: 1));
      final done = session.advance(clock.now);
      expect(done.single.type, GuidedCueType.finished);
      expect(session.elapsedSeconds, 210);
    });

    test('background jump skips stale cues and catches up from the clock', () {
      final clock = GuidedFakeClock();
      final plan = GuidedPlan.scale(kasuya, 20);
      final session = newSession(plan, clock);
      session.advance(clock.now);

      // Simulate the app being suspended from 0 s to 100 s (steps 2 and 3 at
      // 45 s and 90 s passed while suspended).
      clock.advance(const Duration(seconds: 100));
      final resumed = session.advance(clock.now);
      expect(resumed.map((GuidedCueEvent e) => e.type), <GuidedCueType>[
        GuidedCueType.stepStarted,
      ]);
      expect(resumed.single.stepIndex, 2);
      expect(session.elapsedSeconds, closeTo(100, 1e-9));
      expect(session.currentStepIndex, 2);
      // Target is derived from wall-clock elapsed time, not tick count:
      // step 3 (90–135 s) pours 120 → 180 g over 12 s, so at 100 s it is 170 g.
      expect(plan.targetAt(100), closeTo(170, 1e-9));
      expect(plan.displayTargetAt(100), 170);
      expect(plan.stepAt(100).index, 2);

      clock.advance(const Duration(seconds: 32)); // t = 132, 3 s before 135
      final warn = session.advance(clock.now);
      expect(warn.single.type, GuidedCueType.prepareWarning);
      clock.advance(const Duration(seconds: 3)); // 135 -> step 4 starts
      final step4 = session.advance(clock.now);
      expect(step4.single.type, GuidedCueType.stepStarted);
      expect(step4.single.stepIndex, 3);
    });

    test('returning after the total time finishes immediately', () {
      final clock = GuidedFakeClock();
      final plan = GuidedPlan.scale(kasuya, 20);
      final session = newSession(plan, clock);
      session.advance(clock.now);
      clock.advance(const Duration(seconds: 500));
      final events = session.advance(clock.now);
      expect(events.map((GuidedCueEvent e) => e.type).toList(), <GuidedCueType>[
        GuidedCueType.finished,
      ]);
      expect(session.isCompleted, isTrue);
      expect(session.elapsedSeconds, 210);
    });

    test('cancel stops cues; tick helper uses the clock', () {
      final clock = GuidedFakeClock();
      final plan = GuidedPlan.scale(kasuya, 20);
      final session = newSession(plan, clock);
      expect(session.tick().single.type, GuidedCueType.stepStarted);
      session.cancel(clock.now);
      expect(session.status, GuidedBrewStatus.cancelled);
      clock.advance(const Duration(seconds: 300));
      expect(session.tick(), isEmpty);
      expect(session.isCompleted, isFalse);
    });

    test('advance before start does nothing', () {
      final clock = GuidedFakeClock();
      final session = GuidedBrewSession(
        plan: GuidedPlan.scale(kasuya, 20),
        clock: clock.call,
      );
      expect(session.advance(clock.now), isEmpty);
      expect(session.elapsedSeconds, 0);
    });
  });

  group('Per-step feedback', () {
    test('records under / just-right / over per step without changing water', () {
      final clock = GuidedFakeClock();
      final plan = GuidedPlan.scale(kasuya, 20);
      final session = GuidedBrewSession(plan: plan, clock: clock.call);
      session.start();
      expect(session.outcomes.length, 5);
      expect(session.outcomes.every((GuidedPourOutcome? o) => o == null), isTrue);

      final int before = session.plan.totalWaterGrams;
      session.setOutcome(0, GuidedPourOutcome.under);
      session.setOutcome(1, GuidedPourOutcome.justRight);
      session.setOutcome(2, GuidedPourOutcome.over);
      // Changing a result overwrites the same step and never alters targets.
      session.setOutcome(2, GuidedPourOutcome.justRight);
      session.setOutcome(99, GuidedPourOutcome.over); // ignored
      session.setOutcome(-1, GuidedPourOutcome.over); // ignored

      expect(session.snapshotOutcomes(), <GuidedPourOutcome?>[
        GuidedPourOutcome.under,
        GuidedPourOutcome.justRight,
        GuidedPourOutcome.justRight,
        null,
        null,
      ]);
      expect(session.plan.totalWaterGrams, before);
      expect(
        plan.steps.map((GuidedStepPlan s) => s.targetGrams).toList(),
        <int>[60, 120, 180, 240, 300],
      );
      expect(GuidedPourOutcome.under.label, 'น้อยไป');
      expect(GuidedPourOutcome.justRight.label, 'พอดี');
      expect(GuidedPourOutcome.over.label, 'เกิน');
    });
  });

  group('Taste rating + single adjustment advice', () {
    test('maps each taste to one Thai adjustment', () {
      expect(GuidedTaste.balanced.label, 'พอดี');
      expect(GuidedTaste.balanced.advice, 'เก็บสูตรนี้ไว้ได้เลย');
      expect(GuidedTaste.sour.label, 'เปรี้ยวไป');
      expect(GuidedTaste.sour.advice, 'แก้วหน้าบดละเอียดขึ้น 1 ระดับ');
      expect(GuidedTaste.bitter.label, 'ขมไป');
      expect(GuidedTaste.bitter.advice, 'แก้วหน้าบดหยาบขึ้น 1 ระดับ');
      expect(GuidedTaste.weak.label, 'จางไป');
      expect(GuidedTaste.weak.advice, 'แก้วหน้าลดน้ำ หรือเพิ่มผงกาแฟ 1 g');
      expect(GuidedTaste.strong.label, 'เข้มไป');
      expect(GuidedTaste.strong.advice, 'แก้วหน้าเพิ่มน้ำเล็กน้อย');
      expect(GuidedTaste.values.length, 5);
      expect(GuidedTaste.fromCode('bitter'), GuidedTaste.bitter);
      expect(GuidedTaste.fromCode('nope'), isNull);
      expect(GuidedTaste.fromCode(null), isNull);
      expect(kGuidedNoTasteLabel, 'ไม่ได้ให้คะแนน');
    });
  });

  group('Logbook entry + settings', () {
    test('builds an entry with Thai date, step results and JSON round-trip', () {
      final plan = GuidedPlan.scale(kasuya, 20);
      final settings = const GuidedSettings(
        soundOn: false,
        gramsPerSpoon: 6,
        mlPerMark: 60,
      );
      final entry = buildGuidedBrewEntry(
        id: 'e1',
        createdAt: DateTime(2026, 12, 24, 9, 5, 30),
        plan: plan,
        outcomes: <GuidedPourOutcome?>[
          GuidedPourOutcome.under,
          GuidedPourOutcome.justRight,
          GuidedPourOutcome.over,
          null,
          null,
        ],
        elapsedSeconds: 210,
        settings: settings,
        noScale: false,
        taste: GuidedTaste.bitter,
        note: '  ดอกไม้กลาง  ',
      );
      expect(entry.id, 'e1');
      expect(entry.createdAt, DateTime(2026, 12, 24, 9, 5, 30).toIso8601String());
      expect(entry.dateLabel, '24/12/2569');
      expect(entry.recipeId, 'kasuya2016');
      expect(entry.recipeName, kasuya.brewerName);
      expect(entry.doseGrams, 20);
      expect(entry.totalWaterGrams, 300);
      expect(entry.elapsedSeconds, 210);
      expect(entry.taste, GuidedTaste.bitter);
      expect(entry.tasteLabel, 'ขมไป');
      expect(entry.adviceText, 'แก้วหน้าบดหยาบขึ้น 1 ระดับ');
      expect(entry.note, 'ดอกไม้กลาง');
      expect(entry.noScale, isFalse);
      expect(entry.spoonsEstimateText, isNull);
      expect(entry.marksEstimateText, isNull);
      expect(entry.steps.length, 5);
      expect(entry.steps[0].targetGrams, 60);
      expect(entry.steps[0].outcome, GuidedPourOutcome.under);
      expect(entry.steps[3].outcome, isNull);

      final decoded = GuidedBrewEntry.fromJson(entry.toJson());
      expect(decoded.id, entry.id);
      expect(decoded.createdAt, entry.createdAt);
      expect(decoded.dateLabel, entry.dateLabel);
      expect(decoded.recipeId, entry.recipeId);
      expect(decoded.recipeName, entry.recipeName);
      expect(decoded.doseGrams, entry.doseGrams);
      expect(decoded.totalWaterGrams, entry.totalWaterGrams);
      expect(decoded.elapsedSeconds, entry.elapsedSeconds);
      expect(decoded.taste, entry.taste);
      expect(decoded.note, entry.note);
      expect(decoded.noScale, entry.noScale);
      expect(decoded.steps.length, 5);
      expect(decoded.steps[0].outcome, GuidedPourOutcome.under);
      expect(decoded.steps[2].action, entry.steps[2].action);
      expect(decoded.steps[4].outcome, isNull);
    });

    test('an unrated brew stores honestly and has no invented advice', () {
      final entry = buildGuidedBrewEntry(
        id: 'e2',
        createdAt: DateTime(2025, 1, 5),
        plan: GuidedPlan.scale(kasuya, 20),
        outcomes: List<GuidedPourOutcome?>.filled(5, null),
        elapsedSeconds: 100,
        settings: const GuidedSettings(),
        noScale: false,
      );
      expect(entry.dateLabel, '05/01/2568');
      expect(entry.taste, isNull);
      expect(entry.tasteLabel, 'ไม่ได้ให้คะแนน');
      expect(entry.adviceText, isNotEmpty);
      expect(entry.adviceText, isNot(anyOf(
        GuidedTaste.balanced.advice,
        GuidedTaste.sour.advice,
        GuidedTaste.bitter.advice,
        GuidedTaste.weak.advice,
        GuidedTaste.strong.advice,
      )));
    });

    test('settings clamp, serialise and build "brew again" requests', () {
      const defaults = GuidedSettings();
      expect(defaults.soundOn, isTrue);
      expect(defaults.gramsPerSpoon, 5);
      expect(defaults.mlPerMark, 50);
      expect(GuidedSettings.fromJson(defaults.toJson()), defaults);

      final parsed = GuidedSettings.fromJson(<String, Object?>{
        'soundOn': false,
        'gramsPerSpoon': 999,
        'mlPerMark': -4,
      });
      expect(parsed.soundOn, isFalse);
      expect(parsed.gramsPerSpoon, 50);
      expect(parsed.mlPerMark, 5);
      expect(clampGuidedGramsPerSpoon(0), 1);
      expect(clampGuidedMlPerMark(9999), 500);

      final settings = const GuidedSettings(
        soundOn: false,
        gramsPerSpoon: 7,
        mlPerMark: 40,
      );
      final entry = buildGuidedBrewEntry(
        id: 'e3',
        createdAt: DateTime(2026, 12, 24),
        plan: GuidedPlan.scale(kasuya, 12),
        outcomes: List<GuidedPourOutcome?>.filled(5, null),
        elapsedSeconds: 210,
        settings: settings,
        noScale: true,
      );
      expect(entry.noScale, isTrue);
      expect(entry.spoonsEstimateText, '≈ 1.7 ช้อน');
      expect(entry.marksEstimateText, '≈ 4.5 ขีด');
      final request = GuidedBrewAgainRequest.fromEntry(entry);
      expect(request.recipeId, 'kasuya2016');
      expect(request.doseGrams, 12);
      expect(request.noScale, isTrue);
      expect(request.gramsPerSpoon, 7);
      expect(request.mlPerMark, 40);

      expect(guidedSpoonsText(15, 5), '≈ 3 ช้อน');
      expect(guidedMarksText(200, 50), '≈ 4 ขีด');
      expect(guidedSpoonsText(15, 0), '≈ 3 ช้อน'); // safe fallback
      expect(formatGuidedEstimate(2.444), '2.4');
      expect(formatGuidedEstimate(3.0), '3');
    });
  });
}
