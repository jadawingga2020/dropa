import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/guided/guided_brew_engine.dart';
import 'package:dropa/guided/guided_log.dart';
import 'package:dropa/recipes/drip_recipe.dart';
import 'package:dropa/ui_v3/brew_v3_state.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_tokens.dart';
import 'package:dropa/ui_v3/brew_v3_view.dart';
import 'package:dropa/ui_v3/guided_brew_page.dart';
import 'package:dropa/ui_v3/guided_finish_page.dart';
import 'package:dropa/ui_v3/guided_home_page.dart';
import 'package:dropa/ui_v3/guided_logbook_page.dart';

import '../guided/guided_test_support.dart';
import 'test_support.dart';

/// Screenshot harness for guided drip mode ("โหมดนำดริป"). Every capture uses
/// the real bundled recipes, the fake wall clock, recorded fake services and
/// the on-device fonts (via [loadBrewV3TestFonts]) — no Bluetooth, no real
/// scale data, no real TTS.
final Directory _outDir = Directory('docs/ui_v3/progress');

void main() {
  late DripRecipeBook book;
  late DripRecipe kasuya;
  late DripRecipe medina;
  late DripRecipe wolfl;
  late DripRecipe peng;

  setUpAll(() async {
    await loadBrewV3TestFonts();
    if (!_outDir.existsSync()) {
      _outDir.createSync(recursive: true);
    }
    book = loadGuidedRecipeBook();
    kasuya = book.byId('kasuya2016')!;
    medina = book.byId('medina2023')!;
    wolfl = book.byId('wolfl2024')!;
    peng = book.byId('peng2025')!;
  });

  testWidgets('guided — Brew screen entry pill', (WidgetTester tester) async {
    const BrewViewState realReady = BrewViewState(
      demoMode: false,
      lightOn: true,
      weightGrams: null,
      elapsed: null,
      flowGramsPerSecond: null,
      targetGrams: null,
      doseGrams: null,
      isBrewing: false,
      primaryLabel: kBrewV3StartLabel,
      canReset: false,
    );
    await _capturePage(
      tester,
      fileName: 'guided_01_brew_entry.png',
      size: const Size(430, 860),
      child: _theme(
        BrewV3View(
          state: realReady,
          phaseTurns: const AlwaysStoppedAnimation<double>(0.0),
          onLampTap: _noop,
          onConnect: _noop,
          onToggleMode: _noop,
          onOpenGuided: _noop,
          onPrimary: null,
          onReset: null,
          onOpenRecipes: _noop,
          onBackgroundLongPress: _noop,
        ),
      ),
    );
  });

  testWidgets('guided — pre-brew home (scale, estimated, light, no-scale)', (
    WidgetTester tester,
  ) async {
    // 02 — Kasuya, 20 g, scale mode, dark Studio Black: recipe, temp, grind,
    // ratio, dose stepper, scaled cumulative targets for all 5 steps.
    final GuidedTestRig rig = GuidedTestRig();
    await _capturePage(
      tester,
      fileName: 'guided_02_home_kasuya.png',
      size: const Size(430, 1200),
      child: _home(
        rig,
        book,
        BrewBackgroundSelection.studioBlack,
        kasuya.id,
      ),
    );

    // 03 — Medina (timing_estimated) on the light Matcha theme: the
    // "เวลาโดยประมาณ" badge is visible next to the recipe.
    final GuidedTestRig rigLight = GuidedTestRig();
    await _capturePage(
      tester,
      fileName: 'guided_03_home_medina_light.png',
      size: const Size(430, 1200),
      child: _home(
        rigLight,
        book,
        const BrewBackgroundSelection.theme(4),
        medina.id,
      ),
    );

    // 04 — No-scale spoon / pitcher-mark mode: "ค่าประมาณ" badge + caption,
    // user-set grams per spoon and ml per mark, estimates per step.
    final GuidedTestRig rigNoScale = GuidedTestRig();
    await _capturePage(
      tester,
      fileName: 'guided_04_home_noscale.png',
      size: const Size(430, 1460),
      child: _home(
        rigNoScale,
        book,
        BrewBackgroundSelection.studioBlack,
        kasuya.id,
      ),
      beforeCapture: () async {
        await tester.tap(find.byKey(const Key('guided-mode-noscale')));
        await _pumpFrames(tester);
      },
    );
  });

  testWidgets('guided — brewing screens', (WidgetTester tester) async {
    // 05 — Kasuya pouring, 3 s in: big moving target 15 g / step target 60 g,
    // 42 s countdown, "ริน" phase, clearly labelled as a target. No graph.
    final GuidedTestRig rig = GuidedTestRig();
    await _capturePage(
      tester,
      fileName: 'guided_05_brew_pouring.png',
      size: const Size(430, 820),
      child: _brewPage(
        rig,
        GuidedPlan.scale(kasuya, 20),
        background: BrewBackgroundSelection.studioBlack,
      ),
      beforeCapture: () async {
        rig.clock.advance(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 150));
      },
    );

    // 06 — Kasuya at 50 s (step 2/5, hold phase after pouring, target 85 g,
    // 40 s countdown) on the light Matcha theme with step feedback "พอดี".
    final GuidedTestRig rigLight = GuidedTestRig();
    await _capturePage(
      tester,
      fileName: 'guided_06_brew_light_feedback.png',
      size: const Size(430, 820),
      child: _brewPage(
        rigLight,
        GuidedPlan.scale(kasuya, 20),
        background: const BrewBackgroundSelection.theme(4),
      ),
      beforeCapture: () async {
        rigLight.clock.advance(const Duration(seconds: 50));
        await tester.pump(const Duration(milliseconds: 150));
        await tester.tap(find.byKey(const Key('guided-feedback-justRight')));
        await _pumpFrames(tester);
      },
    );

    // 07 — No-scale brew, 3 s in: big target in pitcher marks (≈ 0.3) with
    // "ค่าประมาณ" badge, spoon/mark info and approximate target caption.
    final GuidedTestRig rigNoScale = GuidedTestRig();
    await _capturePage(
      tester,
      fileName: 'guided_07_brew_noscale.png',
      size: const Size(430, 820),
      child: _brewPage(
        rigNoScale,
        GuidedPlan.scale(kasuya, 20),
        background: BrewBackgroundSelection.studioBlack,
        noScale: true,
      ),
      beforeCapture: () async {
        rigNoScale.clock.advance(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 150));
      },
    );

    // 08 — Medina (timing_estimated) while brewing, 6 s in: "เวลาโดยประมาณ"
    // badge in the brew header, target 30 g of 50 g step 1.
    final GuidedTestRig rigMedina = GuidedTestRig();
    await _capturePage(
      tester,
      fileName: 'guided_08_brew_medina_estimated.png',
      size: const Size(430, 810),
      child: _brewPage(
        rigMedina,
        GuidedPlan.scale(medina, 15.5),
        background: BrewBackgroundSelection.studioBlack,
      ),
      beforeCapture: () async {
        rigMedina.clock.advance(const Duration(seconds: 6));
        await tester.pump(const Duration(milliseconds: 150));
      },
    );
  });

  testWidgets('guided — finish, taste advice and logbook', (
    WidgetTester tester,
  ) async {
    // 09 — Finish page: per-step results (น้อยไป / พอดี / เกิน / ไม่ได้ระบุ),
    // taste "ขมไป" -> single advice, note filled in.
    final GuidedTestRig rig = GuidedTestRig();
    await _capturePage(
      tester,
      fileName: 'guided_09_finish.png',
      size: const Size(430, 975),
      child: _theme(
        GuidedFinishPage(
          background: BrewBackgroundSelection.studioBlack,
          plan: GuidedPlan.scale(kasuya, 20),
          outcomes: const <GuidedPourOutcome?>[
            GuidedPourOutcome.under,
            GuidedPourOutcome.justRight,
            GuidedPourOutcome.over,
            null,
            null,
          ],
          elapsedSeconds: 210,
          settings: const GuidedSettings(),
          noScale: false,
          store: rig.store,
          clock: rig.clock.call,
        ),
      ),
      beforeCapture: () async {
        await tester.tap(find.byKey(const Key('guided-taste-bitter')));
        await _pumpFrames(tester);
        await tester.enterText(
          find.byKey(const Key('guided-note-field')),
          'ดอกไม้กลาง หวานปลาย ครั้งหน้าลดอุณหภูมิ 1 °C',
        );
        await _pumpFrames(tester);
      },
    );

    // 10 — Finish page in no-scale mode: "ค่าประมาณ" badge + spoon / mark
    // estimate summary, taste "จางไป" -> single advice.
    final GuidedTestRig rigNoScale = GuidedTestRig();
    await _capturePage(
      tester,
      fileName: 'guided_10_finish_noscale.png',
      size: const Size(430, 970),
      child: _theme(
        GuidedFinishPage(
          background: BrewBackgroundSelection.studioBlack,
          plan: GuidedPlan.scale(medina, 12),
          outcomes: const <GuidedPourOutcome?>[
            GuidedPourOutcome.under,
            GuidedPourOutcome.justRight,
            null,
            null,
            null,
          ],
          elapsedSeconds: 140,
          settings: const GuidedSettings(gramsPerSpoon: 7, mlPerMark: 40),
          noScale: true,
          store: rigNoScale.store,
          clock: rigNoScale.clock.call,
        ),
      ),
      beforeCapture: () async {
        await tester.tap(find.byKey(const Key('guided-taste-weak')));
        await _pumpFrames(tester);
      },
    );

    // 11 — Logbook list (newest first) with mixed scale / no-scale entries.
    final GuidedTestRig rigList = GuidedTestRig(
      entries: <GuidedBrewEntry>[
        buildGuidedBrewEntry(
          id: 'g1',
          createdAt: DateTime(2026, 12, 21, 8, 10),
          plan: GuidedPlan.scale(peng, 15),
          outcomes: const <GuidedPourOutcome?>[
            GuidedPourOutcome.justRight,
            GuidedPourOutcome.justRight,
            GuidedPourOutcome.justRight,
            GuidedPourOutcome.justRight,
          ],
          elapsedSeconds: 150,
          settings: const GuidedSettings(),
          noScale: false,
          taste: GuidedTaste.balanced,
          note: 'หอมสะอาด',
        ),
        buildGuidedBrewEntry(
          id: 'g2',
          createdAt: DateTime(2026, 12, 23, 7, 45),
          plan: GuidedPlan.scale(wolfl, 17),
          outcomes: const <GuidedPourOutcome?>[
            GuidedPourOutcome.over,
            GuidedPourOutcome.justRight,
            GuidedPourOutcome.justRight,
            GuidedPourOutcome.under,
          ],
          elapsedSeconds: 140,
          settings: const GuidedSettings(),
          noScale: false,
          taste: GuidedTaste.bitter,
          note: 'ปลายขม',
        ),
        buildGuidedBrewEntry(
          id: 'g3',
          createdAt: DateTime(2026, 12, 24, 9, 30),
          plan: GuidedPlan.scale(medina, 12),
          outcomes: const <GuidedPourOutcome?>[
            GuidedPourOutcome.under,
            GuidedPourOutcome.justRight,
            GuidedPourOutcome.justRight,
            null,
            null,
          ],
          elapsedSeconds: 140,
          settings: const GuidedSettings(gramsPerSpoon: 7, mlPerMark: 40),
          noScale: true,
          taste: GuidedTaste.weak,
          note: 'จางไปหน่อย',
        ),
      ],
    );
    await _capturePage(
      tester,
      fileName: 'guided_11_logbook_list.png',
      size: const Size(430, 420),
      child: _theme(
        GuidedLogbookPage(
          background: BrewBackgroundSelection.studioBlack,
          store: rigList.store,
        ),
      ),
    );

    // 12 — Logbook detail for the no-scale entry: "ค่าประมาณ" badge, taste +
    // single advice, note, per-step results, "ชงซ้ำ" and delete.
    await _capturePage(
      tester,
      fileName: 'guided_12_logbook_detail.png',
      size: const Size(430, 665),
      child: _theme(
        GuidedLogbookPage(
          background: BrewBackgroundSelection.studioBlack,
          store: rigList.store,
        ),
      ),
      beforeCapture: () async {
        await tester.tap(find.byKey(const Key('guided-log-entry-tap-0')));
        await _pumpFrames(tester);
      },
    );
  });
}

Widget _theme(Widget home) {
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

Widget _home(
  GuidedTestRig rig,
  DripRecipeBook book,
  BrewBackgroundSelection background,
  String recipeId,
) {
  return _theme(
    GuidedHomePage(
      background: background,
      store: rig.store,
      services: rig.services,
      recipeBook: book,
      clock: rig.clock.call,
      initialRecipeId: recipeId,
    ),
  );
}

Widget _brewPage(
  GuidedTestRig rig,
  GuidedPlan plan, {
  required BrewBackgroundSelection background,
  bool noScale = false,
}) {
  return _theme(
    GuidedBrewPage(
      background: background,
      plan: plan,
      settings: const GuidedSettings(),
      noScale: noScale,
      store: rig.store,
      services: rig.services,
      clock: rig.clock.call,
    ),
  );
}

Future<void> _pumpFrames(WidgetTester tester, [int times = 6]) async {
  for (int i = 0; i < times; i++) {
    await tester.pump();
  }
}

Future<void> _capturePage(
  WidgetTester tester, {
  required String fileName,
  required Widget child,
  required Size size,
  Future<void> Function()? beforeCapture,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final GlobalKey boundaryKey = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key: boundaryKey, child: child));
  await _pumpFrames(tester, 8);
  if (beforeCapture != null) {
    await beforeCapture();
    await _pumpFrames(tester, 4);
  }

  final RenderRepaintBoundary boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late Uint8List png;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 1.0);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    png = data!.buffer.asUint8List();
  });

  final File out = File('${_outDir.path}/$fileName');
  out.writeAsBytesSync(png);
  // ignore: avoid_print
  print('captured ${out.path} (${png.lengthInBytes} bytes)');
  expect(png.isNotEmpty, isTrue);

  // Unmount so the guided brew timer / wake lock are torn down cleanly.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void _noop() {}
