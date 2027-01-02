import 'package:flutter/foundation.dart';

/// Bluetooth Low Energy availability as shown to the UI.
enum BleAvailability { poweredOn, poweredOff, unauthorized, unsupported, unknown }

/// One Bluetooth LE device seen during a scan (advertisement data only).
@immutable
class BleDeviceInfo {
  const BleDeviceInfo({
    required this.id,
    this.name,
    this.rssi,
    this.advertisedServices = const <String>[],
  });

  final String id;
  final String? name;
  final int? rssi;

  /// Service UUIDs advertised by the device (not the full GATT database).
  final List<String> advertisedServices;

  String get displayName {
    final String? n = name?.trim();
    if (n != null && n.isNotEmpty) {
      return n;
    }
    return 'อุปกรณ์ไม่ทราบชื่อ';
  }
}

/// One GATT characteristic, including every property the device reports.
///
/// The app never sends custom write commands to the scale. Properties such as
/// `write` are displayed for diagnostics only and are never acted upon.
@immutable
class BleCharacteristicInfo {
  const BleCharacteristicInfo({
    required this.uuid,
    required this.serviceUuid,
    required this.properties,
  });

  final String uuid;
  final String serviceUuid;
  final List<String> properties;

  bool get supportsNotify => properties.contains('notify');
  bool get supportsIndicate => properties.contains('indicate');
  bool get supportsRead => properties.contains('read');
  bool get supportsWrite =>
      properties.contains('write') ||
      properties.contains('writeWithoutResponse');
}

/// One GATT service and its characteristics.
@immutable
class BleServiceInfo {
  const BleServiceInfo({required this.uuid, required this.characteristics});

  final String uuid;
  final List<BleCharacteristicInfo> characteristics;
}

/// Where a raw packet came from.
enum BlePacketSource { notification, indication, read }

/// One raw packet observed from the connected device. The bytes are never
/// parsed or turned into a weight in this phase; the log is stored verbatim.
@immutable
class BleRawPacket {
  const BleRawPacket({
    required this.seq,
    required this.timestamp,
    required this.deviceId,
    required this.characteristicUuid,
    required this.source,
    required this.bytes,
    this.serviceUuid,
  });

  /// 1-based sequence number within the current connection session.
  final int seq;
  final DateTime timestamp;
  final String deviceId;
  final String? serviceUuid;
  final String characteristicUuid;
  final BlePacketSource source;
  final List<int> bytes;

  String get hexSpaced => bytes
      .map((int b) => (b & 0xFF).toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(' ');

  String get hexCompact => bytes
      .map((int b) => (b & 0xFF).toRadixString(16).padLeft(2, '0').toUpperCase())
      .join();

  BleRawPacket copyWith({int? seq, DateTime? timestamp}) {
    return BleRawPacket(
      seq: seq ?? this.seq,
      timestamp: timestamp ?? this.timestamp,
      deviceId: deviceId,
      serviceUuid: serviceUuid,
      characteristicUuid: characteristicUuid,
      source: source,
      bytes: bytes,
    );
  }
}

/// A connection state change reported by the gateway.
@immutable
class BleConnectionEvent {
  const BleConnectionEvent({
    required this.deviceId,
    required this.connected,
    this.error,
  });

  final String deviceId;
  final bool connected;
  final String? error;
}

/// Result of probing one characteristic after connect: whether notifications
/// / indications were subscribed and whether a read succeeded.
@immutable
class BleCharacteristicProbe {
  const BleCharacteristicProbe({
    this.subscribed = false,
    this.read = false,
    this.error,
  });

  final bool subscribed;
  final bool read;
  final String? error;

  BleCharacteristicProbe copyWith({bool? subscribed, bool? read, String? error}) {
    return BleCharacteristicProbe(
      subscribed: subscribed ?? this.subscribed,
      read: read ?? this.read,
      error: error ?? this.error,
    );
  }
}

/// Stable key for a characteristic inside the selected device.
String bleCharacteristicKey(String serviceUuid, String characteristicUuid) =>
    '$serviceUuid|$characteristicUuid';

/// Formats a Bluetooth SIG base UUID (`0000XXXX-0000-1000-8000-00805f9b34fb`)
/// as the short 16-bit `XXXX`; other UUIDs are returned upper-case in full.
String shortBleUuid(String uuid) {
  final String lower = uuid.toLowerCase();
  const String baseSuffix = '-0000-1000-8000-00805f9b34fb';
  if (lower.length == 36 &&
      lower.startsWith('0000') &&
      lower.endsWith(baseSuffix)) {
    return lower.substring(4, 8).toUpperCase();
  }
  return lower.toUpperCase();
}

/// Supported Bluetooth scale protocols, aligned with Crema.
enum ScaleProtocol { icomon, lefu, timemore }

/// Supported scale service / notify UUID constants (short 16-bit forms).
const String kBleScaleServiceShortUuid = 'FFB0';
const String kBleScaleNotifyShortUuid = 'FFB2';
const String kBleLefuServiceShortUuid = 'FFF0';
const String kBleLefuNotifyShortUuid = 'FFF2';
const String kBleLefuAltNotifyShortUuid = 'FFF4';
const String kBleLefuWriteShortUuid = 'FFF1';
const String kBleTimemoreServiceShortUuid = '181D';
const String kBleTimemoreNotifyShortUuid = '2A9D';

/// Prefix of the vendor firmware-update service (`F000FFC0-…`) and its
/// characteristics (`F000FFC1-…`, `F000FFC2-…`) that the app must never read,
/// write or subscribe to.
const String kBleFirmwareUpdateServicePrefix = 'F000FFC';

/// Detects which [ScaleProtocol] a GATT service UUID belongs to, or `null`
/// if unsupported.
ScaleProtocol? detectScaleProtocolForService(String serviceUuid) {
  switch (shortBleUuid(serviceUuid)) {
    case kBleScaleServiceShortUuid:
      return ScaleProtocol.icomon;
    case kBleLefuServiceShortUuid:
      return ScaleProtocol.lefu;
    case kBleTimemoreServiceShortUuid:
      return ScaleProtocol.timemore;
    default:
      return null;
  }
}

/// Whether [uuid] is one of the supported scale data services (`FFB0`, `FFF0`,
/// or `181D`). Accepts short and full Bluetooth SIG base UUIDs in any case.
bool isBleScaleService(String uuid) =>
    detectScaleProtocolForService(uuid) != null;

/// Whether the characteristic is a supported scale notification characteristic:
///  * `FFB0` -> only `FFB2` (strict ICOMON / MY_SCALE guard);
///  * `FFF0` -> `FFF2`, `FFF4`, or `FFF1` (Lefu / Unique Health);
///  * `181D` -> `2A9D` (TIMEMORE Black Mirror).
bool isBleScaleNotifyCharacteristic(
  String serviceUuid,
  String characteristicUuid,
) {
  final String svc = shortBleUuid(serviceUuid);
  final String ch = shortBleUuid(characteristicUuid);
  if (svc == kBleScaleServiceShortUuid) {
    return ch == kBleScaleNotifyShortUuid;
  }
  if (svc == kBleLefuServiceShortUuid) {
    return ch == kBleLefuNotifyShortUuid ||
        ch == kBleLefuAltNotifyShortUuid ||
        ch == kBleLefuWriteShortUuid;
  }
  if (svc == kBleTimemoreServiceShortUuid) {
    return ch == kBleTimemoreNotifyShortUuid;
  }
  return false;
}

/// Whether [device] looks like a compatible scale by advertised name or
/// service UUID (matching Crema's compatibility list).
bool isCompatibleBleScaleDevice(BleDeviceInfo device) {
  final String name = (device.name ?? '').trim().toLowerCase();
  if (name.contains('scale') ||
      name.contains('icomon') ||
      name.contains('nutri') ||
      name.contains('coffee') ||
      name.contains('lefu') ||
      name.contains('unique') ||
      name.contains('korre') ||
      name.contains('morre') ||
      name.contains('lorre') ||
      name.contains('torre') ||
      name.contains('timemore') ||
      name.contains('black mirror') ||
      name.contains('blackmirror') ||
      name.contains('basic') ||
      name.contains('kitchen') ||
      name.startsWith('my') ||
      name.startsWith('lf')) {
    return true;
  }
  return device.advertisedServices.any(isBleScaleService);
}

/// Human-readable label for a [ScaleProtocol].
String scaleProtocolLabel(ScaleProtocol protocol) => switch (protocol) {
  ScaleProtocol.icomon => 'ICOMON / MY_SCALE (FFB0/FFB2)',
  ScaleProtocol.lefu => 'Lefu / Unique Health (FFF0/FFF2)',
  ScaleProtocol.timemore => 'TIMEMORE Black Mirror (181D/2A9D)',
};

/// Whether [uuid] belongs to the firmware-update service (`F000FFC0…`) or one
/// of its characteristics (`F000FFC1…`, `F000FFC2…`).
///
/// Everything in this service (read, write, subscribe) is off limits: the app
/// never touches it, even if it advertises notify/read properties.
bool isBleFirmwareUpdateService(String uuid) {
  final String compact = uuid.trim().toUpperCase().replaceAll('-', '');
  return compact.startsWith(kBleFirmwareUpdateServicePrefix);
}

/// Single gate for notification/indication subscriptions: only supported scale
/// channels (`FFB0/FFB2`, `FFF0/FFF2|FFF4|FFF1`, `181D/2A9D`) are allowed, and
/// never anything in the firmware-update service (`F000FFC0`).
bool bleSubscriptionAllowed(String serviceUuid, String characteristicUuid) {
  if (isBleFirmwareUpdateService(serviceUuid)) {
    return false;
  }
  return isBleScaleNotifyCharacteristic(serviceUuid, characteristicUuid);
}

/// Single gate for GATT reads: everything in `F000FFC0` is forbidden, checked
/// against both the service UUID and the characteristic UUID.
bool bleReadAllowed(String serviceUuid, [String? characteristicUuid]) {
  if (isBleFirmwareUpdateService(serviceUuid)) {
    return false;
  }
  if (characteristicUuid != null &&
      isBleFirmwareUpdateService(characteristicUuid)) {
    return false;
  }
  return true;
}

/// A timestamped entry in the per-session link log: connect, link loss
/// (with time and reason) and every automatic reconnect step.
enum BleLinkLogKind {
  connected,
  linkLost,
  reconnectScheduled,
  reconnectAttempt,
  reconnectSucceeded,
  reconnectFailed,
  reconnectGaveUp,
}

/// One link-log entry (`timestamp` + `kind` + human-readable `reason`).
///
/// The reason is never dropped: it is shown on the BLE page and exported in
/// the JSON log so intermittent drops on real hardware can be diagnosed.
@immutable
class BleLinkLogEntry {
  const BleLinkLogEntry({
    required this.timestamp,
    required this.kind,
    required this.reason,
    this.attempt,
  });

  final DateTime timestamp;
  final BleLinkLogKind kind;
  final String reason;

  /// 1-based automatic reconnect attempt this entry belongs to, if any.
  final int? attempt;
}

/// Stable human-readable label for the packet source.
String blePacketSourceLabel(BlePacketSource source) {
  return switch (source) {
    BlePacketSource.notification => 'NOTIFY',
    BlePacketSource.indication => 'INDICATE',
    BlePacketSource.read => 'READ',
  };
}

/// Error type used by the gateway boundary so UI text stays independent of the
/// BLE plugin's exception classes.
class BleGatewayException implements Exception {
  const BleGatewayException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Normalises any error thrown by a gateway into a short UI message.
String describeBleError(Object error) {
  final String raw = error is BleGatewayException
      ? error.message
      : error.toString();
  final String cleaned = raw
      .replaceFirst(RegExp(r'^Exception:\s*'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) {
    return 'ข้อผิดพลาดที่ไม่ทราบสาเหตุ';
  }
  return cleaned.length > 180 ? '${cleaned.substring(0, 177)}…' : cleaned;
}
