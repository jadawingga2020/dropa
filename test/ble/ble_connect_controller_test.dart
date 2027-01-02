import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:dropa/ble/ble_connect_controller.dart';
import 'package:dropa/ble/ble_device_store.dart';
import 'package:dropa/ble/ble_models.dart';

import 'fake_ble_gateway.dart';

class _MemoryRememberedDeviceStore implements BleRememberedDeviceStore {
  _MemoryRememberedDeviceStore({this.initial});

  BleDeviceInfo? initial;
  BleDeviceInfo? get device => initial;

  @override
  Future<BleDeviceInfo?> load() async => initial;

  @override
  Future<void> save(BleDeviceInfo device) async {
    initial = device;
  }

  @override
  Future<void> clear() async {
    initial = null;
  }
}

class _Harness {
  _Harness({
    FakeBleGateway? gateway,
    FakeBleExportStore? exportStore,
    this.reconnectDelays = const <Duration>[
      Duration(milliseconds: 4),
      Duration(milliseconds: 6),
    ],
  }) : gateway = gateway ?? FakeBleGateway(),
       exportStore = exportStore ?? FakeBleExportStore();

  final FakeBleGateway gateway;
  final FakeBleExportStore exportStore;
  final List<Duration> reconnectDelays;

  late final BleConnectController controller = BleConnectController(
    gateway: gateway,
    exportStore: exportStore,
    scanDuration: const Duration(seconds: 30),
    reconnectDelays: reconnectDelays,
  );

  /// Starts, finds [sampleDevice], stops scanning and connects to it.
  Future<void> connectSample() async {
    gateway.services = sampleServices();
    await controller.start();
    gateway.emitDevice(sampleDevice);
    await pumpEventQueue();
    await controller.stopScanNow();
    await controller.connectDevice(sampleDevice);
    await pumpEventQueue();
  }
}

Future<void> _waitFor(int milliseconds) async {
  await Future<void>.delayed(Duration(milliseconds: milliseconds));
  await pumpEventQueue();
}

void main() {
  test('permission denied stops the flow and can be retried', () async {
    final FakeBleGateway gateway = FakeBleGateway(
      permissionGranted: false,
      requestGranted: false,
    );
    final BleConnectController controller = BleConnectController(
      gateway: gateway,
      exportStore: FakeBleExportStore(),
    );
    addTearDown(() async {
      controller.dispose();
      await gateway.dispose();
    });

    await controller.start();

    expect(controller.phase, BleConnectPhase.permissionDenied);
    expect(controller.statusText, contains('ยังไม่ได้รับสิทธิ์ Bluetooth'));
    expect(gateway.requestPermissionCalls, 1);
    expect(gateway.startScanCalls, 0);

    // Retry after the user grants the permission: scanning starts.
    gateway.requestGranted = true;
    await controller.retryPermission();
    expect(controller.phase, BleConnectPhase.scanning);
    expect(gateway.startScanCalls, 1);
    expect(gateway.permissionGranted, isTrue);
  });

  test('asks for permission when not granted yet and then scans', () async {
    final FakeBleGateway gateway = FakeBleGateway(
      permissionGranted: false,
      requestGranted: true,
    );
    final BleConnectController controller = BleConnectController(
      gateway: gateway,
      exportStore: FakeBleExportStore(),
    );
    addTearDown(() async {
      controller.dispose();
      await gateway.dispose();
    });

    await controller.start();

    expect(controller.phase, BleConnectPhase.scanning);
    expect(gateway.requestPermissionCalls, 1);
    expect(gateway.startScanCalls, 1);
    expect(controller.statusText, contains('กำลังค้นหา'));
  });

  test('lists scan results and stops scanning', () async {
    final FakeBleGateway gateway = FakeBleGateway();
    final BleConnectController controller = BleConnectController(
      gateway: gateway,
      exportStore: FakeBleExportStore(),
    );
    addTearDown(() async {
      controller.dispose();
      await gateway.dispose();
    });

    await controller.start();
    expect(controller.phase, BleConnectPhase.scanning);

    gateway.emitDevice(sampleDevice);
    gateway.emitDevice(unnamedDevice);
    await pumpEventQueue();

    expect(controller.devices.length, 2);
    expect(controller.devices.first.displayName, 'MY_SCALE');
    expect(controller.devices.last.displayName, 'อุปกรณ์ไม่ทราบชื่อ');
    expect(controller.statusText, contains('2'));

    await controller.stopScanNow();
    expect(controller.phase, BleConnectPhase.scanFinished);
    expect(gateway.stopScanCalls, 1);
    expect(controller.statusText, contains('พบ 2 อุปกรณ์'));
  });

  test('bluetooth off is reported and auto-recovers when powered on', () async {
    final FakeBleGateway gateway = FakeBleGateway(
      availability: BleAvailability.poweredOff,
    );
    final BleConnectController controller = BleConnectController(
      gateway: gateway,
      exportStore: FakeBleExportStore(),
    );
    addTearDown(() async {
      controller.dispose();
      await gateway.dispose();
    });

    await controller.start();
    expect(controller.phase, BleConnectPhase.bluetoothOff);
    expect(controller.statusText, contains('Bluetooth ปิดอยู่'));
    expect(gateway.startScanCalls, 0);

    gateway.availability = BleAvailability.poweredOn;
    gateway.emitAvailability(BleAvailability.poweredOn);
    await pumpEventQueue();
    expect(controller.phase, BleConnectPhase.scanning);
    expect(gateway.startScanCalls, 1);
  });

  test(
    'connect subscribes ONLY to FFB0/FFB2, never reads anything, never '
    'touches F000FFC0 and logs only FFB2 packets',
    () async {
      final _Harness h = _Harness();
      addTearDown(() async {
        h.controller.dispose();
        await h.gateway.dispose();
      });

      await h.connectSample();

      final BleConnectController c = h.controller;
      expect(c.phase, BleConnectPhase.connected);
      expect(c.isConnected, isTrue);
      expect(c.selectedDevice, sampleDevice);
      expect(c.services.length, 3);
      expect(c.characteristicCount, 6);
      expect(c.subscribedCharacteristicCount, 1);

      // Only FFB0/FFB2 was subscribed. Nothing else — in particular nothing in
      // the F000FFC0 firmware-update service or the battery service.
      expect(
        h.gateway.subscribedCharacteristics,
        <String>[kScaleNotifyCharKey],
      );
      expect(h.gateway.subscribedCharacteristics, isNot(contains(kScaleWriteCharKey)));
      expect(
        h.gateway.subscribedCharacteristics,
        isNot(contains(kFirmwareNotifyCharKey)),
      );
      expect(h.gateway.subscribedCharacteristics, isNot(contains(kBatteryCharKey)));

      // No characteristic was read (no auto-reads) and nothing was written.
      expect(h.gateway.readCharacteristics, isEmpty);
      expect(
        h.gateway.calls.any((String call) => call.startsWith('read:')),
        isFalse,
      );
      expect(
        h.gateway.calls.any((String call) => call.startsWith('write')),
        isFalse,
      );
      expect(
        h.gateway.calls.any(
          (String call) =>
              call.startsWith('subscribe:') && call.contains('f000ffc0'),
        ),
        isFalse,
      );

      // Probes: FFB2 subscribed; every other characteristic untouched.
      expect(c.probes[kScaleNotifyCharKey]!.subscribed, isTrue);
      expect(c.probes[kScaleNotifyCharKey]!.read, isFalse);
      expect(c.probes[kScaleNotifyCharKey]!.error, isNull);
      for (final String key in <String>[
        kScaleWriteCharKey,
        kScaleFileWriteCharKey,
        kFirmwareNotifyCharKey,
        kFirmwareWriteCharKey,
        kBatteryCharKey,
      ]) {
        expect(c.probes[key]!.subscribed, isFalse, reason: key);
        expect(c.probes[key]!.read, isFalse, reason: key);
        expect(c.probes[key]!.error, isNull, reason: key);
      }
      expect(c.packets, isEmpty);
      expect(c.statusText, contains('FFB0/FFB2'));
      expect(c.statusText, contains('ไม่มีการส่งคำสั่งเขียน'));
      expect(c.linkLog.single.kind, BleLinkLogKind.connected);

      // A notification from FFB2 is logged verbatim.
      h.gateway.emitPacket(
        deviceId: sampleDevice.id,
        serviceUuid: kScaleServiceUuid,
        characteristicUuid: kScaleNotifyUuid,
        bytes: <int>[0xAA, 0x01, 0x02],
      );
      await pumpEventQueue();
      expect(c.packets.length, 1);
      expect(c.packets.single.seq, 1);
      expect(c.packets.single.source, BlePacketSource.notification);
      expect(c.packets.single.hexSpaced, 'AA 01 02');

      // Notifications from the firmware service, battery or write char are
      // dropped even if the gateway ever forwarded them.
      h.gateway.emitPacket(
        deviceId: sampleDevice.id,
        serviceUuid: kFirmwareServiceUuid,
        characteristicUuid: kFirmwareNotifyUuid,
        bytes: <int>[0xFF, 0xFF],
      );
      h.gateway.emitPacket(
        deviceId: sampleDevice.id,
        serviceUuid: kBatteryServiceUuid,
        characteristicUuid: kBatteryLevelUuid,
        bytes: <int>[0x64],
        source: BlePacketSource.indication,
      );
      h.gateway.emitPacket(
        deviceId: sampleDevice.id,
        serviceUuid: kScaleServiceUuid,
        characteristicUuid: kScaleWriteUuid,
        bytes: <int>[0x01],
      );
      h.gateway.emitPacket(
        deviceId: 'unrelated',
        serviceUuid: kScaleServiceUuid,
        characteristicUuid: kScaleNotifyUuid,
        bytes: <int>[0x55],
      );
      await pumpEventQueue();
      expect(c.packets.length, 1);

      // Second FFB2 notification continues the sequence.
      h.gateway.emitPacket(
        deviceId: sampleDevice.id,
        serviceUuid: kScaleServiceUuid,
        characteristicUuid: kScaleNotifyUuid,
        bytes: <int>[0xBB, 0x02],
      );
      await pumpEventQueue();
      expect(c.packets.length, 2);
      expect(c.packets.last.seq, 2);
      expect(c.packets.last.hexSpaced, 'BB 02');

      // Disconnect clears the session and returns to the device list.
      await c.disconnect();
      expect(c.phase, BleConnectPhase.scanFinished);
      expect(c.selectedDevice, isNull);
      expect(c.services, isEmpty);
      expect(c.packets, isEmpty);
      expect(h.gateway.disconnectedDevices, contains(sampleDevice.id));
    },
  );

  test('failed FFB2 subscription is recorded as a probe error, not fatal', () async {
    final _Harness h = _Harness();
    h.gateway.subscribeError = const BleGatewayException('CCCD write failed');
    addTearDown(() async {
      h.controller.dispose();
      await h.gateway.dispose();
    });

    await h.connectSample();

    final BleConnectController c = h.controller;
    expect(c.phase, BleConnectPhase.connected);
    expect(c.probes[kScaleNotifyCharKey]!.subscribed, isFalse);
    expect(c.probes[kScaleNotifyCharKey]!.error, contains('CCCD write failed'));
    expect(c.subscribedCharacteristicCount, 0);
    expect(c.statusText, contains('ไม่ได้สมัครรับช่องข้อมูลตาชั่ง'));
    expect(
      h.gateway.calls,
      contains('subscribe:$kScaleNotifyCharKey'),
    );
    expect(h.gateway.subscribedCharacteristics, isEmpty);
    expect(h.gateway.readCharacteristics, isEmpty);
  });

  test('connection failure surfaces an error and tears down', () async {
    final FakeBleGateway gateway = FakeBleGateway();
    final BleConnectController controller = BleConnectController(
      gateway: gateway,
      exportStore: FakeBleExportStore(),
    );
    addTearDown(() async {
      controller.dispose();
      await gateway.dispose();
    });

    gateway.connectError = const BleGatewayException('connection timeout');
    await controller.start();
    gateway.emitDevice(sampleDevice);
    await pumpEventQueue();
    await controller.stopScanNow();

    await controller.connectDevice(sampleDevice);

    expect(controller.phase, BleConnectPhase.failed);
    expect(controller.connectionError, 'connection timeout');
    expect(controller.statusText, contains('เชื่อมต่อไม่สำเร็จ'));
    expect(controller.selectedDevice, isNull);
    expect(controller.statusText, isNot(contains('write')));
    expect(gateway.disconnectedDevices, contains(sampleDevice.id));
    expect(gateway.readCharacteristics, isEmpty);
    expect(gateway.subscribedCharacteristics, isEmpty);
  });

  test(
    'dropped link is logged with time + reason and auto-reconnect succeeds '
    'through FFB0/FFB2 only',
    () async {
      final _Harness h = _Harness();
      addTearDown(() async {
        h.controller.dispose();
        await h.gateway.dispose();
      });
      await h.connectSample();
      final BleConnectController c = h.controller;
      expect(c.phase, BleConnectPhase.connected);
      final int connectsBefore = h.gateway.connectedDevices.length;

      final DateTime beforeDrop = DateTime.now();
      h.gateway.emitConnection(
        sampleDevice.id,
        connected: false,
        error: 'link timeout (GATT 133)',
      );
      await pumpEventQueue();

      // Immediately after the event the controller is reconnecting and the
      // disconnect has been logged with its time and reason.
      expect(c.phase, BleConnectPhase.reconnecting);
      expect(c.connectionError, 'link timeout (GATT 133)');
      expect(c.statusText, contains('link timeout (GATT 133)'));
      expect(c.statusText, contains('ครั้งที่ 1/2'));
      final BleLinkLogEntry lost = c.linkLog.firstWhere(
        (BleLinkLogEntry e) => e.kind == BleLinkLogKind.linkLost,
      );
      expect(lost.reason, 'link timeout (GATT 133)');
      expect(lost.timestamp.isBefore(beforeDrop), isFalse);
      expect(
        lost.timestamp.difference(DateTime.now()).inSeconds.abs(),
        lessThanOrEqualTo(5),
      );

      await _waitFor(80);

      expect(c.phase, BleConnectPhase.connected);
      expect(c.isConnected, isTrue);
      expect(c.connectionError, isNull);
      expect(c.statusText, contains('เชื่อมต่ออีกครั้งสำเร็จ'));
      expect(h.gateway.connectedDevices.length, connectsBefore + 1);

      // Re-subscribed only to FFB0/FFB2; still zero reads/writes/FFC0 access.
      expect(
        h.gateway.subscribedCharacteristics,
        <String>[kScaleNotifyCharKey, kScaleNotifyCharKey],
      );
      expect(h.gateway.readCharacteristics, isEmpty);
      expect(
        h.gateway.calls.any((String call) => call.startsWith('write')),
        isFalse,
      );
      expect(
        h.gateway.calls.any(
          (String call) =>
              call.startsWith('subscribe:') && call.contains('f000ffc0'),
        ),
        isFalse,
      );

      expect(
        c.linkLog.map((BleLinkLogEntry e) => e.kind).toList(),
        <BleLinkLogKind>[
          BleLinkLogKind.connected,
          BleLinkLogKind.linkLost,
          BleLinkLogKind.reconnectScheduled,
          BleLinkLogKind.reconnectAttempt,
          BleLinkLogKind.reconnectSucceeded,
        ],
      );
      for (final BleLinkLogEntry entry in c.linkLog) {
        expect(entry.reason, isNotEmpty);
      }
      final BleLinkLogEntry attemptEntry = c.linkLog.firstWhere(
        (BleLinkLogEntry e) => e.kind == BleLinkLogKind.reconnectAttempt,
      );
      expect(attemptEntry.attempt, 1);
      expect(attemptEntry.reason, contains('link timeout (GATT 133)'));

      // A second drop after a successful reconnect is handled the same way.
      h.gateway.emitConnection(sampleDevice.id, connected: false);
      await pumpEventQueue();
      expect(c.phase, BleConnectPhase.reconnecting);
      final BleLinkLogEntry secondLost = c.linkLog.lastWhere(
        (BleLinkLogEntry e) => e.kind == BleLinkLogKind.linkLost,
      );
      expect(secondLost.reason, contains('ไม่ระบุสาเหตุ'));
      await _waitFor(80);
      expect(c.phase, BleConnectPhase.connected);
    },
  );

  test(
    'auto-reconnect retries with backoff, keeps retrying at the last delay '
    'after backoff steps are exhausted, and stops when the user disconnects',
    () async {
      final _Harness h = _Harness(
        reconnectDelays: const <Duration>[
          Duration(milliseconds: 4),
          Duration(milliseconds: 6),
        ],
      );
      addTearDown(() async {
        h.controller.dispose();
        await h.gateway.dispose();
      });
      await h.connectSample();
      final BleConnectController c = h.controller;

      h.gateway.connectError = const BleGatewayException('GATT error 133');
      h.gateway.emitConnection(
        sampleDevice.id,
        connected: false,
        error: 'supervision timeout',
      );
      await pumpEventQueue();
      expect(c.phase, BleConnectPhase.reconnecting);

      await _waitFor(45);

      // Still reconnecting after more than 2 failed attempts (keeps retrying
      // using the last delay until cancelled/disconnected/forgotten).
      expect(c.phase, BleConnectPhase.reconnecting);
      expect(c.connectionError, 'GATT error 133');
      final List<int?> attempts = c.linkLog
          .where((BleLinkLogEntry e) => e.kind == BleLinkLogKind.reconnectAttempt)
          .map((BleLinkLogEntry e) => e.attempt)
          .toList();
      expect(attempts.length, greaterThanOrEqualTo(3));
      expect(attempts.take(3).toList(), <int>[1, 2, 3]);
      expect(
        c.linkLog
            .where((BleLinkLogEntry e) => e.kind == BleLinkLogKind.reconnectGaveUp),
        isEmpty,
      );
      expect(
        c.linkLog
            .where((BleLinkLogEntry e) => e.kind == BleLinkLogKind.reconnectFailed)
            .every((BleLinkLogEntry e) => e.reason.contains('GATT error 133')),
        isTrue,
      );

      // Scale recovers mid-loop: the next retry connects automatically.
      h.gateway.connectError = null;
      await _waitFor(40);
      expect(c.phase, BleConnectPhase.connected);
      expect(c.linkLog.last.kind, BleLinkLogKind.reconnectSucceeded);
    },
  );

  test(
    'open app first, turn on scale later: auto-search retries periodically, '
    'pauses in background, auto-connects when scale appears and stops after '
    'explicit forget',
    () async {
      final FakeBleGateway gateway = FakeBleGateway(services: sampleServices());
      final _MemoryRememberedDeviceStore rememberedStore =
          _MemoryRememberedDeviceStore(initial: sampleDevice);
      final BleConnectController c = BleConnectController(
        gateway: gateway,
        exportStore: FakeBleExportStore(),
        rememberedDeviceStore: rememberedStore,
        autoScanWindow: const Duration(milliseconds: 25),
        autoScanCooldown: const Duration(milliseconds: 25),
      );
      addTearDown(() async {
        c.dispose();
        await gateway.dispose();
      });

      // Default production scan timings fit comfortably within ~20 s while
      // staying below Android's 5 scan starts / 30 s limit.
      final BleConnectController prodDefaults = BleConnectController(
        gateway: FakeBleGateway(),
        exportStore: FakeBleExportStore(),
      );
      addTearDown(prodDefaults.dispose);
      expect(
        prodDefaults.autoScanWindow + prodDefaults.autoScanCooldown,
        lessThanOrEqualTo(const Duration(seconds: 20)),
      );
      expect(
        prodDefaults.autoScanWindow + prodDefaults.autoScanCooldown,
        greaterThanOrEqualTo(const Duration(seconds: 12)),
      );

      // Launch while the scale is still powered off.
      await c.autoConnectIfRemembered();
      expect(c.phase, BleConnectPhase.scanning);
      expect(c.autoSearchActive, isTrue);
      expect(gateway.startScanCalls, 1);

      // Wait through a scan window + cooldown: periodic search starts a 2nd scan.
      await _waitFor(70);
      expect(gateway.startScanCalls, greaterThanOrEqualTo(2));
      expect(c.phase, BleConnectPhase.scanning);

      // App goes to background: periodic scanning pauses completely.
      c.pauseAutoSearch();
      await pumpEventQueue();
      final int scansWhenPaused = gateway.startScanCalls;
      await _waitFor(70);
      expect(gateway.startScanCalls, scansWhenPaused);

      // App resumes: auto-search restarts.
      await c.autoConnectIfRemembered();
      expect(c.phase, BleConnectPhase.scanning);
      expect(gateway.startScanCalls, scansWhenPaused + 1);

      // Scale is finally turned on: app connects automatically.
      gateway.emitDevice(sampleDevice);
      await _waitFor(30);
      expect(c.phase, BleConnectPhase.connected);
      expect(c.selectedDevice?.id, sampleDevice.id);
      expect(c.autoSearchActive, isFalse);

      // Explicit forget/disconnect clears the remembered device and prevents
      // auto-search on the next resume.
      await c.forgetDevice();
      expect(rememberedStore.device, isNull);
      final int scansAfterForget = gateway.startScanCalls;
      await c.autoConnectIfRemembered();
      await _waitFor(40);
      expect(gateway.startScanCalls, scansAfterForget);
    },
  );

  test('manual disconnect cancels a pending automatic reconnect', () async {
    final _Harness h = _Harness(
      reconnectDelays: const <Duration>[Duration(seconds: 30)],
    );
    addTearDown(() async {
      h.controller.dispose();
      await h.gateway.dispose();
    });
    await h.connectSample();
    final BleConnectController c = h.controller;
    h.gateway.emitConnection(
      sampleDevice.id,
      connected: false,
      error: 'link lost',
    );
    await pumpEventQueue();
    expect(c.phase, BleConnectPhase.reconnecting);
    final int connectsBefore = h.gateway.connectedDevices.length;

    await c.disconnect();
    await _waitFor(40);

    expect(c.phase, BleConnectPhase.scanFinished);
    expect(c.selectedDevice, isNull);
    expect(c.linkLog, isEmpty);
    expect(h.gateway.connectedDevices.length, connectsBefore);
  });

  test('empty reconnectDelays disables automatic reconnect but still logs', () async {
    final _Harness h = _Harness(reconnectDelays: const <Duration>[]);
    addTearDown(() async {
      h.controller.dispose();
      await h.gateway.dispose();
    });
    await h.connectSample();
    final BleConnectController c = h.controller;
    h.gateway.emitConnection(
      sampleDevice.id,
      connected: false,
      error: 'remote terminated',
    );
    await pumpEventQueue();
    expect(c.phase, BleConnectPhase.linkLost);
    expect(c.linkLog.last.kind, BleLinkLogKind.linkLost);
    expect(c.linkLog.last.reason, 'remote terminated');
    expect(c.maxReconnectAttempts, 0);
  });

  test('packet cap counts dropped packets instead of growing forever', () async {
    final FakeBleGateway gateway = FakeBleGateway(services: sampleServices());
    final BleConnectController controller = BleConnectController(
      gateway: gateway,
      exportStore: FakeBleExportStore(),
      maxPackets: 2,
    );
    addTearDown(() async {
      controller.dispose();
      await gateway.dispose();
    });
    await controller.start();
    gateway.emitDevice(sampleDevice);
    await pumpEventQueue();
    await controller.stopScanNow();
    await controller.connectDevice(sampleDevice);

    for (int i = 0; i < 3; i++) {
      gateway.emitPacket(
        deviceId: sampleDevice.id,
        serviceUuid: kScaleServiceUuid,
        characteristicUuid: kScaleNotifyUuid,
        bytes: <int>[i],
      );
    }
    await pumpEventQueue();

    expect(controller.packets.length, 2);
    expect(controller.droppedPackets, 1);
    expect(controller.packets.map((BleRawPacket p) => p.seq), <int>[1, 2]);
  });

  test(
    'exports the GATT map, link log and raw packets as JSON (no derived weight)',
    () async {
      final _Harness h = _Harness();
      addTearDown(() async {
        h.controller.dispose();
        await h.gateway.dispose();
      });
      await h.connectSample();
      h.gateway.emitPacket(
        deviceId: sampleDevice.id,
        serviceUuid: kScaleServiceUuid,
        characteristicUuid: kScaleNotifyUuid,
        bytes: <int>[0xAA, 0x01, 0x02],
      );
      await pumpEventQueue();

      h.gateway.emitConnection(
        sampleDevice.id,
        connected: false,
        error: 'link timeout',
      );
      await pumpEventQueue();
      await _waitFor(80);
      expect(h.controller.phase, BleConnectPhase.connected);

      await h.controller.exportLog();

      expect(h.exportStore.fileNames.length, 1);
      expect(h.exportStore.fileNames.single, startsWith('dropa_ble_MY_SCALE_'));
      expect(h.exportStore.fileNames.single, endsWith('.json'));
      expect(h.exportStore.subjects.single, contains('MY_SCALE'));

      final Map<String, dynamic> doc =
          jsonDecode(h.exportStore.contents.single) as Map<String, dynamic>;
      expect(doc['format'], 'dropa-ble-log');
      expect(doc['version'], 2);
      final String note = (doc['note'] as String).toLowerCase();
      expect(note, contains('no custom write'));
      expect(note, contains('ffb0/ffb2'));
      expect(note, contains('f000ffc0'));
      expect(doc['packetCount'], 1);
      expect(doc['droppedPackets'], 0);

      final Map<String, dynamic> device = doc['device'] as Map<String, dynamic>;
      expect(device['id'], sampleDevice.id);
      expect(device['name'], 'MY_SCALE');
      expect(device['rssi'], -52);

      final List<dynamic> services = doc['services'] as List<dynamic>;
      expect(services.length, 3);
      final List<dynamic> chars =
          (services.first as Map<String, dynamic>)['characteristics']
              as List<dynamic>;
      expect(chars.length, 3);
      expect(
        (chars[1] as Map<String, dynamic>)['properties'],
        <String>['read', 'write', 'writeWithoutResponse'],
      );

      // Link log carries the time and reason of the disconnect + reconnect.
      final List<dynamic> linkLog = doc['linkLog'] as List<dynamic>;
      expect(linkLog.length, 5);
      final Map<String, dynamic> lost = linkLog[1] as Map<String, dynamic>;
      expect(lost['event'], 'linkLost');
      expect(lost['reason'], 'link timeout');
      expect(DateTime.parse(lost['timestamp'] as String).isUtc, isTrue);
      final Map<String, dynamic> attempt = linkLog[3] as Map<String, dynamic>;
      expect(attempt['event'], 'reconnectAttempt');
      expect(attempt['attempt'], 1);
      expect(attempt['reason'], contains('link timeout'));
      final Map<String, dynamic> succeeded = linkLog[4] as Map<String, dynamic>;
      expect(succeeded['event'], 'reconnectSucceeded');
      expect(succeeded['reason'], isNotEmpty);

      final List<dynamic> packets = doc['packets'] as List<dynamic>;
      expect(packets.length, 1);
      final Map<String, dynamic> notify = packets.single as Map<String, dynamic>;
      expect(notify['seq'], 1);
      expect(notify['source'], 'notification');
      expect(notify['characteristicUuid'], kScaleNotifyUuid);
      expect(notify['length'], 3);
      expect(notify['hex'], 'AA 01 02');
      expect(notify['bytes'], <int>[0xAA, 0x01, 0x02]);
      expect(notify['timestamp'], '2026-12-23T12:00:00.000Z');
      // Raw bytes only: no parsed weight/grams field anywhere in the export.
      expect(h.exportStore.contents.single.contains('"weight'), isFalse);
      expect(h.exportStore.contents.single.contains('grams'), isFalse);

      expect(h.controller.exportMessage, startsWith('บันทึกและส่งออกแล้ว:'));
      expect(h.controller.lastExportPath, contains('dropa_ble_MY_SCALE_'));

      // A failing export is reported without throwing.
      h.exportStore.error = Exception('disk full');
      await h.controller.exportLog();
      expect(h.controller.exportMessage, startsWith('ส่งออกไม่สำเร็จ'));
      expect(h.controller.exporting, isFalse);

      // A share-sheet failure still reports the saved path.
      h.exportStore
        ..error = null
        ..shareError = 'share unavailable';
      await h.controller.exportLog();
      expect(h.controller.exportMessage, contains('share unavailable'));
      expect(h.controller.lastExportPath, isNotNull);
    },
  );

  test('clearPackets empties the log only while a session exists', () async {
    final _Harness h = _Harness();
    addTearDown(() async {
      h.controller.dispose();
      await h.gateway.dispose();
    });
    h.controller.clearPackets();
    expect(h.controller.packets, isEmpty);

    await h.connectSample();
    expect(h.controller.packets, isEmpty);
    h.gateway.emitPacket(
      deviceId: sampleDevice.id,
      serviceUuid: kScaleServiceUuid,
      characteristicUuid: kScaleNotifyUuid,
      bytes: <int>[0x01, 0x02],
    );
    await pumpEventQueue();
    expect(h.controller.packets, isNotEmpty);
    h.controller.clearPackets();
    expect(h.controller.packets, isEmpty);
    expect(h.controller.droppedPackets, 0);
  });
}
