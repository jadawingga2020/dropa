import 'package:shared_preferences/shared_preferences.dart';

import 'ble_models.dart';

/// Persistence boundary for the last successfully connected scale so the app
/// can reconnect automatically on launch / resume without opening the connect
/// page (Round A item 5).
///
/// Production uses [SharedPreferencesBleDeviceStore]; tests inject an in-memory
/// fake so no platform plugin is required.
abstract class BleRememberedDeviceStore {
  /// The remembered device, or null when nothing was saved / the user forgot it.
  Future<BleDeviceInfo?> load();

  /// Remembers [device] after a successful connection.
  Future<void> save(BleDeviceInfo device);

  /// Clears the remembered device (explicit disconnect / forget).
  Future<void> clear();
}

/// SharedPreferences-backed store (Android / iOS).
class SharedPreferencesBleDeviceStore implements BleRememberedDeviceStore {
  const SharedPreferencesBleDeviceStore();

  static const String idKey = 'ble_remembered_device_id';
  static const String nameKey = 'ble_remembered_device_name';
  static const String rssiKey = 'ble_remembered_device_rssi';
  static const String servicesKey = 'ble_remembered_device_services';

  @override
  Future<BleDeviceInfo?> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? id = prefs.getString(idKey);
    if (id == null || id.trim().isEmpty) {
      return null;
    }
    return BleDeviceInfo(
      id: id,
      name: prefs.getString(nameKey),
      rssi: prefs.getInt(rssiKey),
      advertisedServices:
          prefs.getStringList(servicesKey) ?? const <String>[],
    );
  }

  @override
  Future<void> save(BleDeviceInfo device) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(idKey, device.id);
    final String? name = device.name;
    if (name == null) {
      await prefs.remove(nameKey);
    } else {
      await prefs.setString(nameKey, name);
    }
    final int? rssi = device.rssi;
    if (rssi == null) {
      await prefs.remove(rssiKey);
    } else {
      await prefs.setInt(rssiKey, rssi);
    }
    await prefs.setStringList(servicesKey, device.advertisedServices);
  }

  @override
  Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(idKey);
    await prefs.remove(nameKey);
    await prefs.remove(rssiKey);
    await prefs.remove(servicesKey);
  }
}
