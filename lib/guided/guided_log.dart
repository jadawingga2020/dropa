import 'guided_brew_engine.dart';

/// Persisted settings for guided mode.
class GuidedSettings {
  const GuidedSettings({
    this.soundOn = true,
    this.gramsPerSpoon = 5.0,
    this.mlPerMark = 50.0,
  });

  /// Thai voice cues on/off. Vibration stays on when muted.
  final bool soundOn;

  /// No-scale conversions: grams of coffee per spoon the user owns.
  final double gramsPerSpoon;

  /// No-scale conversions: millilitres of water per pitcher mark.
  final double mlPerMark;

  GuidedSettings copyWith({
    bool? soundOn,
    double? gramsPerSpoon,
    double? mlPerMark,
  }) {
    return GuidedSettings(
      soundOn: soundOn ?? this.soundOn,
      gramsPerSpoon: gramsPerSpoon ?? this.gramsPerSpoon,
      mlPerMark: mlPerMark ?? this.mlPerMark,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'soundOn': soundOn,
    'gramsPerSpoon': gramsPerSpoon,
    'mlPerMark': mlPerMark,
  };

  factory GuidedSettings.fromJson(Map<String, Object?> json) {
    double readDouble(String key, double fallback) {
      final Object? value = json[key];
      return value is num && value.isFinite ? value.toDouble() : fallback;
    }

    final Object? sound = json['soundOn'];
    return GuidedSettings(
      soundOn: sound is bool ? sound : true,
      gramsPerSpoon: clampGuidedGramsPerSpoon(
        readDouble('gramsPerSpoon', 5.0),
      ),
      mlPerMark: clampGuidedMlPerMark(readDouble('mlPerMark', 50.0)),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GuidedSettings &&
      other.soundOn == soundOn &&
      other.gramsPerSpoon == gramsPerSpoon &&
      other.mlPerMark == mlPerMark;

  @override
  int get hashCode => Object.hash(soundOn, gramsPerSpoon, mlPerMark);
}

/// One step line stored in a logbook entry.
class GuidedStepLog {
  const GuidedStepLog({
    required this.index,
    required this.targetGrams,
    required this.action,
    required this.outcome,
  });

  final int index;
  final int targetGrams;
  final String action;
  final GuidedPourOutcome? outcome;

  Map<String, Object?> toJson() => <String, Object?>{
    'index': index,
    'targetGrams': targetGrams,
    'action': action,
    'outcome': outcome?.code,
  };

  factory GuidedStepLog.fromJson(Map<String, Object?> json) {
    final Object? index = json['index'];
    final Object? target = json['targetGrams'];
    final Object? action = json['action'];
    final Object? outcome = json['outcome'];
    return GuidedStepLog(
      index: index is num ? index.toInt() : 0,
      targetGrams: target is num ? target.round() : 0,
      action: action is String ? action : '',
      outcome: outcome is String ? GuidedPourOutcome.fromCode(outcome) : null,
    );
  }
}

/// A saved guided brew in the on-device logbook.
class GuidedBrewEntry {
  const GuidedBrewEntry({
    required this.id,
    required this.createdAt,
    required this.dateLabel,
    required this.recipeId,
    required this.recipeName,
    required this.doseGrams,
    required this.totalWaterGrams,
    required this.elapsedSeconds,
    required this.taste,
    required this.note,
    required this.noScale,
    required this.gramsPerSpoon,
    required this.mlPerMark,
    required this.steps,
  });

  final String id;

  /// ISO-8601 instant of the brew, used as stable storage/sort key.
  final String createdAt;

  /// Thai date (`24/12/2569`) shown in the logbook.
  final String dateLabel;
  final String recipeId;
  final String recipeName;
  final double doseGrams;
  final int totalWaterGrams;
  final int elapsedSeconds;
  final GuidedTaste? taste;
  final String note;

  /// True when brewed in spoon / pitcher-mark mode (all values are estimates).
  final bool noScale;
  final double gramsPerSpoon;
  final double mlPerMark;
  final List<GuidedStepLog> steps;

  String get tasteLabel => taste?.label ?? kGuidedNoTasteLabel;

  /// One-at-a-time adjustment advice, or an honest "no rating" line.
  String get adviceText =>
      taste?.advice ?? 'ไม่ได้ระบุรสชาติ จึงยังไม่มีคำแนะนำ';

  /// No-scale coffee dose estimate in spoons (null in scale mode).
  String? get spoonsEstimateText =>
      noScale ? guidedSpoonsText(doseGrams, gramsPerSpoon) : null;

  /// No-scale total water estimate in pitcher marks (null in scale mode).
  String? get marksEstimateText =>
      noScale ? guidedMarksText(totalWaterGrams.toDouble(), mlPerMark) : null;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'createdAt': createdAt,
    'dateLabel': dateLabel,
    'recipeId': recipeId,
    'recipeName': recipeName,
    'doseGrams': doseGrams,
    'totalWaterGrams': totalWaterGrams,
    'elapsedSeconds': elapsedSeconds,
    'taste': taste?.code,
    'note': note,
    'noScale': noScale,
    'gramsPerSpoon': gramsPerSpoon,
    'mlPerMark': mlPerMark,
    'steps': <Map<String, Object?>>[
      for (final GuidedStepLog step in steps) step.toJson(),
    ],
  };

  factory GuidedBrewEntry.fromJson(Map<String, Object?> json) {
    double readDouble(String key, double fallback) {
      final Object? value = json[key];
      return value is num && value.isFinite ? value.toDouble() : fallback;
    }

    String readString(String key) {
      final Object? value = json[key];
      return value is String ? value : '';
    }

    final Object? rawSteps = json['steps'];
    final List<GuidedStepLog> steps = <GuidedStepLog>[];
    if (rawSteps is List) {
      for (final Object? raw in rawSteps) {
        if (raw is Map) {
          steps.add(
            GuidedStepLog.fromJson(<String, Object?>{
              for (final MapEntry<Object?, Object?> e in raw.entries)
                if (e.key is String) e.key! as String: e.value,
            }),
          );
        }
      }
    }
    final Object? taste = json['taste'];
    final Object? noScale = json['noScale'];
    final Object? elapsed = json['elapsedSeconds'];
    final Object? total = json['totalWaterGrams'];
    return GuidedBrewEntry(
      id: readString('id'),
      createdAt: readString('createdAt'),
      dateLabel: readString('dateLabel'),
      recipeId: readString('recipeId'),
      recipeName: readString('recipeName'),
      doseGrams: readDouble('doseGrams', 0),
      totalWaterGrams: total is num ? total.round() : 0,
      elapsedSeconds: elapsed is num ? elapsed.round() : 0,
      taste: taste is String ? GuidedTaste.fromCode(taste) : null,
      note: readString('note'),
      noScale: noScale is bool && noScale,
      gramsPerSpoon: clampGuidedGramsPerSpoon(
        readDouble('gramsPerSpoon', 5.0),
      ),
      mlPerMark: clampGuidedMlPerMark(readDouble('mlPerMark', 50.0)),
      steps: List<GuidedStepLog>.unmodifiable(steps),
    );
  }
}

/// Builds the logbook entry from a finished guided session.
GuidedBrewEntry buildGuidedBrewEntry({
  required String id,
  required DateTime createdAt,
  required GuidedPlan plan,
  required List<GuidedPourOutcome?> outcomes,
  required int elapsedSeconds,
  required GuidedSettings settings,
  required bool noScale,
  GuidedTaste? taste,
  String note = '',
}) {
  final List<GuidedStepLog> steps = <GuidedStepLog>[
    for (final GuidedStepPlan step in plan.steps)
      GuidedStepLog(
        index: step.index,
        targetGrams: step.targetGrams,
        action: step.action,
        outcome: step.index < outcomes.length ? outcomes[step.index] : null,
      ),
  ];
  return GuidedBrewEntry(
    id: id,
    createdAt: createdAt.toIso8601String(),
    dateLabel: formatGuidedThaiDate(createdAt),
    recipeId: plan.recipe.id,
    recipeName: plan.recipe.brewerName,
    doseGrams: plan.doseGrams,
    totalWaterGrams: plan.totalWaterGrams,
    elapsedSeconds: elapsedSeconds,
    taste: taste,
    note: note.trim(),
    noScale: noScale,
    gramsPerSpoon: settings.gramsPerSpoon,
    mlPerMark: settings.mlPerMark,
    steps: List<GuidedStepLog>.unmodifiable(steps),
  );
}

/// Persistence boundary for guided mode: logbook entries + settings.
/// Production uses `SharedPreferences`; tests inject an in-memory fake.
abstract class GuidedStore {
  Future<List<GuidedBrewEntry>> loadEntries();
  Future<void> saveEntries(List<GuidedBrewEntry> entries);
  Future<GuidedSettings> loadSettings();
  Future<void> saveSettings(GuidedSettings settings);
}

/// Returned by the logbook page when the user taps "ชงซ้ำ".
class GuidedBrewAgainRequest {
  const GuidedBrewAgainRequest({
    required this.recipeId,
    required this.doseGrams,
    required this.noScale,
    required this.gramsPerSpoon,
    required this.mlPerMark,
  });

  factory GuidedBrewAgainRequest.fromEntry(GuidedBrewEntry entry) {
    return GuidedBrewAgainRequest(
      recipeId: entry.recipeId,
      doseGrams: clampGuidedDose(entry.doseGrams),
      noScale: entry.noScale,
      gramsPerSpoon: clampGuidedGramsPerSpoon(entry.gramsPerSpoon),
      mlPerMark: clampGuidedMlPerMark(entry.mlPerMark),
    );
  }

  final String recipeId;
  final double doseGrams;
  final bool noScale;
  final double gramsPerSpoon;
  final double mlPerMark;
}
