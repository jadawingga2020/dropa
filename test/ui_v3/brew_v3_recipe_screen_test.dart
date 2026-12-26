import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/recipes/drip_recipe.dart';
import 'package:dropa/ui_v3/brew_v3_appearance.dart';
import 'package:dropa/ui_v3/brew_v3_background_store.dart';
import 'package:dropa/ui_v3/brew_v3_chart.dart';
import 'package:dropa/ui_v3/brew_v3_screen.dart';
import 'package:dropa/ui_v3/brew_v3_state.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_view.dart';

import '../ble/fake_ble_gateway.dart';

/// In-memory persistence boundary: no platform plugin is needed.
class _FakeStore implements BrewBackgroundStore {
  _FakeStore({this.background});

  bool? light;
  BrewBackgroundSelection? background;
  String? pickedPath;

  @override
  Future<bool?> loadLightOn() async => light;

  @override
  Future<void> saveLightOn(bool value) async {
    light = value;
  }

  @override
  Future<BrewBackgroundSelection?> loadBackground() async => background;

  @override
  Future<void> saveBackground(BrewBackgroundSelection selection) async {
    background = selection;
  }

  @override
  Future<BrewBackgroundSelection?> pickAndSaveBackgroundImage() async {
    final String? picked = pickedPath;
    return picked == null ? null : BrewBackgroundSelection.image(picked);
  }
}

DripRecipeBook _fixtureBook() => DripRecipeBook.parse(
  File('assets/recipes/dropa_recipes.json').readAsStringSync(),
);

const Size _phoneSize = Size(430, 1100);

Future<void> _pumpScreen(
  WidgetTester tester, {
  required _FakeStore store,
  DripRecipeBook? book,
  bool demoMode = false,
  FakeBleGateway? bleGateway,
}) async {
  await tester.binding.setSurfaceSize(_phoneSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: BrewV3Screen(
        backgroundStore: store,
        bleGateway: bleGateway ?? FakeBleGateway(),
        recipeBook: book ?? _fixtureBook(),
        demoMode: demoMode,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Fixed-duration pumps instead of `pumpAndSettle` so the Demo timer (which
/// schedules frames every 50 ms while brewing) can never keep it spinning.
Future<void> _settleRoute(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

BrewViewState _state(WidgetTester tester) {
  final BrewV3View view = tester.widget<BrewV3View>(find.byType(BrewV3View));
  return view.liveState?.value ?? view.state;
}

BrewChartData _chart(WidgetTester tester) {
  final BrewV3View view = tester.widget<BrewV3View>(find.byType(BrewV3View));
  return view.chartListenable?.value ?? view.chart;
}

DripBrewProgress? _progress(WidgetTester tester) {
  final BrewV3View view = tester.widget<BrewV3View>(find.byType(BrewV3View));
  return view.recipeProgressListenable?.value ?? view.recipeProgress;
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

List<String?> _tileTexts(WidgetTester tester, String tileKey) {
  return tester
      .widgetList<Text>(
        find.descendant(
          of: find.byKey(Key(tileKey)),
          matching: find.byType(Text),
        ),
      )
      .map((Text t) => t.data)
      .toList();
}

/// Opens "โปรไฟล์ดริป", scrolls to [id], opens its detail and taps
/// "ใช้สูตรนี้". Uses fixed pumps (see [_settleRoute]).
Future<void> _pickRecipe(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(const Key('brew-recipes-button')));
  await tester.pump();
  await _settleRoute(tester);
  expect(find.byKey(const Key('recipe-list')), findsOneWidget);

  final Finder card = find.byKey(Key('recipe-card-$id'));
  await tester.scrollUntilVisible(
    card,
    220,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
  await tester.tap(card);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(find.byKey(const Key('recipe-detail')), findsOneWidget);

  await tester.tap(find.byKey(const Key('recipe-apply-button')));
  await tester.pump();
  await _settleRoute(tester);
  expect(find.byType(BrewV3View), findsOneWidget);
}

void main() {
  testWidgets(
    'Real Scale Mode: choosing Kasuya sets dose 20 g / target 300 g and the '
    '4:6 steps as a plan only (no readings, no timer, Start inert, no BLE)',
    (WidgetTester tester) async {
      final _FakeStore store = _FakeStore();
      final FakeBleGateway ble = FakeBleGateway();
      addTearDown(ble.dispose);
      await _pumpScreen(tester, store: store, bleGateway: ble);

      // Before choosing a recipe: no panel, empty chart, defaults untouched.
      expect(find.byKey(const Key('brew-recipe-panel')), findsNothing);
      expect(_chart(tester).hasData, isFalse);
      expect(_chart(tester).stepTargets, isEmpty);
      expect(_state(tester).targetGrams, isNull);
      expect(_state(tester).doseGrams, isNull);
      expect(find.byKey(const Key('brew-recipes-button')), findsOneWidget);
      expect(find.text('โปรไฟล์ดริป'), findsOneWidget);

      await _pickRecipe(tester, 'kasuya2016');

      final BrewViewState s = _state(tester);
      expect(s.demoMode, isFalse);
      // Recipe plan values applied...
      expect(s.targetGrams, 300);
      expect(s.doseGrams, 20);
      expect(s.targetText, '300');
      // ...while every live measurement stays honest/empty.
      expect(s.weightGrams, isNull);
      expect(s.elapsed, isNull);
      expect(s.flowGramsPerSecond, isNull);
      expect(s.displayText, '--.-');
      expect(s.subtitle, kBrewV3OfflineText);
      expect(s.ratioText, '--');
      expect(s.flowText, '--');
      expect(s.showArc, isFalse);
      expect(s.isBrewing, false);
      expect(s.primaryLabel, 'Start');

      // Chart: recipe plan lines and duration, but no samples.
      final BrewChartData chart = _chart(tester);
      expect(chart.hasData, isFalse);
      expect(chart.samples, isEmpty);
      expect(chart.targetGrams, 300);
      expect(chart.plannedSeconds, 210);
      expect(
        chart.stepTargets.map((BrewChartStepTarget t) => t.atSeconds).toList(),
        <double>[0, 45, 90, 135, 180],
      );
      expect(
        chart.stepTargets.map((BrewChartStepTarget t) => t.grams).toList(),
        <double>[60, 120, 180, 240, 300],
      );
      expect(find.byKey(const Key('brew-chart-step-legend')), findsOneWidget);
      // Panel tile label + chart legend both read "เป้าสะสม".
      // HUD strip, recipe panel and chart legend all show "เป้าสะสม".
      expect(find.text('เป้าสะสม'), findsNWidgets(3));

      // Guidance panel: plan for step 1, no fabricated clock.
      final DripBrewProgress? p = _progress(tester);
      expect(p, isNotNull);
      expect(p!.recipe.id, 'kasuya2016');
      expect(p.phase, DripBrewPhase.unavailable);
      expect(p.hasTimer, isFalse);
      expect(_text(tester, 'brew-recipe-name'), 'Tetsu Kasuya (Japan) 4:6');
      expect(_text(tester, 'brew-recipe-status'), 'รอเชื่อมต่อตาชั่ง');
      expect(_text(tester, 'brew-recipe-step'), 'ขั้น 1/5');
      expect(_text(tester, 'brew-recipe-action'), 'ริน 60 g');
      expect(_text(tester, 'brew-recipe-target'), '60 g');
      expect(_text(tester, 'brew-recipe-temp'), '92 °C');
      expect(_text(tester, 'brew-recipe-countdown'), '—');
      expect(
        _tileTexts(tester, 'brew-recipe-countdown-tile'),
        <String>['ขั้นถัดไป', '—', 'ยังไม่มีตัวจับเวลา'],
      );
      expect(_tileTexts(tester, 'brew-recipe-target-tile')[2], 'รวม 300 g');
      expect(
        _text(tester, 'brew-recipe-sources'),
        'ที่มา: timer.coffee · en.wikipedia.org',
      );
      expect(_text(tester, 'brew-recipe-disclaimer'), _fixtureBook().disclaimerTh);
      expect(find.byKey(const Key('brew-recipe-estimated-badge')), findsNothing);
      expect(find.byKey(const Key('brew-recipe-change')), findsOneWidget);
      expect(find.byKey(const Key('brew-recipe-clear')), findsOneWidget);

      // Start/Reset do nothing in Real mode: no fabricated progress.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.tap(find.byKey(const Key('brew-reset-button')));
      await tester.pump(const Duration(seconds: 2));
      final BrewViewState after = _state(tester);
      expect(after.isBrewing, isFalse);
      expect(after.weightGrams, isNull);
      expect(after.elapsed, isNull);
      expect(_chart(tester).hasData, isFalse);
      expect(_progress(tester)!.phase, DripBrewPhase.unavailable);

      // Nothing in the recipe flow ever talks to the scale.
      expect(ble.calls, isEmpty);
      expect(ble.startScanCalls, 0);
      expect(ble.connectedDevices, isEmpty);
      expect(ble.subscribedCharacteristics, isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Demo brewing with Kasuya: panel shows current step, cumulative target, '
    'temperature and countdown; graph gets step target lines; pause/complete '
    'work honestly',
    (WidgetTester tester) async {
      final _FakeStore store = _FakeStore();
      await _pumpScreen(tester, store: store, demoMode: true);

      // Demo defaults before any recipe: 16 g / 250 g / 3.5 g/s.
      BrewViewState s = _state(tester);
      expect(s.demoMode, isTrue);
      expect(s.doseGrams, 16);
      expect(s.targetGrams, 250);
      expect(find.byKey(const Key('brew-recipe-panel')), findsNothing);
      expect(find.byKey(const Key('brew-chart-step-legend')), findsNothing);

      await _pickRecipe(tester, 'kasuya2016');

      s = _state(tester);
      expect(s.targetGrams, 300);
      expect(s.doseGrams, 20);
      expect(s.weightGrams, 0);
      expect(s.elapsed, Duration.zero);
      expect(s.isBrewing, false);
      expect(s.primaryLabel, 'Start');
      expect(s.subtitle, 'g จาก 300 g · 00:00');
      // Applying a recipe sets target/flow without creating phantom history.
      expect(_chart(tester).hasData, isFalse);
      expect(_chart(tester).stepTargets, hasLength(5));
      expect(_chart(tester).plannedSeconds, 210);

      expect(_text(tester, 'brew-recipe-status'), 'พร้อมเริ่ม');
      expect(_text(tester, 'brew-recipe-step'), 'ขั้น 1/5');
      expect(_text(tester, 'brew-recipe-target'), '60 g');
      expect(_text(tester, 'brew-recipe-temp'), '92 °C');
      expect(_text(tester, 'brew-recipe-countdown'), '00:45');
      expect(
        _tileTexts(tester, 'brew-recipe-countdown-tile'),
        <String>['ขั้นถัดไป', '00:45', 'ขั้น 2 · 00:45'],
      );
      expect(_text(tester, 'brew-recipe-clock'), '00:00 / 03:30');

      // Start: the Demo simulation pours at 300 g / 210 s = 1.4286 g/s.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      s = _state(tester);
      expect(s.isBrewing, isTrue);
      expect(s.primaryLabel, 'Stop');
      expect(s.flowGramsPerSecond, closeTo(300 / 210, 1e-9));
      expect(s.flowText, '1.4');
      expect(_text(tester, 'brew-recipe-status'), 'กำลังชง');

      await tester.pump(const Duration(seconds: 10));
      s = _state(tester);
      expect(s.elapsed, const Duration(seconds: 10));
      expect(s.weightGrams, closeTo(10 * 300 / 210, 1e-6));
      expect(s.subtitle, 'g จาก 300 g · 00:10');
      expect(s.ratioText, '1:0.7');
      expect(s.showArc, isTrue);
      expect(s.isPouring, isTrue);

      BrewChartData chart = _chart(tester);
      expect(chart.hasData, isTrue);
      expect(chart.targetGrams, 300);
      expect(chart.stepTargets, hasLength(5));
      expect(chart.plannedSeconds, 210);
      expect(chart.samples.first.elapsed, Duration.zero);
      expect(chart.samples.last.elapsed, const Duration(seconds: 10));
      expect(chart.samples.last.weightGrams, closeTo(10 * 300 / 210, 1e-6));
      expect(chart.samples.last.flowGramsPerSecond, closeTo(300 / 210, 1e-9));
      expect(find.byKey(const Key('brew-chart-step-legend')), findsOneWidget);

      // Still step 1: next step (step 2 at 00:45) is 35 s away.
      expect(_text(tester, 'brew-recipe-step'), 'ขั้น 1/5');
      expect(_text(tester, 'brew-recipe-target'), '60 g');
      expect(_text(tester, 'brew-recipe-countdown'), '00:35');
      expect(
        _tileTexts(tester, 'brew-recipe-countdown-tile')[2],
        'ขั้น 2 · 00:45',
      );
      expect(_text(tester, 'brew-recipe-clock'), '00:10 / 03:30');

      // At 00:46 the second pour step is active: cumulative target 120 g,
      // next step at 01:30 -> 44 s left.
      await tester.pump(const Duration(seconds: 36));
      s = _state(tester);
      expect(s.elapsed, const Duration(seconds: 46));
      expect(s.weightGrams, closeTo(46 * 300 / 210, 1e-3));
      expect(_text(tester, 'brew-recipe-step'), 'ขั้น 2/5');
      expect(_text(tester, 'brew-recipe-action'), 'ริน 60 g');
      expect(_text(tester, 'brew-recipe-target'), '120 g');
      expect(
        _tileTexts(tester, 'brew-recipe-target-tile')[2],
        'รวม 300 g',
      );
      expect(_text(tester, 'brew-recipe-temp'), '92 °C');
      expect(_text(tester, 'brew-recipe-countdown'), '00:44');
      expect(
        _tileTexts(tester, 'brew-recipe-countdown-tile')[2],
        'ขั้น 3 · 01:30',
      );
      expect(_text(tester, 'brew-recipe-clock'), '00:46 / 03:30');

      // Stop pauses: values and countdown freeze, status says paused.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      s = _state(tester);
      final double pausedWeight = s.weightGrams!;
      expect(s.isBrewing, isFalse);
      expect(s.primaryLabel, 'Start');
      expect(_text(tester, 'brew-recipe-status'), 'หยุดชั่วคราว');
      expect(_text(tester, 'brew-recipe-countdown'), '00:44');
      await tester.pump(const Duration(seconds: 5));
      s = _state(tester);
      expect(s.elapsed, const Duration(seconds: 46));
      expect(s.weightGrams, pausedWeight);
      expect(_text(tester, 'brew-recipe-countdown'), '00:44');

      // Resume and run to the last pour step (starts at 03:00).
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 139));
      s = _state(tester);
      expect(s.elapsed, const Duration(seconds: 185));
      expect(s.weightGrams, closeTo(185 * 300 / 210, 0.05));
      expect(_text(tester, 'brew-recipe-status'), 'กำลังชง');
      expect(_text(tester, 'brew-recipe-step'), 'ขั้น 5/5');
      expect(_text(tester, 'brew-recipe-target'), '300 g');
      expect(_text(tester, 'brew-recipe-countdown'), '00:25');
      expect(
        _tileTexts(tester, 'brew-recipe-countdown-tile')[2],
        'จบ · 03:30',
      );
      expect(_text(tester, 'brew-recipe-clock'), '03:05 / 03:30');

      // Let the simulated pour finish (target 300 g at 03:30).
      await tester.pump(const Duration(seconds: 26));
      s = _state(tester);
      expect(s.isBrewing, isFalse);
      expect(s.primaryLabel, 'Start');
      expect(s.weightGrams, 300);
      expect(s.targetGrams, 300);
      expect(s.flowGramsPerSecond, 0.0);
      expect(s.flowText, '0.0');
      expect(_text(tester, 'brew-recipe-status'), 'ชงเสร็จแล้ว');
      expect(_text(tester, 'brew-recipe-step'), 'ขั้น 5/5');
      expect(_text(tester, 'brew-recipe-countdown'), 'เสร็จสิ้น');
      expect(
        _tileTexts(tester, 'brew-recipe-countdown-tile')[2],
        'ใช้เวลา 03:30',
      );
      chart = _chart(tester);
      expect(chart.hasData, isTrue);
      expect(chart.samples.last.weightGrams, 300);
      expect(chart.samples.last.flowGramsPerSecond, 0.0);
      expect(chart.stepTargets, hasLength(5));

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Estimated recipe (Medina) shows the "เวลาโดยประมาณ" badge, sources and '
    'disclaimer while brewing; clearing the recipe restores Demo defaults',
    (WidgetTester tester) async {
      final _FakeStore store = _FakeStore();
      await _pumpScreen(tester, store: store, demoMode: true);
      await _pickRecipe(tester, 'medina2023');

      BrewViewState s = _state(tester);
      expect(s.targetGrams, 250);
      expect(s.doseGrams, 15.5);
      expect(s.weightGrams, 0);
      expect(s.elapsed, Duration.zero);
      expect(_chart(tester).hasData, isFalse);
      expect(
        _chart(tester).stepTargets.map((BrewChartStepTarget t) => t.atSeconds),
        <double>[0, 30, 60, 90, 120],
      );
      expect(
        _chart(tester).stepTargets.map((BrewChartStepTarget t) => t.grams),
        <double>[50, 100, 150, 200, 250],
      );
      expect(_chart(tester).plannedSeconds, 170);

      // Badge, attribution and disclaimer are visible with the active recipe.
      expect(
        find.byKey(const Key('brew-recipe-estimated-badge')),
        findsOneWidget,
      );
      expect(find.text('เวลาโดยประมาณ'), findsOneWidget);
      expect(_text(tester, 'brew-recipe-name'), 'Carlos Medina (Chile)');
      expect(_text(tester, 'brew-recipe-target'), '50 g');
      expect(_text(tester, 'brew-recipe-temp'), '91 °C');
      expect(_text(tester, 'brew-recipe-countdown'), '00:30');
      expect(
        _tileTexts(tester, 'brew-recipe-countdown-tile')[2],
        'ขั้น 2 · 00:30',
      );
      expect(
        _text(tester, 'brew-recipe-sources'),
        'ที่มา: en.wikipedia.org · slowpoursupply.co',
      );
      expect(_text(tester, 'brew-recipe-disclaimer'), _fixtureBook().disclaimerTh);

      // Brew for 31 s: second step (at 00:30), cumulative target 100 g,
      // next step at 01:00 -> 29 s left.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      s = _state(tester);
      expect(s.flowGramsPerSecond, closeTo(250 / 170, 1e-9));
      expect(s.flowText, '1.5');
      await tester.pump(const Duration(seconds: 31));
      s = _state(tester);
      expect(s.weightGrams, closeTo(31 * 250 / 170, 1e-3));
      expect(_text(tester, 'brew-recipe-status'), 'กำลังชง');
      expect(_text(tester, 'brew-recipe-step'), 'ขั้น 2/5');
      expect(_text(tester, 'brew-recipe-target'), '100 g');
      expect(_text(tester, 'brew-recipe-countdown'), '00:29');
      expect(
        _tileTexts(tester, 'brew-recipe-countdown-tile')[2],
        'ขั้น 3 · 01:00',
      );
      expect(_text(tester, 'brew-recipe-clock'), '00:31 / 02:50');

      // Clear the recipe: panel disappears, Demo defaults are restored and
      // no simulated sample stays in the chart.
      await tester.tap(find.byKey(const Key('brew-recipe-clear')));
      await tester.pump();
      expect(find.byKey(const Key('brew-recipe-panel')), findsNothing);
      expect(_progress(tester), isNull);
      s = _state(tester);
      expect(s.targetGrams, 250);
      expect(s.doseGrams, 16);
      expect(s.weightGrams, 0);
      expect(s.elapsed, Duration.zero);
      expect(s.isBrewing, false);
      expect(s.primaryLabel, 'Start');
      final BrewChartData cleared = _chart(tester);
      expect(cleared.hasData, isFalse);
      expect(cleared.targetGrams, 250);
      expect(cleared.stepTargets, isEmpty);
      expect(cleared.plannedSeconds, isNull);
      expect(find.byKey(const Key('brew-chart-step-legend')), findsNothing);

      // Demo is back to its unchanged default flow of 3.5 g/s.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      s = _state(tester);
      expect(s.flowGramsPerSecond, 3.5);
      expect(s.weightGrams, closeTo(3.5, 1e-6));
      expect(s.flowText, '3.5');
      expect(_chart(tester).hasData, isTrue);
      expect(_chart(tester).stepTargets, isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Switching Demo/Real with a recipe selected: plan and target lines stay, '
    'live values never leak into Real mode',
    (WidgetTester tester) async {
      final _FakeStore store = _FakeStore();
      await _pumpScreen(tester, store: store);
      await _pickRecipe(tester, 'winton2021');

      BrewViewState s = _state(tester);
      expect(s.demoMode, isFalse);
      expect(s.targetGrams, 300);
      expect(s.doseGrams, 20);
      expect(s.weightGrams, isNull);
      expect(_chart(tester).hasData, isFalse);
      expect(_chart(tester).stepTargets, hasLength(5));
      expect(_chart(tester).plannedSeconds, 210);
      expect(find.text('เวลาโดยประมาณ'), findsOneWidget);
      expect(_text(tester, 'brew-recipe-sources'),
          'ที่มา: honestcoffeeguide.com · en.wikipedia.org');

      // Real -> Demo is only available programmatically for tests (DEMO button
      // was removed from the main screen).
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpScreen(tester, store: _FakeStore(), demoMode: true);
      await _pickRecipe(tester, 'winton2021');
      s = _state(tester);
      expect(s.demoMode, isTrue);
      expect(s.targetGrams, 300);
      expect(s.doseGrams, 20);
      expect(s.weightGrams, 0);
      expect(s.elapsed, Duration.zero);
      expect(_chart(tester).hasData, isFalse);
      expect(_text(tester, 'brew-recipe-status'), 'พร้อมเริ่ม');
      expect(_text(tester, 'brew-recipe-step'), 'ขั้น 1/5');
      expect(_text(tester, 'brew-recipe-target'), '60 g');
      expect(_text(tester, 'brew-recipe-temp'), '93 °C');
      expect(_text(tester, 'brew-recipe-countdown'), '00:40');
      expect(
        _tileTexts(tester, 'brew-recipe-countdown-tile')[2],
        'ขั้น 2 · 00:40',
      );

      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      s = _state(tester);
      expect(s.weightGrams, closeTo(5 * 300 / 210, 1e-3));
      expect(_chart(tester).hasData, isTrue);

      // Demo -> Real (fresh Real mount): no simulated readings leak.
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpScreen(tester, store: _FakeStore(), demoMode: false);
      await _pickRecipe(tester, 'winton2021');
      s = _state(tester);
      expect(s.demoMode, isFalse);
      expect(s.weightGrams, isNull);
      expect(s.elapsed, isNull);
      expect(s.flowGramsPerSecond, isNull);
      expect(s.targetGrams, 300);
      expect(s.doseGrams, 20);
      expect(s.primaryLabel, 'Start');
      expect(s.subtitle, kBrewV3OfflineText);
      final BrewChartData realChart = _chart(tester);
      expect(realChart.hasData, isFalse);
      expect(realChart.samples, isEmpty);
      expect(realChart.targetGrams, 300);
      expect(realChart.stepTargets, hasLength(5));
      expect(realChart.plannedSeconds, 210);
      expect(find.byKey(const Key('brew-chart-step-legend')), findsOneWidget);
      expect(_text(tester, 'brew-recipe-status'), 'รอเชื่อมต่อตาชั่ง');
      expect(_text(tester, 'brew-recipe-countdown'), '—');
      expect(
        _tileTexts(tester, 'brew-recipe-countdown-tile')[2],
        'ยังไม่มีตัวจับเวลา',
      );
      await tester.pump(const Duration(seconds: 2));
      expect(_state(tester).weightGrams, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Choosing another recipe mid-brew resets Demo progress and the chart; '
    'backing out of the page keeps the current recipe',
    (WidgetTester tester) async {
      final _FakeStore store = _FakeStore();
      await _pumpScreen(tester, store: store, demoMode: true);
      await _pickRecipe(tester, 'kasuya2016');

      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 12));
      BrewViewState s = _state(tester);
      expect(s.isBrewing, isTrue);
      expect(s.weightGrams, closeTo(12 * 300 / 210, 1e-3));
      expect(_chart(tester).hasData, isTrue);

      // Pick a different recipe while the demo brew runs.
      await _pickRecipe(tester, 'jaafar2026');
      s = _state(tester);
      expect(s.isBrewing, false);
      expect(s.weightGrams, 0);
      expect(s.elapsed, Duration.zero);
      expect(s.targetGrams, 200);
      expect(s.doseGrams, 15);
      expect(s.primaryLabel, 'Start');
      expect(s.flowGramsPerSecond, 0.0);
      final BrewChartData chart = _chart(tester);
      expect(chart.hasData, isFalse);
      expect(chart.targetGrams, 200);
      expect(chart.plannedSeconds, 130);
      expect(
        chart.stepTargets.map((BrewChartStepTarget t) => t.atSeconds),
        <double>[0, 58, 60, 120],
      );
      expect(
        chart.stepTargets.map((BrewChartStepTarget t) => t.grams),
        <double>[100, 100, 200, 200],
      );
      expect(_text(tester, 'brew-recipe-name'), 'Nas Jaafar (Malaysia)');
      expect(_text(tester, 'brew-recipe-status'), 'พร้อมเริ่ม');
      expect(_text(tester, 'brew-recipe-step'), 'ขั้น 1/4');
      expect(_text(tester, 'brew-recipe-action'), 'เปิดวาล์ว รินวน');
      expect(_text(tester, 'brew-recipe-target'), '100 g');
      expect(_text(tester, 'brew-recipe-countdown'), '00:58');
      expect(find.byKey(const Key('brew-recipe-estimated-badge')), findsNothing);

      // New Demo flow = 200 g / 130 s.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      expect(_state(tester).flowGramsPerSecond, closeTo(200 / 130, 1e-9));
      await tester.pump(const Duration(milliseconds: 500));

      // Open the page and back out: the active recipe and brew are unchanged.
      await tester.tap(find.byKey(const Key('brew-recipes-button')));
      await tester.pump();
      await _settleRoute(tester);
      expect(find.byKey(const Key('recipe-list')), findsOneWidget);
      // The active recipe is marked "ใช้อยู่" in the list.
      expect(
        find.byKey(const Key('recipe-selected-chip-jaafar2026')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('recipe-back-button')));
      await tester.pump();
      await _settleRoute(tester);
      expect(find.byType(BrewV3View), findsOneWidget);
      s = _state(tester);
      expect(s.targetGrams, 200);
      expect(s.doseGrams, 15);
      expect(s.isBrewing, isTrue);
      expect(_text(tester, 'brew-recipe-name'), 'Nas Jaafar (Malaysia)');

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('active recipe panel follows the light theme palette', (
    WidgetTester tester,
  ) async {
    final _FakeStore store = _FakeStore(
      background: const BrewBackgroundSelection.theme(4),
    );
    await _pumpScreen(tester, store: store, demoMode: true);
    await _pickRecipe(tester, 'medina2023');

    final Container panel = tester.widget<Container>(
      find.byKey(const Key('brew-recipe-panel')),
    );
    final BoxDecoration decoration = panel.decoration! as BoxDecoration;
    expect(decoration.color, BrewV3Appearance.light.chartCard);
    expect(decoration.border!.top.color, BrewV3Appearance.light.chartBorder);

    final Text name = tester.widget<Text>(
      find.byKey(const Key('brew-recipe-name')),
    );
    expect(name.style!.color, kBrewV3LightTextColor);
    final Text target = tester.widget<Text>(
      find.byKey(const Key('brew-recipe-target')),
    );
    expect(target.style!.color, kBrewV3LightTextColor);
    final Text disclaimer = tester.widget<Text>(
      find.byKey(const Key('brew-recipe-disclaimer')),
    );
    expect(disclaimer.style!.color, kBrewV3LightTextColor);

    final BrewChartPainter painter = tester
        .widget<CustomPaint>(find.byKey(const Key('brew-chart-canvas')))
        .painter! as BrewChartPainter;
    expect(painter.appearance.isLight, isTrue);
    expect(painter.appearance.textLabel, kBrewV3LightTextColor);
    expect(painter.data.stepTargets, hasLength(5));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
