import 'dart:io';

import 'package:dropa/guided/guided_log.dart';
import 'package:dropa/guided/guided_services.dart';
import 'package:dropa/recipes/drip_recipe.dart';

/// Loads the real bundled recipe book from disk (same bytes as the asset).
DripRecipeBook loadGuidedRecipeBook() {
  return DripRecipeBook.parse(
    File('assets/recipes/dropa_recipes.json').readAsStringSync(),
  );
}

/// Mutable wall clock for deterministic engine / widget tests.
class GuidedFakeClock {
  GuidedFakeClock([DateTime? start])
    : now = start ?? DateTime(2026, 12, 24, 9, 0, 0);

  DateTime now;

  void advance(Duration duration) {
    now = now.add(duration);
  }

  DateTime call() => now;
}

class GuidedRecordingSpeaker implements GuidedSpeaker {
  final List<String> spoken = <String>[];
  int stopCalls = 0;

  @override
  Future<void> speak(String text) async {
    spoken.add(text);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }
}

class GuidedRecordingVibrator implements GuidedVibrator {
  int vibrateCalls = 0;

  @override
  Future<void> vibrate() async {
    vibrateCalls++;
  }
}

class GuidedRecordingWakeLock implements GuidedWakeLock {
  int enableCalls = 0;
  int disableCalls = 0;
  bool enabled = false;

  @override
  Future<void> enable() async {
    enableCalls++;
    enabled = true;
  }

  @override
  Future<void> disable() async {
    disableCalls++;
    enabled = false;
  }
}

/// In-memory [GuidedStore] for widget tests and the render harness.
class GuidedMemoryStore implements GuidedStore {
  GuidedMemoryStore({
    List<GuidedBrewEntry>? entries,
    this.settings = const GuidedSettings(),
  }) : entries = entries ?? <GuidedBrewEntry>[];

  List<GuidedBrewEntry> entries;
  GuidedSettings settings;
  bool failSaveEntries = false;

  @override
  Future<List<GuidedBrewEntry>> loadEntries() async =>
      List<GuidedBrewEntry>.of(entries);

  @override
  Future<void> saveEntries(List<GuidedBrewEntry> entries) async {
    if (failSaveEntries) {
      throw StateError('save failed');
    }
    this.entries = List<GuidedBrewEntry>.of(entries);
  }

  @override
  Future<GuidedSettings> loadSettings() async => settings;

  @override
  Future<void> saveSettings(GuidedSettings settings) async {
    this.settings = settings;
  }
}

/// Bundles a fake clock + recording services for guided widget tests.
class GuidedTestRig {
  GuidedTestRig({
    List<GuidedBrewEntry>? entries,
    GuidedSettings settings = const GuidedSettings(),
  }) : store = GuidedMemoryStore(entries: entries, settings: settings);

  final GuidedFakeClock clock = GuidedFakeClock();
  final GuidedRecordingSpeaker speaker = GuidedRecordingSpeaker();
  final GuidedRecordingVibrator vibrator = GuidedRecordingVibrator();
  final GuidedRecordingWakeLock wakeLock = GuidedRecordingWakeLock();
  final GuidedMemoryStore store;

  late final GuidedServices services = GuidedServices(
    speaker: speaker,
    vibrator: vibrator,
    wakeLock: wakeLock,
  );
}
