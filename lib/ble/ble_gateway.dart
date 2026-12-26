import 'ble_models.dart';

/// Boundary between the Brew UI / Phase 3 diagnostics and the BLE plugin.
///
/// Deliberately has **no write API**: the app must not send write commands or
/// custom scale commands while the packet format is unverified. The only
/// standard GATT operations are discovery and notification/indication
/// subscription, restricted to the scale's `FFB0/FFB2` characteristic. The
/// firmware-update service `F000FFC0` must never be read, written or
/// subscribed to, and the controller no longer reads other characteristics
/// automatically (`readCharacteristic` exists only as a guarded manual hook
/// and is never called by [BleConnectController]).
abstract class BleGateway {
  /// Advertisement results emitted while scanning.
  Stream<BleDeviceInfo> get scanResults;

  /// Bluetooth adapter availability changes.
  Stream<BleAvailability> get availabilityChanges;

  /// Connection state changes for one device.
  Stream<BleConnectionEvent> connectionEvents(String deviceId);

  /// Raw values received from subscribed characteristics (notifications or
  /// indications), already attributed to a characteristic.
  Stream<BleRawPacket> get packets;

  Future<BleAvailability> checkAvailability();

  Future<bool> hasPermissions();

  /// Shows the platform permission prompts and returns whether Bluetooth
  /// permissions were granted afterwards.
  Future<bool> requestPermissions();

  Future<void> startScan();

  Future<void> stopScan();

  Future<void> connect(String deviceId, {Duration timeout});

  Future<void> disconnect(String deviceId);

  Future<List<BleServiceInfo>> discoverServices(String deviceId);

  /// Subscribes to notifications (preferred) or indications on [characteristic].
  ///
  /// Implementations must reject anything other than `FFB0/FFB2`
  /// ([bleSubscriptionAllowed]).
  Future<void> subscribe(String deviceId, BleCharacteristicInfo characteristic);

  /// Performs a single read-only GATT read. Never called automatically by the
  /// controller, and implementations must reject the `F000FFC0` service
  /// ([bleReadAllowed]).
  Future<List<int>> readCharacteristic(
    String deviceId,
    BleCharacteristicInfo characteristic, {
    Duration timeout,
  });
}
