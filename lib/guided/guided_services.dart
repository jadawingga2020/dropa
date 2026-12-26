import 'dart:convert';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'guided_log.dart';

/// Spoken cues boundary (Thai TTS in production, recorded fake in tests).
abstract class GuidedSpeaker {
  Future<void> speak(String text);
  Future<void> stop();
}

/// Vibration boundary (haptic feedback in production, fake in tests).
abstract class GuidedVibrator {
  Future<void> vibrate();
}

/// Screen wake-lock boundary ("จอไม่ดับ" while guiding, fake in tests).
abstract class GuidedWakeLock {
  Future<void> enable();
  Future<void> disable();
}

/// Bundles the device feedback services used by guided brew.
///
/// [announce] always vibrates and speaks only while sound is on. All calls are
/// best-effort: a missing TTS engine / haptics implementation never breaks the
/// timer or the brew flow.
class GuidedServices {
  GuidedServices({
    GuidedSpeaker? speaker,
    GuidedVibrator? vibrator,
    GuidedWakeLock? wakeLock,
  }) : speaker = speaker ?? FlutterTtsGuidedSpeaker(),
       vibrator = vibrator ?? HapticGuidedVibrator(),
       wakeLock = wakeLock ?? WakelockPlusGuidedWakeLock();

  final GuidedSpeaker speaker;
  final GuidedVibrator vibrator;
  final GuidedWakeLock wakeLock;

  Future<void> announce(String text, {required bool soundOn}) async {
    try {
      await vibrator.vibrate();
    } catch (_) {
      // Vibration is best-effort.
    }
    if (!soundOn) {
      return;
    }
    try {
      await speaker.speak(text);
    } catch (_) {
      // TTS is best-effort.
    }
  }

  Future<void> stopSpeech() async {
    try {
      await speaker.stop();
    } catch (_) {
      // TTS is best-effort.
    }
  }

  Future<void> enableWakeLock() async {
    try {
      await wakeLock.enable();
    } catch (_) {
      // Keeping the screen on is best-effort.
    }
  }

  Future<void> disableWakeLock() async {
    try {
      await wakeLock.disable();
    } catch (_) {
      // Keeping the screen on is best-effort.
    }
  }
}

/// Thai TTS through `flutter_tts` (`th-TH`).
class FlutterTtsGuidedSpeaker implements GuidedSpeaker {
  FlutterTtsGuidedSpeaker([FlutterTts? tts]) : _tts = tts ?? FlutterTts() {
    _ready = _configure();
  }

  final FlutterTts _tts;
  late final Future<void> _ready;

  Future<void> _configure() async {
    try {
      await _tts.setLanguage('th-TH');
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
    } catch (_) {
      // No Thai TTS engine available; speak() will stay silent.
    }
  }

  @override
  Future<void> speak(String text) async {
    try {
      await _ready;
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      // Stay silent if the platform TTS is unavailable.
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _ready;
      await _tts.stop();
    } catch (_) {
      // Nothing to stop.
    }
  }
}

/// Haptic feedback via Flutter's built-in `HapticFeedback.vibrate()`.
class HapticGuidedVibrator implements GuidedVibrator {
  @override
  Future<void> vibrate() async {
    await HapticFeedback.vibrate();
  }
}

/// Keeps the screen awake during a guided brew via `wakelock_plus`.
class WakelockPlusGuidedWakeLock implements GuidedWakeLock {
  @override
  Future<void> enable() => WakelockPlus.enable();

  @override
  Future<void> disable() => WakelockPlus.disable();
}

/// On-device guided logbook + settings backed by `shared_preferences`.
class SharedPreferencesGuidedStore implements GuidedStore {
  const SharedPreferencesGuidedStore();

  static const String entriesKey = 'guided_brew_log_v1';
  static const String settingsKey = 'guided_settings_v1';

  @override
  Future<List<GuidedBrewEntry>> loadEntries() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(entriesKey);
      if (raw == null || raw.isEmpty) {
        return <GuidedBrewEntry>[];
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <GuidedBrewEntry>[];
      }
      final List<GuidedBrewEntry> entries = <GuidedBrewEntry>[];
      for (final Object? item in decoded) {
        if (item is Map) {
          entries.add(
            GuidedBrewEntry.fromJson(<String, Object?>{
              for (final MapEntry<Object?, Object?> e in item.entries)
                if (e.key is String) e.key! as String: e.value,
            }),
          );
        }
      }
      return entries;
    } catch (_) {
      return <GuidedBrewEntry>[];
    }
  }

  @override
  Future<void> saveEntries(List<GuidedBrewEntry> entries) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(<Map<String, Object?>>[
      for (final GuidedBrewEntry entry in entries) entry.toJson(),
    ]);
    await prefs.setString(entriesKey, encoded);
  }

  @override
  Future<GuidedSettings> loadSettings() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(settingsKey);
      if (raw == null || raw.isEmpty) {
        return const GuidedSettings();
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return const GuidedSettings();
      }
      return GuidedSettings.fromJson(<String, Object?>{
        for (final MapEntry<Object?, Object?> e in decoded.entries)
          if (e.key is String) e.key! as String: e.value,
      });
    } catch (_) {
      return const GuidedSettings();
    }
  }

  @override
  Future<void> saveSettings(GuidedSettings settings) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(settingsKey, jsonEncode(settings.toJson()));
  }
}
