import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/ble/ble_connect_controller.dart';
import 'package:dropa/ble/ble_models.dart';
import 'package:dropa/recipes/drip_recipe.dart';
import 'package:dropa/ui_v3/ble_connect_page.dart';
import 'package:dropa/ui_v3/brew_v3_background_sheet.dart';
import 'package:dropa/ui_v3/brew_v3_chart.dart';
import 'package:dropa/ui_v3/brew_v3_state.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_tokens.dart';
import 'package:dropa/ui_v3/brew_v3_view.dart';
import 'package:dropa/ui_v3/drip_profiles_page.dart';

import '../ble/fake_ble_gateway.dart';
import 'test_support.dart';

/// Logical size of the target image `docs/ui_v3/dropa_brew_ui_v3.png`.
const Size kTargetSize = Size(430, 592);

/// State used only for the render harness: mirrors the reference capture
/// (`?w=131.4`): 131.4 g, target 250 g, 00:00, ratio 1:8.2, flow 0.0. The
/// primary label uses the new Start/Stop wording (the reference's "Pause"
/// slot shows "Stop"). Clearly labelled DEMO in the UI.
const BrewViewState kTargetState = BrewViewState(
  demoMode: true,
  lightOn: true,
  weightGrams: 131.4,
  elapsed: Duration.zero,
  flowGramsPerSecond: 0.0,
  targetGrams: 250,
  doseGrams: 16,
  isBrewing: false,
  primaryLabel: kBrewV3StopLabel,
  canReset: true,
);

const BrewViewState kLampOffState = BrewViewState(
  demoMode: true,
  lightOn: false,
  weightGrams: 131.4,
  elapsed: Duration.zero,
  flowGramsPerSecond: 0.0,
  targetGrams: 250,
  doseGrams: 16,
  isBrewing: false,
  primaryLabel: kBrewV3StopLabel,
  canReset: true,
);

/// Synthetic demo history (60 s, 10.5 g / 3 s -> 210 g, target 250 g) used
/// only by the chart render captures; it is generated data, never a scale
/// measurement.
BrewChartData _demoChartData() {
  return BrewChartData(
    targetGrams: 250,
    samples: <BrewChartSample>[
      for (int i = 0; i <= 20; i++)
        BrewChartSample(
          elapsed: Duration(seconds: i * 3),
          weightGrams: i * 10.5,
          flowGramsPerSecond: 3.2 + 0.45 * _sin(i * 0.9),
        ),
    ],
  );
}

double _sin(double x) => math.sin(x);

final Directory _outDir = Directory('docs/ui_v3/progress');

void main() {
  setUpAll(() async {
    await loadBrewV3TestFonts();
    if (!_outDir.existsSync()) {
      _outDir.createSync(recursive: true);
    }
  });

  testWidgets('step 1 — background and light', (WidgetTester tester) async {
    await _capture(
      tester,
      fileName: 'step1_background_light.png',
      child: _sceneOnly(
        layers: const BrewV3Layers(
          light: true,
          gauge: false,
          device: false,
          lamp: true,
        ),
      ),
    );
  });

  testWidgets('step 2 — device vectors', (WidgetTester tester) async {
    await _capture(
      tester,
      fileName: 'step2_device.png',
      child: _sceneOnly(
        layers: const BrewV3Layers(
          light: true,
          gauge: false,
          device: true,
          lamp: true,
        ),
      ),
    );
  });

  testWidgets('step 3 — gauge, numbers and buttons', (
    WidgetTester tester,
  ) async {
    await _capture(tester, fileName: 'step3_gauge_numbers.png', child: _full());
  });

  testWidgets('step 4 — picked background photo with 55% shade', (
    WidgetTester tester,
  ) async {
    final String photoPath = await _createSyntheticTestBackground(tester);
    await _capture(
      tester,
      fileName: 'step4_background_image.png',
      backgroundPath: photoPath,
      child: _full(background: BrewBackgroundSelection.image(photoPath)),
    );
  });

  testWidgets('extra — lamp off and real offline states', (
    WidgetTester tester,
  ) async {
    await _capture(
      tester,
      fileName: 'extra_lamp_off.png',
      child: _full(state: kLampOffState),
    );
    const BrewViewState realOffline = BrewViewState(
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
    await _capture(
      tester,
      fileName: 'extra_real_offline.png',
      child: _full(state: realOffline, onPrimary: null, onReset: null),
    );
    // Connected Real Scale Mode: real BLE status line + waiting-for-decoding
    // headline; still no weight, Start/Reset stay inert and the graph is empty.
    final BrewViewState realConnected = BrewViewState.realOffline(
      lightOn: true,
      scaleConnected: true,
      scaleStatusText: 'เชื่อมต่อแล้ว · MY_SCALE',
    );
    await _capture(
      tester,
      fileName: 'extra_real_connected.png',
      child: _full(state: realConnected, onPrimary: null, onReset: null),
    );
  });

  testWidgets('extra — connect page states (fake gateway, approved design)', (
    WidgetTester tester,
  ) async {
    // Fake gateway + synthetic packets: the render harness never touches real
    // Bluetooth and the bytes are fabricated test vectors, not scale data.
    // Every capture gets a fresh gateway and a unique page key so states never
    // leak into each other.
    const List<Duration> shortReconnect = <Duration>[
      Duration(milliseconds: 20),
    ];

    Future<void> settle() async {
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
    }

    FakeBleGateway newGateway() => FakeBleGateway(services: sampleServices());

    Future<void> scanAndConnect(FakeBleGateway gateway) async {
      gateway.emitDevice(sampleDevice);
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byKey(const Key('ble-stop-scan-button')));
      await settle();
      final Finder device = find.byKey(
        const Key('ble-device-AA:BB:CC:DD:EE:FF'),
      );
      await tester.ensureVisible(device);
      await tester.pump();
      await tester.tap(device);
      await settle();
    }

    Future<void> captureState({
      required String name,
      required String fileName,
      required FakeBleGateway gateway,
      List<Duration> reconnectDelays = const <Duration>[],
      BrewBackgroundSelection background = BrewBackgroundSelection.studioBlack,
      Future<void> Function(FakeBleGateway gateway)? drive,
      Size size = const Size(430, 900),
    }) async {
      await _capture(
        tester,
        fileName: fileName,
        size: size,
        child: _theme(
          _ConnectCaptureHost(
            key: ValueKey<String>('connect-capture-$name'),
            gateway: gateway,
            reconnectDelays: reconnectDelays,
            background: background,
          ),
        ),
        beforeCapture: () async {
          await settle();
          if (drive != null) {
            await drive(gateway);
          }
        },
      );
    }

    // 01 — scanning: radar rings, default core, found device cards, stop scan.
    final FakeBleGateway scanGateway = newGateway();
    addTearDown(scanGateway.dispose);
    await captureState(
      name: 'scan',
      fileName: 'connect_01_scan.png',
      gateway: scanGateway,
      drive: (FakeBleGateway g) async {
        g.emitDevice(sampleDevice);
        g.emitDevice(unnamedDevice);
        await tester.pump();
        await tester.pump();
      },
    );

    // 02 — no scale found: no rings, no card, "สแกนใหม่".
    final FakeBleGateway noneGateway = newGateway();
    addTearDown(noneGateway.dispose);
    await captureState(
      name: 'none',
      fileName: 'connect_02_none.png',
      gateway: noneGateway,
      drive: (FakeBleGateway g) async {
        await tester.tap(find.byKey(const Key('ble-stop-scan-button')));
        await settle();
      },
    );

    // 03 — connecting: orange core, rings, card with "ยกเลิก" (held by a
    // completer so the state stays visible for the capture).
    final FakeBleGateway connectingGateway = newGateway();
    final Completer<void> connectGate = Completer<void>();
    connectingGateway.connectCompleter = connectGate;
    addTearDown(connectingGateway.dispose);
    await captureState(
      name: 'connecting',
      fileName: 'connect_03_connecting.png',
      gateway: connectingGateway,
      drive: scanAndConnect,
    );

    // 04 — connected: green core, no rings, card "ตัดการเชื่อมต่อ" + "ลืมอุปกรณ์".
    final FakeBleGateway connectedGateway = newGateway();
    addTearDown(connectedGateway.dispose);
    await captureState(
      name: 'connected',
      fileName: 'connect_04_connected.png',
      gateway: connectedGateway,
      drive: scanAndConnect,
    );

    // 05 — connection failed: red core, short human copy, card "ลองอีกครั้ง"
    // and "สแกนใหม่"; the raw gateway error is NOT on the main screen.
    final FakeBleGateway errorGateway = newGateway()
      ..connectError = const BleGatewayException('GATT error 133');
    addTearDown(errorGateway.dispose);
    await captureState(
      name: 'error',
      fileName: 'connect_05_error.png',
      gateway: errorGateway,
      drive: scanAndConnect,
    );

    // 06 — "ข้อมูลสำหรับนักพัฒนา" expanded: safety note, device info (MAC/dBm),
    // big "ล้าง" / "ส่งออก" buttons and the link log (with synthetic packets).
    final FakeBleGateway devGateway = newGateway();
    addTearDown(devGateway.dispose);
    await captureState(
      name: 'developer',
      fileName: 'connect_06_developer.png',
      gateway: devGateway,
      drive: (FakeBleGateway g) async {
        await scanAndConnect(g);
        // Synthetic bytes for layout only — not a real scale measurement.
        g.emitPacket(
          deviceId: sampleDevice.id,
          serviceUuid: kScaleServiceUuid,
          characteristicUuid: kScaleNotifyUuid,
          bytes: <int>[0xAA, 0x55, 0x01, 0x02, 0x00, 0x00],
        );
        g.emitPacket(
          deviceId: sampleDevice.id,
          serviceUuid: kScaleServiceUuid,
          characteristicUuid: kScaleNotifyUuid,
          bytes: <int>[0xAA, 0x55, 0x01, 0x03, 0x00, 0x00],
        );
        g.emitPacket(
          deviceId: sampleDevice.id,
          serviceUuid: kScaleServiceUuid,
          characteristicUuid: kScaleNotifyUuid,
          bytes: <int>[0xAA, 0x55, 0x01, 0x04, 0x00, 0x00],
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('ble-dev-toggle')));
        await settle();
        // Let the ink ripple finish so the screenshot is clean.
        await tester.pump(const Duration(milliseconds: 600));
      },
    );

    // 07 — expanded developer section scrolled down to the GATT map (FFB0
    // subscribed, F000FFC0 blocked) and the raw packet log.
    final FakeBleGateway devLogsGateway = newGateway();
    addTearDown(devLogsGateway.dispose);
    await captureState(
      name: 'developer-logs',
      fileName: 'connect_07_developer_logs.png',
      gateway: devLogsGateway,
      drive: (FakeBleGateway g) async {
        await scanAndConnect(g);
        g.emitPacket(
          deviceId: sampleDevice.id,
          serviceUuid: kScaleServiceUuid,
          characteristicUuid: kScaleNotifyUuid,
          bytes: <int>[0xAA, 0x55, 0x01, 0x02, 0x00, 0x00],
        );
        g.emitPacket(
          deviceId: sampleDevice.id,
          serviceUuid: kScaleServiceUuid,
          characteristicUuid: kScaleNotifyUuid,
          bytes: <int>[0xAA, 0x55, 0x01, 0x03, 0x00, 0x00],
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('ble-dev-toggle')));
        await settle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('ble-packet-count')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
      },
    );

    // 08 — link dropped, automatic reconnect pending: orange core, rings,
    // card with "ยกเลิก" (fake gateway drop reason; long delay holds it here).
    final FakeBleGateway reconnectGateway = newGateway();
    addTearDown(reconnectGateway.dispose);
    await captureState(
      name: 'reconnecting',
      fileName: 'connect_08_reconnecting.png',
      gateway: reconnectGateway,
      reconnectDelays: const <Duration>[Duration(seconds: 30)],
      drive: (FakeBleGateway g) async {
        await scanAndConnect(g);
        g.emitConnection(
          sampleDevice.id,
          connected: false,
          error: 'link timeout (GATT 133)',
        );
        await tester.pump();
        await tester.pump();
      },
    );

    // 09 — automatic reconnect gave up: red core, short human copy, card
    // "ลองอีกครั้ง" + "สแกนใหม่" (raw reason only inside the dev section).
    final FakeBleGateway lostGateway = newGateway();
    addTearDown(lostGateway.dispose);
    await captureState(
      name: 'link-lost',
      fileName: 'connect_09_link_lost.png',
      gateway: lostGateway,
      reconnectDelays: shortReconnect,
      drive: (FakeBleGateway g) async {
        await scanAndConnect(g);
        g.connectError = const BleGatewayException('GATT error 133');
        g.emitConnection(
          sampleDevice.id,
          connected: false,
          error: 'supervision timeout',
        );
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        await settle();
      },
    );

    // 10 — background follows the theme picked on the Brew screen (Matcha,
    // light): same painted background, dark text, light cards.
    final FakeBleGateway matchaGateway = newGateway();
    addTearDown(matchaGateway.dispose);
    await captureState(
      name: 'theme-matcha',
      fileName: 'connect_10_theme_matcha.png',
      gateway: matchaGateway,
      background: const BrewBackgroundSelection.theme(4),
      drive: scanAndConnect,
    );

    // 11 — dark theme (Ocean) while scanning.
    final FakeBleGateway oceanGateway = newGateway();
    addTearDown(oceanGateway.dispose);
    await captureState(
      name: 'theme-ocean',
      fileName: 'connect_11_theme_ocean.png',
      gateway: oceanGateway,
      background: const BrewBackgroundSelection.theme(8),
      drive: (FakeBleGateway g) async {
        g.emitDevice(sampleDevice);
        await tester.pump();
        await tester.pump();
      },
    );

    // 12 — permission denied: short human copy and a single primary button.
    final FakeBleGateway permissionGateway = FakeBleGateway(
      permissionGranted: false,
      requestGranted: false,
    );
    addTearDown(permissionGateway.dispose);
    await captureState(
      name: 'permission',
      fileName: 'connect_12_permission.png',
      gateway: permissionGateway,
    );

    // 13 — Bluetooth off: short human copy and "ลองอีกครั้ง".
    final FakeBleGateway offGateway = FakeBleGateway(
      availability: BleAvailability.poweredOff,
    );
    addTearDown(offGateway.dispose);
    await captureState(
      name: 'bluetooth-off',
      fileName: 'connect_13_bluetooth_off.png',
      gateway: offGateway,
    );

    // Dispose the last page so its scan timer / subscriptions are torn down.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    // Release the held connect future after the page is gone.
    if (!connectGate.isCompleted) {
      connectGate.complete();
    }
    await tester.pump();
  });

  testWidgets('extra — brew history graph below the controls', (
    WidgetTester tester,
  ) async {
    final BrewChartData chart = _demoChartData();
    await _capture(
      tester,
      fileName: 'extra_chart_demo.png',
      size: const Size(430, 840),
      child: _theme(
        BrewV3View(
          state: kTargetState,
          phaseTurns: const AlwaysStoppedAnimation<double>(0.0),
          chart: chart,
          onLampTap: _noop,
          onConnect: _noop,
          onToggleMode: _noop,
          onPrimary: _noop,
          onReset: _noop,
          onOpenRecipes: _noop,
          onBackgroundLongPress: _noop,
        ),
      ),
    );
    await _capture(
      tester,
      fileName: 'extra_chart_selected.png',
      size: const Size(430, 300),
      child: _theme(
        Scaffold(
          backgroundColor: BrewV3Colors.bg,
          body: Center(
            child: SizedBox(
              width: 430,
              child: BrewV3ChartCard(
                data: chart,
                demoMode: true,
                initialSelectedIndex: 11,
              ),
            ),
          ),
        ),
      ),
    );
  });

  testWidgets('extra — all 10 background themes (full Brew screen)', (
    WidgetTester tester,
  ) async {
    const List<String> slugs = <String>[
      'studio_black',
      'dark_bold',
      'aurora',
      'matcha',
      'y2k_grid',
      'latte',
      'dark_roast',
      'ocean',
      'sunset',
      'sakura',
    ];
    final BrewChartData chart = _demoChartData();
    for (final BrewBackgroundTheme theme in kBrewBackgroundThemes) {
      final String index = theme.id.toString().padLeft(2, '0');
      await _capture(
        tester,
        fileName: 'theme_${index}_${slugs[theme.id - 1]}.png',
        size: const Size(430, 860),
        child: _theme(
          BrewV3View(
            state: kTargetState,
            phaseTurns: const AlwaysStoppedAnimation<double>(0.0),
            chart: chart,
            background: BrewBackgroundSelection.theme(theme.id),
            onLampTap: _noop,
            onConnect: _noop,
            onToggleMode: _noop,
            onPrimary: _noop,
            onReset: _noop,
            onOpenRecipes: _noop,
            onBackgroundLongPress: _noop,
          ),
        ),
      );
    }
  });

  testWidgets('extra — "เลือกพื้นหลัง" theme sheet (selected theme framed)', (
    WidgetTester tester,
  ) async {
    await _capture(
      tester,
      fileName: 'extra_theme_sheet.png',
      size: const Size(430, 760),
      child: _sheetOverlay(const BrewBackgroundSelection.theme(5)),
    );
  });

  testWidgets('extra — "สีเอง" custom colour editor', (
    WidgetTester tester,
  ) async {
    await _capture(
      tester,
      fileName: 'extra_theme_custom_color.png',
      size: const Size(430, 760),
      child: _sheetOverlay(const BrewBackgroundSelection.theme(4)),
      beforeCapture: () async {
        await tester.tap(find.byKey(const Key('brew-theme-custom-button')));
        await tester.pump();
      },
    );
  });

  testWidgets(
    'extra — "โปรไฟล์ดริป" recipes: list, detail, active recipe panel and graph '
    'step targets (Demo and Real Scale Mode, dark and light themes)',
    (WidgetTester tester) async {
      final DripRecipeBook book = _recipeBook();
      final DripRecipe jaafar = book.byId('jaafar2026')!;
      final DripRecipe medina = book.byId('medina2023')!;
      final DripRecipe kasuya = book.byId('kasuya2016')!;

      // 01 — recipe list (dark): all six summaries, "ใช้อยู่" on the selected
      // one, "เวลาโดยประมาณ" only on the two flagged recipes, attribution.
      await _capture(
        tester,
        fileName: 'recipe_01_list.png',
        size: const Size(430, 1000),
        child: _theme(
          DripProfilesPage(initialBook: book, selectedRecipeId: jaafar.id),
        ),
      );

      // 02 — Medina detail (top): estimated badge + explanation, macros, steps.
      await _capture(
        tester,
        fileName: 'recipe_02_detail_estimated.png',
        size: const Size(430, 900),
        child: _theme(DripProfilesPage(initialBook: book)),
        beforeCapture: () async {
          await _openRecipeDetail(tester, medina.id);
        },
      );

      // 03 — detail scrolled to the note, sources/credits and disclaimer with
      // the pinned "ใช้สูตรนี้" apply bar.
      await _capture(
        tester,
        fileName: 'recipe_03_detail_sources.png',
        size: const Size(430, 900),
        child: _theme(
          DripProfilesPage(
            initialBook: book,
            selectedRecipeId: medina.id,
          ),
        ),
        beforeCapture: () async {
          await _openRecipeDetail(tester, medina.id);
          await tester.scrollUntilVisible(
            find.byKey(const Key('recipe-disclaimer')),
            220,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pump();
        },
      );

      // 04 — list on the light Matcha theme (follows the Brew background).
      await _capture(
        tester,
        fileName: 'recipe_04_list_light_matcha.png',
        size: const Size(430, 1000),
        child: _theme(
          DripProfilesPage(
            initialBook: book,
            selectedRecipeId: medina.id,
            background: const BrewBackgroundSelection.theme(4),
          ),
        ),
      );

      // 05 — Demo ready with Kasuya 4:6: dose 20 g / target 300 g, step 1/5,
      // countdown 00:45, graph plan lines with no samples yet.
      final BrewViewState readyState = BrewViewState(
        demoMode: true,
        lightOn: true,
        weightGrams: 0,
        elapsed: Duration.zero,
        flowGramsPerSecond: 0.0,
        targetGrams: kasuya.waterG,
        doseGrams: kasuya.doseG,
        isBrewing: false,
        primaryLabel: kBrewV3StartLabel,
        canReset: false,
      );
      await _capture(
        tester,
        fileName: 'recipe_05_ready_kasuya.png',
        size: const Size(430, 1120),
        child: _recipeBrewView(
          book: book,
          recipe: kasuya,
          state: readyState,
          chart: _recipeChart(kasuya),
          progress: DripBrewProgress(
            recipe: kasuya,
            disclaimerTh: book.disclaimerTh,
            elapsedSeconds: 0,
            isBrewing: false,
            isCompleted: false,
          ),
        ),
      );

      // 06 — Demo brewing Medina at 01:03 (synthetic Demo samples at the
      // recipe's average flow): step 3/5, cumulative target 150 g, 91 °C,
      // countdown 00:27 to step 4, estimated badge, sources, graph with plan
      // lines and samples.
      const int medinaElapsed = 63;
      final double medinaFlow = medina.demoFlowGramsPerSecond;
      final BrewViewState medinaBrewingState = BrewViewState(
        demoMode: true,
        lightOn: true,
        weightGrams: medinaElapsed * medinaFlow,
        elapsed: const Duration(seconds: medinaElapsed),
        flowGramsPerSecond: medinaFlow,
        targetGrams: medina.waterG,
        doseGrams: medina.doseG,
        isBrewing: true,
        primaryLabel: kBrewV3StopLabel,
        canReset: true,
      );
      await _capture(
        tester,
        fileName: 'recipe_06_brewing_medina_demo.png',
        size: const Size(430, 1120),
        child: _recipeBrewView(
          book: book,
          recipe: medina,
          state: medinaBrewingState,
          chart: _recipeChart(
            medina,
            samples: _demoRecipeSamples(medina, medinaElapsed),
          ),
          progress: DripBrewProgress(
            recipe: medina,
            disclaimerTh: book.disclaimerTh,
            elapsedSeconds: medinaElapsed.toDouble(),
            isBrewing: true,
            isCompleted: false,
          ),
        ),
      );

      // 07 — Real Scale Mode with Medina's plan: readings stay empty ("--.-",
      // offline subtitle), no timer, Start/Reset inert, target lines only.
      final BrewViewState realState = BrewViewState.realOffline(
        lightOn: true,
        plannedDoseGrams: medina.doseG,
        plannedTargetGrams: medina.waterG,
      );
      await _capture(
        tester,
        fileName: 'recipe_07_real_plan_medina.png',
        size: const Size(430, 1120),
        child: _recipeBrewView(
          book: book,
          recipe: medina,
          state: realState,
          chart: _recipeChart(medina),
          progress: DripBrewProgress(
            recipe: medina,
            disclaimerTh: book.disclaimerTh,
            elapsedSeconds: null,
            isBrewing: false,
            isCompleted: false,
          ),
          onPrimary: null,
          onReset: null,
        ),
      );

      // 08 — Demo brewing Kasuya at 01:40 on the light Matcha theme: step 3/5,
      // cumulative target 180 g, countdown 00:35, light panel + graph.
      const int kasuyaElapsed = 100;
      final double kasuyaFlow = kasuya.demoFlowGramsPerSecond;
      final BrewViewState kasuyaBrewingState = BrewViewState(
        demoMode: true,
        lightOn: true,
        weightGrams: kasuyaElapsed * kasuyaFlow,
        elapsed: const Duration(seconds: kasuyaElapsed),
        flowGramsPerSecond: kasuyaFlow,
        targetGrams: kasuya.waterG,
        doseGrams: kasuya.doseG,
        isBrewing: true,
        primaryLabel: kBrewV3StopLabel,
        canReset: true,
      );
      await _capture(
        tester,
        fileName: 'recipe_08_brewing_kasuya_light.png',
        size: const Size(430, 1120),
        child: _recipeBrewView(
          book: book,
          recipe: kasuya,
          state: kasuyaBrewingState,
          chart: _recipeChart(
            kasuya,
            samples: _demoRecipeSamples(kasuya, kasuyaElapsed),
          ),
          progress: DripBrewProgress(
            recipe: kasuya,
            disclaimerTh: book.disclaimerTh,
            elapsedSeconds: kasuyaElapsed.toDouble(),
            isBrewing: true,
            isCompleted: false,
          ),
          background: const BrewBackgroundSelection.theme(4),
        ),
      );
    },
  );
}

DripRecipeBook _recipeBook() => DripRecipeBook.parse(
  File('assets/recipes/dropa_recipes.json').readAsStringSync(),
);

List<BrewChartStepTarget> _recipeStepTargets(DripRecipe recipe) {
  return <BrewChartStepTarget>[
    for (final DripRecipeStep step in recipe.steps)
      BrewChartStepTarget(
        atSeconds: step.atSec.toDouble(),
        grams: step.pourToG,
      ),
  ];
}

BrewChartData _recipeChart(
  DripRecipe recipe, {
  List<BrewChartSample> samples = const <BrewChartSample>[],
}) {
  return BrewChartData(
    samples: samples,
    targetGrams: recipe.waterG,
    stepTargets: _recipeStepTargets(recipe),
    plannedSeconds: recipe.totalSec.toDouble(),
  );
}

/// Synthetic Demo-only samples at the recipe's average flow (never a real
/// scale measurement) for the recipe render captures.
List<BrewChartSample> _demoRecipeSamples(DripRecipe recipe, int upToSeconds) {
  final double flow = recipe.demoFlowGramsPerSecond;
  final List<int> times = <int>[
    for (int t = 0; t < upToSeconds; t += 3) t,
    upToSeconds,
  ];
  return <BrewChartSample>[
    for (final int t in times)
      BrewChartSample(
        elapsed: Duration(seconds: t),
        weightGrams: t * flow,
        flowGramsPerSecond: flow,
      ),
  ];
}

Widget _recipeBrewView({
  required DripRecipeBook book,
  required DripRecipe recipe,
  required BrewViewState state,
  required BrewChartData chart,
  required DripBrewProgress progress,
  BrewBackgroundSelection background = BrewBackgroundSelection.studioBlack,
  VoidCallback? onPrimary = _noop,
  VoidCallback? onReset = _noop,
}) {
  return _theme(
    BrewV3View(
      state: state,
      phaseTurns: const AlwaysStoppedAnimation<double>(0.0),
      chart: chart,
      recipeProgress: progress,
      background: background,
      onLampTap: _noop,
      onConnect: _noop,
      onToggleMode: _noop,
      onPrimary: onPrimary,
      onReset: onReset,
      onOpenRecipes: _noop,
      onClearRecipe: _noop,
      onBackgroundLongPress: _noop,
    ),
  );
}

Future<void> _openRecipeDetail(WidgetTester tester, String id) async {
  final Finder card = find.byKey(Key('recipe-card-$id'));
  await tester.scrollUntilVisible(
    card,
    180,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
  await tester.tap(card);
  await tester.pump();
  // Let the ink ripple settle so the capture is clean.
  await tester.pump(const Duration(milliseconds: 500));
}

Widget _sheetOverlay(BrewBackgroundSelection selection) {
  return _theme(
    Stack(
      fit: StackFit.expand,
      children: <Widget>[
        BrewV3View(
          state: kTargetState,
          phaseTurns: const AlwaysStoppedAnimation<double>(0.0),
          chart: _demoChartData(),
          background: selection,
          onLampTap: _noop,
          onConnect: _noop,
          onToggleMode: _noop,
          onPrimary: _noop,
          onReset: _noop,
          onOpenRecipes: _noop,
          onBackgroundLongPress: _noop,
        ),
        const Positioned.fill(child: ColoredBox(color: Color(0x99000000))),
        Align(
          alignment: Alignment.bottomCenter,
          child: BrewBackgroundSheet(selection: selection),
        ),
      ],
    ),
  );
}

/// Owns a throw-away [BleConnectController] per render capture (the real app
/// owns one controller at app level) so capture teardown can cancel timers.
class _ConnectCaptureHost extends StatefulWidget {
  const _ConnectCaptureHost({
    super.key,
    required this.gateway,
    required this.reconnectDelays,
    required this.background,
  });

  final FakeBleGateway gateway;
  final List<Duration> reconnectDelays;
  final BrewBackgroundSelection background;

  @override
  State<_ConnectCaptureHost> createState() => _ConnectCaptureHostState();
}

class _ConnectCaptureHostState extends State<_ConnectCaptureHost> {
  late final BleConnectController _controller;

  @override
  void initState() {
    super.initState();
    _controller = BleConnectController(
      gateway: widget.gateway,
      exportStore: FakeBleExportStore(),
      reconnectDelays: widget.reconnectDelays,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BleConnectPage(
      controller: _controller,
      background: widget.background,
    );
  }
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

Widget _sceneOnly({required BrewV3Layers layers}) {
  return _theme(
    Scaffold(
      backgroundColor: BrewV3Colors.bg,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: kTargetSize.width,
            child: AspectRatio(
              aspectRatio: 360 / 450,
              child: BrewV3Scene(
                state: kTargetState,
                phaseTurns: const AlwaysStoppedAnimation<double>(0.0),
                layers: layers,
                onBackgroundLongPress: () {},
                showModeChip: false,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _full({
  BrewViewState state = kTargetState,
  BrewBackgroundSelection background = BrewBackgroundSelection.studioBlack,
  VoidCallback? onPrimary = _noop,
  VoidCallback? onReset = _noop,
}) {
  return _theme(
    BrewV3View(
      state: state,
      phaseTurns: const AlwaysStoppedAnimation<double>(0.0),
      background: background,
      onLampTap: _noop,
      onConnect: _noop,
      onToggleMode: _noop,
      onPrimary: onPrimary,
      onReset: onReset,
      onOpenRecipes: _noop,
      onBackgroundLongPress: _noop,
    ),
  );
}

void _noop() {}

Future<void> _capture(
  WidgetTester tester, {
  required String fileName,
  required Widget child,
  String? backgroundPath,
  Size size = kTargetSize,
  Future<void> Function()? beforeCapture,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  if (backgroundPath != null) {
    // Prime the image cache from the real async zone BEFORE the widget tree
    // is built. If `Image.file` starts its file IO inside the fake-async test
    // zone the continuation never resumes; loading the exact same FileImage
    // key here first makes the widget resolve it from the cache synchronously.
    await tester.runAsync(() async {
      final ImageStream stream = FileImage(
        File(backgroundPath),
      ).resolve(ImageConfiguration.empty);
      final Completer<void> done = Completer<void>();
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (ImageInfo info, bool synchronousCall) {
          if (!done.isCompleted) {
            done.complete();
          }
        },
        onError: (Object error, StackTrace? stackTrace) {
          if (!done.isCompleted) {
            done.completeError(error, stackTrace);
          }
        },
      );
      stream.addListener(listener);
      try {
        await done.future.timeout(const Duration(seconds: 10));
      } finally {
        stream.removeListener(listener);
      }
    });
  }

  final GlobalKey boundaryKey = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(key: boundaryKey, child: child),
  );
  await tester.pump();
  if (backgroundPath != null) {
    // Image.file resolves from the primed cache and schedules one rebuild.
    await tester.pump();
  }
  if (beforeCapture != null) {
    await beforeCapture();
    await tester.pump();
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
  // Surface the capture in the test log for traceability.
  // ignore: avoid_print
  print('captured ${out.path} (${png.lengthInBytes} bytes)');
  expect(png.isNotEmpty, isTrue);
}

/// Synthetic, generated test image used ONLY to verify the 55% shade and
/// BoxFit.cover rendering of step 4. It is not a stock/photo asset.
///
/// It is rendered through a RepaintBoundary (the same capture path as the
/// screenshots) so no extra engine image API is needed inside the test zone.
Future<String> _createSyntheticTestBackground(WidgetTester tester) async {
  final GlobalKey key = GlobalKey();
  await tester.binding.setSurfaceSize(const Size(430, 592));
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: const _SyntheticBackdrop(),
    ),
  );
  final RenderRepaintBoundary boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late Uint8List png;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 1.0);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    png = data!.buffer.asUint8List();
  });
  final File file = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}dropa_v3_test_background.png',
  );
  file.writeAsBytesSync(png);
  // ignore: avoid_print
  print('synthetic background written: ${file.path} (${png.length} bytes)');
  return file.path;
}

/// Warm gradient + soft discs so the 55% shade and BoxFit.cover crop are
/// obvious in the step 4 screenshot. Clearly synthetic, never shipped.
class _SyntheticBackdrop extends StatelessWidget {
  const _SyntheticBackdrop();

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: 430,
        height: 592,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Color(0xFFE0A060),
                Color(0xFF9A5A3A),
                Color(0xFF2B4A5C),
              ],
              stops: <double>[0.0, 0.5, 1.0],
            ),
          ),
          child: Stack(
            children: const <Widget>[
              Positioned(left: 24, top: 74, child: _Disc(92, 0x88FFE2B8)),
              Positioned(left: 296, top: 56, child: _Disc(68, 0x77FFD08A)),
              Positioned(left: 300, top: 320, child: _Disc(140, 0x6684C7E8)),
              Positioned(left: 34, top: 420, child: _Disc(112, 0x77F0A868)),
              Positioned(left: 226, top: 236, child: _Disc(48, 0x99FFF1D6)),
              Positioned(left: 160, top: 500, child: _Disc(60, 0x7787B8A0)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Disc extends StatelessWidget {
  const _Disc(this.size, this.argb);

  final double size;
  final int argb;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color(argb),
      ),
    );
  }
}
