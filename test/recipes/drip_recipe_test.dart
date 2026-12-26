import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:dropa/recipes/drip_recipe.dart';

const String _assetPath = 'assets/recipes/dropa_recipes.json';

Map<String, dynamic> _base() =>
    jsonDecode(File(_assetPath).readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _recipeAt(Map<String, dynamic> root, int index) =>
    (root['recipes'] as List<dynamic>)[index] as Map<String, dynamic>;

Map<String, dynamic> _stepAt(Map<String, dynamic> recipe, int index) =>
    (recipe['steps'] as List<dynamic>)[index] as Map<String, dynamic>;

DripRecipeBook _loadFixture() =>
    DripRecipeBook.parse(File(_assetPath).readAsStringSync());

DripBrewProgress _progress(
  DripRecipe recipe, {
  double? elapsed,
  bool brewing = false,
  bool completed = false,
}) {
  return DripBrewProgress(
    recipe: recipe,
    disclaimerTh: 'disclaimer',
    elapsedSeconds: elapsed,
    isBrewing: brewing,
    isCompleted: completed,
  );
}

void main() {
  test('bundled recipe JSON parses into the 6 curated recipes', () {
    final DripRecipeBook book = _loadFixture();
    expect(book.version, 1);
    expect(book.checked, '2026-12-24');
    expect(
      book.disclaimerTh,
      'รวบรวมจากแหล่งออนไลน์ ไม่ได้รับการรับรองจากเจ้าของสูตร',
    );
    expect(book.recipes.map((DripRecipe r) => r.id).toList(), <String>[
      'jaafar2026',
      'peng2025',
      'wolfl2024',
      'medina2023',
      'winton2021',
      'kasuya2016',
    ]);

    final DripRecipe jaafar = book.byId('jaafar2026')!;
    expect(jaafar.brewerName, 'Nas Jaafar (Malaysia)');
    expect(jaafar.event, contains('World Brewers Cup 2026'));
    expect(jaafar.dripper, 'UFO V3 บนฐาน Hario Switch');
    expect(jaafar.doseG, 15);
    expect(jaafar.waterG, 200);
    expect(jaafar.targetGrams, 200);
    expect(jaafar.doseGrams, 15);
    expect(jaafar.ratioText, '1:13.3');
    expect(jaafar.tempLabel, '92 °C');
    expect(jaafar.totalSec, 130);
    expect(jaafar.totalClock, '02:10');
    expect(jaafar.grind, contains('700 µm'));
    expect(jaafar.timingEstimated, isFalse);
    expect(jaafar.steps, hasLength(4));
    expect(jaafar.steps[0].atSec, 0);
    expect(jaafar.steps[0].pourToG, 100);
    expect(jaafar.steps[0].tempC, 92);
    expect(jaafar.steps[0].action, 'เปิดวาล์ว รินวน');
    expect(jaafar.steps[1].atSec, 58);
    expect(jaafar.steps[1].pourToG, 100);
    expect(jaafar.steps[1].tempC, isNull);
    expect(jaafar.steps[1].action, 'ปิดวาล์ว');
    expect(jaafar.steps[2].pourToG, 200);
    expect(jaafar.steps[3].atSec, 120);
    expect(jaafar.steps[3].action, 'เปิดวาล์ว ปล่อยไหลจนหมด');
    expect(jaafar.noteTh, 'ต้องมีดริปเปอร์แบบเปิด/ปิดวาล์วได้');
    expect(jaafar.sources, hasLength(2));
    expect(jaafar.sourceHosts, <String>['gota.cafe', 'coffeenotes.fyi']);

    final DripRecipe peng = book.byId('peng2025')!;
    expect(peng.tempLabel, '96 → 80 °C');
    expect(peng.steps.map((DripRecipeStep s) => s.tempC).toList(), <int?>[
      96,
      96,
      80,
    ]);
    expect(peng.ratioText, '1:14.0');

    final DripRecipe medina = book.byId('medina2023')!;
    expect(medina.doseG, 15.5);
    expect(medina.steps, hasLength(5));
    expect(medina.totalSec, 170);

    final DripRecipe winton = book.byId('winton2021')!;
    expect(winton.steps.map((DripRecipeStep s) => s.atSec).toList(), <int>[
      0,
      40,
      75,
      110,
      145,
    ]);
    expect(winton.steps[0].tempC, 93);
    expect(winton.steps[1].tempC, 88);
    expect(winton.noteTh, contains('ค่าประมาณ'));

    final DripRecipe kasuya = book.byId('kasuya2016')!;
    expect(kasuya.steps.map((DripRecipeStep s) => s.atSec).toList(), <int>[
      0,
      45,
      90,
      135,
      180,
    ]);
    expect(kasuya.steps.map((DripRecipeStep s) => s.pourToG).toList(), <double>[
      60,
      120,
      180,
      240,
      300,
    ]);

    // Only the two recipes flagged in the JSON are marked estimated.
    expect(
      book.recipes
          .where((DripRecipe r) => r.timingEstimated)
          .map((DripRecipe r) => r.id)
          .toList(),
      <String>['medina2023', 'winton2021'],
    );

    // stepIndexAt picks the latest step that has started.
    expect(jaafar.stepIndexAt(0), 0);
    expect(jaafar.stepIndexAt(57.9), 0);
    expect(jaafar.stepIndexAt(58), 1);
    expect(jaafar.stepIndexAt(59.99), 1);
    expect(jaafar.stepIndexAt(60), 2);
    expect(jaafar.stepIndexAt(500), 3);

    // Demo flow is the average flow that reaches the target at total_sec.
    expect(jaafar.demoFlowGramsPerSecond, closeTo(200 / 130, 1e-12));
    expect(medina.demoFlowGramsPerSecond, closeTo(250 / 170, 1e-12));

    final DripRecipeSelection selection = book.selectionFor(medina);
    expect(selection.recipe.id, 'medina2023');
    expect(selection.disclaimerTh, book.disclaimerTh);
    expect(selection.checked, '2026-12-24');
    expect(book.byId('missing'), isNull);
    expect(book.byId(null), isNull);
  });

  test('validation rejects malformed recipe data with the field path', () {
    final List<(String, void Function(Map<String, dynamic>), String)> cases =
        <(String, void Function(Map<String, dynamic>), String)>[
          (
            'not an object',
            (Map<String, dynamic> root) {
              root['recipes'] = <String>['x'];
            },
            r'$.recipes[0]',
          ),
          (
            'unsupported version',
            (Map<String, dynamic> root) {
              root['version'] = 2;
            },
            r'$.version',
          ),
          (
            'missing disclaimer',
            (Map<String, dynamic> root) {
              root.remove('disclaimer_th');
            },
            r'$.disclaimer_th',
          ),
          (
            'empty recipes',
            (Map<String, dynamic> root) {
              root['recipes'] = <dynamic>[];
            },
            r'$.recipes',
          ),
          (
            'duplicate id',
            (Map<String, dynamic> root) {
              _recipeAt(root, 1)['id'] = 'jaafar2026';
            },
            r'$.recipes[1].id',
          ),
          (
            'non-positive dose',
            (Map<String, dynamic> root) {
              _recipeAt(root, 0)['dose_g'] = 0;
            },
            r'$.recipes[0].dose_g',
          ),
          (
            'wrong timing_estimated type',
            (Map<String, dynamic> root) {
              _recipeAt(root, 0)['timing_estimated'] = 'no';
            },
            r'$.recipes[0].timing_estimated',
          ),
          (
            'empty steps',
            (Map<String, dynamic> root) {
              _recipeAt(root, 0)['steps'] = <dynamic>[];
            },
            r'$.recipes[0].steps',
          ),
          (
            'first step must start at 0',
            (Map<String, dynamic> root) {
              _stepAt(_recipeAt(root, 0), 0)['at_sec'] = 5;
            },
            r'$.recipes[0].steps[0].at_sec',
          ),
          (
            'steps must be strictly increasing',
            (Map<String, dynamic> root) {
              _stepAt(_recipeAt(root, 0), 1)['at_sec'] = 0;
            },
            r'$.recipes[0].steps[1].at_sec',
          ),
          (
            'step at/after total time',
            (Map<String, dynamic> root) {
              _stepAt(_recipeAt(root, 0), 3)['at_sec'] = 130;
            },
            r'$.recipes[0].steps[3].at_sec',
          ),
          (
            'pour target above water',
            (Map<String, dynamic> root) {
              _stepAt(_recipeAt(root, 0), 2)['pour_to_g'] = 220;
            },
            r'$.recipes[0].steps[2].pour_to_g',
          ),
          (
            'pour target decreases',
            (Map<String, dynamic> root) {
              _stepAt(_recipeAt(root, 0), 1)['pour_to_g'] = 40;
            },
            r'$.recipes[0].steps[1].pour_to_g',
          ),
          (
            'bad step temperature',
            (Map<String, dynamic> root) {
              _stepAt(_recipeAt(root, 0), 0)['temp_c'] = 'hot';
            },
            r'$.recipes[0].steps[0].temp_c',
          ),
          (
            'last step must reach water_g',
            (Map<String, dynamic> root) {
              _stepAt(_recipeAt(root, 0), 3)['pour_to_g'] = 150;
              _stepAt(_recipeAt(root, 0), 2)['pour_to_g'] = 150;
            },
            r'$.recipes[0].steps',
          ),
          (
            'missing sources',
            (Map<String, dynamic> root) {
              _recipeAt(root, 0)['sources'] = <dynamic>[];
            },
            r'$.recipes[0].sources',
          ),
          (
            'blank source entry',
            (Map<String, dynamic> root) {
              _recipeAt(root, 0)['sources'] = <dynamic>['  '];
            },
            r'$.recipes[0].sources[0]',
          ),
        ];

    for (final (
          String name,
          void Function(Map<String, dynamic>) mutate,
          String path,
        )
        in cases) {
      final Map<String, dynamic> root = _base();
      mutate(root);
      expect(
        () => DripRecipeBook.parse(jsonEncode(root)),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message ($name)',
            contains(path),
          ),
        ),
        reason: name,
      );
    }

    expect(() => DripRecipeBook.parse('not json'), throwsFormatException);
  });

  test('formatting helpers handle whole grams, decimals, clocks and hosts', () {
    expect(formatDripGrams(15), '15');
    expect(formatDripGrams(15.5), '15.5');
    expect(formatDripGrams(250.0), '250');
    expect(formatDripGrams(double.nan), '0');
    expect(formatDripClock(0), '00:00');
    expect(formatDripClock(58), '00:58');
    expect(formatDripClock(130), '02:10');
    expect(formatDripClock(600), '10:00');
    expect(formatDripClock(-5), '00:00');
    expect(dripSourceHost('https://www.coffeenotes.fyi/recipe/x'), 'coffeenotes.fyi');
    expect(dripSourceHost('https://en.wikipedia.org/wiki/World_Brewers_Cup'), 'en.wikipedia.org');
    expect(dripSourceHost('not a url'), 'not a url');
  });

  test('progress follows elapsed time: step, target, temp and countdown', () {
    final DripRecipeBook book = _loadFixture();
    final DripRecipe jaafar = book.byId('jaafar2026')!;

    // Ready at 00:00: step 1 of 4, next step at 00:58.
    DripBrewProgress p = _progress(jaafar, elapsed: 0);
    expect(p.phase, DripBrewPhase.ready);
    expect(p.statusLabel, 'พร้อมเริ่ม');
    expect(p.currentStepIndex, 0);
    expect(p.stepCounterText, 'ขั้น 1/4');
    expect(p.currentStep.action, 'เปิดวาล์ว รินวน');
    expect(p.cumulativeTargetG, 100);
    expect(p.temperatureValueText, '92 °C');
    expect(p.nextStepIndex, 1);
    expect(p.countdownSeconds, 58);
    expect(p.countdownValueText, '00:58');
    expect(p.countdownCaptionText, 'ขั้น 2 · 00:58');
    expect(p.elapsedClockText, '00:00 / 02:10');

    // 59.2 s: the valve is closed (step 2, no own temp -> recipe temp),
    // 0.8 s left rounded up to 1 s until step 3 at 01:00.
    p = _progress(jaafar, elapsed: 59.2, brewing: true);
    expect(p.phase, DripBrewPhase.brewing);
    expect(p.statusLabel, 'กำลังชง');
    expect(p.currentStepIndex, 1);
    expect(p.stepCounterText, 'ขั้น 2/4');
    expect(p.currentStep.action, 'ปิดวาล์ว');
    expect(p.cumulativeTargetG, 100);
    expect(p.temperatureValueText, '92 °C');
    expect(p.nextStepIndex, 2);
    expect(p.countdownSeconds, 1);
    expect(p.countdownValueText, '00:01');
    expect(p.countdownCaptionText, 'ขั้น 3 · 01:00');
    expect(p.elapsedClockText, '00:59 / 02:10');

    // 60 s: step 3 pours to the cumulative 200 g target.
    p = _progress(jaafar, elapsed: 60, brewing: true);
    expect(p.currentStepIndex, 2);
    expect(p.cumulativeTargetG, 200);
    expect(p.nextStepIndex, 3);
    expect(p.countdownSeconds, 60);
    expect(p.countdownCaptionText, 'ขั้น 4 · 02:00');

    // 125 s: last step, 5 s until the recipe finishes.
    p = _progress(jaafar, elapsed: 125, brewing: true);
    expect(p.currentStepIndex, 3);
    expect(p.stepCounterText, 'ขั้น 4/4');
    expect(p.nextStepIndex, isNull);
    expect(p.countdownSeconds, 5);
    expect(p.countdownValueText, '00:05');
    expect(p.countdownCaptionText, 'จบ · 02:10');

    // Completed: shows the finish state and the elapsed time.
    p = _progress(jaafar, elapsed: 130.05, completed: true);
    expect(p.phase, DripBrewPhase.completed);
    expect(p.statusLabel, 'ชงเสร็จแล้ว');
    expect(p.countdownSeconds, 0);
    expect(p.countdownValueText, 'เสร็จสิ้น');
    expect(p.countdownCaptionText, 'ใช้เวลา 02:10');
    expect(p.elapsedClockText, '02:10 / 02:10');
  });

  test('progress handles pause and step-specific temperatures', () {
    final DripRecipeBook book = _loadFixture();

    DripBrewProgress p = _progress(
      book.byId('jaafar2026')!,
      elapsed: 10,
    );
    expect(p.phase, DripBrewPhase.paused);
    expect(p.statusLabel, 'หยุดชั่วคราว');
    expect(p.countdownValueText, '00:48');
    expect(p.countdownCaptionText, 'ขั้น 2 · 00:58');

    // Peng: 96 °C for the bloom/pour steps, 80 °C for the Melodrip step.
    final DripRecipe peng = book.byId('peng2025')!;
    p = _progress(peng, elapsed: 10, brewing: true);
    expect(p.temperatureValueText, '96 °C');
    p = _progress(peng, elapsed: 75, brewing: true);
    expect(p.currentStepIndex, 2);
    expect(p.temperatureValueText, '80 °C');
    expect(p.cumulativeTargetG, 210);
    expect(p.nextStepIndex, isNull);
    expect(p.countdownValueText, '00:30');
    expect(p.countdownCaptionText, 'จบ · 01:45');

    // Winton: 93 °C bloom, then 88 °C for later pours.
    final DripRecipe winton = book.byId('winton2021')!;
    expect(_progress(winton, elapsed: 0).temperatureValueText, '93 °C');
    expect(
      _progress(winton, elapsed: 50, brewing: true).temperatureValueText,
      '88 °C',
    );
  });

  test('without a timer (Real Scale Mode) the plan is shown honestly', () {
    final DripRecipe kasuya = _loadFixture().byId('kasuya2016')!;
    final DripBrewProgress p = _progress(kasuya, elapsed: null);
    expect(p.hasTimer, isFalse);
    expect(p.phase, DripBrewPhase.unavailable);
    expect(p.statusLabel, 'รอเชื่อมต่อตาชั่ง');
    expect(p.currentStepIndex, 0);
    expect(p.currentStep.action, 'ริน 60 g');
    expect(p.cumulativeTargetG, 60);
    expect(p.temperatureValueText, '92 °C');
    expect(p.nextStepIndex, isNull);
    expect(p.countdownSeconds, isNull);
    expect(p.countdownValueText, '—');
    expect(p.countdownCaptionText, 'ยังไม่มีตัวจับเวลา');
    expect(p.elapsedClockText, isNull);
  });

  testWidgets('bundled asset loads through rootBundle', (WidgetTester tester) async {
    final DripRecipeBook? book = await tester.runAsync(
      loadDripRecipeBookFromAsset,
    );
    expect(book, isNotNull);
    expect(book!.recipes, hasLength(6));
    expect(book.byId('winton2021')!.timingEstimated, isTrue);
  });
}
