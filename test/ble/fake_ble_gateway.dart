import 'dart:async';

import 'package:dropa/ble/ble_export.dart';
import 'package:dropa/ble/ble_gateway.dart';
import 'package:dropa/ble/ble_models.dart';

/// In-memory [BleGateway] fake for controller and widget tests.
///
/// Every call the controller makes is recorded in [calls]. The class has no
/// write methods because the real boundary does not either.
class FakeBleGateway implements BleGateway {
  FakeBleGateway({
    this.permissionGranted = true,
    this.requestGranted = true,
    this.availability = BleAvailability.poweredOn,
    List<BleServiceInfo>? services,
    Map<String, List<int>>? readValues,
  }) : services = services ?? <BleServiceInfo>[],
       readValues = readValues ?? <String, List<int>>{};

  bool permissionGranted;
  bool requestGranted;
  BleAvailability availability;
  List<BleServiceInfo> services;
  Map<String, List<int>> readValues;
  Object? connectError;

  /// Optional gate used by render tests to hold the controller in the
  /// `connecting` phase until the completer is completed.
  Completer<void>? connectCompleter;
  Object? discoverError;
  Object? startScanError;
  Object? subscribeError;
  int requestPermissionCalls = 0;
  int startScanCalls = 0;
  int stopScanCalls = 0;
  final List<String> calls = <String>[];
  final List<String> subscribedCharacteristics = <String>[];
  final List<String> readCharacteristics = <String>[];
  final List<String> connectedDevices = <String>[];
  final List<String> disconnectedDevices = <String>[];

  final StreamController<BleDeviceInfo> _scan =
      StreamController<BleDeviceInfo>.broadcast();
  final StreamController<BleAvailability> _availability =
      StreamController<BleAvailability>.broadcast();
  final StreamController<BleRawPacket> _packets =
      StreamController<BleRawPacket>.broadcast();
  final Map<String, StreamController<BleConnectionEvent>> _connection =
      <String, StreamController<BleConnectionEvent>>{};

  StreamController<BleConnectionEvent> _connectionFor(String deviceId) {
    return _connection.putIfAbsent(
      deviceId,
      () => StreamController<BleConnectionEvent>.broadcast(),
    );
  }

  @override
  Stream<BleDeviceInfo> get scanResults => _scan.stream;

  @override
  Stream<BleAvailability> get availabilityChanges => _availability.stream;

  @override
  Stream<BleConnectionEvent> connectionEvents(String deviceId) =>
      _connectionFor(deviceId).stream;

  @override
  Stream<BleRawPacket> get packets => _packets.stream;

  @override
  Future<BleAvailability> checkAvailability() async {
    calls.add('checkAvailability');
    return availability;
  }

  @override
  Future<bool> hasPermissions() async {
    calls.add('hasPermissions');
    return permissionGranted;
  }

  @override
  Future<bool> requestPermissions() async {
    calls.add('requestPermissions');
    requestPermissionCalls++;
    permissionGranted = requestGranted;
    return requestGranted;
  }

  @override
  Future<void> startScan() async {
    calls.add('startScan');
    startScanCalls++;
    final Object? error = startScanError;
    if (error != null) {
      throw error;
    }
  }

  @override
  Future<void> stopScan() async {
    calls.add('stopScan');
    stopScanCalls++;
  }

  @override
  Future<void> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    calls.add('connect:$deviceId');
    final Completer<void>? gate = connectCompleter;
    if (gate != null) {
      await gate.future;
    }
    final Object? error = connectError;
    if (error != null) {
      throw error;
    }
    connectedDevices.add(deviceId);
  }

  @override
  Future<void> disconnect(String deviceId) async {
    calls.add('disconnect:$deviceId');
    disconnectedDevices.add(deviceId);
  }

  @override
  Future<List<BleServiceInfo>> discoverServices(String deviceId) async {
    calls.add('discoverServices:$deviceId');
    final Object? error = discoverError;
    if (error != null) {
      throw error;
    }
    return services;
  }

  @override
  Future<void> subscribe(
    String deviceId,
    BleCharacteristicInfo characteristic,
  ) async {
    final String key = '${characteristic.serviceUuid}|${characteristic.uuid}';
    calls.add('subscribe:$key');
    final Object? error = subscribeError;
    if (error != null) {
      throw error;
    }
    subscribedCharacteristics.add(key);
  }

  @override
  Future<List<int>> readCharacteristic(
    String deviceId,
    BleCharacteristicInfo characteristic, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final String key = bleCharacteristicKey(
      characteristic.serviceUuid,
      characteristic.uuid,
    );
    calls.add('read:$key');
    readCharacteristics.add(key);
    final List<int>? value = readValues[key];
    if (value == null) {
      throw const BleGatewayException('read failed');
    }
    return List<int>.unmodifiable(value);
  }

  // ---- Test drivers -------------------------------------------------------

  void emitDevice(BleDeviceInfo device) => _scan.add(device);

  void emitAvailability(BleAvailability value) => _availability.add(value);

  void emitConnection(String deviceId, {required bool connected, String? error}) {
    _connectionFor(deviceId).add(
      BleConnectionEvent(deviceId: deviceId, connected: connected, error: error),
    );
  }

  /// Emits a raw notification/indication packet from the connected device.
  void emitPacket({
    required String deviceId,
    required String serviceUuid,
    required String characteristicUuid,
    required List<int> bytes,
    BlePacketSource source = BlePacketSource.notification,
    int seq = 0,
  }) {
    _packets.add(
      BleRawPacket(
        seq: seq,
        timestamp: DateTime.utc(2026, 12, 23, 12),
        deviceId: deviceId,
        serviceUuid: serviceUuid,
        characteristicUuid: characteristicUuid,
        source: source,
        bytes: List<int>.unmodifiable(bytes),
      ),
    );
  }

  Future<void> dispose() async {
    await _scan.close();
    await _availability.close();
    await _packets.close();
    for (final StreamController<BleConnectionEvent> controller
        in _connection.values) {
      await controller.close();
    }
  }
}

/// In-memory export boundary capturing the JSON the controller produces.
class FakeBleExportStore implements BleExportStore {
  final List<String> fileNames = <String>[];
  final List<String> contents = <String>[];
  final List<String> subjects = <String>[];
  Object? error;
  String? shareError;

  @override
  Future<BleExportResult> saveAndShare({
    required String fileName,
    required String content,
    required String subject,
  }) async {
    fileNames.add(fileName);
    contents.add(content);
    subjects.add(subject);
    final Object? failure = error;
    if (failure != null) {
      throw failure;
    }
    return BleExportResult(
      path: r'C:\dropa_fake\ble_exports\' + fileName,
      shared: shareError == null,
      shareError: shareError,
    );
  }
}

/// MY_SCALE-style GATT layout used across the BLE tests.
///
///  * `FFB0` is the scale data service: `FFB2` (notify) is the only
///    characteristic the app may subscribe to; `FFB1` and `FFB4` advertise
///    read/write properties as bait that the app must never touch.
///  * `F000FFC0` is the vendor firmware-update service, advertising read,
///    notify and indicate as bait. The app must never read, write or
///    subscribe to anything in it.
///  * `180F` (battery) advertises read + indicate and must not be read or
///    subscribed either.
const String kScaleServiceUuid = '0000ffb0-0000-1000-8000-00805f9b34fb';
const String kScaleNotifyUuid = '0000ffb2-0000-1000-8000-00805f9b34fb';
const String kScaleWriteUuid = '0000ffb1-0000-1000-8000-00805f9b34fb';
const String kScaleFileWriteUuid = '0000ffb4-0000-1000-8000-00805f9b34fb';
const String kFirmwareServiceUuid = 'f000ffc0-0000-1000-8000-00805f9b34fb';
const String kFirmwareNotifyUuid = 'f000ffc1-0000-1000-8000-00805f9b34fb';
const String kFirmwareWriteUuid = 'f000ffc2-0000-1000-8000-00805f9b34fb';
const String kBatteryServiceUuid = '0000180f-0000-1000-8000-00805f9b34fb';
const String kBatteryLevelUuid = '00002a19-0000-1000-8000-00805f9b34fb';

const String kScaleNotifyCharKey = '$kScaleServiceUuid|$kScaleNotifyUuid';
const String kScaleWriteCharKey = '$kScaleServiceUuid|$kScaleWriteUuid';
const String kScaleFileWriteCharKey = '$kScaleServiceUuid|$kScaleFileWriteUuid';
const String kFirmwareNotifyCharKey = '$kFirmwareServiceUuid|$kFirmwareNotifyUuid';
const String kFirmwareWriteCharKey = '$kFirmwareServiceUuid|$kFirmwareWriteUuid';
const String kBatteryCharKey = '$kBatteryServiceUuid|$kBatteryLevelUuid';

List<BleServiceInfo> sampleServices() {
  return const <BleServiceInfo>[
    BleServiceInfo(
      uuid: kScaleServiceUuid,
      characteristics: <BleCharacteristicInfo>[
        BleCharacteristicInfo(
          uuid: kScaleNotifyUuid,
          serviceUuid: kScaleServiceUuid,
          properties: <String>['notify'],
        ),
        BleCharacteristicInfo(
          uuid: kScaleWriteUuid,
          serviceUuid: kScaleServiceUuid,
          properties: <String>['read', 'write', 'writeWithoutResponse'],
        ),
        BleCharacteristicInfo(
          uuid: kScaleFileWriteUuid,
          serviceUuid: kScaleServiceUuid,
          properties: <String>['read', 'writeWithoutResponse'],
        ),
      ],
    ),
    BleServiceInfo(
      uuid: kFirmwareServiceUuid,
      characteristics: <BleCharacteristicInfo>[
        BleCharacteristicInfo(
          uuid: kFirmwareNotifyUuid,
          serviceUuid: kFirmwareServiceUuid,
          properties: <String>['read', 'notify', 'indicate'],
        ),
        BleCharacteristicInfo(
          uuid: kFirmwareWriteUuid,
          serviceUuid: kFirmwareServiceUuid,
          properties: <String>['read', 'write', 'writeWithoutResponse'],
        ),
      ],
    ),
    BleServiceInfo(
      uuid: kBatteryServiceUuid,
      characteristics: <BleCharacteristicInfo>[
        BleCharacteristicInfo(
          uuid: kBatteryLevelUuid,
          serviceUuid: kBatteryServiceUuid,
          properties: <String>['read', 'indicate'],
        ),
      ],
    ),
  ];
}

const BleDeviceInfo sampleDevice = BleDeviceInfo(
  id: 'AA:BB:CC:DD:EE:FF',
  name: 'MY_SCALE',
  rssi: -52,
  advertisedServices: <String>[kScaleServiceUuid],
);

const BleDeviceInfo unnamedDevice = BleDeviceInfo(
  id: '11:22:33:44:55:66',
  name: null,
  rssi: -80,
);
