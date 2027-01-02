import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:universal_ble/universal_ble.dart' as ub;

import 'ble_gateway.dart';
import 'ble_models.dart';

/// Real BLE implementation backed by the `universal_ble` plugin (BSD-3-Clause).
///
/// Scope: scan, connect, discover services/characteristics and subscribe to
/// the scale's `FFB0/FFB2` notification characteristic. Guards enforce that:
///  * only `FFB0/FFB2` can ever be subscribed ([bleSubscriptionAllowed]);
///  * the firmware-update service `F000FFC0` is never read, written or
///    subscribed ([bleReadAllowed] / [bleSubscriptionAllowed]);
///  * there is no write method in this class, so no custom scale command is
///    ever sent.
class UniversalBleGateway implements BleGateway {
  UniversalBleGateway();

  final StreamController<BleRawPacket> _packetController =
      StreamController<BleRawPacket>.broadcast();
  final Map<String, StreamSubscription<List<int>>> _valueSubscriptions =
      <String, StreamSubscription<List<int>>>{};
  final Map<String, BlePacketSource> _subscriptionSources =
      <String, BlePacketSource>{};

  @override
  Stream<BleDeviceInfo> get scanResults =>
      ub.UniversalBle.scanStream.map(_mapDevice);

  @override
  Stream<BleAvailability> get availabilityChanges =>
      ub.UniversalBle.availabilityStream.map(_mapAvailability);

  @override
  Stream<BleConnectionEvent> connectionEvents(String deviceId) =>
      ub.UniversalBle.connectionChangeStream(deviceId).map(
        (ub.BleConnectionChange change) => BleConnectionEvent(
          deviceId: change.deviceId,
          connected: change.isConnected,
          error: change.error,
        ),
      );

  @override
  Stream<BleRawPacket> get packets => _packetController.stream;

  @override
  Future<BleAvailability> checkAvailability() async {
    final ub.AvailabilityState state = await ub.UniversalBle
        .getBluetoothAvailabilityState();
    return _mapAvailability(state);
  }

  @override
  Future<bool> hasPermissions() async {
    try {
      return await ub.UniversalBle.hasPermissions();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermissions() async {
    try {
      await ub.UniversalBle.requestPermissions();
      return await ub.UniversalBle.hasPermissions();
    } catch (_) {
      // Denied or unavailable; report as "not granted" so the UI can explain.
      return false;
    }
  }

  @override
  Future<void> startScan() {
    return ub.UniversalBle.startScan();
  }

  @override
  Future<void> stopScan() async {
    try {
      await ub.UniversalBle.stopScan();
    } catch (_) {
      // Stopping a scan that is not running must not surface as an error.
    }
  }

  @override
  Future<void> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    // A reconnect after a dropped link needs fresh value-stream listeners;
    // stale ones from the previous link are cancelled here. The CCCD
    // subscription itself is re-issued by subscribe() after discovery.
    await _cancelSubscriptionsFor(deviceId);
    await ub.UniversalBle.connect(deviceId, timeout: timeout);
  }

  @override
  Future<void> disconnect(String deviceId) async {
    await _cancelSubscriptionsFor(deviceId);
    try {
      await ub.UniversalBle.disconnect(deviceId);
    } catch (_) {
      // Best-effort teardown; the UI already leaves the connected state.
    }
  }

  @override
  Future<List<BleServiceInfo>> discoverServices(String deviceId) async {
    final List<ub.BleService> services = await ub.UniversalBle.discoverServices(
      deviceId,
      timeout: const Duration(seconds: 15),
    );
    return services
        .map(
          (ub.BleService service) => BleServiceInfo(
            uuid: service.uuid,
            characteristics: service.characteristics
                .map(
                  (ub.BleCharacteristic characteristic) => BleCharacteristicInfo(
                    uuid: characteristic.uuid,
                    serviceUuid: service.uuid,
                    properties: characteristic.properties
                        .map((ub.CharacteristicProperty p) => p.name)
                        .toList(growable: false),
                  ),
                )
                .toList(growable: false),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> subscribe(
    String deviceId,
    BleCharacteristicInfo characteristic,
  ) async {
    // Hard guard: subscriptions are allowed only on supported scale channels
    // (FFB0/FFB2, FFF0/FFF2|FFF4|FFF1, 181D/2A9D). In particular the F000FFC0
    // firmware-update service can never be subscribed.
    if (!bleSubscriptionAllowed(
      characteristic.serviceUuid,
      characteristic.uuid,
    )) {
      throw const BleGatewayException(
        'สมัครรับได้เฉพาะ FFB0/FFB2, FFF0/FFF2, 181D/2A9D เท่านั้น (ห้ามแตะ service F000FFC0)',
      );
    }
    final bool useNotify = characteristic.supportsNotify;
    if (!useNotify && !characteristic.supportsIndicate) {
      throw BleGatewayException(
        '${shortBleUuid(characteristic.uuid)} ไม่มีคุณสมบัติ notify/indicate',
      );
    }
    final String key =
        '$deviceId|${characteristic.serviceUuid}|${characteristic.uuid}';
    final BlePacketSource source = useNotify
        ? BlePacketSource.notification
        : BlePacketSource.indication;
    final bool addedListener = !_valueSubscriptions.containsKey(key);
    if (addedListener) {
      // Attach the value-stream listener before enabling CCCD notifications so
      // the earliest frames are never dropped.
      _subscriptionSources[key] = source;
      _valueSubscriptions[key] = ub.UniversalBle.characteristicValueStream(
        deviceId,
        characteristic.uuid,
        serviceId: characteristic.serviceUuid,
      ).listen(
        (List<int> value) {
          _packetController.add(
            BleRawPacket(
              seq: 0,
              timestamp: DateTime.now(),
              deviceId: deviceId,
              serviceUuid: characteristic.serviceUuid,
              characteristicUuid: characteristic.uuid,
              source: _subscriptionSources[key] ?? source,
              bytes: List<int>.unmodifiable(value),
            ),
          );
        },
        onError: (Object _) {
          // A single failed notification stream must not crash the session.
        },
      );
    }
    // Standard GATT subscription (CCCD) needed to observe packets. No value
    // is written to any characteristic.
    try {
      if (useNotify) {
        await ub.UniversalBle.subscribeNotifications(
          deviceId,
          characteristic.serviceUuid,
          characteristic.uuid,
        );
      } else {
        await ub.UniversalBle.subscribeIndications(
          deviceId,
          characteristic.serviceUuid,
          characteristic.uuid,
        );
      }
    } catch (_) {
      if (addedListener) {
        await _valueSubscriptions.remove(key)?.cancel();
        _subscriptionSources.remove(key);
      }
      rethrow;
    }
    // On Android, request low-latency BLE connection parameters so scale
    // notifications arrive promptly instead of being delayed/batched by a
    // power-saving connection interval. This is an OS link parameter hint
    // only — it never reads, writes or subscribes to any characteristic.
    unawaited(_requestLowLatencyConnection(deviceId));
  }

  Future<void> _requestLowLatencyConnection(String deviceId) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await ub.UniversalBle.requestConnectionPriority(
        deviceId,
        ub.BleConnectionPriority.highPerformance,
        timeout: const Duration(seconds: 2),
      );
    } catch (_) {
      // Best-effort hint: older stacks or devices may reject priority changes.
    }
  }

  @override
  Future<List<int>> readCharacteristic(
    String deviceId,
    BleCharacteristicInfo characteristic, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    // Hard guard: the firmware-update service F000FFC0 must never be read.
    // The controller never calls this method automatically.
    if (!bleReadAllowed(characteristic.serviceUuid, characteristic.uuid)) {
      throw const BleGatewayException(
        'ห้ามอ่าน characteristic ใน service F000FFC0 (firmware update)',
      );
    }
    final List<int> value = await ub.UniversalBle.read(
      deviceId,
      characteristic.serviceUuid,
      characteristic.uuid,
      timeout: timeout,
    );
    return List<int>.unmodifiable(value);
  }

  Future<void> _cancelSubscriptionsFor(String deviceId) async {
    final String prefix = '$deviceId|';
    final List<String> keys = _valueSubscriptions.keys
        .where((String key) => key.startsWith(prefix))
        .toList();
    for (final String key in keys) {
      await _valueSubscriptions.remove(key)?.cancel();
      _subscriptionSources.remove(key);
    }
  }

  BleDeviceInfo _mapDevice(ub.BleDevice device) {
    final String? sanitized = device.name?.trim();
    final String? raw = device.rawName?.trim();
    final String? name = (sanitized != null && sanitized.isNotEmpty)
        ? sanitized
        : (raw != null && raw.isNotEmpty ? raw : null);
    return BleDeviceInfo(
      id: device.deviceId,
      name: name,
      rssi: device.rssi,
      advertisedServices: device.services,
    );
  }

  BleAvailability _mapAvailability(ub.AvailabilityState state) {
    return switch (state) {
      ub.AvailabilityState.poweredOn => BleAvailability.poweredOn,
      ub.AvailabilityState.poweredOff => BleAvailability.poweredOff,
      ub.AvailabilityState.unauthorized => BleAvailability.unauthorized,
      ub.AvailabilityState.unsupported => BleAvailability.unsupported,
      _ => BleAvailability.unknown,
    };
  }
}
