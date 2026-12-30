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

  testWidgets('customizer renders Lampang Rooster, 10 drippers, 10 showers & saves', (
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
          child: Builder(
            builder: (BuildContext context) {
              return DripperShowerCustomizerPage(
                initialConfig: BrewGearConfig.lampang(
                  LampangRoosterColorway.blackGold,
                ),
                store: store,
              );
            },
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
        await precacheImage(AssetImage(c.dripperSideAsset), ctx);
        await precacheImage(AssetImage(c.dripperTopAsset), ctx);
        await precacheImage(AssetImage(c.serverAsset), ctx);
        if (c.cupAsset != null) {
          await precacheImage(AssetImage(c.cupAsset!), ctx);
        }
      }
    });
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('gear-lampang-card')), findsOneWidget);
    expect(find.text('รุ่นพิเศษ'), findsWidgets);
    expect(find.text(kSimulatedFlowDisclaimer), findsOneWidget);
    await _saveCapture(tester, captureKey, '01_lampang_black_side.png');

    // Switch preview angle to Top-Down.
    await tester.tap(find.byKey(const Key('gear-angle-top')));
    await tester.pump(const Duration(milliseconds: 200));
    await _saveCapture(tester, captureKey, '02_lampang_black_top.png');

    // Switch to Cream Glossy colorway.
    await tester.tap(find.byKey(const Key('gear-lampang-lampang_cream')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('gear-angle-side')));
    await tester.pump(const Duration(milliseconds: 200));
    await _saveCapture(tester, captureKey, '03_lampang_cream_side.png');

    // Scroll horizontal dripper list to #7 (Wave pleated), bring fully into view, and tap it.
    await tester.scrollUntilVisible(
      find.byKey(const Key('gear-dripper-card-wave_pleated')),
      180,
      scrollable: find.descendant(
        of: find.byKey(const Key('gear-dripper-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(
      find.byKey(const Key('gear-dripper-card-wave_pleated')),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('gear-dripper-card-wave_pleated')));
    await tester.pump(const Duration(milliseconds: 200));
    // Scroll back up so the hero preview clearly displays the selected Wave dripper.
    await tester.drag(find.byKey(const Key('gear-scroll-view')), const Offset(0, 300));
    await tester.pump(const Duration(milliseconds: 200));
    await _saveCapture(tester, captureKey, '04_custom_dripper_wave.png');

    // Switch to Shower tab, scroll horizontal list to #6 (Spiral) and tap it.
    await tester.tap(find.byKey(const Key('gear-tab-shower')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.scrollUntilVisible(
      find.byKey(const Key('gear-shower-card-spiral')),
      180,
      scrollable: find.descendant(
        of: find.byKey(const Key('gear-shower-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(
      find.byKey(const Key('gear-shower-card-spiral')),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('gear-shower-card-spiral')));
    await tester.pump(const Duration(milliseconds: 200));
    await _saveCapture(tester, captureKey, '05_shower_tab_spiral.png');

    // Save preset via dialog (use pump instead of pumpAndSettle because the
    // live spray preview runs a continuous repeating animation).
    await tester.tap(find.byKey(const Key('gear-save-preset-button')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
      find.byKey(const Key('gear-preset-name-input')),
      'ชุดคลื่นเกลียว',
    );
    await tester.tap(find.byKey(const Key('gear-preset-confirm-save')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(store.presets.length, 1);
    expect(store.presets.first.name, 'ชุดคลื่นเกลียว');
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

  testWidgets('BrewV3View renders all 3 Lampang studio scenes & custom dripper', (
    WidgetTester tester,
  ) async {
    final GlobalKey captureKey = GlobalKey();
    tester.view.physicalSize = const Size(430, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final (LampangRoosterColorway c, bool shower, String out)
        in <(LampangRoosterColorway, bool, String)>[
      (LampangRoosterColorway.blackGold, false, '06_brew_scene_lampang_black.png'),
      (LampangRoosterColorway.creamGlossy, false, '07_brew_scene_lampang_cream.png'),
      (LampangRoosterColorway.whiteSpeckled, false, '08_brew_scene_lampang_white.png'),
    ]) {
      final BrewGearConfig gear = BrewGearConfig.lampang(
        c,
        showerEnabled: shower,
        showerStyle: ShowerStyle.doubleRing,
        showerHeightMm: 46,
      );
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
      await _saveCapture(tester, captureKey, out);
    }

    // Also render a custom vector dripper (#7 Wave Pleated) on the clean empty studio scale.
    const BrewGearConfig waveGear = BrewGearConfig(
      dripperStyle: DripperStyle.wavePleated,
      material: DripperMaterial.ceramic,
      colorValue: 0xFFE8E3D8,
      ribStyle: DripperRibStyle.wave,
      holeType: DripperHoleType.singleLarge,
      showerEnabled: true,
      showerStyle: ShowerStyle.doubleRing,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: captureKey,
          child: const BrewV3View(
            state: BrewViewState(
              demoMode: true,
              lightOn: true,
              weightGrams: 120,
              elapsed: Duration(seconds: 65),
              flowGramsPerSecond: 2.8,
              targetGrams: 250,
              doseGrams: 16,
              isBrewing: true,
              primaryLabel: 'Stop',
              canReset: true,
            ),
            phaseTurns: AlwaysStoppedAnimation<double>(0.25),
            useStudioPhoto: true,
            gearConfig: waveGear,
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final BuildContext ctx = tester.element(find.byType(BrewV3View));
      await precacheImage(const AssetImage(kBrewStudioEmptyScaleAsset), ctx);
    });
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('brew-scene-custom-dripper')), findsOneWidget);
    expect(find.byKey(const Key('brew-scene-custom-shower')), findsOneWidget);
    await _saveCapture(tester, captureKey, '09_brew_scene_custom_wave.png');
  });

  testWidgets('GuidedLogbookPage persists and shows brewGear card', (
    WidgetTester tester,
  ) async {
    final _MemoryGuidedStore store = _MemoryGuidedStore();
    final BrewGearConfig gear = BrewGearConfig.lampang(
      LampangRoosterColorway.blackGold,
      showerEnabled: true,
      showerStyle: ShowerStyle.spiral,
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
    expect(find.textContaining('ถ้วยเล็ก 2 ใบ'), findsOneWidget);
  });
}
