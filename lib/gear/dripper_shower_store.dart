import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'dripper_shower_models.dart';

const String kBrewGearActiveKey = 'dropa_brew_gear_active_v1';
const String kBrewGearPresetsKey = 'dropa_brew_gear_presets_v1';
const int kMaxSavedGearPresets = 30;

/// Offline persistence boundary for the active gear and user-saved presets.
abstract interface class BrewGearStore {
  Future<BrewGearConfig> loadActive();
  Future<void> saveActive(BrewGearConfig config);
  Future<List<SavedGearPreset>> loadPresets();
  Future<void> savePresets(List<SavedGearPreset> presets);
}

/// On-device `SharedPreferences` implementation (works 100% offline).
class SharedPreferencesBrewGearStore implements BrewGearStore {
  const SharedPreferencesBrewGearStore();

  @override
  Future<BrewGearConfig> loadActive() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(kBrewGearActiveKey);
      if (raw == null || raw.isEmpty) {
        return BrewGearConfig.defaults;
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map) {
        return BrewGearConfig.fromJson(<String, Object?>{
          for (final MapEntry<Object?, Object?> e in decoded.entries)
            if (e.key is String) e.key! as String: e.value,
        });
      }
    } catch (_) {
      // Corrupted JSON falls back cleanly to default glass V60 setup.
    }
    return BrewGearConfig.defaults;
  }

  @override
  Future<void> saveActive(BrewGearConfig config) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(kBrewGearActiveKey, jsonEncode(config.toJson()));
  }

  @override
  Future<List<SavedGearPreset>> loadPresets() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(kBrewGearPresetsKey);
      if (raw == null || raw.isEmpty) {
        return const <SavedGearPreset>[];
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is List) {
        final List<SavedGearPreset> out = <SavedGearPreset>[];
        for (final Object? item in decoded) {
          if (item is Map) {
            out.add(
              SavedGearPreset.fromJson(<String, Object?>{
                for (final MapEntry<Object?, Object?> e in item.entries)
                  if (e.key is String) e.key! as String: e.value,
              }),
            );
          }
          if (out.length >= kMaxSavedGearPresets) break;
        }
        return out;
      }
    } catch (_) {
      // Corrupted JSON falls back cleanly to empty presets list.
    }
    return const <SavedGearPreset>[];
  }

  @override
  Future<void> savePresets(List<SavedGearPreset> presets) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<SavedGearPreset> trimmed = presets.length > kMaxSavedGearPresets
        ? presets.sublist(0, kMaxSavedGearPresets)
        : presets;
    await prefs.setString(
      kBrewGearPresetsKey,
      jsonEncode(trimmed.map((SavedGearPreset p) => p.toJson()).toList()),
    );
  }
}

/// In-memory store used by unit and widget tests.
class MemoryBrewGearStore implements BrewGearStore {
  MemoryBrewGearStore({
    this.active = BrewGearConfig.defaults,
    List<SavedGearPreset> presets = const <SavedGearPreset>[],
  }) : presets = List<SavedGearPreset>.of(presets);

  BrewGearConfig active;
  List<SavedGearPreset> presets;

  @override
  Future<BrewGearConfig> loadActive() async => active;

  @override
  Future<void> saveActive(BrewGearConfig config) async {
    active = config;
  }

  @override
  Future<List<SavedGearPreset>> loadPresets() async =>
      List<SavedGearPreset>.unmodifiable(presets);

  @override
  Future<void> savePresets(List<SavedGearPreset> next) async {
    presets = List<SavedGearPreset>.of(next);
  }
}
