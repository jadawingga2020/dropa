import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:dropa/brew/brew_history_store.dart';
import 'package:dropa/brew/brew_voice_coach.dart';
import 'package:dropa/brew/real_brew_engine.dart';
import 'package:dropa/guided/guided_services.dart';
import 'package:dropa/recipes/custom_profile_store.dart';
import 'package:dropa/recipes/drip_recipe.dart';
import 'package:dropa/ui_v3/brew_v3_chart.dart';

class _TestClock {
  DateTime now = DateTime.utc(2026, 12, 26, 12, 0, 0);
  DateTime call() => now;
  void advance(Duration d) => now = now.add(d);
}

class _FakeSpeaker implements GuidedSpeaker {
  final List<String> spoken = <String>[];
  int stops = 0;

  @override
  Future<void> speak(String text) async {
    spoken.add(text);
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}

DripRecipe _twoStepRecipe() => const DripRecipe(
  id: 'test_recipe',
  brewerName: 'Test V60',
  event: 'Test',
  dripper: 'V60',
  doseG: 15,
  waterG: 200,
  ratio: 13.3,
  tempC: '92',
  totalSec: 90,
  grind: 'ปานกลาง',
  timingEstimated: false,
  steps: <DripRecipeStep>[
    DripRecipeStep(atSec: 0, pourToG: 60, tempC: 92, action: 'บลูม'),
    DripRecipeStep(atSec: 40, pourToG: 200, tempC: 92, action: 'รินให้ครบ'),
  ],
  noteTh: '',
  sources: <String>['test'],
);

void main() {
  test('full real brew with simulated packets runs countdown -> ready -> '
      'pour detection -> steps -> completion and emits Thai cues', () {
    final _TestClock clock = _TestClock();
    final RealBrewEngine engine = RealBrewEngine(clock: clock.call);
    engine.setRecipe(_twoStepRecipe());
    engine.updateConnection(connected: true);

    // Weight at 0 g, idle -> timer has not started.
    engine.onReading(grams: 0.0, flowGramsPerSecond: 0.0, stable: true);
    expect(engine.phase, RealBrewPhase.idle);
    expect(engine.elapsed, isNull);
    expect(engine.samples, isEmpty);

    // Press Start -> 3-second countdown.
    expect(engine.start(), isTrue);
    expect(engine.phase, RealBrewPhase.countdown);
    expect(engine.countdownRemainingSeconds, 3);
    expect(engine.takePendingCues().map((BrewVoiceCue c) => c.text), <String>['3']);

    clock.advance(const Duration(seconds: 1));
    engine.tick();
    expect(engine.takePendingCues().map((BrewVoiceCue c) => c.text), <String>['2']);

    clock.advance(const Duration(seconds: 1));
    engine.tick();
    expect(engine.takePendingCues().map((BrewVoiceCue c) => c.text), <String>['1']);

    clock.advance(const Duration(seconds: 1));
    engine.tick();
    expect(engine.phase, RealBrewPhase.readyToPour);
    expect(engine.elapsed, isNull);
    expect(
      engine.takePendingCues().map((BrewVoiceCue c) => c.text),
      <String>['เริ่มรินได้'],
    );

    // Sustained pour >= 1 g starts the brew clock.
    engine.onReading(grams: 1.5, flowGramsPerSecond: 2.0, stable: false);
    expect(engine.phase, RealBrewPhase.readyToPour); // 1st packet confirming
    clock.advance(const Duration(milliseconds: 150));
    engine.onReading(grams: 2.5, flowGramsPerSecond: 2.5, stable: false);
    expect(engine.phase, RealBrewPhase.brewing);
    expect(engine.elapsed, Duration.zero);
    expect(engine.currentStepIndex, 0);
    expect(engine.samples, hasLength(1));
    expect(
      engine.takePendingCues().map((BrewVoiceCue c) => c.text),
      <String>['รินถึง 60 กรัม'],
    );

    // Flow too fast -> "ช้าลงหน่อย" (and suppressed during 5 s cooldown).
    clock.advance(const Duration(seconds: 5));
    engine.onReading(grams: 25.0, flowGramsPerSecond: 12.0, stable: false);
    expect(
      engine.takePendingCues().map((BrewVoiceCue c) => c.text),
      <String>['ช้าลงหน่อย'],
    );
    clock.advance(const Duration(seconds: 2));
    engine.onReading(grams: 35.0, flowGramsPerSecond: 12.0, stable: false);
    expect(engine.takePendingCues(), isEmpty);

    // Within 10 g of step 1 target -> "อีก 10 กรัม".
    clock.advance(const Duration(seconds: 4));
    engine.onReading(grams: 53.0, flowGramsPerSecond: 3.0, stable: false);
    expect(
      engine.takePendingCues().map((BrewVoiceCue c) => c.text),
      <String>['อีก 10 กรัม'],
    );

    // Reaches step 1 target -> "พอแล้ว".
    clock.advance(const Duration(seconds: 2));
    engine.onReading(grams: 60.0, flowGramsPerSecond: 0.0, stable: true);
    expect(
      engine.takePendingCues().map((BrewVoiceCue c) => c.text),
      <String>['พอแล้ว'],
    );

    // 3 s before step 2 -> "เตรียมรินรอบต่อไป".
    clock.advance(const Duration(seconds: 25)); // elapsed = 38 s
    engine.tick();
    expect(
      engine.takePendingCues().map((BrewVoiceCue c) => c.text),
      <String>['เตรียมรินรอบต่อไป'],
    );

    // Enter step 2 at 40 s -> "รินถึง 200 กรัม".
    clock.advance(const Duration(seconds: 2));
    engine.tick();
    expect(engine.currentStepIndex, 1);
    expect(
      engine.takePendingCues().map((BrewVoiceCue c) => c.text),
      <String>['รินถึง 200 กรัม'],
    );

    // Reach final target at 90 s while unstable -> still brewing.
    clock.advance(const Duration(seconds: 50));
    engine.onReading(grams: 200.0, flowGramsPerSecond: 0.5, stable: false);
    expect(engine.phase, RealBrewPhase.brewing);

    // Scale stabilizes -> auto completes and announces "ชงเสร็จแล้ว".
    clock.advance(const Duration(seconds: 2));
    engine.onReading(grams: 200.0, flowGramsPerSecond: 0.0, stable: true);
    expect(engine.phase, RealBrewPhase.completed);
    expect(engine.canReset, isTrue);
    expect(
      engine.takePendingCues().map((BrewVoiceCue c) => c.text),
      contains('ชงเสร็จแล้ว'),
    );
    expect(engine.samples.length, greaterThanOrEqualTo(4));
  });

  test('not tared after countdown prompts Tare and waits for ±0.5 g', () {
    final _TestClock clock = _TestClock();
    final RealBrewEngine engine = RealBrewEngine(clock: clock.call);
    engine.setRecipe(_twoStepRecipe());
    engine.updateConnection(connected: true);
    engine.onReading(grams: 25.0, flowGramsPerSecond: 0.0, stable: true);

    expect(engine.start(), isTrue);
    engine.takePendingCues();
    clock.advance(const Duration(seconds: 3));
    engine.tick();

    expect(engine.phase, RealBrewPhase.needsTare);
    expect(engine.elapsed, isNull);
    expect(
      engine.takePendingCues().map((BrewVoiceCue c) => c.text),
      <String>['กด Tare ที่ตาชั่ง'],
    );

    // Still not near zero (1.2 g) -> stays waiting for Tare.
    engine.onReading(grams: 1.2, flowGramsPerSecond: 0.0, stable: true);
    expect(engine.phase, RealBrewPhase.needsTare);

    // User presses Tare on the physical scale (0.2 g <= 0.5 g) -> ready!
    engine.onReading(grams: 0.2, flowGramsPerSecond: 0.0, stable: true);
    expect(engine.phase, RealBrewPhase.readyToPour);
    expect(
      engine.takePendingCues().map((BrewVoiceCue c) => c.text),
      <String>['เริ่มรินได้'],
    );
  });

  test('disconnect mid-brew keeps timer running, warns user and never '
      'fabricates weight', () {
    final _TestClock clock = _TestClock();
    final RealBrewEngine engine = RealBrewEngine(clock: clock.call);
    engine.setRecipe(_twoStepRecipe());
    engine.updateConnection(connected: true);
    engine.onReading(grams: 0.0, flowGramsPerSecond: 0.0, stable: true);
    engine.start();
    clock.advance(const Duration(seconds: 3));
    engine.tick();
    engine.onReading(grams: 2.0, flowGramsPerSecond: 2.0, stable: false);
    engine.onReading(grams: 4.0, flowGramsPerSecond: 2.0, stable: false);
    expect(engine.phase, RealBrewPhase.brewing);

    clock.advance(const Duration(seconds: 10));
    engine.onReading(grams: 35.0, flowGramsPerSecond: 3.0, stable: false);
    final int samplesBeforeDrop = engine.samples.length;

    // Link drops mid-brew.
    engine.updateConnection(connected: false);
    expect(engine.disconnectedDuringBrew, isTrue);
    expect(engine.hadDisconnect, isTrue);
    expect(engine.weightGrams, isNull);
    expect(engine.flowGramsPerSecond, isNull);

    // Timer continues without inventing any weight or samples.
    clock.advance(const Duration(seconds: 15));
    engine.tick();
    expect(engine.elapsed, const Duration(seconds: 25));
    expect(engine.weightGrams, isNull);
    expect(engine.samples.length, samplesBeforeDrop);

    // Scale reconnects and sends real data again -> resumes smoothly.
    engine.updateConnection(connected: true);
    expect(engine.disconnectedDuringBrew, isFalse);
    engine.onReading(grams: 58.0, flowGramsPerSecond: 1.5, stable: false);
    expect(engine.weightGrams, 58.0);
    expect(engine.elapsed, const Duration(seconds: 25));
    expect(engine.samples.length, samplesBeforeDrop + 1);
  });

  test('BrewVoiceCoach never overlaps cues, respects 5 s flow cooldown and mute', () async {
    final _TestClock clock = _TestClock();
    final _FakeSpeaker speaker = _FakeSpeaker();
    final BrewVoiceCoach coach = BrewVoiceCoach(
      speaker: speaker,
      clock: clock.call,
      estimatedMsPerChar: 1,
    );
    addTearDown(coach.dispose);

    coach.enqueue(const BrewVoiceCue(text: 'เริ่มรินได้'));
    coach.enqueue(const BrewVoiceCue(text: 'รินถึง 60 กรัม'));
    await pumpEventQueue();
    // Second cue stays queued until the guard timer finishes (no overlap!).
    expect(speaker.spoken, <String>['เริ่มรินได้']);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    await pumpEventQueue();
    expect(speaker.spoken, <String>['เริ่มรินได้', 'รินถึง 60 กรัม']);

    // Wait for second cue to finish.
    await Future<void>.delayed(const Duration(milliseconds: 650));
    await pumpEventQueue();

    coach.enqueue(const BrewVoiceCue(text: 'ช้าลงหน่อย', isFlowHint: true));
    clock.advance(const Duration(seconds: 2));
    coach.enqueue(const BrewVoiceCue(text: 'เร่งขึ้นหน่อย', isFlowHint: true));
    await pumpEventQueue();
    expect(speaker.spoken.last, 'ช้าลงหน่อย');
    expect(speaker.spoken.where((String s) => s == 'เร่งขึ้นหน่อย'), isEmpty);

    coach.setMuted(true);
    coach.enqueue(const BrewVoiceCue(text: 'ชงเสร็จแล้ว', priority: BrewCuePriority.high));
    await pumpEventQueue();
    expect(speaker.spoken.where((String s) => s == 'ชงเสร็จแล้ว'), isEmpty);
  });

  test('custom recipe validation and JSON round-trip', () {
    final DripRecipeBook book = DripRecipeBook.parse(
      File('assets/recipes/dropa_recipes.json').readAsStringSync(),
    );
    final DripRecipe copied = book.recipes.first.copyAsCustom(
      newId: newCustomProfileId(DateTime.utc(2026, 12, 26)),
      brewerName: 'My Copy',
    );
    expect(copied.isCustom, isTrue);
    expect(validateCustomRecipe(copied), isNull);

    final DripRecipe restored = DripRecipe.fromJson(copied.toJson());
    expect(restored.id, copied.id);
    expect(restored.brewerName, 'My Copy');
    expect(restored.steps.length, copied.steps.length);

    final DripRecipe badTime = copied.copyAsCustom(
      newId: 'bad_time',
      steps: const <DripRecipeStep>[
        DripRecipeStep(atSec: 0, pourToG: 60, tempC: null, action: 'ก'),
        DripRecipeStep(atSec: 0, pourToG: 300, tempC: null, action: 'ข'),
      ],
    );
    expect(validateCustomRecipe(badTime), isNotNull);

    final DripRecipe badTarget = copied.copyAsCustom(
      newId: 'bad_target',
      waterG: 200,
      steps: const <DripRecipeStep>[
        DripRecipeStep(atSec: 0, pourToG: 120, tempC: null, action: 'ก'),
        DripRecipeStep(atSec: 40, pourToG: 100, tempC: null, action: 'ข'),
      ],
    );
    expect(validateCustomRecipe(badTarget), isNotNull);

    // BrewHistoryRecord JSON round-trip.
    final BrewHistoryRecord rec = BrewHistoryRecord(
      id: 'h1',
      finishedAt: DateTime.utc(2026, 12, 26, 10, 0),
      recipeId: copied.id,
      recipeName: copied.brewerName,
      doseGrams: 15,
      targetGrams: 200,
      finalWeightGrams: 199.5,
      elapsed: const Duration(seconds: 95),
      completed: true,
      hadDisconnect: false,
      samples: const <BrewChartSample>[
        BrewChartSample(
          elapsed: Duration.zero,
          weightGrams: 0,
          flowGramsPerSecond: 0,
        ),
        BrewChartSample(
          elapsed: Duration(seconds: 10),
          weightGrams: 50,
          flowGramsPerSecond: 4.5,
        ),
      ],
    );
    final BrewHistoryRecord restoredRec = BrewHistoryRecord.fromJson(
      rec.toJson(),
    );
    expect(restoredRec.finalWeightGrams, 199.5);
    expect(restoredRec.samples, hasLength(2));
  });
}
