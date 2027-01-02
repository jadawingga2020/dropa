import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/ble/ble_connect_controller.dart';
import 'package:dropa/ble/ble_models.dart';
import 'package:dropa/brew/scale_mode.dart';
import 'package:dropa/main.dart';
import 'package:dropa/ui_v3/ble_connect_page.dart';
import 'package:dropa/ui_v3/brew_v3_background_store.dart';
import 'package:dropa/ui_v3/brew_v3_screen.dart';
import 'package:dropa/ui_v3/brew_v3_state.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_tokens.dart';
import 'package:dropa/ui_v3/brew_v3_view.dart';

import '../ble/fake_ble_gateway.dart';

class _MemoryBackgroundStore implements BrewBackgroundStore {
  _MemoryBackgroundStore({this.background});

  final BrewBackgroundSelection? background;

  @override
  Future<bool?> loadLightOn() async => null;

  @override
  Future<void> saveLightOn(bool value) async {}

  @override
  Future<BrewBackgroundSelection?> loadBackground() async => background;

  @override
  Future<void> saveBackground(BrewBackgroundSelection selection) async {}

  @override
  Future<BrewBackgroundSelection?> pickAndSaveBackgroundImage() async => null;
}

/// Standalone page host that owns a [BleConnectController] for its own
/// lifetime (the production app owns the single controller in `DropaApp`).
/// Unmounting the host cancels timers/subscriptions in tests.
class _ConnectHost extends StatefulWidget {
  const _ConnectHost({
    required this.gateway,
    this.reconnectDelays = kBleDefaultReconnectDelays,
  });

  final FakeBleGateway gateway;
  final List<Duration> reconnectDelays;

  @override
  State<_ConnectHost> createState() => _ConnectHostState();
}

class _ConnectHostState extends State<_ConnectHost> {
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
  Widget build(BuildContext context) =>
      BleConnectPage(controller: _controller);
}

Future<void> _settleAsync(WidgetTester tester) async {
  // Async controller work (permission -> scan -> connect -> discover) uses
  // futures/microtasks only; pump a few frames without waiting on the
  // indeterminate progress spinner.
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _toggleDeveloper(WidgetTester tester) async {
  await _tapVisible(tester, find.byKey(const Key('ble-dev-toggle')));
  await tester.pump();
}

String _title(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('ble-state-title'))).data!;

String _subtitle(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('ble-state-subtitle'))).data!;

Color? _coreBorder(WidgetTester tester) {
  final Container core = tester.widget<Container>(
    find.byKey(const Key('ble-status-core')),
  );
  final BoxDecoration decoration = core.decoration! as BoxDecoration;
  return (decoration.border! as Border).top.color;
}

Future<FakeBleGateway> _openConnectPage(
  WidgetTester tester, {
  FakeBleGateway? gateway,
}) async {
  await tester.binding.setSurfaceSize(const Size(430, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final FakeBleGateway gw = gateway ?? FakeBleGateway(services: sampleServices());
  addTearDown(gw.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: _ConnectHost(
        gateway: gw,
        reconnectDelays: const <Duration>[Duration(milliseconds: 30)],
      ),
    ),
  );
  await _settleAsync(tester);
  return gw;
}

Future<void> _scanAndConnect(
  WidgetTester tester,
  FakeBleGateway gateway, {
  bool alreadySettled = false,
}) async {
  if (!alreadySettled) {
    await _settleAsync(tester);
  }
  gateway.emitDevice(sampleDevice);
  await tester.pump();
  await tester.pump();
  await tester.tap(find.byKey(const Key('ble-stop-scan-button')));
  await _settleAsync(tester);
  await _tapVisible(
    tester,
    find.byKey(const Key('ble-device-AA:BB:CC:DD:EE:FF')),
  );
  await _settleAsync(tester);
}

Future<void> _openBleFromTopLeft(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('brew-connect-button')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await _settleAsync(tester);
  await tester.tap(find.byKey(const Key('sheet-open-bluetooth')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await _settleAsync(tester);
}

void main() {
  testWidgets(
    '"เชื่อมต่อ" opens the redesigned BLE page: main screen shows only radar, '
    'scale glyph, big status, device card and buttons; developer section is '
    'collapsed; FFB0/FFB2 only, F000FFC0 blocked; export and Real empty',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final FakeBleGateway gateway = FakeBleGateway(
        services: sampleServices(),
      );
      final FakeBleExportStore exportStore = FakeBleExportStore();
      addTearDown(gateway.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: BrewV3Screen(
            backgroundStore: _MemoryBackgroundStore(),
            bleGateway: gateway,
            bleExportStore: exportStore,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Real Scale Mode: disconnected pill opens the Bluetooth connect page.
      expect(find.text('REAL · OFFLINE'), findsNothing);
      expect(find.byKey(const Key('brew-connect-button')), findsOneWidget);
      expect(find.text('ไม่เชื่อมต่อ'), findsOneWidget);

      await _openBleFromTopLeft(tester);

      // Main screen (scanning): radar + scale glyph, big status, short human
      // subtitle, buttons and the collapsed developer summary.
      expect(find.byType(BleConnectPage), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.byKey(const Key('ble-scan-view')), findsOneWidget);
      expect(find.byKey(const Key('ble-radar-rings')), findsOneWidget);
      expect(find.byKey(const Key('ble-scale-glyph')), findsOneWidget);
      expect(_title(tester), 'กำลังหาตาชั่ง…');
      expect(_subtitle(tester), 'เปิดตาชั่งและวางไว้ใกล้มือถือ');
      expect(_coreBorder(tester), const Color(0xFF2A2A30));
      expect(find.text('ข้อมูลสำหรับนักพัฒนา'), findsOneWidget);
      expect(find.byKey(const Key('ble-stop-scan-button')), findsOneWidget);
      expect(find.text('หยุดสแกน'), findsOneWidget);

      // Developer content, safety note, link log, services and packets are
      // NOT built while the section is collapsed.
      expect(find.byKey(const Key('ble-dev-content')), findsNothing);
      expect(find.byKey(const Key('ble-safety-note')), findsNothing);
      expect(find.byKey(const Key('ble-link-log-card')), findsNothing);
      expect(find.byKey(const Key('ble-packet-count')), findsNothing);
      expect(
        find.byKey(const Key('ble-service-$kScaleServiceUuid')),
        findsNothing,
      );
      expect(gateway.startScanCalls, 1);

      // Advertisement results appear as device cards with a primary button.
      gateway.emitDevice(sampleDevice);
      gateway.emitDevice(unnamedDevice);
      await tester.pump();
      await tester.pump();
      expect(find.text('MY_SCALE'), findsOneWidget);
      expect(find.text('อุปกรณ์ไม่ทราบชื่อ'), findsOneWidget);
      expect(find.text('เชื่อมต่อ'), findsNWidgets(2));
      expect(
        find.byKey(const Key('ble-device-card-AA:BB:CC:DD:EE:FF')),
        findsOneWidget,
      );
      // MAC / dBm moved into the developer section, not the main screen.
      expect(find.textContaining('AA:BB:CC'), findsNothing);
      expect(find.textContaining('-52 dBm'), findsNothing);
      expect(find.textContaining('-80 dBm'), findsNothing);

      // Stop scanning so the list is stable before connecting.
      await tester.tap(find.byKey(const Key('ble-stop-scan-button')));
      await _settleAsync(tester);
      expect(_title(tester), 'เลือกตาชั่ง');
      expect(_subtitle(tester), 'แตะการ์ดด้านล่างเพื่อเชื่อมต่อ');
      expect(find.byKey(const Key('ble-radar-rings')), findsNothing);
      expect(find.byKey(const Key('ble-rescan-button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('ble-device-AA:BB:CC:DD:EE:FF')));
      await _settleAsync(tester);

      // Connected session: green core, big status, auto-reconnect hint.
      expect(find.byKey(const Key('ble-session-view')), findsOneWidget);
      expect(
        find.byKey(const Key('ble-device-card-AA:BB:CC:DD:EE:FF')),
        findsOneWidget,
      );
      expect(_title(tester), 'เชื่อมต่อแล้ว');
      expect(_subtitle(tester), 'ครั้งหน้าจะต่อให้อัตโนมัติ');
      expect(_coreBorder(tester), BrewV3Colors.targetGreen);
      expect(find.byKey(const Key('ble-radar-rings')), findsNothing);
      expect(find.text('ตัดการเชื่อมต่อ'), findsOneWidget);
      expect(find.text('ลืมอุปกรณ์'), findsOneWidget);
      expect(find.byKey(const Key('ble-disconnect-button')), findsOneWidget);
      expect(find.byKey(const Key('ble-forget-button')), findsOneWidget);

      // Only FFB0/FFB2 was subscribed, nothing read, never F000FFC0.
      expect(gateway.subscribedCharacteristics, <String>[kScaleNotifyCharKey]);
      expect(gateway.readCharacteristics, isEmpty);
      expect(gateway.calls.any((String c) => c.startsWith('read:')), isFalse);
      expect(gateway.calls.any((String c) => c.contains('write')), isFalse);
      expect(
        gateway.calls.any(
          (String c) => c.startsWith('subscribe:') && c.contains('f000ffc0'),
        ),
        isFalse,
      );

      // Still collapsed after connecting: no services / packets / link log.
      expect(find.byKey(const Key('ble-dev-content')), findsNothing);
      expect(find.byKey(const Key('ble-link-log-card')), findsNothing);
      expect(find.byKey(const Key('ble-packet-count')), findsNothing);

      // Expand "ข้อมูลสำหรับนักพัฒนา".
      await _toggleDeveloper(tester);
      expect(find.byKey(const Key('ble-dev-content')), findsOneWidget);
      expect(find.byKey(const Key('ble-safety-note')), findsOneWidget);
      final String safetyText = tester
          .widget<Text>(find.byKey(const Key('ble-safety-note-text')))
          .data!;
      expect(safetyText, contains('FFB0/FFB2'));
      expect(safetyText, contains('F000FFC0'));
      expect(safetyText, contains('ไม่อ่าน characteristics อื่นอัตโนมัติ'));
      expect(safetyText, contains('ไม่ส่งคำสั่งเขียน'));

      // Link log starts with the connect event (time + reason).
      await _scrollTo(tester, find.byKey(const Key('ble-link-log-card')));
      expect(find.byKey(const Key('ble-link-log-card')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('ble-link-log-count'))).data,
        '(1)',
      );
      expect(find.text('เชื่อมต่อ'), findsOneWidget);
      expect(find.textContaining('MY_SCALE สำเร็จ'), findsOneWidget);

      // Every service and characteristic is listed inside the developer
      // section; F000FFC0 is shown as blocked, never probed.
      final Finder scaleService = find.byKey(
        const Key('ble-service-$kScaleServiceUuid'),
      );
      await _scrollTo(tester, scaleService);
      expect(scaleService, findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('ble-char-$kScaleNotifyCharKey')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('ble-char-$kScaleWriteCharKey')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('ble-char-$kScaleFileWriteCharKey')),
        findsOneWidget,
      );
      expect(find.text('FFB0'), findsWidgets);
      expect(find.text('FFB2'), findsWidgets);
      expect(find.text('FFB1'), findsWidgets);
      expect(find.text('FFB4'), findsWidgets);
      expect(find.text('NOTIFY'), findsWidgets);
      expect(find.text('WRITE'), findsWidgets);
      expect(find.textContaining('สมัครรับแล้ว (FFB0/FFB2)'), findsOneWidget);

      final Finder firmwareService = find.byKey(
        const Key('ble-service-$kFirmwareServiceUuid'),
      );
      await _scrollTo(tester, firmwareService);
      expect(firmwareService, findsOneWidget);
      expect(find.text('BLOCKED'), findsOneWidget);
      expect(
        find.byKey(const Key('ble-blocked-service-$kFirmwareServiceUuid')),
        findsOneWidget,
      );
      expect(
        find.textContaining('ไม่อ่าน ไม่เขียน ไม่สมัครรับ'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('ble-char-$kFirmwareNotifyCharKey')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('ble-char-$kFirmwareWriteCharKey')),
        findsOneWidget,
      );
      expect(
        find.text('ห้ามแตะ service F000FFC0 (ไม่อ่าน / ไม่เขียน / ไม่สมัครรับ)'),
        findsNWidgets(2),
      );

      final Finder batteryService = find.byKey(
        const Key('ble-service-$kBatteryServiceUuid'),
      );
      await _scrollTo(tester, batteryService);
      expect(batteryService, findsOneWidget);
      expect(
        find.textContaining('ไม่ได้สมัครรับ (รองรับ FFB0/FFB2, FFF0/FFF2, 181D/2A9D)'),
        findsWidgets,
      );
      expect(find.textContaining('ไม่อ่านอัตโนมัติ'), findsWidgets);

      // No automatic reads happened, so the packet log starts empty.
      await _scrollTo(tester, find.byKey(const Key('ble-packet-count')));
      expect(
        tester.widget<Text>(find.byKey(const Key('ble-packet-count'))).data,
        '(0)',
      );

      // A raw FFB2 notification is logged and displayed as hex, never parsed.
      gateway.emitPacket(
        deviceId: sampleDevice.id,
        serviceUuid: kScaleServiceUuid,
        characteristicUuid: kScaleNotifyUuid,
        bytes: <int>[0xAA, 0x01, 0x02],
      );
      await tester.pump();
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const Key('ble-packet-count'))).data,
        '(1)',
      );
      expect(find.text('AA 01 02'), findsOneWidget);

      // Notifications from F000FFC0 or other characteristics never appear.
      gateway.emitPacket(
        deviceId: sampleDevice.id,
        serviceUuid: kFirmwareServiceUuid,
        characteristicUuid: kFirmwareNotifyUuid,
        bytes: <int>[0xDE, 0xAD],
      );
      gateway.emitPacket(
        deviceId: sampleDevice.id,
        serviceUuid: kBatteryServiceUuid,
        characteristicUuid: kBatteryLevelUuid,
        bytes: <int>[0x64],
        source: BlePacketSource.indication,
      );
      await tester.pump();
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const Key('ble-packet-count'))).data,
        '(1)',
      );
      expect(find.text('DE AD'), findsNothing);
      expect(find.text('64'), findsNothing);
      expect(tester.takeException(), isNull);

      // "ล้าง" and "ส่งออก" sit inside the developer section and are easy to
      // hit (48dp tall, half-width pills).
      await tester.ensureVisible(find.byKey(const Key('ble-export-button')));
      await tester.pump();
      final Size exportSize = tester.getSize(
        find.byKey(const Key('ble-export-button')),
      );
      final Size clearSize = tester.getSize(
        find.byKey(const Key('ble-clear-packets-button')),
      );
      expect(exportSize.height, greaterThanOrEqualTo(48));
      expect(clearSize.height, greaterThanOrEqualTo(48));

      // Export writes the JSON log (GATT map + link log + packets).
      await tester.tap(find.byKey(const Key('ble-export-button')));
      await _settleAsync(tester);
      expect(exportStore.contents.length, 1);
      final Map<String, dynamic> doc =
          jsonDecode(exportStore.contents.single) as Map<String, dynamic>;
      expect(doc['format'], 'dropa-ble-log');
      expect(doc['version'], 2);
      expect(doc['packetCount'], 1);
      expect(
        (doc['packets'] as List<dynamic>).last,
        containsPair('hex', 'AA 01 02'),
      );
      final List<dynamic> linkLog = doc['linkLog'] as List<dynamic>;
      expect(linkLog.length, 1);
      expect(
        (linkLog.single as Map<String, dynamic>)['event'],
        'connected',
      );
      expect(find.byKey(const Key('ble-export-message')), findsOneWidget);
      expect(find.textContaining('บันทึกและส่งออกแล้ว'), findsOneWidget);

      // "ล้าง" clears the packet log.
      await tester.ensureVisible(find.byKey(const Key('ble-clear-packets-button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('ble-clear-packets-button')));
      await tester.pump();
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const Key('ble-packet-count'))).data,
        '(0)',
      );
      expect(find.text('AA 01 02'), findsNothing);
      expect(find.byKey(const Key('ble-packets-empty')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Leaving the page keeps the app-level session alive; the Real Brew
      // screen shows the real connection status (never a weight) and only an
      // explicit user disconnect ends the link.
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _settleAsync(tester);
      expect(find.byType(BleConnectPage), findsNothing);
      expect(gateway.disconnectedDevices, isNot(contains(sampleDevice.id)));

      final BrewViewState state =
          tester.widget<BrewV3View>(find.byType(BrewV3View)).state;
      expect(state.demoMode, isFalse);
      expect(state.scaleConnected, isTrue);
      expect(state.subtitle, 'เชื่อมต่อแล้ว · MY_SCALE');
      expect(state.weightHeadlineText, kBrewV3WaitingDecodeText);
      expect(state.weightHeadlineText, 'รอถอดรหัสข้อมูล');
      expect(state.weightGrams, isNull);
      expect(state.flowGramsPerSecond, isNull);
      expect(state.displayText, '--.-');
      expect(
        tester.widget<BrewV3View>(find.byType(BrewV3View)).chart.hasData,
        isFalse,
      );
      expect(find.byKey(const Key('brew-connect-button')), findsOneWidget);

      // Still no write/read was sent during the whole session.
      expect(gateway.readCharacteristics, isEmpty);
      expect(gateway.calls.any((String c) => c.contains('write')), isFalse);
    },
  );

  testWidgets(
    'app-level BLE session survives leaving the connect page: connected → '
    'back to Brew shows "เชื่อมต่อแล้ว · MY_SCALE" → reopen shows the connected '
    'session without scanning again; only the user disconnect ends it',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final FakeBleGateway gateway = FakeBleGateway(
        services: sampleServices(),
      );
      final FakeBleExportStore exportStore = FakeBleExportStore();
      addTearDown(gateway.dispose);

      // Production shell owns the single app-level BleConnectController.
      await tester.pumpWidget(
        DropaApp(
          bleGateway: gateway,
          bleExportStore: exportStore,
          initialScaleMode: ScaleMode.bluetooth,
        ),
      );
      await tester.pump();
      await tester.pump();

      // 1) Open connect page: the idle controller starts its first scan once.
      await _openBleFromTopLeft(tester);
      expect(find.byType(BleConnectPage), findsOneWidget);
      expect(gateway.startScanCalls, 1);

      // 2) Connect to MY_SCALE.
      await _scanAndConnect(tester, gateway, alreadySettled: true);
      expect(_title(tester), 'เชื่อมต่อแล้ว');
      expect(find.byKey(const Key('ble-session-view')), findsOneWidget);
      expect(gateway.connectedDevices, <String>[sampleDevice.id]);
      expect(gateway.subscribedCharacteristics, <String>[kScaleNotifyCharKey]);

      // 3) Leave the connect page with the back button: no disconnect.
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _settleAsync(tester);
      expect(find.byType(BleConnectPage), findsNothing);
      expect(gateway.disconnectedDevices, isEmpty);

      // Brew screen shows the real connection state and waits for decoding.
      BrewViewState state =
          tester.widget<BrewV3View>(find.byType(BrewV3View)).state;
      expect(state.demoMode, isFalse);
      expect(state.scaleConnected, isTrue);
      expect(state.subtitle, 'เชื่อมต่อแล้ว · MY_SCALE');
      expect(state.subtitle, isNot(kBrewV3OfflineText));
      expect(state.weightHeadlineText, 'รอถอดรหัสข้อมูล');
      expect(state.weightGrams, isNull);
      expect(state.elapsed, isNull);
      expect(state.flowGramsPerSecond, isNull);
      expect(state.displayText, '--.-');
      expect(find.byKey(const Key('brew-connect-button')), findsOneWidget);

      // 4) Re-enter the connect page while connected: shows the live session,
      // does NOT scan again, does NOT reconnect and does NOT disconnect.
      final int connectsBefore = gateway.connectedDevices.length;
      final int startsBefore = gateway.startScanCalls;
      await _openBleFromTopLeft(tester);
      expect(find.byType(BleConnectPage), findsOneWidget);
      expect(find.byKey(const Key('ble-session-view')), findsOneWidget);
      expect(find.byKey(const Key('ble-scan-view')), findsNothing);
      expect(_title(tester), 'เชื่อมต่อแล้ว');
      expect(_subtitle(tester), 'ครั้งหน้าจะต่อให้อัตโนมัติ');
      expect(find.text('ตัดการเชื่อมต่อ'), findsOneWidget);
      expect(gateway.startScanCalls, startsBefore);
      expect(gateway.connectedDevices.length, connectsBefore);
      expect(gateway.disconnectedDevices, isEmpty);
      expect(gateway.subscribedCharacteristics, <String>[kScaleNotifyCharKey]);
      expect(gateway.readCharacteristics, isEmpty);
      expect(gateway.calls.any((String c) => c.contains('write')), isFalse);

      // 5) Only the user's explicit "ตัดการเชื่อมต่อ" ends the session; the
      // Brew screen then honestly returns to "รอเชื่อมต่อตาชั่ง".
      await tester.tap(find.byKey(const Key('ble-disconnect-button')));
      await _settleAsync(tester);
      expect(gateway.disconnectedDevices, contains(sampleDevice.id));
      expect(find.byKey(const Key('ble-session-view')), findsNothing);
      expect(find.byKey(const Key('ble-scan-view')), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _settleAsync(tester);
      expect(find.byType(BleConnectPage), findsNothing);
      state = tester.widget<BrewV3View>(find.byType(BrewV3View)).state;
      expect(state.scaleConnected, isFalse);
      expect(state.subtitle, kBrewV3OfflineText);
      expect(state.weightGrams, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'a dropped link is logged in the developer section, main screen shows only '
    'short human status, auto-reconnect succeeds and exhausted retries offer '
    'manual retry / rescan',
    (WidgetTester tester) async {
      final FakeBleGateway gateway = await _openConnectPage(tester);
      await _scanAndConnect(tester, gateway, alreadySettled: true);
      expect(_title(tester), 'เชื่อมต่อแล้ว');

      // Link drops: main screen shows the orange reconnect state with short
      // human wording — the raw reason stays out of the main screen.
      gateway.emitConnection(
        sampleDevice.id,
        connected: false,
        error: 'link timeout (GATT 133)',
      );
      await tester.pump();
      await tester.pump();
      expect(_title(tester), 'กำลังเชื่อมต่อใหม่…');
      expect(_subtitle(tester), 'รอสักครู่');
      expect(_coreBorder(tester), BrewV3Colors.accent);
      expect(find.byKey(const Key('ble-radar-rings')), findsOneWidget);
      expect(find.text('ยกเลิก'), findsOneWidget);
      expect(find.textContaining('link timeout'), findsNothing);
      expect(find.textContaining('GATT 133'), findsNothing);
      expect(find.byKey(const Key('ble-dev-content')), findsNothing);

      // The log (time + raw reason) lives in "ข้อมูลสำหรับนักพัฒนา".
      await _toggleDeveloper(tester);
      expect(find.byKey(const Key('ble-link-log-card')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('ble-link-log-count'))).data,
        '(3)',
      );
      expect(find.text('หลุด'), findsOneWidget);
      expect(find.text('ตั้งเวลาต่อใหม่'), findsOneWidget);
      expect(find.textContaining('link timeout (GATT 133)'), findsWidgets);

      // The automatic reconnect succeeds and is logged.
      await tester.pump(const Duration(milliseconds: 30));
      await _settleAsync(tester);
      expect(_title(tester), 'เชื่อมต่อแล้ว');
      expect(_subtitle(tester), 'ครั้งหน้าจะต่อให้อัตโนมัติ');
      expect(
        tester.widget<Text>(find.byKey(const Key('ble-link-log-count'))).data,
        '(5)',
      );
      expect(find.text('ต่อใหม่สำเร็จ'), findsOneWidget);
      expect(
        gateway.subscribedCharacteristics,
        <String>[kScaleNotifyCharKey, kScaleNotifyCharKey],
      );
      expect(gateway.readCharacteristics, isEmpty);

      // A second drop fails to reconnect: controller keeps retrying with the
      // last delay until the user explicitly cancels / rescans.
      gateway.connectError = const BleGatewayException('GATT error 133');
      gateway.emitConnection(
        sampleDevice.id,
        connected: false,
        error: 'supervision timeout',
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      await _settleAsync(tester);
      expect(_title(tester), 'กำลังเชื่อมต่อใหม่…');
      expect(_subtitle(tester), 'รอสักครู่');
      expect(_coreBorder(tester), BrewV3Colors.accent);
      expect(find.byKey(const Key('ble-radar-rings')), findsOneWidget);
      expect(find.text('ต่อใหม่ไม่สำเร็จ'), findsWidgets);
      expect(find.text('หยุดต่อใหม่'), findsNothing);
      expect(find.text('ยกเลิก'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Cancel ends the retry loop and returns to the device list / scan view.
      await _tapVisible(tester, find.text('ยกเลิก'));
      await _settleAsync(tester);
      expect(find.byKey(const Key('ble-scan-view')), findsOneWidget);
      expect(find.byKey(const Key('ble-session-view')), findsNothing);
      await _tapVisible(tester, find.byKey(const Key('ble-rescan-button')));
      await _settleAsync(tester);
      expect(_title(tester), 'กำลังหาตาชั่ง…');
      expect(gateway.startScanCalls, 2);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('manual cancel stops a pending automatic reconnect', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final FakeBleGateway gateway = FakeBleGateway(services: sampleServices());
    addTearDown(gateway.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: _ConnectHost(
          gateway: gateway,
          reconnectDelays: const <Duration>[Duration(seconds: 30)],
        ),
      ),
    );
    await _scanAndConnect(tester, gateway);

    gateway.emitConnection(
      sampleDevice.id,
      connected: false,
      error: 'link lost',
    );
    await tester.pump();
    await tester.pump();
    expect(_title(tester), 'กำลังเชื่อมต่อใหม่…');
    expect(find.textContaining('link lost'), findsNothing);
    expect(find.text('ยกเลิก'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ble-disconnect-button')));
    await _settleAsync(tester);
    expect(find.byKey(const Key('ble-scan-view')), findsOneWidget);
    expect(find.byKey(const Key('ble-session-view')), findsNothing);

    // Even well after the scheduled delay, no reconnect attempt happens.
    final int connectsBefore = gateway.connectedDevices.length;
    await tester.pump(const Duration(seconds: 31));
    await _settleAsync(tester);
    expect(gateway.connectedDevices.length, connectsBefore);
    expect(find.byKey(const Key('ble-scan-view')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
    'permission denial is explained in human language and can be retried',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final FakeBleGateway gateway = FakeBleGateway(
        permissionGranted: false,
        requestGranted: false,
      );
      addTearDown(gateway.dispose);

      await tester.pumpWidget(
        MaterialApp(home: _ConnectHost(gateway: gateway)),
      );
      await _settleAsync(tester);

      expect(_title(tester), 'ยังไม่ได้รับสิทธิ์ Bluetooth');
      expect(
        _subtitle(tester),
        'อนุญาตให้แอปใช้ Bluetooth ในการตั้งค่า แล้วลองอีกครั้ง',
      );
      expect(_coreBorder(tester), BrewV3Colors.overTarget);
      expect(find.byKey(const Key('ble-radar-rings')), findsNothing);
      expect(gateway.requestPermissionCalls, 1);
      expect(gateway.startScanCalls, 0);
      expect(find.byKey(const Key('ble-retry-permission-button')), findsOneWidget);
      expect(find.text('ข้อมูลสำหรับนักพัฒนา'), findsOneWidget);

      // Granting on retry starts the scan.
      gateway.requestGranted = true;
      await tester.tap(find.byKey(const Key('ble-retry-permission-button')));
      await _settleAsync(tester);
      expect(gateway.requestPermissionCalls, 2);
      expect(gateway.startScanCalls, 1);
      expect(gateway.permissionGranted, isTrue);
      expect(_title(tester), 'กำลังหาตาชั่ง…');
      expect(find.byKey(const Key('ble-stop-scan-button')), findsOneWidget);

      // Unmount the page so its scan timer and stream subscriptions are closed.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('Bluetooth off and empty scan results are shown honestly', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final FakeBleGateway gateway = FakeBleGateway(
      availability: BleAvailability.poweredOff,
    );
    addTearDown(gateway.dispose);

    await tester.pumpWidget(
      MaterialApp(home: _ConnectHost(gateway: gateway)),
    );
    await _settleAsync(tester);

    expect(_title(tester), 'Bluetooth ปิดอยู่');
    expect(_subtitle(tester), 'เปิด Bluetooth แล้วลองอีกครั้ง');
    expect(_coreBorder(tester), BrewV3Colors.overTarget);
    expect(gateway.startScanCalls, 0);
    expect(find.byKey(const Key('ble-retry-button')), findsOneWidget);
    expect(find.text('ลองอีกครั้ง'), findsOneWidget);

    // Technical detail (empty device list) is inside the developer section.
    expect(find.byKey(const Key('ble-devices-empty')), findsNothing);
    await _toggleDeveloper(tester);
    expect(find.byKey(const Key('ble-devices-empty')), findsOneWidget);

    // Turning Bluetooth on starts scanning; no devices yields an honest hint.
    gateway.availability = BleAvailability.poweredOn;
    gateway.emitAvailability(BleAvailability.poweredOn);
    await _settleAsync(tester);
    expect(_title(tester), 'กำลังหาตาชั่ง…');
    expect(gateway.startScanCalls, 1);

    await tester.tap(find.byKey(const Key('ble-stop-scan-button')));
    await _settleAsync(tester);
    expect(_title(tester), 'ไม่พบตาชั่ง');
    expect(
      _subtitle(tester),
      'เช็กว่าเปิดตาชั่ง Bluetooth และปิดแอพอื่นที่ต่ออยู่',
    );
    expect(find.byKey(const Key('ble-radar-rings')), findsNothing);
    expect(find.byKey(const Key('ble-rescan-button')), findsOneWidget);
    expect(find.byKey(const Key('ble-devices-empty')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
    'connection failure shows a short human error on the main screen, keeps '
    'the raw error only in the developer section, and retries the device',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final FakeBleGateway gateway = FakeBleGateway(services: sampleServices())
        ..connectError = const BleGatewayException('GATT error 133');
      addTearDown(gateway.dispose);

      await tester.pumpWidget(
        MaterialApp(home: _ConnectHost(gateway: gateway)),
      );
      await _scanAndConnect(tester, gateway);

      expect(find.byKey(const Key('ble-scan-view')), findsOneWidget);
      expect(find.byKey(const Key('ble-session-view')), findsNothing);
      expect(_title(tester), 'เชื่อมต่อไม่สำเร็จ');
      expect(_subtitle(tester), 'ลองเข้าใกล้ตาชั่งแล้วเชื่อมต่ออีกครั้ง');
      expect(_coreBorder(tester), BrewV3Colors.overTarget);
      expect(find.byKey(const Key('ble-radar-rings')), findsNothing);
      expect(
        find.byKey(const Key('ble-device-card-AA:BB:CC:DD:EE:FF')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('ble-retry-button')), findsOneWidget);
      expect(find.byKey(const Key('ble-rescan-button')), findsOneWidget);
      expect(gateway.disconnectedDevices, contains(sampleDevice.id));

      // Raw error text is NOT on the main screen (and the section is closed).
      expect(find.textContaining('GATT error 133'), findsNothing);
      expect(find.byKey(const Key('ble-dev-content')), findsNothing);

      // It is visible to developers after expanding the section.
      await _toggleDeveloper(tester);
      expect(find.byKey(const Key('ble-dev-raw-error')), findsOneWidget);
      expect(find.textContaining('GATT error 133'), findsWidgets);

      // Clearing the fault and tapping "ลองอีกครั้ง" reconnects to the card's
      // device and subscribes only to FFB0/FFB2.
      gateway.connectError = null;
      await _tapVisible(tester, find.byKey(const Key('ble-retry-button')));
      await _settleAsync(tester);
      expect(_title(tester), 'เชื่อมต่อแล้ว');
      expect(gateway.subscribedCharacteristics, <String>[kScaleNotifyCharKey]);
      expect(gateway.readCharacteristics, isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'the connect page paints the theme chosen on the Brew screen and '
    '"ลืมอุปกรณ์" ends the session and starts a fresh scan',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const BrewBackgroundSelection matcha = BrewBackgroundSelection.theme(4);
      expect(matcha.isLight, isTrue);
      final FakeBleGateway gateway = FakeBleGateway(
        services: sampleServices(),
      );
      addTearDown(gateway.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: BrewV3Screen(
            backgroundStore: _MemoryBackgroundStore(background: matcha),
            bleGateway: gateway,
            bleExportStore: FakeBleExportStore(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      await _openBleFromTopLeft(tester);

      // Same painted background as the Brew screen, with light-theme text.
      final BrewV3Background bg = tester.widget<BrewV3Background>(
        find.byType(BrewV3Background),
      );
      expect(bg.selection, matcha);
      expect(find.byKey(const Key('brew-theme-background')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('ble-state-title'))).style!.color,
        kBrewV3LightTextColor,
      );
      final Scaffold pageScaffold = tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(BleConnectPage),
          matching: find.byType(Scaffold),
        ),
      );
      expect(pageScaffold.backgroundColor, matcha.baseColor);

      // Connect, then "ลืมอุปกรณ์" disconnects and scans fresh (no remember).
      await _scanAndConnect(tester, gateway);
      expect(_title(tester), 'เชื่อมต่อแล้ว');
      expect(gateway.startScanCalls, 1);

      await _tapVisible(tester, find.byKey(const Key('ble-forget-button')));
      await _settleAsync(tester);
      expect(gateway.disconnectedDevices, contains(sampleDevice.id));
      expect(gateway.startScanCalls, 2);
      expect(find.byKey(const Key('ble-scan-view')), findsOneWidget);
      expect(find.byKey(const Key('ble-session-view')), findsNothing);
      expect(_title(tester), 'กำลังหาตาชั่ง…');
      expect(
        find.byKey(const Key('ble-device-card-AA:BB:CC:DD:EE:FF')),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
