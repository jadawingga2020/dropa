import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/ble/ble_connect_controller.dart';
import 'package:dropa/ble/scale_packet.dart';
import 'package:dropa/recipes/drip_recipe.dart';
import 'package:dropa/ui_v3/brew_v3_background_store.dart';
import 'package:dropa/ui_v3/brew_v3_chart.dart';
import 'package:dropa/ui_v3/brew_v3_screen.dart';
import 'package:dropa/ui_v3/brew_v3_state.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_view.dart';

import '../ble/fake_ble_gateway.dart';

/// In-memory persistence boundary: no platform plugin is needed.
class _FakeStore implements BrewBackgroundStore {
  bool? light;
  BrewBackgroundSelection? background;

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
  Future<BrewBackgroundSelection?> pickAndSaveBackgroundImage() async => null;
}

class _TestClock {
  DateTime now = DateTime.utc(2026, 12, 25, 10, 0, 0);

  DateTime call() => now;

  void advance(Duration duration) {
    now = now.add(duration);
  }
}

List<int> _ffb2({int stable = 1, int milligrams = 0}) {
  final List<int> bytes = List<int>.filled(kScaleFfb2PacketLength, 0);
  bytes[0] = kScaleFfb2Header0;
  bytes[1] = kScaleFfb2Header1;
  bytes[2] = stable;
  bytes[3] = (milligrams >> 24) & 0xFF;
  bytes[4] = (milligrams >> 16) & 0xFF;
  bytes[5] = (milligrams >> 8) & 0xFF;
  bytes[6] = milligrams & 0xFF;
  int sum = 0;
  for (int i = 2; i <= 18; i++) {
    sum += bytes[i] & 0xFF;
  }
  bytes[19] = sum & 0xFF;
  return bytes;
}

DripRecipeBook _fixtureBook() => DripRecipeBook.parse(
  File('assets/recipes/dropa_recipes.json').readAsStringSync(),
);

const Size _phoneSize = Size(430, 1100);

class _RealHarness {
  _RealHarness({
    required this.gateway,
    required this.controller,
    required this.clock,
    this.book,
  });

  final FakeBleGateway gateway;
  final BleConnectController controller;
  final _TestClock clock;
  final DripRecipeBook? book;
}

_RealHarness _newHarness({bool withBook = false}) {
  final FakeBleGateway gateway = FakeBleGateway(services: sampleServices());
  final _TestClock clock = _TestClock();
  final BleConnectController controller = BleConnectController(
    gateway: gateway,
    exportStore: FakeBleExportStore(),
    scanDuration: const Duration(seconds: 30),
    reconnectDelays: const <Duration>[],
    clock: clock.call,
  );
  addTearDown(() async {
    controller.dispose();
    await gateway.dispose();
  });
  return _RealHarness(
    gateway: gateway,
    controller: controller,
    clock: clock,
    book: withBook ? _fixtureBook() : null,
  );
}

Future<void> _pumpScreen(
  WidgetTester tester,
  _RealHarness h, {
  DripRecipeBook? book,
}) async {
  await tester.binding.setSurfaceSize(_phoneSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: BrewV3Screen(
        backgroundStore: _FakeStore(),
        bleController: h.controller,
        recipeBook: book ?? h.book,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
}

Future<void> _settleRoute(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _connect(
  WidgetTester tester,
  FakeBleGateway gateway,
  BleConnectController controller,
) async {
  gateway.services = sampleServices();
  await controller.start();
  gateway.emitDevice(sampleDevice);
  await tester.pump();
  await controller.stopScanNow();
  await controller.connectDevice(sampleDevice);
  await tester.pump();
  expect(controller.phase, BleConnectPhase.connected);
}

void _emitFfb2(FakeBleGateway gateway, List<int> bytes) {
  gateway.emitPacket(
    deviceId: sampleDevice.id,
    serviceUuid: kScaleServiceUuid,
    characteristicUuid: kScaleNotifyUuid,
    bytes: bytes,
  );
}

BrewViewState _state(WidgetTester tester) {
  final BrewV3View view = tester.widget<BrewV3View>(find.byType(BrewV3View));
  return view.liveState?.value ?? view.state;
}

BrewChartData _chart(WidgetTester tester) {
  final BrewV3View view = tester.widget<BrewV3View>(find.byType(BrewV3View));
  return view.chartListenable?.value ?? view.chart;
}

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
    'Real Scale Mode shows decoded weight, flow and real graph samples; '
    'Demo Mode never receives or replaces the real data',
    (WidgetTester tester) async {
      final _RealHarness h = _newHarness();
      await _pumpScreen(tester, h);
      await _connect(tester, h.gateway, h.controller);

      // Connected, but no valid frame decoded yet: honest placeholder only.
      BrewViewState state = _state(tester);
      expect(state.demoMode, isFalse);
      expect(state.scaleConnected, isTrue);
      expect(state.weightGrams, isNull);
      expect(state.weightHeadlineText, kBrewV3WaitingDecodeText);
      expect(state.subtitle, 'เชื่อมต่อแล้ว · MY_SCALE');
      expect(_chart(tester).hasData, isFalse);

      // First valid frame: 135.08 g stable.
      _emitFfb2(h.gateway, _ffb2(stable: 1, milligrams: 135080));
      await _settle(tester);

      state = _state(tester);
      expect(state.weightGrams, closeTo(135.08, 1e-9));
      expect(state.weightHeadlineText, '135.1');
      expect(state.displayText, '135.1');
      expect(state.showsDecodePlaceholder, isFalse);
      // Round B: elapsed/chart stay empty until the user starts brewing and pours >= 1 g.
      expect(state.elapsed, isNull);
      expect(state.timeText, '00:00');
      expect(state.flowGramsPerSecond, isNull);
      expect(state.flowText, '--');
      expect(state.ratioText, '--');
      expect(state.isBrewing, isFalse);
      expect(state.subtitle, 'เชื่อมต่อแล้ว · MY_SCALE');

      BrewChartData chart = _chart(tester);
      expect(chart.hasData, isFalse);

      // +2 s, +5 g: first flow estimate = 2.5 g/s; timer still waits for Start.
      h.clock.advance(const Duration(seconds: 2));
      _emitFfb2(h.gateway, _ffb2(stable: 0, milligrams: 140080));
      await _settle(tester);

      state = _state(tester);
      expect(state.weightGrams, closeTo(140.08, 1e-9));
      expect(state.weightText, '140.1');
      expect(state.flowGramsPerSecond, closeTo(2.5, 1e-9));
      expect(state.flowText, '2.5');
      expect(state.elapsed, isNull);

      // While connected to a real scale, DEMO is hidden and the status pill
      // shows "เชื่อมต่อแล้ว" with a green dot.
      expect(find.byKey(const Key('brew-mode-chip')), findsNothing);
      expect(find.text('DEMO'), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('brew-connect-button-label'))).data,
        'เชื่อมต่อแล้ว',
      );
      final BoxDecoration connectedDot =
          tester
                  .widget<Container>(find.byKey(const Key('brew-connect-status-dot')))
                  .decoration!
              as BoxDecoration;
      expect(connectedDot.color, const Color(0xFF3DDC97));

      // Back to Real-mode isolation check: disconnect stays in Real Scale Mode
      // with no fake data, no DEMO button, and shows "ไม่เชื่อมต่อ".
      await h.controller.disconnect();
      await _settle(tester);
      expect(_state(tester).demoMode, isFalse);
      expect(_state(tester).weightGrams, isNull);
      expect(find.byKey(const Key('brew-mode-chip')), findsNothing);
      expect(find.text('DEMO'), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('brew-connect-button-label'))).data,
        'ไม่เชื่อมต่อ',
      );
      expect(_chart(tester).hasData, isFalse);

      // Still no write/read on the scale.
      expect(h.gateway.readCharacteristics, isEmpty);
      expect(
        h.gateway.calls.any((String c) => c.startsWith('write')),
        isFalse,
      );
    },
  );

  testWidgets(
    'Real Scale Mode with a recipe shows real weight, flow, ratio, elapsed '
    'and recipe target lines on top of real graph samples',
    (WidgetTester tester) async {
      final _RealHarness h = _newHarness(withBook: true);
      await _pumpScreen(tester, h, book: h.book);

      await _pickRecipe(tester, 'kasuya2016');
      BrewViewState state = _state(tester);
      expect(state.demoMode, isFalse);
      expect(state.weightGrams, isNull);
      expect(state.doseGrams, 20);
      expect(state.targetGrams, 300);
      expect(_chart(tester).hasData, isFalse);
      expect(_chart(tester).stepTargets, hasLength(5));

      await _connect(tester, h.gateway, h.controller);

      // First valid frame at elapsed 00:00: 135.08 g / dose 20 g = 1:6.8.
      _emitFfb2(h.gateway, _ffb2(stable: 1, milligrams: 135080));
      await _settle(tester);

      state = _state(tester);
      expect(state.weightGrams, closeTo(135.08, 1e-9));
      expect(state.ratioText, '1:6.8');
      expect(state.flowText, '--');
      expect(state.elapsed, isNull);
      expect(state.subtitle, 'เชื่อมต่อแล้ว · MY_SCALE');
      expect(state.targetGrams, 300);
      expect(state.isBrewing, isFalse);

      // +2 s, +5 g: flow 2.5 g/s, ratio 140.08/20 = 1:7.0; timer still idle.
      h.clock.advance(const Duration(seconds: 2));
      _emitFfb2(h.gateway, _ffb2(stable: 1, milligrams: 140080));
      await _settle(tester);

      state = _state(tester);
      expect(state.weightGrams, closeTo(140.08, 1e-9));
      expect(state.flowGramsPerSecond, closeTo(2.5, 1e-9));
      expect(state.flowText, '2.5');
      expect(state.ratioText, '1:7.0');
      expect(state.elapsed, isNull);

      final BrewChartData chart = _chart(tester);
      expect(chart.hasData, isFalse);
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
    },
  );

  testWidgets(
    'invalid frames never become a weight; disconnect clears the real values '
    'and graph back to the honest offline state',
    (WidgetTester tester) async {
      final _RealHarness h = _newHarness();
      await _pumpScreen(tester, h);
      await _connect(tester, h.gateway, h.controller);

      // All-zero keep-alive + bad checksum + truncated frame: all rejected.
      final List<int> badChecksum = _ffb2(milligrams: 135080);
      badChecksum[19] = 0x00;
      _emitFfb2(h.gateway, List<int>.filled(20, 0));
      _emitFfb2(h.gateway, badChecksum);
      _emitFfb2(h.gateway, <int>[0xAC, 0x40, 0x01]);
      await _settle(tester);

      expect(h.controller.invalidPackets, 3);
      BrewViewState state = _state(tester);
      expect(state.scaleConnected, isTrue);
      expect(state.weightGrams, isNull);
      expect(state.weightHeadlineText, kBrewV3WaitingDecodeText);
      expect(state.subtitle, 'เชื่อมต่อแล้ว · MY_SCALE');
      expect(_chart(tester).hasData, isFalse);

      // One valid frame shows the weight (chart stays empty until Start + pour).
      h.clock.advance(const Duration(milliseconds: 250));
      _emitFfb2(h.gateway, _ffb2(stable: 1, milligrams: 135080));
      await _settle(tester);
      expect(_state(tester).weightGrams, closeTo(135.08, 1e-9));
      expect(_chart(tester).hasData, isFalse);

      // ...and an explicit disconnect clears reading, flow, elapsed and graph.
      await h.controller.disconnect();
      await _settle(tester);
      state = _state(tester);
      expect(state.scaleConnected, isFalse);
      expect(state.weightGrams, isNull);
      expect(state.elapsed, isNull);
      expect(state.flowGramsPerSecond, isNull);
      expect(state.subtitle, kBrewV3OfflineText);
      expect(state.weightHeadlineText, '0.0');
      expect(_chart(tester).hasData, isFalse);
      expect(_chart(tester).samples, isEmpty);
    },
  );

  testWidgets(
    'high-frequency FFB2 packets update liveState and interpolate visuals '
    'without rebuilding BrewV3View; reconnect shows กำลังหา and never switches '
    'to DEMO',
    (WidgetTester tester) async {
      final FakeBleGateway gateway = FakeBleGateway(services: sampleServices());
      final _TestClock clock = _TestClock();
      final BleConnectController controller = BleConnectController(
        gateway: gateway,
        exportStore: FakeBleExportStore(),
        scanDuration: const Duration(seconds: 30),
        reconnectDelays: const <Duration>[Duration(seconds: 30)],
        clock: clock.call,
      );
      addTearDown(() async {
        controller.dispose();
        await gateway.dispose();
      });
      await tester.binding.setSurfaceSize(_phoneSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: BrewV3Screen(
            backgroundStore: _FakeStore(),
            bleController: controller,
            recipeBook: _fixtureBook(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      await _pickRecipe(tester, 'kasuya2016');
      await _connect(tester, gateway, controller);
      await _settle(tester);

      // Initial reading snaps immediately.
      _emitFfb2(gateway, _ffb2(stable: 1, milligrams: 50000));
      await _settle(tester);
      final BrewV3View viewBefore = tester.widget<BrewV3View>(
        find.byType(BrewV3View),
      );
      final double startArc = viewBefore.visuals!.value.arcFraction;
      expect(startArc, closeTo(50 / 300, 1e-4));

      // Jump to 200 g across multiple rapid packets: liveState updates right
      // away while the BrewV3View instance itself is never rebuilt.
      clock.advance(const Duration(milliseconds: 50));
      _emitFfb2(gateway, _ffb2(stable: 0, milligrams: 100000));
      clock.advance(const Duration(milliseconds: 50));
      _emitFfb2(gateway, _ffb2(stable: 0, milligrams: 150000));
      clock.advance(const Duration(milliseconds: 50));
      _emitFfb2(gateway, _ffb2(stable: 0, milligrams: 200000));
      await tester.pump(const Duration(milliseconds: 16));

      final BrewV3View viewAfter = tester.widget<BrewV3View>(
        find.byType(BrewV3View),
      );
      expect(identical(viewBefore, viewAfter), isTrue);
      expect(viewAfter.liveState!.value.weightGrams, closeTo(200.0, 1e-9));

      // Ticker smoothly interpolates the arc toward 200/300 (~0.667) over
      // 60 fps frames.
      await tester.pump(const Duration(milliseconds: 16));
      final double midArc = viewAfter.visuals!.value.arcFraction;
      expect(midArc, greaterThan(startArc));
      expect(midArc, lessThan(200 / 300));
      for (int i = 0; i < 18; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(viewAfter.visuals!.value.arcFraction, closeTo(200 / 300, 0.005));

      // Link loss during real scale use: pill switches to "กำลังหา", never
      // flips to DEMO and clears the reading instead of inventing weight.
      gateway.emitConnection(sampleDevice.id, connected: false, error: 'lost');
      await _settle(tester);
      expect(
        tester.widget<Text>(find.byKey(const Key('brew-connect-button-label'))).data,
        'กำลังหา',
      );
      expect(_state(tester).demoMode, isFalse);
      expect(_state(tester).weightGrams, isNull);
    },
  );
}
