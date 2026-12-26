import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/guided/guided_brew_engine.dart';
import 'package:dropa/guided/guided_log.dart';
import 'package:dropa/recipes/drip_recipe.dart';
import 'package:dropa/ui_v3/brew_v3_background_store.dart';
import 'package:dropa/ui_v3/brew_v3_chart.dart';
import 'package:dropa/ui_v3/brew_v3_screen.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_tokens.dart';
import 'package:dropa/ui_v3/guided_brew_page.dart';
import 'package:dropa/ui_v3/guided_finish_page.dart';
import 'package:dropa/ui_v3/guided_home_page.dart';
import 'package:dropa/ui_v3/guided_logbook_page.dart';

import '../ble/fake_ble_gateway.dart';
import '../guided/guided_test_support.dart';
import 'test_support.dart';

class _MemoryBackgroundStore implements BrewBackgroundStore {
  @override
  Future<bool?> loadLightOn() async => null;

  @override
  Future<void> saveLightOn(bool value) async {}

  @override
  Future<BrewBackgroundSelection?> loadBackground() async => null;

  @override
  Future<void> saveBackground(BrewBackgroundSelection selection) async {}

  @override
  Future<BrewBackgroundSelection?> pickAndSaveBackgroundImage() async => null;
}

Widget _app(Widget home) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: BrewV3Colors.bg,
    ),
    home: home,
  );
}

Future<void> _setSurface(WidgetTester tester, [Size size = const Size(430, 1700)]) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<void> _pumpAsync(WidgetTester tester, [int times = 4]) async {
  for (int i = 0; i < times; i++) {
    await tester.pump();
  }
}

Future<void> _pumpRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump(const Duration(milliseconds: 50));
}

/// Pumps enough frames for a dialog dismiss + route pop animations to finish.
Future<void> _settleRoutes(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 350));
  }
  await _pumpAsync(tester);
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

/// Text inside a keyed widget (e.g. a button or badge key).
String _textUnder(WidgetTester tester, Key key) {
  return tester
      .widget<Text>(
        find.descendant(of: find.byKey(key), matching: find.byType(Text)),
      )
      .data!;
}

Widget _home({
  required DripRecipeBook book,
  required GuidedTestRig rig,
  String? initialRecipeId,
  double? initialDoseGrams,
}) {
  return _app(
    GuidedHomePage(
      background: BrewBackgroundSelection.studioBlack,
      store: rig.store,
      services: rig.services,
      recipeBook: book,
      clock: rig.clock.call,
      initialRecipeId: initialRecipeId,
      initialDoseGrams: initialDoseGrams,
    ),
  );
}

/// Pushes [GuidedBrewPage] from a tiny host route so cancel / finish pops have
/// somewhere to return to.
Future<void> _pushBrew(
  WidgetTester tester, {
  required DripRecipeBook book,
  required GuidedTestRig rig,
  required GuidedPlan plan,
  bool noScale = false,
  GuidedSettings? settings,
}) async {
  await tester.pumpWidget(
    _app(
      Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const Key('host-open-brew'),
              onPressed: () {
                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => GuidedBrewPage(
                      background: BrewBackgroundSelection.studioBlack,
                      plan: plan,
                      settings: settings ?? const GuidedSettings(),
                      noScale: noScale,
                      store: rig.store,
                      services: rig.services,
                      clock: rig.clock.call,
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('host-open-brew')));
  await _pumpRoute(tester);
}

void main() {
  late DripRecipeBook book;
  late DripRecipe kasuya;
  late DripRecipe medina;

  setUpAll(() async {
    await loadBrewV3TestFonts();
    book = loadGuidedRecipeBook();
    kasuya = book.byId('kasuya2016')!;
    medina = book.byId('medina2023')!;
  });

  group('A — entry + pre-brew setup', () {
    testWidgets('Brew screen "นำดริป" pill opens guided home without BLE', (
      WidgetTester tester,
    ) async {
      await _setSurface(tester);
      final GuidedTestRig rig = GuidedTestRig();
      final FakeBleGateway gateway = FakeBleGateway(services: sampleServices());
      addTearDown(gateway.dispose);

      await tester.pumpWidget(
        _app(
          BrewV3Screen(
            backgroundStore: _MemoryBackgroundStore(),
            bleGateway: gateway,
            bleExportStore: FakeBleExportStore(),
            recipeBook: book,
            guidedStore: rig.store,
            guidedServices: rig.services,
            guidedClock: rig.clock.call,
          ),
        ),
      );
      await _pumpAsync(tester, 6);

      // Per DROPA_ONE_SCREEN_MODE.md the standalone "นำดริป" and DEMO buttons
      // are removed from the main screen; guided mode lives inside the single
      // Brew screen and the top-left badge opens the mode sheet + logbook.
      expect(find.byKey(const Key('brew-connect-button')), findsOneWidget);
      expect(find.byKey(const Key('brew-mode-chevron')), findsOneWidget);
      expect(find.byKey(const Key('brew-guided-button')), findsNothing);
      expect(find.byKey(const Key('brew-mode-chip')), findsNothing);
      final Rect lampRect = tester.getRect(
        find.byKey(const Key('brew-lamp-hotspot')),
      );
      expect(
        tester.getRect(find.byKey(const Key('brew-connect-button'))).overlaps(lampRect),
        isFalse,
      );
      expect(
        tester.getRect(find.byKey(const Key('brew-voice-toggle'))).overlaps(lampRect),
        isFalse,
      );
      expect(gateway.calls, isEmpty);

      await _unmount(tester);
    });

    testWidgets('Demo mode also hides the removed DEMO and guided entry pills', (
      WidgetTester tester,
    ) async {
      await _setSurface(tester, const Size(430, 900));
      final GuidedTestRig rig = GuidedTestRig();
      final FakeBleGateway gateway = FakeBleGateway(services: sampleServices());
      addTearDown(gateway.dispose);
      await tester.pumpWidget(
        _app(
          BrewV3Screen(
            backgroundStore: _MemoryBackgroundStore(),
            bleGateway: gateway,
            bleExportStore: FakeBleExportStore(),
            recipeBook: book,
            guidedStore: rig.store,
            guidedServices: rig.services,
            guidedClock: rig.clock.call,
            demoMode: true,
          ),
        ),
      );
      await _pumpAsync(tester, 6);
      expect(find.byKey(const Key('brew-guided-button')), findsNothing);
      expect(find.byKey(const Key('brew-mode-chip')), findsNothing);
      expect(find.byKey(const Key('brew-connect-button')), findsOneWidget);
      await _unmount(tester);
    });

    testWidgets(
      'home: recipe, dose 8–40 g rescales every step, checklist, '
      'temperature, grind and timing_estimated badge',
      (WidgetTester tester) async {
        await _setSurface(tester);
        final GuidedTestRig rig = GuidedTestRig();
        await tester.pumpWidget(
          _home(book: book, rig: rig, initialRecipeId: kasuya.id),
        );
        await _pumpAsync(tester);

        expect(find.byKey(const Key('guided-setup-card')), findsOneWidget);
        // Six recipes from the bundled book are selectable.
        expect(book.recipes.length, 6);
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-recipe-temp'))).data,
          isNotEmpty,
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-recipe-grind'))).data,
          isNotEmpty,
        );
        expect(find.byKey(const Key('guided-recipe-ratio')), findsOneWidget);
        // Kasuya is not an estimated-timing recipe.
        expect(find.byKey(const Key('guided-estimated-badge')), findsNothing);
        // 20 g -> 300 g, 5 cumulative step targets (60/120/180/240/300).
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-total-water'))).data,
          '300 g',
        );
        for (int i = 0; i < 5; i++) {
          expect(find.byKey(Key('guided-plan-step-$i')), findsOneWidget);
        }
        expect(
          find.descendant(
            of: find.byKey(const Key('guided-plan-step-4')),
            matching: find.text('300 g'),
          ),
          findsOneWidget,
        );

        // Checklist starts empty and toggles.
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-checklist-count'))).data,
          '0/4',
        );
        await tester.tap(find.byKey(const Key('guided-checklist-0')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('guided-checklist-2')));
        await tester.pump();
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-checklist-count'))).data,
          '2/4',
        );

        // Dose 10 g -> total water 150 g and every step scaled.
        await tester.enterText(find.byKey(const Key('guided-dose-field')), '10');
        await tester.pump();
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-total-water'))).data,
          '150 g',
        );
        for (final int grams in <int>[30, 60, 90, 120, 150]) {
          expect(
            find.descendant(
              of: find.byKey(const Key('guided-setup-card')),
              matching: find.text('$grams g'),
            ),
            findsWidgets,
          );
        }

        // Out-of-range values are rejected with an inline message and the
        // start button stays inert.
        await tester.enterText(find.byKey(const Key('guided-dose-field')), '3');
        await tester.pump();
        expect(find.text('รับได้ 8–40 g'), findsOneWidget);
        await tester.tap(find.byKey(const Key('guided-start-button')));
        await _pumpRoute(tester);
        expect(find.byKey(const Key('guided-home-page')), findsOneWidget);
        expect(find.byKey(const Key('guided-brew-page')), findsNothing);

        // "−" clamps the out-of-range value up into 8–40 g.
        await tester.tap(find.byKey(const Key('guided-dose-minus')));
        await tester.pump();
        expect(
          tester.widget<TextField>(find.byKey(const Key('guided-dose-field')))
              .controller!
              .text,
          '8',
        );
        expect(find.text('รับได้ 8–40 g'), findsNothing);
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-total-water'))).data,
          '120 g',
        );

        await tester.enterText(find.byKey(const Key('guided-dose-field')), '99');
        await tester.pump();
        expect(find.text('รับได้ 8–40 g'), findsOneWidget);

        // "+" clamps down to the 40 g maximum.
        await tester.tap(find.byKey(const Key('guided-dose-plus')));
        await tester.pump();
        expect(
          tester.widget<TextField>(find.byKey(const Key('guided-dose-field')))
              .controller!
              .text,
          '40',
        );
        expect(find.text('รับได้ 8–40 g'), findsNothing);
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-total-water'))).data,
          '600 g',
        );

        // Verify kasuya never shows the estimated badge.
        expect(find.byKey(const Key('guided-estimated-badge')), findsNothing);

        // Switch to Medina (timing_estimated = true): badge + dose reset to
        // 15.5 g -> 250 g. Only the two flagged recipes carry the badge.
        final Iterable<DripRecipe> estimated = book.recipes.where(
          (DripRecipe r) => r.timingEstimated,
        );
        expect(estimated.map((DripRecipe r) => r.id).toSet(), <String>{
          'medina2023',
          'winton2021',
        });
        await tester.tap(find.byKey(const Key('guided-recipe-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(medina.brewerName).last);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('guided-estimated-badge')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('guided-estimated-badge')),
            matching: find.text('เวลาโดยประมาณ'),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-total-water'))).data,
          '250 g',
        );
        expect(
          tester.widget<TextField>(find.byKey(const Key('guided-dose-field')))
              .controller!
              .text,
          '15.5',
        );

        await _unmount(tester);
      },
    );

    testWidgets('home: load failure shows retry', (WidgetTester tester) async {
      await _setSurface(tester, const Size(430, 900));
      final GuidedTestRig rig = GuidedTestRig();
      await tester.pumpWidget(
        _app(
          GuidedHomePage(
            background: BrewBackgroundSelection.studioBlack,
            store: rig.store,
            services: rig.services,
            recipeLoader: () async => throw StateError('broken asset'),
            clock: rig.clock.call,
          ),
        ),
      );
      await _pumpAsync(tester);
      expect(find.byKey(const Key('guided-error')), findsOneWidget);
      expect(find.byKey(const Key('guided-retry-button')), findsOneWidget);

      // Loader heals on retry; the failing loader is only called again and
      // fails again, which is enough to show the retry button stays available.
      await tester.tap(find.byKey(const Key('guided-retry-button')));
      await _pumpAsync(tester);
      expect(find.byKey(const Key('guided-error')), findsOneWidget);
      await _unmount(tester);
    });
  });

  group('A — guided brew: target, countdown, cues, pause, cancel', () {
    testWidgets(
      'target is clearly labelled (never real weight), countdown runs, '
      'Thai voice + vibration fire at step start and 3 s before, mute stops '
      'only the voice, wake lock is held while brewing',
      (WidgetTester tester) async {
        await _setSurface(tester, const Size(430, 1400));
        final GuidedTestRig rig = GuidedTestRig();
        await tester.pumpWidget(
          _home(book: book, rig: rig, initialRecipeId: kasuya.id),
        );
        await _pumpAsync(tester);
        await tester.tap(find.byKey(const Key('guided-start-button')));
        await _pumpRoute(tester);

        expect(find.byKey(const Key('guided-brew-page')), findsOneWidget);
        // No real weight/flow graph exists in guided mode.
        expect(find.byType(BrewV3ChartCard), findsNothing);
        expect(find.byKey(const Key('guided-brew-estimated-badge')), findsNothing);

        // Step 1 cue at t = 0 + vibration + wake lock.
        expect(rig.speaker.spoken, <String>['ขั้น 1 รินถึง 60 กรัม']);
        expect(rig.vibrator.vibrateCalls, 1);
        expect(rig.wakeLock.enabled, isTrue);
        expect(rig.wakeLock.enableCalls, 1);

        // Target labels at t = 0.
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-target-label'))).data,
          'เป้า · เป้าน้ำหนักสะสม',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-target-caption'))).data,
          contains('ไม่ใช่ค่าน้ำหนักจริง'),
        );
        expect(_textUnder(tester, const Key('guided-target-pill')), 'เป้า');
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-big-target'))).data,
          '0',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-target-unit'))).data,
          'g · เป้าขั้นนี้ 60 g',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-next-countdown'))).data,
          'ขั้นต่อไปในอีก 45 วิ',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-step-label'))).data,
          startsWith('ขั้น 1/5 · ริน'),
        );

        // 3 s later the target has moved at ~5 g/s -> 15 g, countdown 42 s.
        rig.clock.advance(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-big-target'))).data,
          '15',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-next-countdown'))).data,
          'ขั้นต่อไปในอีก 42 วิ',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-elapsed'))).data,
          '00:03 / 03:30',
        );
        final LinearProgressIndicator bar = tester.widget<LinearProgressIndicator>(
          find.byKey(const Key('guided-countdown-bar')),
        );
        expect(bar.value, closeTo(3 / 45, 1e-9));

        // At 12 s the pour target reaches 60 g and holds (stop 3 s before).
        rig.clock.advance(const Duration(seconds: 9));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-big-target'))).data,
          '60',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-step-action'))).data,
          isNotEmpty,
        );

        // 42 s: "เตรียมตัว" cue exactly 3 s before the next step (broadcast
        // along with vibration; no duplicate on the next tick).
        rig.clock.advance(const Duration(seconds: 30));
        await tester.pump(const Duration(milliseconds: 100));
        expect(rig.speaker.spoken, <String>['ขั้น 1 รินถึง 60 กรัม', 'เตรียมตัว']);
        expect(rig.vibrator.vibrateCalls, 2);
        rig.clock.advance(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 100));
        expect(rig.speaker.spoken.length, 2);
        expect(rig.vibrator.vibrateCalls, 2);

        // 45 s: step 2 starts, target still at cumulative 60 g and rises.
        rig.clock.advance(const Duration(seconds: 2));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-step-label'))).data,
          startsWith('ขั้น 2/5'),
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-big-target'))).data,
          '60',
        );
        expect(
          rig.speaker.spoken,
          <String>['ขั้น 1 รินถึง 60 กรัม', 'เตรียมตัว', 'ขั้น 2 รินถึง 120 กรัม'],
        );
        expect(rig.vibrator.vibrateCalls, 3);

        // Mute: voice off (persisted) but vibration still fires.
        final int spokenBefore = rig.speaker.spoken.length;
        await tester.tap(find.byKey(const Key('guided-sound-toggle')));
        await _pumpAsync(tester);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('guided-sound-toggle-label')))
              .data,
          'เสียงปิด',
        );
        expect(rig.store.settings.soundOn, isFalse);
        // 87 s = 42 s into step 2 -> warning for step 3.
        rig.clock.advance(const Duration(seconds: 42));
        await tester.pump(const Duration(milliseconds: 100));
        expect(rig.speaker.spoken.length, spokenBefore);
        expect(rig.vibrator.vibrateCalls, 4);

        // Unmounting the brew page releases the wake lock and timer.
        await _unmount(tester);
        expect(rig.wakeLock.enabled, isFalse);
        expect(rig.wakeLock.disableCalls, greaterThanOrEqualTo(1));
      },
    );

    testWidgets(
      'pause freezes the clock and cues; resume continues without drift',
      (WidgetTester tester) async {
        await _setSurface(tester, const Size(430, 1400));
        final GuidedTestRig rig = GuidedTestRig();
        await _pushBrew(
          tester,
          book: book,
          rig: rig,
          plan: GuidedPlan.scale(kasuya, 20),
        );
        expect(rig.speaker.spoken, <String>['ขั้น 1 รินถึง 60 กรัม']);

        rig.clock.advance(const Duration(seconds: 10));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-big-target'))).data,
          '50',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-elapsed'))).data,
          '00:10 / 03:30',
        );

        // Pause.
        await tester.tap(find.byKey(const Key('guided-pause-button')));
        await tester.pump();
        expect(_textUnder(tester, const Key('guided-pause-button')), 'ชงต่อ');
        expect(find.byKey(const Key('guided-paused-note')), findsOneWidget);

        // 120 s pass while paused: nothing moves, no cues fire.
        rig.clock.advance(const Duration(seconds: 120));
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-elapsed'))).data,
          '00:10 / 03:30',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-big-target'))).data,
          '50',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-next-countdown'))).data,
          'ขั้นต่อไปในอีก 35 วิ',
        );
        expect(rig.speaker.spoken, <String>['ขั้น 1 รินถึง 60 กรัม']);
        expect(rig.vibrator.vibrateCalls, 1);

        // Resume: active time 10 + 35 = 45 s -> step 2 starts on time.
        await tester.tap(find.byKey(const Key('guided-pause-button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(_textUnder(tester, const Key('guided-pause-button')), 'พัก');
        rig.clock.advance(const Duration(seconds: 35));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-step-label'))).data,
          startsWith('ขั้น 2/5'),
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-elapsed'))).data,
          '00:45 / 03:30',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-big-target'))).data,
          '60',
        );
        expect(
          rig.speaker.spoken,
          <String>['ขั้น 1 รินถึง 60 กรัม', 'ขั้น 2 รินถึง 120 กรัม'],
        );

        await _unmount(tester);
      },
    );

    testWidgets(
      'switching apps (wall-clock jump) catches up immediately with no time '
      'drift and no backlog of stale cues; completion opens finish',
      (WidgetTester tester) async {
        await _setSurface(tester, const Size(430, 1400));
        final GuidedTestRig rig = GuidedTestRig();
        await _pushBrew(
          tester,
          book: book,
          rig: rig,
          plan: GuidedPlan.scale(kasuya, 20),
        );
        expect(rig.speaker.spoken, <String>['ขั้น 1 รินถึง 60 กรัม']);

        // App suspended for 100 s: steps 2 and 3 pass in the background.
        rig.clock.advance(const Duration(seconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-step-label'))).data,
          startsWith('ขั้น 3/5'),
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-elapsed'))).data,
          '01:40 / 03:30',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-next-countdown'))).data,
          'ขั้นต่อไปในอีก 35 วิ',
        );
        // Target at 100 s = 120 + 60 * (10/12) = 170 g (wall-clock derived).
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-big-target'))).data,
          '170',
        );
        // Only the current step is announced — no stale backlog.
        expect(
          rig.speaker.spoken,
          <String>['ขั้น 1 รินถึง 60 กรัม', 'ขั้น 3 รินถึง 180 กรัม'],
        );
        expect(rig.vibrator.vibrateCalls, 2);

        // Returning after the end: opens the finish page immediately.
        rig.clock.advance(const Duration(seconds: 200));
        await tester.pump(const Duration(milliseconds: 100));
        await _pumpRoute(tester);
        await _pumpAsync(tester);
        expect(find.byKey(const Key('guided-finish-page')), findsOneWidget);
        expect(rig.wakeLock.enabled, isFalse);
        expect(rig.speaker.spoken.last, 'ชงเสร็จแล้ว');

        await _unmount(tester);
      },
    );

    testWidgets('cancel asks for confirmation, saves nothing, pops and cleans up', (
      WidgetTester tester,
    ) async {
      await _setSurface(tester, const Size(430, 1400));
      final GuidedTestRig rig = GuidedTestRig();
      await _pushBrew(
        tester,
        book: book,
        rig: rig,
        plan: GuidedPlan.scale(kasuya, 20),
      );
      rig.clock.advance(const Duration(seconds: 20));
      await tester.pump(const Duration(milliseconds: 100));

      // Cancel -> keep brewing.
      await tester.tap(find.byKey(const Key('guided-cancel-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('ยกเลิกการชง?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('guided-cancel-keep')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('guided-brew-page')), findsOneWidget);

      // Cancel -> confirm.
      await tester.tap(find.byKey(const Key('guided-cancel-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.byKey(const Key('guided-cancel-confirm')));
      await _settleRoutes(tester);
      expect(find.byKey(const Key('guided-brew-page')), findsNothing);
      expect(find.byKey(const Key('host-open-brew')), findsOneWidget);
      expect(rig.store.entries, isEmpty);
      expect(rig.wakeLock.enabled, isFalse);
      expect(rig.speaker.stopCalls, greaterThanOrEqualTo(1));

      // No cues fire after cancel even if the clock moves on.
      final int spokenAtCancel = rig.speaker.spoken.length;
      rig.clock.advance(const Duration(seconds: 300));
      await tester.pump(const Duration(seconds: 1));
      expect(rig.speaker.spoken.length, spokenAtCancel);
      await _unmount(tester);
    });

    testWidgets('timing_estimated recipe shows "เวลาโดยประมาณ" while brewing', (
      WidgetTester tester,
    ) async {
      await _setSurface(tester, const Size(430, 1400));
      final GuidedTestRig rig = GuidedTestRig();
      await _pushBrew(
        tester,
        book: book,
        rig: rig,
        plan: GuidedPlan.scale(medina, 15.5),
      );
      expect(find.byKey(const Key('guided-brew-estimated-badge')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('guided-brew-estimated-badge')),
          matching: find.text('เวลาโดยประมาณ'),
        ),
        findsOneWidget,
      );
      await _unmount(tester);
    });

    testWidgets('back gesture/button also confirms cancel', (
      WidgetTester tester,
    ) async {
      await _setSurface(tester, const Size(430, 1400));
      final GuidedTestRig rig = GuidedTestRig();
      await _pushBrew(
        tester,
        book: book,
        rig: rig,
        plan: GuidedPlan.scale(kasuya, 20),
      );
      await tester.tap(find.byKey(const Key('guided-brew-back-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('ยกเลิกการชง?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('guided-cancel-confirm')));
      await _settleRoutes(tester);
      expect(find.byKey(const Key('guided-brew-page')), findsNothing);
      expect(find.byKey(const Key('host-open-brew')), findsOneWidget);
      expect(rig.store.entries, isEmpty);
      await _unmount(tester);
    });
  });

  group('B — per-step results, finish, taste advice, notes, logbook', () {
    testWidgets(
      'per-step น้อยไป/พอดี/เกิน is recorded per step, finish shows taste '
      'advice + notes, save writes the logbook and returns home',
      (WidgetTester tester) async {
        await _setSurface(tester);
        final GuidedTestRig rig = GuidedTestRig();
        await tester.pumpWidget(
          _home(book: book, rig: rig, initialRecipeId: kasuya.id),
        );
        await _pumpAsync(tester);
        await tester.tap(find.byKey(const Key('guided-start-button')));
        await _pumpRoute(tester);

        // Step 1: น้อยไป.
        expect(find.byKey(const Key('guided-feedback-card')), findsOneWidget);
        await tester.tap(find.byKey(const Key('guided-feedback-under')));
        await tester.pump();
        expect(
          tester
              .widget<Text>(find.byKey(const Key('guided-feedback-status')))
              .data,
          'บันทึกแล้ว: ขั้น 1 น้อยไป',
        );

        // Step 2: เกิน. (Cumulative targets stay unchanged: 120 g.)
        rig.clock.advance(const Duration(seconds: 45));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-step-label'))).data,
          startsWith('ขั้น 2/5'),
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-target-unit'))).data,
          'g · เป้าขั้นนี้ 120 g',
        );
        await tester.tap(find.byKey(const Key('guided-feedback-over')));
        await tester.pump();
        expect(
          tester
              .widget<Text>(find.byKey(const Key('guided-feedback-status')))
              .data,
          'บันทึกแล้ว: ขั้น 2 เกิน',
        );

        // Finish the brew.
        rig.clock.advance(const Duration(seconds: 165));
        await tester.pump(const Duration(milliseconds: 100));
        await _pumpRoute(tester);
        await _pumpAsync(tester);
        expect(find.byKey(const Key('guided-finish-page')), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-finish-title'))).data,
          'ชงเสร็จแล้ว',
        );
        // Per-step results summary (unrecorded steps are honest "ไม่ได้ระบุ").
        expect(
          tester
              .widget<Text>(find.byKey(const Key('guided-summary-outcome-0')))
              .data,
          'น้อยไป',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('guided-summary-outcome-1')))
              .data,
          'เกิน',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('guided-summary-outcome-2')))
              .data,
          'ไม่ได้ระบุ',
        );
        // Total water still 300 g regardless of step feedback.
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-finish-summary-text'))).data,
          contains('น้ำ 300 g'),
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-finish-summary-text'))).data,
          contains('03:30'),
        );
        expect(find.byKey(const Key('guided-finish-estimated-badge')), findsNothing);

        // Taste: no selection shows the hint, then one adjustment appears.
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-advice'))).data,
          'เลือกรสที่ตรงที่สุด',
        );
        await tester.tap(find.byKey(const Key('guided-taste-bitter')));
        await tester.pump();
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-advice'))).data,
          'แก้วหน้าบดหยาบขึ้น 1 ระดับ',
        );
        // Switching taste swaps to the new single advice (never a list).
        await tester.tap(find.byKey(const Key('guided-taste-weak')));
        await tester.pump();
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-advice'))).data,
          'แก้วหน้าลดน้ำ หรือเพิ่มผงกาแฟ 1 g',
        );
        await tester.tap(find.byKey(const Key('guided-taste-bitter')));
        await tester.pump();

        await tester.enterText(
          find.byKey(const Key('guided-note-field')),
          'ดอกไม้กลาง หวานปลาย',
        );
        await tester.pump();

        await tester.tap(find.byKey(const Key('guided-save-button')));
        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 400));
        }
        await _pumpAsync(tester);

        // Back on the guided home; the entry is persisted in the store.
        expect(find.byKey(const Key('guided-home-page')), findsOneWidget);
        expect(rig.store.entries.length, 1);
        final GuidedBrewEntry entry = rig.store.entries.single;
        expect(entry.recipeId, 'kasuya2016');
        expect(entry.recipeName, kasuya.brewerName);
        expect(entry.doseGrams, 20);
        expect(entry.totalWaterGrams, 300);
        expect(entry.elapsedSeconds, 210);
        expect(entry.taste, GuidedTaste.bitter);
        expect(entry.adviceText, 'แก้วหน้าบดหยาบขึ้น 1 ระดับ');
        expect(entry.note, 'ดอกไม้กลาง หวานปลาย');
        expect(entry.noScale, isFalse);
        expect(entry.dateLabel, '24/12/2569');
        expect(entry.steps.length, 5);
        expect(entry.steps[0].outcome, GuidedPourOutcome.under);
        expect(entry.steps[1].outcome, GuidedPourOutcome.over);
        expect(entry.steps[2].outcome, isNull);
        // Home preview refreshed with the saved entry.
        expect(find.byKey(const Key('guided-preview-entry-0')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('guided-preview-entry-0')),
            matching: find.textContaining('ขมไป'),
          ),
          findsOneWidget,
        );

        await _unmount(tester);
      },
    );

    testWidgets(
      'unrated brew is saved honestly as "ไม่ได้ให้คะแนน" with no invented advice',
      (WidgetTester tester) async {
        await _setSurface(tester);
        final GuidedTestRig rig = GuidedTestRig();
        final GuidedPlan plan = GuidedPlan.scale(kasuya, 20);
        final List<GuidedPourOutcome?> outcomes =
            List<GuidedPourOutcome?>.filled(5, null);
        await tester.pumpWidget(
          _app(
            GuidedFinishPage(
              background: BrewBackgroundSelection.studioBlack,
              plan: plan,
              outcomes: outcomes,
              elapsedSeconds: 210,
              settings: const GuidedSettings(),
              noScale: false,
              store: rig.store,
              clock: rig.clock.call,
            ),
          ),
        );
        await _pumpAsync(tester);
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-advice'))).data,
          'เลือกรสที่ตรงที่สุด',
        );
        await tester.tap(find.byKey(const Key('guided-save-button')));
        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await _pumpAsync(tester);
        expect(rig.store.entries.length, 1);
        final GuidedBrewEntry entry = rig.store.entries.single;
        expect(entry.taste, isNull);
        expect(entry.tasteLabel, 'ไม่ได้ให้คะแนน');
        expect(entry.note, isEmpty);
        expect(entry.adviceText, isNot(contains('บด')));
        await _unmount(tester);
      },
    );

    testWidgets(
      'logbook lists saved brews on device, detail view, delete and "ชงซ้ำ" '
      'request',
      (WidgetTester tester) async {
        await _setSurface(tester);
        final GuidedTestRig rig = GuidedTestRig();
        final GuidedPlan kasuyaPlan = GuidedPlan.scale(kasuya, 20);
        final GuidedPlan medinaPlan = GuidedPlan.scale(medina, 12);
        final GuidedBrewEntry older = buildGuidedBrewEntry(
          id: 'e-kasuya',
          createdAt: DateTime(2026, 12, 20, 8, 0),
          plan: kasuyaPlan,
          outcomes: <GuidedPourOutcome?>[
            GuidedPourOutcome.justRight,
            GuidedPourOutcome.justRight,
            GuidedPourOutcome.justRight,
            GuidedPourOutcome.justRight,
            GuidedPourOutcome.justRight,
          ],
          elapsedSeconds: 210,
          settings: const GuidedSettings(),
          noScale: false,
          taste: GuidedTaste.balanced,
          note: 'หอมสะอาด',
        );
        final GuidedBrewEntry newer = buildGuidedBrewEntry(
          id: 'e-medina',
          createdAt: DateTime(2026, 12, 24, 9, 30),
          plan: medinaPlan,
          outcomes: <GuidedPourOutcome?>[
            GuidedPourOutcome.under,
            GuidedPourOutcome.over,
            null,
            null,
            null,
          ],
          elapsedSeconds: 140,
          settings: const GuidedSettings(
            soundOn: false,
            gramsPerSpoon: 7,
            mlPerMark: 40,
          ),
          noScale: true,
          taste: GuidedTaste.weak,
          note: 'จางไปหน่อย',
        );
        rig.store.entries = <GuidedBrewEntry>[older, newer];
        GuidedBrewAgainRequest? captured;

        await tester.pumpWidget(
          _app(
            Builder(
              builder: (BuildContext context) => Scaffold(
                body: Center(
                  child: TextButton(
                    key: const Key('host-open-log'),
                    onPressed: () async {
                      captured = await Navigator.of(context)
                          .push<GuidedBrewAgainRequest>(
                            MaterialPageRoute<GuidedBrewAgainRequest>(
                              builder: (BuildContext context) =>
                                  GuidedLogbookPage(
                                    background:
                                        BrewBackgroundSelection.studioBlack,
                                    store: rig.store,
                                  ),
                            ),
                          );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const Key('host-open-log')));
        await _pumpRoute(tester);
        await _pumpAsync(tester);

        expect(find.byKey(const Key('guided-logbook-page')), findsOneWidget);
        expect(find.byKey(const Key('guided-log-entry-0')), findsOneWidget);
        expect(find.byKey(const Key('guided-log-entry-1')), findsOneWidget);
        // Newest first: Medina with "ค่าประมาณ" badge.
        expect(
          find.descendant(
            of: find.byKey(const Key('guided-log-entry-0')),
            matching: find.textContaining(medina.brewerName),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('guided-log-entry-0')),
            matching: find.text(kGuidedApproxLabel),
          ),
          findsOneWidget,
        );

        // Detail of the no-scale entry.
        await tester.tap(find.byKey(const Key('guided-log-entry-tap-0')));
        await tester.pump();
        expect(find.byKey(const Key('guided-log-detail')), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-log-detail-taste'))).data,
          'จางไป',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-log-detail-advice'))).data,
          'แก้วหน้าลดน้ำ หรือเพิ่มผงกาแฟ 1 g',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-log-detail-note'))).data,
          'จางไปหน่อย',
        );
        final String approxText = tester
            .widget<Text>(find.byKey(const Key('guided-log-detail-approx')))
            .data!;
        expect(approxText, contains(kGuidedApproxLabel));
        expect(approxText, contains('≈ 1.7 ช้อน'));
        expect(approxText, contains('≈ 4.9 ขีด')); // 194 g / 40 ml per mark
        expect(approxText, contains('1 ช้อน = 7 g'));
        expect(approxText, contains('1 ขีด = 40 มล.'));
        expect(
          find.descendant(
            of: find.byKey(const Key('guided-log-step-0')),
            matching: find.text('น้อยไป'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('guided-log-step-1')),
            matching: find.text('เกิน'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('guided-log-step-2')),
            matching: find.text('ไม่ได้ระบุ'),
          ),
          findsOneWidget,
        );

        // "ชงซ้ำ" pops with the request built from this entry.
        await tester.tap(find.byKey(const Key('guided-log-again')));
        await _pumpRoute(tester);
        await _pumpAsync(tester);
        expect(captured, isNotNull);
        expect(captured!.recipeId, 'medina2023');
        expect(captured!.doseGrams, 12);
        expect(captured!.noScale, isTrue);
        expect(captured!.gramsPerSpoon, 7);
        expect(captured!.mlPerMark, 40);
        // Let the popped route finish its exit transition completely.
        for (int i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        await _pumpAsync(tester, 6);
        expect(find.byKey(const Key('guided-logbook-page')), findsNothing);

        // Reopen the logbook and delete an entry.
        captured = null;
        await tester.tap(find.byKey(const Key('host-open-log')));
        await _pumpRoute(tester);
        await _pumpAsync(tester);
        await tester.tap(find.byKey(const Key('guided-log-entry-tap-1')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('guided-log-delete')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('ลบรายการนี้?'), findsOneWidget);
        await tester.tap(find.byKey(const Key('guided-log-delete-confirm')));
        await _pumpAsync(tester, 6);
        expect(rig.store.entries.length, 1);
        expect(rig.store.entries.single.id, 'e-medina');
        expect(find.byKey(const Key('guided-log-entry-1')), findsNothing);
        expect(find.byKey(const Key('guided-log-entry-0')), findsOneWidget);
        await _unmount(tester);
      },
    );

    testWidgets(
      'home logbook -> "ชงซ้ำ" prefills recipe, dose and no-scale settings',
      (WidgetTester tester) async {
        await _setSurface(tester);
        final GuidedTestRig rig = GuidedTestRig();
        final GuidedBrewEntry entry = buildGuidedBrewEntry(
          id: 'e-repeat',
          createdAt: DateTime(2026, 12, 24, 9, 30),
          plan: GuidedPlan.scale(medina, 12),
          outcomes: List<GuidedPourOutcome?>.filled(5, null),
          elapsedSeconds: 140,
          settings: const GuidedSettings(soundOn: true, gramsPerSpoon: 7, mlPerMark: 40),
          noScale: true,
          taste: GuidedTaste.sour,
          note: 'เปรี้ยว',
        );
        rig.store.entries = <GuidedBrewEntry>[entry];
        await tester.pumpWidget(
          _home(book: book, rig: rig, initialRecipeId: kasuya.id),
        );
        await _pumpAsync(tester);
        // Starts on Kasuya (not estimated) with scale mode.
        expect(find.byKey(const Key('guided-approx-badge')), findsNothing);

        await tester.scrollUntilVisible(
          find.byKey(const Key('guided-open-logbook')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('guided-open-logbook')));
        await _pumpRoute(tester);
        await _pumpAsync(tester);
        expect(find.byKey(const Key('guided-logbook-page')), findsOneWidget);

        await tester.tap(find.byKey(const Key('guided-log-entry-tap-0')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('guided-log-again')));
        await _pumpRoute(tester);
        await _pumpAsync(tester, 6);

        expect(find.byKey(const Key('guided-home-page')), findsOneWidget);
        expect(find.byKey(const Key('guided-estimated-badge')), findsOneWidget);
        expect(find.byKey(const Key('guided-approx-badge')), findsOneWidget);
        expect(
          tester.widget<TextField>(find.byKey(const Key('guided-dose-field')))
              .controller!
              .text,
          '12',
        );
        expect(
          tester.widget<TextField>(find.byKey(const Key('guided-grams-per-spoon')))
              .controller!
              .text,
          '7',
        );
        expect(
          tester.widget<TextField>(find.byKey(const Key('guided-ml-per-mark')))
              .controller!
              .text,
          '40',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-recipe-event'))).data,
          contains(medina.event),
        );
        final String example = tester
            .widget<Text>(find.byKey(const Key('guided-approx-example')))
            .data!;
        expect(example, contains('≈ 1.7 ช้อน'));
        expect(example, contains('≈ 4.9 ขีด'));
        expect(example, contains(kGuidedApproxLabel));
        expect(rig.store.settings.gramsPerSpoon, 7);
        expect(rig.store.settings.mlPerMark, 40);
        expect(find.textContaining('พร้อมเริ่มชง'), findsOneWidget);
        await _unmount(tester);
      },
    );
  });

  group('C — no-scale spoon / pitcher-mark mode ("ค่าประมาณ")', () {
    testWidgets(
      'no-scale settings (grams per spoon, ml per mark) convert dose and '
      'water, validate, persist and label everything "ค่าประมาณ"',
      (WidgetTester tester) async {
        await _setSurface(tester, const Size(430, 1800));
        final GuidedTestRig rig = GuidedTestRig();
        await tester.pumpWidget(
          _home(book: book, rig: rig, initialRecipeId: kasuya.id),
        );
        await _pumpAsync(tester);

        // Defaults: scale mode, no approx badge.
        expect(find.byKey(const Key('guided-approx-badge')), findsNothing);
        expect(find.byKey(const Key('guided-scale-caption')), findsOneWidget);

        await tester.tap(find.byKey(const Key('guided-mode-noscale')));
        await tester.pump();
        expect(find.byKey(const Key('guided-approx-badge')), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-approx-caption'))).data,
          contains(kGuidedApproxLabel),
        );
        // Defaults: 5 g per spoon, 50 ml per mark.
        expect(
          tester.widget<TextField>(find.byKey(const Key('guided-grams-per-spoon')))
              .controller!
              .text,
          '5',
        );
        expect(
          tester.widget<TextField>(find.byKey(const Key('guided-ml-per-mark')))
              .controller!
              .text,
          '50',
        );
        // 20 g = ≈ 4 spoons, 300 g = ≈ 6 marks; step 1 (60 g) = ≈ 1.2 marks.
        String approxSummary() => tester
            .widget<Text>(find.byKey(const Key('guided-approx-summary')))
            .data!;
        expect(approxSummary(), contains('≈ 4 ช้อน'));
        expect(approxSummary(), contains('≈ 6 ขีด'));
        expect(approxSummary(), contains(kGuidedApproxLabel));
        expect(
          find.descendant(
            of: find.byKey(const Key('guided-plan-step-0')),
            matching: find.text('≈ 1.2 ขีด'),
          ),
          findsOneWidget,
        );

        // Change grams per spoon with "+" (0.5 step) -> persisted.
        await tester.tap(find.byKey(const Key('guided-grams-per-spoon-plus')));
        await _pumpAsync(tester);
        expect(
          tester.widget<TextField>(find.byKey(const Key('guided-grams-per-spoon')))
              .controller!
              .text,
          '5.5',
        );
        expect(approxSummary(), contains('≈ 3.6 ช้อน'));
        expect(rig.store.settings.gramsPerSpoon, 5.5);

        // Change ml per mark by typing -> persisted; uneven estimates round
        // to one decimal.
        await tester.enterText(
          find.byKey(const Key('guided-ml-per-mark')),
          '60',
        );
        await _pumpAsync(tester);
        expect(approxSummary(), contains('≈ 5 ขีด'));
        // Step 1 (60 g) is now ≈ 1 mark at 60 ml per mark.
        expect(
          find.descendant(
            of: find.byKey(const Key('guided-plan-step-0')),
            matching: find.text('≈ 1 ขีด'),
          ),
          findsOneWidget,
        );
        expect(rig.store.settings.mlPerMark, 60);

        // Invalid spoon value blocks starting and shows a range message.
        await tester.enterText(
          find.byKey(const Key('guided-grams-per-spoon')),
          '0',
        );
        await tester.pump();
        expect(find.text('รับได้ 1–50 g ต่อช้อน'), findsOneWidget);
        await tester.tap(find.byKey(const Key('guided-start-button')));
        await _pumpRoute(tester);
        expect(find.byKey(const Key('guided-home-page')), findsOneWidget);
        expect(find.byKey(const Key('guided-brew-page')), findsNothing);

        // Fix back to 5 g / 50 ml and start.
        await tester.enterText(
          find.byKey(const Key('guided-grams-per-spoon')),
          '5',
        );
        await tester.enterText(
          find.byKey(const Key('guided-ml-per-mark')),
          '50',
        );
        await _pumpAsync(tester);
        expect(find.text('รับได้ 1–50 g ต่อช้อน'), findsNothing);
        await tester.tap(find.byKey(const Key('guided-start-button')));
        await _pumpRoute(tester);
        expect(find.byKey(const Key('guided-brew-page')), findsOneWidget);

        // Brew page: approx badge, spoon/mark info, approx target label.
        expect(find.byKey(const Key('guided-brew-approx-badge')), findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('guided-brew-approx-info')))
              .data,
          'ผง 20 g ≈ 4 ช้อน · 1 ขีด = 50 มล.',
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-target-label'))).data,
          contains('ประมาณ'),
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-target-caption'))).data,
          contains('เป้าประมาณ'),
        );
        expect(find.byType(BrewV3ChartCard), findsNothing);
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-big-target'))).data,
          '≈ 0',
        );
        rig.clock.advance(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 100));
        // 15 g target / 50 ml per mark = 0.3 marks, labelled as an estimate.
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-big-target'))).data,
          '≈ 0.3',
        );
        final String unit = tester
            .widget<Text>(find.byKey(const Key('guided-target-unit')))
            .data!;
        expect(unit, contains(kGuidedApproxLabel));
        expect(unit, contains('≈ 1.2 ขีด (60 g)'));

        // Target pacing still runs in no-scale mode (step 2 at 45 s).
        rig.clock.advance(const Duration(seconds: 42));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.widget<Text>(find.byKey(const Key('guided-step-label'))).data,
          startsWith('ขั้น 2/5'),
        );
        // Step feedback caption stays honest about being approximate.
        expect(find.text('เทียบกับเป้าประมาณตอนจบขั้น'), findsOneWidget);

        // Finish: strikes + approx badge + estimate summary.
        rig.clock.advance(const Duration(seconds: 165));
        await tester.pump(const Duration(milliseconds: 100));
        await _pumpRoute(tester);
        await _pumpAsync(tester);
        expect(find.byKey(const Key('guided-finish-approx-badge')), findsOneWidget);
        final String finishApprox = tester
            .widget<Text>(find.byKey(const Key('guided-finish-approx-text')))
            .data!;
        expect(finishApprox, contains('≈ 4 ช้อน'));
        expect(finishApprox, contains('≈ 6 ขีด'));
        expect(finishApprox, contains(kGuidedApproxLabel));

        await _unmount(tester);
      },
    );
  });
}
