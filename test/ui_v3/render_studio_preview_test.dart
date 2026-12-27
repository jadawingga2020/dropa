import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/ui_v3/brew_v3_chart.dart';
import 'package:dropa/ui_v3/brew_v3_state.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_view.dart';

import 'test_support.dart';

/// Local preview outputs (ignored via `.gitignore`'s `build/` rule).
const String _outDir = 'build/studio_preview';

Future<void> _capture(
  WidgetTester tester, {
  required String fileName,
  required BrewViewState state,
  required Size size,
  bool realPouring = false,
  double wavePhase = 0.25,
  BrewChartData chart = BrewChartData.empty,
  BrewBackgroundSelection background = BrewBackgroundSelection.studioBlack,
  bool? useStudioPhoto,
  bool showVoiceToggle = false,
}) async {
  final GlobalKey key = GlobalKey();
  final AnimationController controller = AnimationController(
    vsync: const TestVSync(),
    duration: const Duration(seconds: 1),
    value: wavePhase,
  );
  addTearDown(controller.dispose);

  final ValueNotifier<BrewVisualState> visuals = ValueNotifier<BrewVisualState>(
    BrewVisualState.fromState(
      state,
      realPouring: realPouring,
      wavePhase: wavePhase,
    ),
  );
  addTearDown(visuals.dispose);

  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: BrewV3View(
            state: state,
            visuals: visuals,
            phaseTurns: controller,
            background: background,
            useStudioPhoto: useStudioPhoto,
            chart: chart,
            onPrimary: () {},
            onReset: () {},
            onOpenRecipes: () {},
            onConnect: () {},
            onToggleVoice: showVoiceToggle ? () {} : null,
            onToggleSceneStyle: () {},
          ),
        ),
      ),
    ),
  );

  // Precache bundled asset image cleanly inside runAsync so JPEG decoding finishes.
  await tester.runAsync(() async {
    final BuildContext ctx = key.currentContext!;
    await precacheImage(
      const AssetImage('assets/images/brew_studio_option_c.jpg'),
      ctx,
    );
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));

  late Uint8List bytes;
  await tester.runAsync(() async {
    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    bytes = data!.buffer.asUint8List();
    image.dispose();
  });

  final Directory outDir = Directory(_outDir)..createSync(recursive: true);
  final File out = File('${outDir.path}${Platform.pathSeparator}$fileName');
  out.writeAsBytesSync(bytes);
}

BrewChartData _demoChart() {
  return BrewChartData(
    targetGrams: 250,
    samples: <BrewChartSample>[
      for (int i = 0; i <= 20; i++)
        BrewChartSample(
          elapsed: Duration(seconds: i * 3),
          weightGrams: i * 10.5,
          flowGramsPerSecond: 3.2 + 0.45 * math.sin(i * 0.9),
        ),
    ],
  );
}

void main() {
  setUpAll(() async {
    await loadBrewV3TestFonts();
  });

  testWidgets('render Option C studio previews', (WidgetTester tester) async {
    // 1. Mid-pour active brewing (3.5 g/s continuous amber stream + ripples)
    await _capture(
      tester,
      fileName: 'studio_c_01_brewing_mid.png',
      size: const Size(430, 820),
      state: const BrewViewState(
        demoMode: false,
        lightOn: true,
        scaleConnected: true,
        connectionStatus: BrewConnectionBadgeStatus.connected,
        weightGrams: 131.4,
        elapsed: Duration(minutes: 1, seconds: 12),
        flowGramsPerSecond: 3.5,
        targetGrams: 250,
        doseGrams: 16,
        isBrewing: true,
        primaryLabel: kBrewV3StopLabel,
        canReset: true,
      ),
      realPouring: true,
      wavePhase: 0.35,
      chart: _demoChart(),
      showVoiceToggle: true,
    );

    // 1b. Classic Aurora mode with the compact "ดั้งเดิม" toggle pill
    await _capture(
      tester,
      fileName: 'studio_c_05_classic_aurora.png',
      size: const Size(430, 820),
      background: const BrewBackgroundSelection.theme(3),
      useStudioPhoto: false,
      showVoiceToggle: true,
      state: const BrewViewState(
        demoMode: false,
        lightOn: true,
        scaleConnected: false,
        connectionStatus: BrewConnectionBadgeStatus.searching,
        scaleStatusText: 'กำลังค้นหาตาชั่ง...',
        weightGrams: null,
        elapsed: null,
        flowGramsPerSecond: null,
        targetGrams: null,
        doseGrams: null,
        isBrewing: false,
        primaryLabel: kBrewV3StartLabel,
        canReset: false,
      ),
    );

    // 2. Gentle drip phase (0.9 g/s falling glistening amber teardrops)
    await _capture(
      tester,
      fileName: 'studio_c_02_gentle_drip.png',
      size: const Size(430, 560),
      state: const BrewViewState(
        demoMode: false,
        lightOn: true,
        scaleConnected: true,
        connectionStatus: BrewConnectionBadgeStatus.connected,
        weightGrams: 46.2,
        elapsed: Duration(seconds: 28),
        flowGramsPerSecond: 0.9,
        targetGrams: 250,
        doseGrams: 16,
        isBrewing: true,
        primaryLabel: kBrewV3StopLabel,
        canReset: true,
      ),
      realPouring: true,
      wavePhase: 0.22,
    );

    // 3. Offline empty server + blank OLED placeholders
    await _capture(
      tester,
      fileName: 'studio_c_03_offline.png',
      size: const Size(430, 560),
      state: const BrewViewState(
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
      ),
    );

    // 4. Lamp off state (dimmed ambient backdrop, glowing OLED & coffee)
    await _capture(
      tester,
      fileName: 'studio_c_04_lamp_off.png',
      size: const Size(430, 560),
      state: const BrewViewState(
        demoMode: false,
        lightOn: false,
        scaleConnected: true,
        connectionStatus: BrewConnectionBadgeStatus.connected,
        weightGrams: 224.8,
        elapsed: Duration(minutes: 2, seconds: 18),
        flowGramsPerSecond: 4.8,
        targetGrams: 250,
        doseGrams: 16,
        isBrewing: true,
        primaryLabel: kBrewV3StopLabel,
        canReset: true,
      ),
      realPouring: true,
      wavePhase: 0.6,
    );
  });
}
