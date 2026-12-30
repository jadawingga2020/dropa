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

void main() {
  setUpAll(() async {
    await loadBrewV3TestFonts();
  });

  testWidgets('selector renders ONLY Lampang Rooster 3 sets & เหยือกดริปกาแฟ tab', (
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
              LampangRoosterColorway.blackGold,
            ),
            store: store,
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final BuildContext ctx = tester.element(
        find.byType(DripperShowerCustomizerPage),
      );
      for (final LampangRoosterColorway c in LampangRoosterColorway.values) {
        await precacheImage(AssetImage(c.assembledSideAsset), ctx);
        await precacheImage(AssetImage(c.dripperTopAsset), ctx);
        await precacheImage(AssetImage(c.serverAsset), ctx);
      }
      await precacheImage(const AssetImage(kClearSwitchDripperSideAsset), ctx);
      await precacheImage(const AssetImage(kClearSwitchDripperTopAsset), ctx);
      await precacheImage(const AssetImage(kClearGlassServerAsset), ctx);
    });
    await tester.pumpAndSettle();

    // Confirm old 10-dripper section and "ชาวเวอร์" tab are completely gone.
    expect(find.byKey(const Key('gear-lampang-card')), findsOneWidget);
    expect(find.text('ดริปเปอร์ 10 แบบ'), findsNothing);
    expect(find.text('ชาวเวอร์'), findsNothing);
    expect(find.text('เหยือกดริปกาแฟ'), findsOneWidget);
    await _saveCapture(tester, captureKey, '01_lampang_black_side.png');

    // Top-down spiral rib preview.
    await tester.tap(find.byKey(const Key('gear-angle-top')));
    await tester.pumpAndSettle();
    await _saveCapture(tester, captureKey, '02_lampang_black_top.png');

    // Switch to Cream Glossy colorway.
    await tester.tap(find.byKey(const Key('gear-lampang-lampang_cream')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gear-angle-side')));
    await tester.pumpAndSettle();
    await _saveCapture(tester, captureKey, '03_lampang_cream_side.png');

    // Switch to "เหยือกดริปกาแฟ" tab showing the 3 Special Edition carafes.
    await tester.tap(find.byKey(const Key('gear-tab-carafe')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gear-carafe-card')), findsOneWidget);
    expect(find.byKey(const Key('gear-carafe-hero-image')), findsOneWidget);
    expect(find.text('ชาวเวอร์ 10 รูปแบบ'), findsNothing);
    await _saveCapture(tester, captureKey, '04_carafe_tab_cream.png');

    // Tap Black Gold carafe.
    await tester.tap(find.byKey(const Key('gear-carafe-lampang_black')));
    await tester.pumpAndSettle();
    await _saveCapture(tester, captureKey, '05_carafe_tab_black.png');

    // Tap Clear Glass carafe option.
    await tester.tap(find.byKey(const Key('gear-carafe-clear-glass')));
    await tester.pumpAndSettle();
    expect(find.textContaining('เหยือกแก้วใส'), findsWidgets);
    await _saveCapture(tester, captureKey, '11_clear_carafe.png');

    // Switch back to Dripper tab to inspect Clear Glass Switch Dripper (side & top).
    await tester.tap(find.byKey(const Key('gear-tab-dripper')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gear-clear-dripper-hero-image')), findsOneWidget);
    await _saveCapture(tester, captureKey, '09_clear_dripper_side.png');

    await tester.tap(find.byKey(const Key('gear-angle-top')));
    await tester.pumpAndSettle();
    await _saveCapture(tester, captureKey, '10_clear_dripper_top.png');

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

  testWidgets('apply button saves active config and pops selected gear', (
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
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('gear-lampang-lampang_white')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('gear-apply-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(popped, isNotNull);
    expect(popped!.isLampangEdition, isTrue);
    expect(popped!.lampangColorway, LampangRoosterColorway.whiteSpeckled);
    expect(store.active, popped);
  });

  testWidgets('BrewV3View renders all 3 clean Lampang studio scenes without cups or shower bar', (
    WidgetTester tester,
  ) async {
    final GlobalKey captureKey = GlobalKey();
    tester.view.physicalSize = const Size(430, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final (LampangRoosterColorway c, String out)
        in <(LampangRoosterColorway, String)>[
      (LampangRoosterColorway.blackGold, '06_brew_scene_lampang_black.png'),
      (LampangRoosterColorway.creamGlossy, '07_brew_scene_lampang_cream.png'),
      (LampangRoosterColorway.whiteSpeckled, '08_brew_scene_lampang_white.png'),
    ]) {
      final BrewGearConfig gear = BrewGearConfig.lampang(c);
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: captureKey,
            child: BrewV3View(
              state: const BrewViewState(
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
              ),
              phaseTurns: const AlwaysStoppedAnimation<double>(0.25),
              useStudioPhoto: true,
              gearConfig: gear,
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        final BuildContext ctx = tester.element(find.byType(BrewV3View));
        await precacheImage(AssetImage(c.studioSceneAsset), ctx);
      });
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const Key('brew-scene-gear-overlay')), findsOneWidget);
      expect(find.byKey(const Key('brew-scene-lampang-assembled')), findsOneWidget);
      expect(find.byKey(const Key('brew-scene-custom-shower')), findsNothing);
      await _saveCapture(tester, captureKey, out);
    }

    // Clear Glass Switch Dripper + Clear Glass Range Server studio scene.
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: captureKey,
          child: const BrewV3View(
            state: BrewViewState(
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
            ),
            phaseTurns: AlwaysStoppedAnimation<double>(0.25),
            useStudioPhoto: true,
            gearConfig: BrewGearConfig.clearGlass,
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final BuildContext ctx = tester.element(find.byType(BrewV3View));
      await precacheImage(const AssetImage(kBrewStudioClearSwitchAsset), ctx);
    });
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('brew-scene-gear-overlay')), findsOneWidget);
    expect(find.byKey(const Key('brew-scene-clear-glass-set')), findsOneWidget);
    await _saveCapture(tester, captureKey, '12_brew_scene_clear_glass.png');
  });

  testWidgets('GuidedLogbookPage persists and shows brewGear card', (
    WidgetTester tester,
  ) async {
    final _MemoryGuidedStore store = _MemoryGuidedStore();
    final BrewGearConfig gear = BrewGearConfig.lampang(
      LampangRoosterColorway.blackGold,
    );
    final GuidedBrewEntry entry = GuidedBrewEntry(
      id: 'g1',
      createdAt: '2026-12-30T11:50:00Z',
      dateLabel: '30/12/2569',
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
    await tester.tap(find.byKey(const Key('guided-log-entry-tap-0')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('guided-log-detail-gear-card')), findsOneWidget);
    expect(find.textContaining('เหยือกเข้าชุด'), findsOneWidget);
  });
}
