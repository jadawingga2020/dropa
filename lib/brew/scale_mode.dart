import 'package:shared_preferences/shared_preferences.dart';

/// Operating mode selected by the user (persisted across launches).
enum ScaleMode {
  /// Connected Bluetooth scale: app reads live weight/flow directly.
  bluetooth('bluetooth', 'ตาชั่งบลูทูธ', 'แอพอ่านน้ำหนักเอง'),

  /// Plain digital scale (no Bluetooth): app paces target weight & timer.
  plainScale('plain_scale', 'ตาชั่งธรรมดา', 'ดูตาชั่งแล้วรินตามแอพ'),

  /// No scale at all: spoon / pitcher-mark estimates with "ค่าประมาณ" badge.
  noScale('no_scale', 'ไม่มีตาชั่ง', 'ตวงประมาณด้วยช้อนและขีดเหยือก');

  const ScaleMode(this.code, this.label, this.subtitle);

  final String code;
  final String label;
  final String subtitle;

  bool get usesBluetooth => this == ScaleMode.bluetooth;
  bool get isGuided => this != ScaleMode.bluetooth;
  bool get isNoScale => this == ScaleMode.noScale;

  static ScaleMode? fromCode(String? code) {
    for (final ScaleMode mode in ScaleMode.values) {
      if (mode.code == code) {
        return mode;
      }
    }
    return null;
  }
}

/// Persistence boundary for the user's chosen [ScaleMode].
abstract class ScaleModeStore {
  /// Returns null when the user has never chosen a mode (first launch).
  Future<ScaleMode?> loadMode();

  Future<void> saveMode(ScaleMode mode);
}

/// On-device [ScaleModeStore] backed by `shared_preferences`.
class SharedPreferencesScaleModeStore implements ScaleModeStore {
  const SharedPreferencesScaleModeStore();

  static const String storageKey = 'dropa_scale_mode_v1';

  @override
  Future<ScaleMode?> loadMode() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return ScaleMode.fromCode(prefs.getString(storageKey));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveMode(ScaleMode mode) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, mode.code);
  }
}
