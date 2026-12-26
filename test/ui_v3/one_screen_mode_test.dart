import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/brew/scale_mode.dart';
import 'package:dropa/guided/guided_brew_engine.dart';
import 'package:dropa/guided/guided_log.dart';
import 'package:dropa/guided/guided_services.dart';
import 'package:dropa/main.dart';
import 'package:dropa/recipes/drip_recipe.dart';
import 'package:dropa/ui_v3/ble_connect_page.dart';
import 'package:dropa/ui_v3/brew_v3_background_store.dart';
import 'package:dropa/ui_v3/brew_v3_screen.dart';
import 'package:dropa/ui_v3/brew_v3_state.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_view.dart';

import '../ble/fake_ble_gateway.dart';

class _MemModeStore implements ScaleModeStore {
  _MemModeStore([this.mode]);
  ScaleMode? mode;

  @override
  Future<ScaleMode?> loadMode() async => mode;

  @override
  Future<void> saveMode(ScaleMode next) async {
    mode = next;
  }
}

class _MemBgStore implements BrewBackgroundStore {
  @override
  Future<BrewBackgroundSelection?> loadBackground() async => null;
  @override
  Future<bool?> loadLightOn() async => true;
  @override
  Future<BrewBackgroundSelection?> pickAndSaveBackgroundImage() async => null;
  @override
  Future<void> saveBackground(BrewBackgroundSelection selection) async {}
  @override
  Future<void> saveLightOn(bool value) async {}
}

class _MemGuidedStore implements GuidedStore {
  List<GuidedBrewEntry> entries = <GuidedBrewEntry>[];
  GuidedSettings settings = const GuidedSettings();

  @override
  Future<List<GuidedBrewEntry>> loadEntries() async =>
      List<GuidedBrewEntry>.of(entries);

  @override
  Future<void> saveEntries(List<GuidedBrewEntry> next) async {
    entries = List<GuidedBrewEntry>.of(next);
  }

  @override
  Future<GuidedSettings> loadSettings() async => settings;

  @override
  Future<void> saveSettings(GuidedSettings next) async {
    settings = next;
  }
}

class _FakeSpeaker implements GuidedSpeaker {
  final List<String> spoken = <String>[];
  @override
  Future<void> speak(String text) async => spoken.add(text);
  @override
  Future<void> stop() async {}
}

class _FakeWakeLock implements GuidedWakeLock {
  final List<bool> events = <bool>[];

  @override
  Future<void> enable() async => events.add(true);

  @override
  Future<void> disable() async => events.add(false);
}

class _TestClock {
  DateTime now = DateTime.utc(2026, 12, 26, 14, 0, 0);
  DateTime call() => now;
  void advance(Duration d) => now = now.add(d);
}

DripRecipeBook _book() => DripRecipeBook.parse(
  File('assets/recipes/dropa_recipes.json').readAsStringSync(),
);

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets(
    'first launch shows mode picker with 2 large cards and no-scale link; '
    'persists chosen mode',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final _MemModeStore modeStore = _MemModeStore();
      final FakeBleGateway gw = FakeBleGateway();
      addTearDown(gw.dispose);

      final _FakeWakeLock wakeLock = _FakeWakeLock();
      await tester.pumpWidget(
        DropaApp(
          bleGateway: gw,
          bleExportStore: FakeBleExportStore(),
          scaleModeStore: modeStore,
          wakeLock: wakeLock,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(wakeLock.events, <bool>[true]);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(wakeLock.events, <bool>[true, false]);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(wakeLock.events, <bool>[true, false, true]);
      await tester.pump();

      expect(find.byKey(const Key('scale-mode-picker-page')), findsOneWidget);
      expect(find.byKey(const Key('mode-pick-bluetooth')), findsOneWidget);
      expect(find.byKey(const Key('mode-pick-plain')), findsOneWidget);
      expect(find.byKey(const Key('mode-pick-noscale')), findsOneWidget);
      expect(find.text('ตาชั่งบลูทูธ'), findsOneWidget);
      expect(find.text('ตาชั่งธรรมดา'), findsOneWidget);
      expect(find.text('ไม่มีตาชั่ง (ตวงประมาณ)'), findsOneWidget);
      // No BLE scan happens before user picks Bluetooth mode.
      expect(gw.startScanCalls, 0);

      // Pick plain scale -> enters single Brew screen, persists, never scans BLE.
      await tester.tap(find.byKey(const Key('mode-pick-plain')));
      await tester.pump();
      await tester.pump();

      expect(modeStore.mode, ScaleMode.plainScale);
      expect(find.byType(BrewV3View), findsOneWidget);
      expect(find.text('ตาชั่งธรรมดา'), findsOneWidget);
      expect(find.byKey(const Key('brew-mode-chevron')), findsOneWidget);
      expect(find.byKey(const Key('brew-mode-chip')), findsNothing);
      expect(find.text('DEMO'), findsNothing);
      expect(find.byKey(const Key('brew-guided-button')), findsNothing);
      expect(find.text('กำลังหา'), findsNothing);
      expect(gw.startScanCalls, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(wakeLock.events.last, isFalse);
    },
  );

  testWidgets(
    'plainScale mode runs on single Brew screen with dose 8–40 g, countdown, '
    'plan chart, recommended flow, pause/resume/cancel, finish sheet saving '
    'without per-step outcome while preserving old logbook entries',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final _TestClock clock = _TestClock();
      final _FakeSpeaker speaker = _FakeSpeaker();
      final _MemModeStore modeStore = _MemModeStore(ScaleMode.plainScale);
      final _MemGuidedStore guidedStore = _MemGuidedStore()
        ..entries = <GuidedBrewEntry>[
          const GuidedBrewEntry(
            id: 'old_entry',
            createdAt: '2026-12-24T10:00:00.000Z',
            dateLabel: '24/12/2569',
            recipeId: 'kasuya2016',
            recipeName: 'Old Log Entry',
            doseGrams: 20,
            totalWaterGrams: 300,
            elapsedSeconds: 210,
            taste: GuidedTaste.balanced,
            note: 'legacy note',
            noScale: false,
            gramsPerSpoon: 5,
            mlPerMark: 50,
            steps: <GuidedStepLog>[
              GuidedStepLog(
                index: 0,
                targetGrams: 60,
                action: 'bloom',
                outcome: GuidedPourOutcome.justRight,
              ),
            ],
          ),
        ];

      final FakeBleGateway gw = FakeBleGateway();
      addTearDown(gw.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: BrewV3Screen(
            backgroundStore: _MemBgStore(),
            bleGateway: gw,
            bleExportStore: FakeBleExportStore(),
            scaleModeStore: modeStore,
            initialScaleMode: ScaleMode.plainScale,
            guidedStore: guidedStore,
            recipeBook: _book(),
            voiceSpeaker: speaker,
            guidedClock: clock.call,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Open recipes and pick Kasuya; adjust dose +0.5 g before starting.
      await tester.tap(find.byKey(const Key('brew-recipes-button')));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('recipe-card-jaafar2026')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('recipe-dose-card')), findsOneWidget);
      await tester.tap(find.byKey(const Key('recipe-dose-plus')));
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-dose-value'))).data,
        '15.5 g',
      );
      await tester.tap(find.byKey(const Key('recipe-apply-button')));
      await _settle(tester);

      // Plan chart & target mode headline are active; no real weight claim.
      final BrewV3View view = tester.widget<BrewV3View>(find.byType(BrewV3View));
      expect(view.liveState!.value.isTargetMode, isTrue);
      expect(view.liveState!.value.targetBadgeText, 'เป้า');
      expect(view.liveState!.value.rightLabel, 'ความเร็วแนะนำ');
      expect(view.chartListenable!.value.isPlanMode, isTrue);
      expect(find.text('แผนการริน'), findsOneWidget);
      expect(find.text('แผนการริน (ไม่ใช่ค่าน้ำหนักจริง)'), findsOneWidget);
      expect(find.byKey(const Key('brew-hud-temp')), findsOneWidget);
      expect(find.byKey(const Key('brew-hud-action')), findsOneWidget);
      expect(find.byKey(const Key('brew-voice-toggle-icon')), findsOneWidget);
      // Compact recipe bar avoids duplicating HUD metric tiles.
      expect(find.byKey(const Key('brew-recipe-target-tile')), findsNothing);
      expect(find.byKey(const Key('brew-recipe-temp-tile')), findsNothing);
      expect(find.byKey(const Key('brew-recipe-countdown-tile')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('brew-recipe-status'))).data,
        'พร้อมเริ่ม',
      );
      expect(find.text('รอเชื่อมต่อตาชั่ง'), findsNothing);
      expect(find.text('ยังไม่มีตัวจับเวลา'), findsNothing);
      expect(gw.startScanCalls, 0);

      // Press Start -> 3s countdown -> timer starts without any scale weight.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      expect(find.text('Stop'), findsOneWidget);
      expect(find.textContaining('เริ่มใน 3'), findsOneWidget);

      clock.advance(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 150));

      // Pause / resume via Stop dialog.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('guided-stop-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('guided-stop-resume')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Advance past total recipe time -> finish sheet pops on main screen.
      clock.advance(const Duration(seconds: 200));
      await tester.pump(const Duration(milliseconds: 150));
      await _settle(tester);
      expect(find.byKey(const Key('guided-finish-sheet')), findsOneWidget);
      // No per-step "น้อยไป/พอดี/เกิน" controls.
      expect(find.text('น้อยไป'), findsNothing);
      expect(find.text('เกิน'), findsNothing);

      await tester.tap(find.byKey(const Key('finish-taste-balanced')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('finish-sheet-save')));
      await _settle(tester);

      // Old entry preserved AND new entry appended with null per-step outcomes.
      expect(guidedStore.entries, hasLength(2));
      expect(guidedStore.entries.first.recipeName, 'Old Log Entry');
      expect(
        guidedStore.entries.first.steps.single.outcome,
        GuidedPourOutcome.justRight,
      );
      expect(guidedStore.entries.last.taste, GuidedTaste.balanced);
      expect(
        guidedStore.entries.last.steps.every((GuidedStepLog s) => s.outcome == null),
        isTrue,
      );

      // Top-left mode sheet opens logbook & allows switching to noScale mode.
      await tester.tap(find.byKey(const Key('brew-connect-button')));
      await _settle(tester);
      expect(find.byKey(const Key('scale-mode-sheet')), findsOneWidget);
      expect(find.byKey(const Key('sheet-open-logbook')), findsOneWidget);
      expect(find.byKey(const Key('sheet-grams-per-spoon')), findsOneWidget);
      expect(find.byKey(const Key('sheet-ml-per-mark')), findsOneWidget);

      await tester.tap(find.byKey(const Key('sheet-mode-no_scale')));
      await _settle(tester);
      expect(find.text('ไม่มีตาชั่ง'), findsOneWidget);
      final BrewViewState noScaleState = tester
          .widget<BrewV3View>(find.byType(BrewV3View))
          .liveState!
          .value;
      expect(noScaleState.isNoScale, isTrue);
      expect(noScaleState.targetBadgeText, 'เป้า · ค่าประมาณ');
      expect(noScaleState.noScaleHeadlineOverride, contains('ขีด'));
      expect(noScaleState.displayText, '--');
      expect(noScaleState.modeBadgeDotColor, const Color(0xFF5BC0EB));
      expect(find.byKey(const Key('brew-ble-subtitle-hotspot')), findsNothing);
      expect(gw.startScanCalls, 0);

      // Switching to Bluetooth mode exposes direct subtitle shortcut to BLE page.
      await tester.tap(find.byKey(const Key('brew-connect-button')));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('sheet-mode-bluetooth')));
      await _settle(tester);
      expect(find.byKey(const Key('brew-ble-subtitle-hotspot')), findsOneWidget);
      await tester.tap(find.byKey(const Key('brew-ble-subtitle-hotspot')));
      await _settle(tester);
      expect(find.byType(BleConnectPage), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
