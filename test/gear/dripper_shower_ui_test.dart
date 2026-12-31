import 'dart:io';
import 'dart:ui' as ui;

import 'package:dropa/gear/dripper_shower_models.dart';
import 'package:dropa/gear/dripper_shower_store.dart';
import 'package:dropa/guided/guided_log.dart';
import 'package:dropa/ui_v3/brew_v3_state.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_view.dart';
import 'package:dropa/ui_v3/dripper_shower_customizer_page.dart';
import 'package:dropa/ui_v3/guided_logbook_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../ui_v3/test_support.dart';

class _MemoryGuidedStore implements GuidedStore {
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

Future<void> _saveCapture(
  WidgetTester tester,
  GlobalKey key,
  String filename,
) async {
  await tester.runAsync(() async {
    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final Directory dir = Directory('build/gear_preview')
      ..createSync(recursive: true);
    File('${dir.path}/$filename').writeAsBytesSync(
      bytes!.buffer.asUint8List(),
    );
  });
}

Future<void> _precacheAllGear(WidgetTester tester, BuildContext ctx) async {
  await tester.runAsync(() async {
    const List<String> assets = <String>[
      'assets/images/brew_studio_option_c.jpg',
      kBrewStudioEmptyScaleAsset,
      kBrewStudioClearSwitchAsset,
      kClearSwitchDripperFilledSideAsset,
      kClearSwitchDripperTopAsset,
      kClearGlassServerAsset,
      kClearGlassServerCutoutAsset,
      kStandardV60DripperCutoutAsset,
      kStandardGlassServerCutoutAsset,
      kStandardV60StandThumbAsset,
      kStandardGlassServerThumbAsset,
      kWalnutCollarAsset,
    ];
    for (final String p in assets) {
      await precacheImage(AssetImage(p), ctx);
    }
    for (final LampangRoosterColorway c in LampangRoosterColorway.values) {
      await precacheImage(AssetImage(c.coneSideAsset), ctx);
      await precacheImage(AssetImage(c.dripperTopAsset), ctx);
      await precacheImage(AssetImage(c.serverAsset), ctx);
      await precacheImage(AssetImage(c.studioSceneAsset), ctx);
    }
  });
}

void main() {
  setUpAll(() async {
    await loadBrewV3TestFonts();
  });

  testWidgets('selector enforces matched real-studio sets with live previews', (
    WidgetTester tester,
  ) async {
    final MemoryBrewGearStore store = MemoryBrewGearStore();
    final GlobalKey captureKey = GlobalKey();

    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: captureKey,
          child: DripperShowerCustomizerPage(
            initialConfig: BrewGearConfig.lampang(
              LampangRoosterColorway.whiteSpeckled,
            ),
            store: store,
          ),
        ),
      ),
    );
    await _precacheAllGear(
      tester,
      tester.element(find.byType(DripperShowerCustomizerPage)),
    );
    await tester.pump(const Duration(milliseconds: 220));

    // Confirm matched set cards & clean labels (no 10-dripper clutter or shower tab).
    expect(find.byKey(const Key('gear-lampang-card')), findsOneWidget);
    expect(find.text('ดริปเปอร์ 10 แบบ'), findsNothing);
    expect(find.text('ชาวเวอร์'), findsNothing);
    expect(find.text('เหยือกดริปกาแฟ'), findsOneWidget);
    expect(find.text('อนิเมะชั่นสด'), findsOneWidget);
    await _saveCapture(tester, captureKey, '01_lampang_white_matched_picker.png');

    // Switch to Clear Glass Switch -> auto-pairs Clear Glass Server!
    await tester.tap(find.byKey(const Key('gear-dripper-clear-glass')));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const Key('gear-clear-dripper-hero-image')), findsOneWidget);
    await _saveCapture(tester, captureKey, '02_clear_switch_matched_picker.png');

    // Top-down Switch valve interior view.
    await tester.tap(find.byKey(const Key('gear-angle-top')));
    await tester.pump(const Duration(milliseconds: 220));
    await _saveCapture(tester, captureKey, '03_clear_switch_top_picker.png');

    // Switch to Standard V60 (+ black metal stand)!
    await tester.tap(find.byKey(const Key('gear-select-standard')));
    await tester.pump(const Duration(milliseconds: 220));
    await _saveCapture(tester, captureKey, '04_standard_v60_with_stand_picker.png');

    // Switch to Carafe tab and pick Lampang Black Gold -> auto-pairs Black Gold set!
    await tester.tap(find.byKey(const Key('gear-tab-carafe')));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.byKey(const Key('gear-carafe-lampang_black')));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const Key('gear-carafe-hero-image')), findsOneWidget);
    expect(find.textContaining('กาไก่ดำหางทอง'), findsWidgets);
    await _saveCapture(tester, captureKey, '05_carafe_tab_black_matched.png');

    // Save preset via dialog.
    await tester.tap(find.byKey(const Key('gear-save-preset-button')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.byKey(const Key('gear-preset-name-input')),
      'ชุดกาไก่ดำ',
    );
    await tester.tap(find.byKey(const Key('gear-preset-confirm-save')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(store.presets.length, 1);
    expect(store.presets.first.name, 'ชุดกาไก่ดำ');
  });

  testWidgets('apply button saves matched set and snaps server automatically', (
    WidgetTester tester,
  ) async {
    final MemoryBrewGearStore store = MemoryBrewGearStore();
    BrewGearConfig? popped;
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext ctx) => ElevatedButton(
              onPressed: () async {
                popped = await Navigator.of(ctx).push<BrewGearConfig>(
                  MaterialPageRoute<BrewGearConfig>(
                    builder: (_) => DripperShowerCustomizerPage(
                      initialConfig: BrewGearConfig.defaults,
                      store: store,
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.tap(find.byKey(const Key('gear-lampang-lampang_white')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('gear-tab-carafe')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('gear-carafe-clear-glass')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('gear-apply-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(popped, isNotNull);
    expect(popped!.activeDripper, DripperOption.clearSwitch);
    expect(popped!.activeServer, ServerOption.clearGlass);
    expect(popped!.isMixedSet, isFalse);
    expect(store.active, popped);
  });

  testWidgets('BrewV3View renders all 5 authentic matched studio scenes & preserves classic vector', (
    WidgetTester tester,
  ) async {
    final GlobalKey captureKey = GlobalKey();
    tester.view.physicalSize = const Size(430, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const BrewViewState activeBrew = BrewViewState(
      demoMode: true,
      lightOn: true,
      weightGrams: 185,
      elapsed: Duration(seconds: 105),
      flowGramsPerSecond: 3.2,
      targetGrams: 300,
      doseGrams: 20,
      isBrewing: true,
      primaryLabel: 'Stop',
      canReset: true,
    );

    final List<(BrewGearConfig, String, Key)> scenarios =
        <(BrewGearConfig, String, Key)>[
          (
            BrewGearConfig.lampang(LampangRoosterColorway.blackGold),
            '06_brew_scene_lampang_black.png',
            const Key('brew-scene-ceramic-gauge-layer'),
          ),
          (
            BrewGearConfig.lampang(LampangRoosterColorway.creamGlossy),
            '07_brew_scene_lampang_cream.png',
            const Key('brew-scene-ceramic-gauge-layer'),
          ),
          (
            BrewGearConfig.lampang(LampangRoosterColorway.whiteSpeckled),
            '08_brew_scene_lampang_white.png',
            const Key('brew-scene-ceramic-gauge-layer'),
          ),
          (
            BrewGearConfig.clearGlass,
            '10_brew_scene_clear_switch_filled_animated.png',
            const Key('brew-scene-clear-liquid-layer'),
          ),
        ];

    for (final (BrewGearConfig gear, String out, Key animKey) in scenarios) {
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: captureKey,
            child: BrewV3View(
              state: activeBrew,
              phaseTurns: const AlwaysStoppedAnimation<double>(0.25),
              useStudioPhoto: true,
              gearConfig: gear,
            ),
          ),
        ),
      );
      await _precacheAllGear(tester, tester.element(find.byType(BrewV3View)));
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.byKey(const Key('brew-scene-gear-overlay')), findsOneWidget);
      expect(find.byKey(animKey), findsOneWidget);
      expect(find.byKey(const Key('brew-scene-steam-layer')), findsOneWidget);
      await _saveCapture(tester, captureKey, out);
    }

    // Classic Vector ("ดั้งเดิม") mode on Sunset theme with custom gear active:
    // MUST preserve the original vector stand + V60 + glass server + ticks!
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: captureKey,
          child: BrewV3View(
            state: activeBrew,
            phaseTurns: const AlwaysStoppedAnimation<double>(0.25),
            useStudioPhoto: false,
            background: const BrewBackgroundSelection.theme(9),
            gearConfig: BrewGearConfig.lampang(
              LampangRoosterColorway.whiteSpeckled,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const Key('brew-scene-gear-overlay')), findsNothing);
    await _saveCapture(tester, captureKey, '13_classic_vector_sunset_preserved.png');

    // Standard Default ("สมจริง") mode with V60 + black metal stand!
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: captureKey,
          child: const BrewV3View(
            state: activeBrew,
            phaseTurns: AlwaysStoppedAnimation<double>(0.25),
            useStudioPhoto: true,
            gearConfig: BrewGearConfig.defaults,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const Key('brew-scene-gear-overlay')), findsNothing);
    await _saveCapture(tester, captureKey, '14_brew_scene_standard_with_stand.png');
  });

  testWidgets('GuidedLogbookPage persists and shows matched brewGear card', (
    WidgetTester tester,
  ) async {
    final _MemoryGuidedStore store = _MemoryGuidedStore();
    final BrewGearConfig gear = BrewGearConfig.lampang(
      LampangRoosterColorway.blackGold,
    );
    final GuidedBrewEntry entry = GuidedBrewEntry(
      id: 'g1',
      createdAt: '2026-12-31T07:15:00Z',
      dateLabel: '31/12/2569',
      recipeId: 'kasuya2016',
      recipeName: 'Tetsu Kasuya',
      doseGrams: 20,
      totalWaterGrams: 300,
      elapsedSeconds: 210,
      taste: null,
      note: 'หอมหวานมาก',
      noScale: false,
      gramsPerSpoon: 5,
      mlPerMark: 50,
      steps: const <GuidedStepLog>[],
      brewGear: gear,
    );
    await store.saveEntries(<GuidedBrewEntry>[entry]);

    final GuidedBrewEntry roundTrip = GuidedBrewEntry.fromJson(entry.toJson());
    expect(roundTrip.brewGear, gear);

    await tester.pumpWidget(
      MaterialApp(
        home: GuidedLogbookPage(
          store: store,
          background: BrewBackgroundSelection.studioBlack,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('กาไก่ลำปาง'), findsOneWidget);
    expect(find.textContaining('ดำหางทอง'), findsOneWidget);
    await tester.tap(find.byKey(const Key('guided-log-entry-tap-0')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('guided-log-detail-gear-card')), findsOneWidget);
  });
}
