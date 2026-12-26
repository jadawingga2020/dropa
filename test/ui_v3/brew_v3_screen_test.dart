import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/brew/scale_mode.dart';
import 'package:dropa/main.dart';
import 'package:dropa/ui_v3/brew_v3_appearance.dart';
import 'package:dropa/ui_v3/brew_v3_background_store.dart';
import 'package:dropa/ui_v3/brew_v3_chart.dart';
import 'package:dropa/ui_v3/brew_v3_painters.dart';
import 'package:dropa/ui_v3/brew_v3_screen.dart';
import 'package:dropa/ui_v3/brew_v3_state.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_tokens.dart';
import 'package:dropa/ui_v3/brew_v3_view.dart';

/// In-memory fake for the persistence boundary. No platform plugin is needed.
class FakeBrewBackgroundStore implements BrewBackgroundStore {
  FakeBrewBackgroundStore({this.light, this.background, this.pickedPath});

  bool? light;
  BrewBackgroundSelection? background;
  String? pickedPath;

  final List<bool> savedLight = <bool>[];
  final List<BrewBackgroundSelection> savedBackgrounds =
      <BrewBackgroundSelection>[];
  int pickCalls = 0;

  @override
  Future<bool?> loadLightOn() async => light;

  @override
  Future<void> saveLightOn(bool value) async {
    light = value;
    savedLight.add(value);
  }

  @override
  Future<BrewBackgroundSelection?> loadBackground() async => background;

  @override
  Future<void> saveBackground(BrewBackgroundSelection selection) async {
    background = selection;
    savedBackgrounds.add(selection);
  }

  @override
  Future<BrewBackgroundSelection?> pickAndSaveBackgroundImage() async {
    pickCalls++;
    final String? picked = pickedPath;
    if (picked == null) {
      return null;
    }
    final BrewBackgroundSelection selection = BrewBackgroundSelection.image(
      picked,
    );
    background = selection;
    return selection;
  }
}

Future<void> _pumpScreen(
  WidgetTester tester,
  FakeBrewBackgroundStore store, {
  bool demoMode = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: BrewV3Screen(backgroundStore: store, demoMode: demoMode),
    ),
  );
  // Two pumps so the async load in initState can complete.
  await tester.pump();
  await tester.pump();
}

BrewViewState _state(WidgetTester tester) {
  final BrewV3View view = tester.widget<BrewV3View>(find.byType(BrewV3View));
  return view.liveState?.value ?? view.state;
}

BackgroundLightPainter _lightPainter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(find.byKey(const Key('brew-light-layer')))
            .painter!
        as BackgroundLightPainter;

LampPainter _lampPainter(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byKey(const Key('brew-lamp-layer'))).painter!
        as LampPainter;

BrewV3Appearance _gaugeAppearance(WidgetTester tester) =>
    (tester.widget<CustomPaint>(find.byKey(const Key('brew-gauge-layer'))).painter!
            as GaugePainter)
        .appearance;

BrewV3Appearance _deviceAppearance(WidgetTester tester) =>
    (tester.widget<CustomPaint>(find.byKey(const Key('brew-device-layer'))).painter!
            as DevicePainter)
        .appearance;

BrewChartPainter _chartPainter(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byKey(const Key('brew-chart-canvas'))).painter!
        as BrewChartPainter;

BrewBackgroundPainter _backgroundPainter(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byKey(const Key('brew-theme-background'))).painter!
        as BrewBackgroundPainter;

Future<void> _setPhoneSurface(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(430, 760));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

/// Holds the Brew background for 650 ms (past the 600 ms threshold), lifts
/// and settles the bottom sheet animation.
Future<void> _longPressBackground(WidgetTester tester) async {
  final Offset center = tester.getCenter(
    find.byKey(const Key('brew-scene')),
  );
  final TestGesture hold = await tester.startGesture(center);
  await tester.pump(const Duration(milliseconds: 650));
  await hold.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('DropaApp boots into Real Scale Mode offline', (
    WidgetTester tester,
  ) async {
    await _setPhoneSurface(tester);
    // No plugin mocks here on purpose: the default device store must degrade
    // to defaults instead of crashing when preferences are unavailable.
    await tester.pumpWidget(const DropaApp(initialScaleMode: ScaleMode.bluetooth));
    await tester.pump();
    await tester.pump();

    final BrewViewState state = _state(tester);
    expect(state.demoMode, isFalse);
    expect(state.weightGrams, isNull);
    expect(state.subtitle, kBrewV3OfflineText);
    expect(find.text('ไม่เชื่อมต่อ'), findsOneWidget);
    expect(find.byKey(const Key('brew-connect-button')), findsOneWidget);
    expect(find.text('REAL · OFFLINE'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Real Scale Mode is the default, honest and stays empty', (
    WidgetTester tester,
  ) async {
    await _setPhoneSurface(tester);
    final FakeBrewBackgroundStore store = FakeBrewBackgroundStore();
    await _pumpScreen(tester, store);

    BrewViewState s = _state(tester);
    expect(s.demoMode, isFalse);
    expect(s.weightGrams, isNull);
    expect(s.elapsed, isNull);
    expect(s.flowGramsPerSecond, isNull);
    expect(s.targetGrams, isNull);
    expect(s.doseGrams, isNull);
    expect(s.weightText, '0.0');
    expect(s.displayText, '--.-');
    expect(s.subtitle, 'รอเชื่อมต่อตาชั่ง');
    expect(s.ratioText, '--');
    expect(s.flowText, '--');
    expect(s.showArc, isFalse);
    expect(s.isBrewing, isFalse);
    expect(find.text('ไม่เชื่อมต่อ'), findsOneWidget);
    expect(find.text('REAL · OFFLINE'), findsNothing);
    // DEMO button is removed from the main screen in all modes.
    expect(find.text('DEMO'), findsNothing);
    expect(find.byKey(const Key('brew-mode-chip')), findsNothing);
    expect(find.byKey(const Key('brew-mode-chevron')), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);
    // The old "พื้นดำ" button is replaced by the "สตูดิโอดำ" theme.
    expect(find.text('พื้นดำ'), findsNothing);
    expect(find.byKey(const Key('brew-clear-background-button')), findsNothing);
    expect(find.byKey(const Key('brew-background-image')), findsNothing);
    expect(find.byKey(const Key('brew-background-shade')), findsNothing);
    // Default background is the painted "สตูดิโอดำ" theme.
    expect(
      tester.widget<BrewV3View>(find.byType(BrewV3View)).background,
      BrewBackgroundSelection.studioBlack,
    );
    expect(find.byKey(const Key('brew-theme-background')), findsOneWidget);

    // Start / Reset cannot fabricate readings in Real Scale Mode, and the
    // graph stays empty (no demo history may leak).
    final BrewV3View realView = tester.widget<BrewV3View>(
      find.byType(BrewV3View),
    );
    expect(realView.chart.hasData, isFalse);
    expect(find.text('ยังไม่มีข้อมูลการชง'), findsOneWidget);
    await tester.tap(find.byKey(const Key('brew-primary-button')));
    await tester.tap(find.byKey(const Key('brew-reset-button')));
    await tester.pump(const Duration(seconds: 2));
    s = _state(tester);
    expect(s.demoMode, isFalse);
    expect(s.weightGrams, isNull);
    expect(s.primaryLabel, 'Start');
    expect(s.isBrewing, isFalse);
    expect(
      tester.widget<BrewV3View>(find.byType(BrewV3View)).chart.hasData,
      isFalse,
    );
  });

  testWidgets('Demo Mode is labelled, simulated and never leaks into Real mode', (
    WidgetTester tester,
  ) async {
    await _setPhoneSurface(tester);
    final FakeBrewBackgroundStore store = FakeBrewBackgroundStore();
    await _pumpScreen(tester, store, demoMode: true);

    BrewViewState s = _state(tester);
    expect(s.demoMode, isTrue);
    expect(find.text('DEMO'), findsNothing);
    expect(find.text('REAL · OFFLINE'), findsNothing);
    expect(s.weightGrams, 0.0);
    expect(s.targetGrams, 250.0);
    expect(s.doseGrams, 16.0);
    expect(s.subtitle, 'g จาก 250 g · 00:00');
    expect(s.ratioText, '1:0.0');
    expect(s.flowText, '0.0');
    expect(s.displayText, '0.0');
    expect(s.primaryLabel, 'Start');
    expect(s.showArc, isFalse);
    // No demo history exists until the user presses Start.
    expect(
      tester.widget<BrewV3View>(find.byType(BrewV3View)).chart.hasData,
      isFalse,
    );
    expect(find.text('กด Start เพื่อเริ่มบันทึกกราฟ'), findsOneWidget);

    // Start begins the unchanged DemoBrewController (3.5 g/s, 50 ms ticks);
    // while brewing the primary button shows Stop.
    await tester.tap(find.byKey(const Key('brew-primary-button')));
    await tester.pump();
    s = _state(tester);
    expect(s.isBrewing, isTrue);
    expect(s.primaryLabel, 'Stop');
    expect(find.text('Stop'), findsOneWidget);
    expect(s.flowText, '3.5');

    await tester.pump(const Duration(seconds: 2));
    s = _state(tester);
    expect(s.weightGrams, closeTo(7.0, 1e-6));
    expect(s.elapsed, const Duration(seconds: 2));
    expect(s.weightText, '7.0');
    expect(s.displayText, '7.0');
    expect(s.subtitle, 'g จาก 250 g · 00:02');
    expect(s.ratioText, '1:0.4');
    expect(s.showArc, isTrue);
    expect(s.isPouring, isTrue);

    // Stop holds the values and sets the flow readout to 0.0 (as in the
    // reference's `(on?3.5:0).toFixed(1)`).
    await tester.tap(find.byKey(const Key('brew-primary-button')));
    await tester.pump();
    s = _state(tester);
    expect(s.isBrewing, isFalse);
    expect(s.primaryLabel, 'Start');
    expect(find.text('Start'), findsOneWidget);
    expect(s.flowText, '0.0');
    expect(s.isPouring, isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(_state(tester).weightGrams, closeTo(7.0, 1e-6));

    // Reset returns to zero.
    await tester.tap(find.byKey(const Key('brew-reset-button')));
    await tester.pump();
    s = _state(tester);
    expect(s.weightGrams, 0.0);
    expect(s.elapsed, Duration.zero);
    expect(s.subtitle, 'g จาก 250 g · 00:00');

    // Start again, then switch back to Real: no simulated value may leak.
    await tester.tap(find.byKey(const Key('brew-primary-button')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_state(tester).weightGrams, greaterThan(0));

    // Remounting in Real Scale Mode: no simulated value may leak.
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpScreen(tester, store, demoMode: false);
    s = _state(tester);
    expect(s.demoMode, isFalse);
    expect(s.weightGrams, isNull);
    expect(s.elapsed, isNull);
    expect(s.flowGramsPerSecond, isNull);
    expect(s.primaryLabel, 'Start');
    expect(s.subtitle, 'รอเชื่อมต่อตาชั่ง');
    expect(find.text('ไม่เชื่อมต่อ'), findsOneWidget);
    expect(find.byKey(const Key('brew-connect-button')), findsOneWidget);
    expect(find.text('DEMO'), findsNothing);
    // The demo history is not shown in Real Scale Mode.
    final BrewV3View realView = tester.widget<BrewV3View>(
      find.byType(BrewV3View),
    );
    expect((realView.chartListenable?.value ?? realView.chart).hasData, isFalse);
    expect(find.text('ยังไม่มีข้อมูลการชง'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(_state(tester).weightGrams, isNull);

    // Dispose so no demo timer or ticker survives the test.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Demo graph records weight and flow, lets the user tap to inspect past '
    'values, and clears on reset',
    (WidgetTester tester) async {
      await _setPhoneSurface(tester);
      final FakeBrewBackgroundStore store = FakeBrewBackgroundStore();
      await _pumpScreen(tester, store, demoMode: true);
      expect(find.text('กด Start เพื่อเริ่มบันทึกกราฟ'), findsOneWidget);

      // Start and let the demo controller run for 2 seconds.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      final BrewV3View chartView = tester.widget<BrewV3View>(
        find.byType(BrewV3View),
      );
      BrewChartData chart =
          chartView.chartListenable?.value ?? chartView.chart;
      expect(chart.hasData, isTrue);
      expect(chart.targetGrams, 250.0);
      expect(chart.samples.first.elapsed, Duration.zero);
      expect(chart.samples.first.weightGrams, 0.0);
      expect(chart.samples.first.flowGramsPerSecond, 3.5);
      expect(chart.samples.last.elapsed, const Duration(seconds: 2));
      expect(chart.samples.last.weightGrams, closeTo(7.0, 1e-6));
      expect(chart.samples.last.flowGramsPerSecond, 3.5);
      // One sample every 250 ms including t = 0: 0, .25, ..., 2.0 s = 9 points.
      expect(chart.samples.length, 9);
      for (int i = 1; i < chart.samples.length; i++) {
        expect(
          chart.samples[i].elapsed - chart.samples[i - 1].elapsed,
          greaterThanOrEqualTo(kBrewV3ChartSampleInterval),
        );
      }
      expect(find.text('แตะกราฟเพื่อดูค่าย้อนหลัง'), findsOneWidget);

      // Stop records an explicit flow = 0 point at the same moment.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      chart = chartView.chartListenable?.value ?? chartView.chart;
      expect(chart.samples.length, 10);
      expect(chart.samples.last.elapsed, const Duration(seconds: 2));
      expect(chart.samples.last.weightGrams, closeTo(7.0, 1e-6));
      expect(chart.samples.last.flowGramsPerSecond, 0.0);

      // Bring the graph on screen and tap its left edge: the readout shows the
      // first recorded value (00:00, 0.0 g, 3.5 g/s).
      final Finder plot = find.byKey(const Key('brew-chart-plot'));
      await tester.ensureVisible(plot);
      await tester.pumpAndSettle();
      final Rect plotRect = tester.getRect(plot);
      await tester.tapAt(
        Offset(
          plotRect.left + BrewChartGeometry.leftPad + 0.5,
          plotRect.center.dy,
        ),
      );
      await tester.pump();
      expect(
        find.text('ที่ 00:00 · น้ำหนัก 0.0 g · flow 3.5 g/s'),
        findsOneWidget,
      );

      // Tap near the right edge: nearest sample is the latest (stopped) one.
      await tester.tapAt(
        Offset(plotRect.right - BrewChartGeometry.rightPad - 0.5, plotRect.center.dy),
      );
      await tester.pump();
      expect(
        find.text('ที่ 00:02 · น้ำหนัก 7.0 g · flow 0.0 g/s'),
        findsOneWidget,
      );

      // Reset clears the history and the readout returns to the start hint.
      await tester.ensureVisible(find.byKey(const Key('brew-reset-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('brew-reset-button')));
      await tester.pump();
      chart = chartView.chartListenable?.value ?? chartView.chart;
      expect(chart.hasData, isFalse);
      expect(find.text('กด Start เพื่อเริ่มบันทึกกราฟ'), findsOneWidget);
      expect(find.textContaining('ที่ '), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Small screens scroll instead of squeezing the device scene', (
    WidgetTester tester,
  ) async {
    // Short viewport: the scene keeps its 360:450 aspect from the width
    // (430 x 537.5) and the page scrolls; the device is never shrunk to fit.
    await tester.binding.setSurfaceSize(const Size(430, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final FakeBrewBackgroundStore store = FakeBrewBackgroundStore();
    await _pumpScreen(tester, store);

    final Size scene = tester.getSize(find.byKey(const Key('brew-scene')));
    expect(scene.width, 430.0);
    expect(scene.height, closeTo(430.0 * 450.0 / 360.0, 1e-6));
    expect(scene.height, greaterThan(400.0));

    final Finder scrollView = find.byKey(const Key('brew-scroll-view'));
    final ScrollableState scrollable = tester.state<ScrollableState>(
      find.descendant(of: scrollView, matching: find.byType(Scrollable)).first,
    );
    expect(scrollable.position.pixels, 0.0);
    expect(scrollable.position.maxScrollExtent, greaterThan(0));

    // Dragging up scrolls the page down to the graph.
    await tester.drag(scrollView, const Offset(0, -180));
    await tester.pump();
    expect(scrollable.position.pixels, greaterThan(0));

    // The graph card below the fold is reachable by scrolling.
    await tester.ensureVisible(find.byKey(const Key('brew-chart-card')));
    await tester.pumpAndSettle();
    final Rect chartRect = tester.getRect(
      find.byKey(const Key('brew-chart-card')),
    );
    expect(chartRect.top, greaterThanOrEqualTo(0));
    expect(chartRect.bottom, lessThanOrEqualTo(400.0 + 0.5));

    // Narrower phone: the scene scales only with width, never with height.
    await tester.binding.setSurfaceSize(const Size(320, 480));
    await tester.pump();
    final Size narrowScene = tester.getSize(
      find.byKey(const Key('brew-scene')),
    );
    expect(narrowScene.width, 320.0);
    expect(narrowScene.height, closeTo(320.0 * 450.0 / 360.0, 1e-6));
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
  });

  testWidgets('Lamp toggles light and bulb, persists, and has a >= 48dp target', (
    WidgetTester tester,
  ) async {
    await _setPhoneSurface(tester);
    final FakeBrewBackgroundStore store = FakeBrewBackgroundStore();
    await _pumpScreen(tester, store);

    expect(_state(tester).lightOn, isTrue);
    final Size hit = tester.getSize(find.byKey(const Key('brew-lamp-hotspot')));
    expect(hit.width, greaterThanOrEqualTo(48.0));
    expect(hit.height, greaterThanOrEqualTo(48.0));
    expect(_lightPainter(tester).lightOn, isTrue);
    expect(_lampPainter(tester).lightOn, isTrue);

    await tester.tap(find.byKey(const Key('brew-lamp-hotspot')));
    await tester.pump();
    expect(_state(tester).lightOn, isFalse);
    expect(store.savedLight, <bool>[false]);
    expect(_lightPainter(tester).lightOn, isFalse);
    expect(_lampPainter(tester).lightOn, isFalse);

    await tester.tap(find.byKey(const Key('brew-lamp-hotspot')));
    await tester.pump();
    expect(_state(tester).lightOn, isTrue);
    expect(store.savedLight, <bool>[false, true]);

    // A fresh screen restores the saved (off) lamp state.
    await tester.tap(find.byKey(const Key('brew-lamp-hotspot')));
    await tester.pump();
    expect(store.light, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpScreen(tester, store);
    expect(_state(tester).lightOn, isFalse);
    expect(_lightPainter(tester).lightOn, isFalse);
    expect(_lampPainter(tester).lightOn, isFalse);
  });

  testWidgets(
    'Long-press background 600 ms opens the theme sheet; 12 px movement '
    'cancels; 5x2 grid, selected orange frame and close button',
    (WidgetTester tester) async {
      await _setPhoneSurface(tester);
      final FakeBrewBackgroundStore store = FakeBrewBackgroundStore();
      await _pumpScreen(tester, store);
      final Offset center = tester.getCenter(
        find.byKey(const Key('brew-scene')),
      );

      // Short tap: nothing happens (and no picker is opened directly).
      final TestGesture shortPress = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 200));
      await shortPress.up();
      await tester.pump();
      expect(find.text('เลือกพื้นหลัง'), findsNothing);
      expect(store.pickCalls, 0);

      // 550 ms is still below the 600 ms threshold.
      final TestGesture early = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 550));
      expect(find.text('เลือกพื้นหลัง'), findsNothing);
      await early.cancel();
      await tester.pump();

      // Moving more than 12 px before the deadline cancels the hold.
      final TestGesture moved = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 100));
      await moved.moveBy(const Offset(13, 0));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('เลือกพื้นหลัง'), findsNothing);
      await moved.up();
      await tester.pump();

      // Holding 650 ms opens the sheet while the finger is still down.
      final TestGesture hold = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 650));
      await tester.pump();
      expect(find.text('เลือกพื้นหลัง'), findsOneWidget);
      await hold.up();
      await tester.pumpAndSettle();

      // 5x2 grid of the 10 themes; the selected one (default #1) has the
      // orange #FF5A1F frame, the others use the normal tile border.
      expect(find.byKey(const Key('brew-theme-grid')), findsOneWidget);
      for (int id = 1; id <= 10; id++) {
        expect(find.byKey(Key('brew-theme-tile-$id')), findsOneWidget);
      }
      BoxDecoration frame(int id) =>
          tester
                  .widget<Container>(find.byKey(Key('brew-theme-frame-$id')))
                  .decoration!
              as BoxDecoration;
      expect(frame(1).color, const Color(0xFFFF5A1F));
      expect(frame(4).color, BrewV3Appearance.dark.tileBorder);
      expect(find.text('สตูดิโอดำ'), findsOneWidget);
      expect(find.text('ซากุระ'), findsOneWidget);
      expect(find.text('รูปจากคลัง'), findsOneWidget);
      expect(find.text('สีเอง'), findsOneWidget);
      expect(find.byKey(const Key('brew-theme-sheet-close')), findsOneWidget);

      // Closing does not change the background or persist anything.
      await tester.tap(find.byKey(const Key('brew-theme-sheet-close')));
      await tester.pumpAndSettle();
      expect(find.text('เลือกพื้นหลัง'), findsNothing);
      expect(
        tester.widget<BrewV3View>(find.byType(BrewV3View)).background,
        BrewBackgroundSelection.studioBlack,
      );
      expect(store.savedBackgrounds, isEmpty);

      // Drifting 11 px stays within the 12 px tolerance: still opens.
      final TestGesture within = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 100));
      await within.moveBy(const Offset(11, 0));
      await tester.pump(const Duration(milliseconds: 550));
      expect(find.text('เลือกพื้นหลัง'), findsOneWidget);
      await within.up();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Selecting Matcha applies the light palette (#2A1D14 numbers, labels, '
    'graph, grid and arc track), keeps the lamp tappable, persists and '
    'restores',
    (WidgetTester tester) async {
      await _setPhoneSurface(tester);
      final FakeBrewBackgroundStore store = FakeBrewBackgroundStore();
      await _pumpScreen(tester, store);

      // Default is theme 1 with the original dark palette.
      BrewV3View view = tester.widget<BrewV3View>(find.byType(BrewV3View));
      expect(view.background, BrewBackgroundSelection.studioBlack);
      expect(_gaugeAppearance(tester), BrewV3Appearance.dark);
      expect(_deviceAppearance(tester), BrewV3Appearance.dark);
      expect(_chartPainter(tester).appearance, BrewV3Appearance.dark);
      expect(find.byKey(const Key('brew-clear-background-button')), findsNothing);
      expect(find.text('พื้นดำ'), findsNothing);

      await _longPressBackground(tester);
      expect(find.text('เลือกพื้นหลัง'), findsOneWidget);
      await tester.tap(find.byKey(const Key('brew-theme-tile-4')));
      await tester.pumpAndSettle();

      view = tester.widget<BrewV3View>(find.byType(BrewV3View));
      expect(view.background, const BrewBackgroundSelection.theme(4));
      expect(store.background, const BrewBackgroundSelection.theme(4));
      expect(store.savedBackgrounds, <BrewBackgroundSelection>[
        const BrewBackgroundSelection.theme(4),
      ]);
      expect(find.text('เลือกพื้นหลัง'), findsNothing);
      expect(
        _backgroundPainter(tester).selection,
        const BrewBackgroundSelection.theme(4),
      );

      // Light palette: #2A1D14 for numbers, labels, graph, grid lines and
      // the arc track.
      final BrewV3Appearance gauge = _gaugeAppearance(tester);
      expect(gauge.isLight, isTrue);
      expect(gauge.textPrimary, const Color(0xFF2A1D14));
      expect(gauge.textSub, const Color(0xFF2A1D14));
      expect(gauge.textLabel, const Color(0xFF2A1D14));
      expect(gauge.arcTrack.withValues(alpha: 1.0), kBrewV3LightTextColor);
      expect(gauge.arcTrack.a, lessThan(0.3));
      expect(gauge.accent, BrewV3Colors.accent);

      final BrewV3Appearance device = _deviceAppearance(tester);
      expect(device.isLight, isTrue);
      expect(device.textPrimary, kBrewV3LightTextColor);
      // Device stays visible: dark warm handle/outline on the light backdrop,
      // scale LCD keeps its dark screen with green digits.
      expect(device.device.glassOutline, const Color(0xFF4B3B30));
      expect(device.device.handle, const Color(0xFF4A3B30));
      expect(device.device.display, BrewV3Colors.targetGreen);

      final BrewChartPainter chart = _chartPainter(tester);
      expect(chart.appearance.isLight, isTrue);
      expect(chart.appearance.textLabel, kBrewV3LightTextColor);
      expect(chart.appearance.chartTargetLabel, kBrewV3LightTextColor);
      expect(
        chart.appearance.chartGrid.withValues(alpha: 1.0),
        kBrewV3LightTextColor,
      );
      expect(
        chart.appearance.chartAxis.withValues(alpha: 1.0),
        kBrewV3LightTextColor,
      );
      final Container card = tester.widget<Container>(
        find.byKey(const Key('brew-chart-card')),
      );
      expect(
        (card.decoration! as BoxDecoration).color,
        BrewV3Appearance.light.chartCard,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('brew-chart-readout')))
            .style!
            .color,
        kBrewV3LightTextColor,
      );
      expect(
        tester.widget<Text>(find.text('น้ำหนัก (g)')).style!.color,
        kBrewV3LightTextColor,
      );

      // Control row uses the light palette too (Start is disabled in Real
      // Scale Mode so its ink is #2A1D14 at reduced opacity).
      final Material primaryMaterial = tester.widget<Material>(
        find
            .ancestor(
              of: find.byKey(const Key('brew-primary-button')),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(primaryMaterial.color, BrewV3Appearance.light.buttonFill);
      final Color startColor = tester.widget<Text>(find.text('Start')).style!.color!;
      expect(startColor.withValues(alpha: 1.0), kBrewV3LightTextColor);
      expect(startColor.a, lessThan(1.0));

      // The lamp still toggles on light themes.
      await tester.tap(find.byKey(const Key('brew-lamp-hotspot')));
      await tester.pump();
      expect(_state(tester).lightOn, isFalse);
      expect(store.savedLight, <bool>[false]);
      expect(_lampPainter(tester).lightOn, isFalse);
      expect(_lightPainter(tester).lightOn, isFalse);
      expect(_lightPainter(tester).isLight, isTrue);

      // A fresh screen restores the chosen theme and light palette.
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpScreen(tester, store);
      view = tester.widget<BrewV3View>(find.byType(BrewV3View));
      expect(view.background, const BrewBackgroundSelection.theme(4));
      expect(_gaugeAppearance(tester).isLight, isTrue);
      expect(
        _backgroundPainter(tester).selection,
        const BrewBackgroundSelection.theme(4),
      );
    },
  );

  testWidgets(
    'Gallery button picks a photo (BoxFit.cover + 55% black shade), keeps '
    'dark-theme text, persists and restores; cancelling keeps the theme',
    (WidgetTester tester) async {
      await _setPhoneSurface(tester);
      final FakeBrewBackgroundStore store = FakeBrewBackgroundStore(
        pickedPath: r'C:\dropa_fake\picked_background.jpg',
      );
      await _pumpScreen(tester, store);
      expect(find.byKey(const Key('brew-background-image')), findsNothing);

      await _longPressBackground(tester);
      // Long-press only opens the sheet now; the picker is not called yet.
      expect(store.pickCalls, 0);
      await tester.tap(find.byKey(const Key('brew-theme-gallery-button')));
      await tester.pumpAndSettle();
      expect(store.pickCalls, 1);
      expect(find.text('เลือกพื้นหลัง'), findsNothing);

      final BrewV3View view = tester.widget<BrewV3View>(
        find.byType(BrewV3View),
      );
      expect(
        view.background,
        BrewBackgroundSelection.image(store.pickedPath!),
      );
      final Image image = tester.widget<Image>(
        find.byKey(const Key('brew-background-image')),
      );
      expect(image.fit, BoxFit.cover);
      expect(image.image, isA<ResizeImage>());
      final ResizeImage resized = image.image as ResizeImage;
      expect(resized.width, isNotNull);
      expect(resized.width, greaterThan(0));
      expect(resized.imageProvider, isA<FileImage>());
      expect((resized.imageProvider as FileImage).file.path, store.pickedPath);

      expect(find.byKey(const Key('brew-background-shade')), findsOneWidget);
      final ColoredBox shade = tester.widget<ColoredBox>(
        find.byKey(const Key('brew-background-shade')),
      );
      // Black at 55% (#000000 with alpha 140/255).
      expect(shade.color, const Color(0x8C000000));
      expect((shade.color.a * 100).round(), 55);
      // Gallery photos keep the original light text on the shaded photo.
      expect(_gaugeAppearance(tester).isLight, isFalse);

      // A fresh screen restores the photo + shade.
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpScreen(tester, store);
      expect(
        tester.widget<BrewV3View>(find.byType(BrewV3View)).background,
        BrewBackgroundSelection.image(store.pickedPath!),
      );
      expect(find.byKey(const Key('brew-background-image')), findsOneWidget);
      expect(find.byKey(const Key('brew-background-shade')), findsOneWidget);

      // Cancelling the picker keeps the current photo selection.
      store.pickedPath = null;
      await _longPressBackground(tester);
      await tester.tap(find.byKey(const Key('brew-theme-gallery-button')));
      await tester.pumpAndSettle();
      expect(store.pickCalls, 2);
      expect(
        tester.widget<BrewV3View>(find.byType(BrewV3View)).background,
        BrewBackgroundSelection.image(r'C:\dropa_fake\picked_background.jpg'),
      );
      expect(find.byKey(const Key('brew-background-image')), findsOneWidget);
    },
  );

  testWidgets(
    'Custom colour editor previews the 140 brightness rule, applies a bright '
    'colour with dark #2A1D14 text, persists and restores; dark custom '
    'colours keep light text',
    (WidgetTester tester) async {
      await _setPhoneSurface(tester);
      final FakeBrewBackgroundStore store = FakeBrewBackgroundStore();
      await _pumpScreen(tester, store);

      await _longPressBackground(tester);
      await tester.tap(find.byKey(const Key('brew-theme-custom-button')));
      await tester.pumpAndSettle();

      expect(find.text('สีพื้นหลังเอง'), findsOneWidget);
      expect(find.byKey(const Key('brew-custom-preview')), findsOneWidget);
      expect(find.byKey(const Key('brew-custom-back-button')), findsOneWidget);
      Text previewNumber() => tester.widget<Text>(
        find.byKey(const Key('brew-custom-preview-number')),
      );
      Slider slider(String channel) => tester.widget<Slider>(
        find.byKey(Key('brew-custom-$channel-slider')),
      );

      // Default custom colour: #FF5A1F -> 0.3*255+0.59*90+0.11*31 = 133.01
      // which is not > 140, so the preview uses light text.
      expect(find.text('#FF5A1F'), findsOneWidget);
      expect(previewNumber().style!.color, Colors.white);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('brew-custom-preview-contrast')))
            .data,
        'ตัวหนังสือสว่าง',
      );

      // G -> 255 gives #FFFF1F: 76.5 + 150.45 + 3.41 = 230.36 > 140, so the
      // preview switches to dark #2A1D14 text.
      slider('g').onChanged!(255);
      await tester.pump();
      expect(find.text('#FFFF1F'), findsOneWidget);
      expect(previewNumber().style!.color, kBrewV3LightTextColor);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('brew-custom-preview-contrast')))
            .data,
        'ตัวหนังสือเข้ม',
      );

      // R, G, B -> 0 gives black -> light text again.
      slider('r').onChanged!(0);
      await tester.pump();
      slider('g').onChanged!(0);
      await tester.pump();
      slider('b').onChanged!(0);
      await tester.pump();
      expect(find.text('#000000'), findsOneWidget);
      expect(previewNumber().style!.color, Colors.white);

      // Back returns to the theme grid without changing the background.
      await tester.tap(find.byKey(const Key('brew-custom-back-button')));
      await tester.pump();
      expect(find.text('เลือกพื้นหลัง'), findsOneWidget);
      expect(store.savedBackgrounds, isEmpty);

      // Re-open the editor (draft stays black), set G -> 255 (#00FF00,
      // 150.45 > 140) and apply.
      await tester.tap(find.byKey(const Key('brew-theme-custom-button')));
      await tester.pump();
      slider('g').onChanged!(255);
      await tester.pump();
      expect(previewNumber().style!.color, kBrewV3LightTextColor);
      await tester.tap(find.byKey(const Key('brew-custom-apply-button')));
      await tester.pumpAndSettle();

      const BrewBackgroundSelection expected = BrewBackgroundSelection.custom(
        Color.fromARGB(255, 0, 255, 0),
      );
      final BrewV3View view = tester.widget<BrewV3View>(
        find.byType(BrewV3View),
      );
      expect(view.background, expected);
      expect(store.background, expected);
      expect(store.savedBackgrounds, <BrewBackgroundSelection>[expected]);
      expect(find.text('เลือกพื้นหลัง'), findsNothing);
      expect(_gaugeAppearance(tester).isLight, isTrue);
      expect(_gaugeAppearance(tester).textPrimary, kBrewV3LightTextColor);
      expect(_chartPainter(tester).appearance.textLabel, kBrewV3LightTextColor);
      expect(_backgroundPainter(tester).selection, expected);

      // Restart restores the custom colour and its light palette.
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpScreen(tester, store);
      expect(
        tester.widget<BrewV3View>(find.byType(BrewV3View)).background,
        expected,
      );
      expect(_gaugeAppearance(tester).isLight, isTrue);

      // A dark custom colour keeps the original light text palette.
      await tester.pumpWidget(const SizedBox.shrink());
      final FakeBrewBackgroundStore darkStore = FakeBrewBackgroundStore(
        background: const BrewBackgroundSelection.custom(Color(0xFF101010)),
      );
      await _pumpScreen(tester, darkStore);
      expect(_gaugeAppearance(tester), BrewV3Appearance.dark);
      expect(_chartPainter(tester).appearance.textLabel, BrewV3Colors.textLabel);

      // In the sheet "สีเอง" is highlighted and the editor starts from the
      // currently selected custom colour.
      await _longPressBackground(tester);
      final Container customButton = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(const Key('brew-theme-custom-button')),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (customButton.decoration! as BoxDecoration).border!.top.color,
        const Color(0xFFFF5A1F),
      );
      await tester.tap(find.byKey(const Key('brew-theme-custom-button')));
      await tester.pump();
      expect(find.text('#101010'), findsOneWidget);
    },
  );
}
