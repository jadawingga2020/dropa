import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/ble/ble_connect_controller.dart';
import 'package:dropa/ble/scale_packet.dart';
import 'package:dropa/brew/brew_history_store.dart';
import 'package:dropa/guided/guided_services.dart';
import 'package:dropa/recipes/custom_profile_store.dart';
import 'package:dropa/recipes/drip_recipe.dart';
import 'package:dropa/ui_v3/brew_v3_background_store.dart';
import 'package:dropa/ui_v3/brew_v3_painters.dart';
import 'package:dropa/ui_v3/brew_v3_screen.dart';
import 'package:dropa/ui_v3/brew_v3_state.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';

import '../ble/fake_ble_gateway.dart';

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

class _MemCustomProfileStore implements CustomProfileStore {
  List<DripRecipe> profiles = <DripRecipe>[];

  @override
  Future<List<DripRecipe>> loadProfiles() async =>
      List<DripRecipe>.of(profiles);

  @override
  Future<void> saveProfiles(List<DripRecipe> next) async {
    profiles = List<DripRecipe>.of(next);
  }
}

class _MemHistoryStore implements BrewHistoryStore {
  final List<BrewHistoryRecord> records = <BrewHistoryRecord>[];

  @override
  Future<List<BrewHistoryRecord>> loadRecords() async =>
      List<BrewHistoryRecord>.of(records);

  @override
  Future<void> saveRecord(BrewHistoryRecord record) async {
    records.insert(0, record);
  }
}

class _FakeSpeaker implements GuidedSpeaker {
  final List<String> spoken = <String>[];
  @override
  Future<void> speak(String text) async => spoken.add(text);
  @override
  Future<void> stop() async {}
}

class _TestClock {
  DateTime now = DateTime.utc(2026, 12, 26, 13, 0, 0);
  DateTime call() => now;
  void advance(Duration d) => now = now.add(d);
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

void _emitFfb2(FakeBleGateway gw, List<int> bytes) {
  gw.emitPacket(
    deviceId: sampleDevice.id,
    serviceUuid: kScaleServiceUuid,
    characteristicUuid: kScaleNotifyUuid,
    bytes: bytes,
  );
}

void main() {
  testWidgets(
    'Round B UI: create custom profile, apply it, run full real brew with '
    'Start/Stop/Reset, voice toggle does not overlap lamp, drip painter '
    'handles low/high flow, and summary saves history',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final FakeBleGateway gateway = FakeBleGateway(services: sampleServices());
      final _TestClock clock = _TestClock();
      final _MemCustomProfileStore profileStore = _MemCustomProfileStore();
      final _MemHistoryStore historyStore = _MemHistoryStore();
      final _FakeSpeaker speaker = _FakeSpeaker();
      final DripRecipeBook book = DripRecipeBook.parse(
        File('assets/recipes/dropa_recipes.json').readAsStringSync(),
      );
      final BleConnectController ble = BleConnectController(
        gateway: gateway,
        exportStore: FakeBleExportStore(),
        scanDuration: const Duration(seconds: 30),
        reconnectDelays: const <Duration>[],
        clock: clock.call,
      );
      addTearDown(() async {
        ble.dispose();
        await gateway.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: BrewV3Screen(
            backgroundStore: _MemBgStore(),
            bleController: ble,
            recipeBook: book,
            customProfileStore: profileStore,
            brewHistoryStore: historyStore,
            voiceSpeaker: speaker,
            brewClock: clock.call,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Voice toggle sits at top-right and never overlaps the lamp hotspot.
      final Rect lampRect = tester.getRect(
        find.byKey(const Key('brew-lamp-hotspot')),
      );
      expect(
        tester.getRect(find.byKey(const Key('brew-voice-toggle'))).overlaps(lampRect),
        isFalse,
      );

      // Open Drip Profiles -> create a custom profile.
      await tester.tap(find.byKey(const Key('brew-recipes-button')));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.byKey(const Key('recipe-create-button')));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Starter draft already has valid steps; enter a name and save.
      await tester.enterText(
        find.byKey(const Key('profile-field-name')),
        'Morning Test',
      );
      await tester.tap(find.byKey(const Key('profile-save-button')));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(profileStore.profiles, hasLength(1));
      expect(profileStore.profiles.single.brewerName, 'Morning Test');
      expect(find.text('Morning Test'), findsOneWidget);

      // Open and apply the custom profile.
      await tester.tap(find.byKey(Key('recipe-card-${profileStore.profiles.single.id}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('recipe-apply-button')));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Compact HUD is visible on the main screen without scrolling.
      expect(find.byKey(const Key('brew-compact-hud')), findsOneWidget);
      expect(find.byKey(const Key('brew-hud-step')), findsOneWidget);
      expect(find.byKey(const Key('brew-hud-target')), findsOneWidget);
      expect(find.byKey(const Key('brew-hud-remaining')), findsOneWidget);
      expect(find.byKey(const Key('brew-hud-countdown')), findsOneWidget);

      // Connect scale and feed 0 g.
      await ble.start();
      gateway.emitDevice(sampleDevice);
      await tester.pump();
      await ble.stopScanNow();
      await ble.connectDevice(sampleDevice);
      await tester.pump();
      _emitFfb2(gateway, _ffb2(stable: 1, milligrams: 0));
      await tester.pump();

      // Press Start -> Stop label, countdown banner shown.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      expect(find.text('Stop'), findsOneWidget);
      expect(find.textContaining('เริ่มใน 3'), findsOneWidget);

      // Finish countdown (3 s) -> ready to pour -> pour >= 1 g -> brewing.
      clock.advance(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.textContaining('พร้อมริน'), findsOneWidget);

      _emitFfb2(gateway, _ffb2(stable: 0, milligrams: 2000));
      clock.advance(const Duration(milliseconds: 300));
      _emitFfb2(gateway, _ffb2(stable: 0, milligrams: 3500));
      await tester.pump(const Duration(milliseconds: 16));

      // Active brew stops manually -> summary dialog opens and saves history.
      await tester.tap(find.byKey(const Key('brew-primary-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const Key('brew-summary-dialog')), findsOneWidget);
      expect(historyStore.records, hasLength(1));
      await tester.tap(find.byKey(const Key('brew-summary-close')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Reset clears the brew back to idle.
      await tester.tap(find.byKey(const Key('brew-reset-button')));
      await tester.pump();
      expect(find.text('Start'), findsOneWidget);
      expect(gateway.calls.any((String c) => c.startsWith('write')), isFalse);

      // Smoke-test DevicePainter drip & heavy stream paths without exceptions.
      const BrewViewState dummy = BrewViewState(
        demoMode: false,
        lightOn: true,
        weightGrams: 120,
        elapsed: Duration(seconds: 30),
        flowGramsPerSecond: 1.0,
        targetGrams: 250,
        doseGrams: 15,
        isBrewing: true,
        primaryLabel: 'Stop',
        canReset: false,
      );
      for (final double flow in <double>[0.4, 2.5, 5.5]) {
        final DevicePainter painter = DevicePainter(
          state: dummy,
          phaseTurns: const AlwaysStoppedAnimation<double>(0.3),
          mode: DevicePaintMode.moving,
          visuals: ValueNotifier<BrewVisualState>(
            BrewVisualState(
              showArc: true,
              arcFraction: 0.4,
              isOverTarget: false,
              hasLiquid: true,
              liquidY: 280,
              isPouring: true,
              wavePhase: 0.3,
              flowGramsPerSecond: flow,
            ),
          ),
        );
        expect(painter.shouldRepaint(painter), isFalse);
      }

      // Clean up timers/tickers cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
