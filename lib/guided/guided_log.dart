import '../brew/brew_history_store.dart';
import '../gear/dripper_shower_models.dart';
import '../journal/brew_journal_models.dart';
import '../recipes/drip_recipe.dart';
import 'guided_brew_engine.dart';

/// Persisted settings for guided mode.
class GuidedSettings {
  const GuidedSettings({
    this.soundOn = true,
    this.gramsPerSpoon = 5.0,
    this.mlPerMark = 50.0,
    this.lastEquipment,
    this.lastBrewMethodId,
  });

  /// Thai voice cues on/off. Vibration stays on when muted.
  final bool soundOn;

  /// No-scale conversions: grams of coffee per spoon the user owns.
  final double gramsPerSpoon;

  /// No-scale conversions: millilitres of water per pitcher mark.
  final double mlPerMark;

  /// Last used grinder / kettle / filter paper (pre-filled for next brew).
  final BrewEquipment? lastEquipment;

  /// Last chosen [BrewMethod.id] (pre-filled for next brew).
  final String? lastBrewMethodId;

  GuidedSettings copyWith({
    bool? soundOn,
    double? gramsPerSpoon,
    double? mlPerMark,
    BrewEquipment? lastEquipment,
    String? lastBrewMethodId,
  }) {
    return GuidedSettings(
      soundOn: soundOn ?? this.soundOn,
      gramsPerSpoon: gramsPerSpoon ?? this.gramsPerSpoon,
      mlPerMark: mlPerMark ?? this.mlPerMark,
      lastEquipment: lastEquipment ?? this.lastEquipment,
      lastBrewMethodId: lastBrewMethodId ?? this.lastBrewMethodId,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'soundOn': soundOn,
    'gramsPerSpoon': gramsPerSpoon,
    'mlPerMark': mlPerMark,
    if (lastEquipment != null && lastEquipment!.isNotEmpty)
      'lastEquipment': lastEquipment!.toJson(),
    if (lastBrewMethodId != null && lastBrewMethodId!.isNotEmpty)
      'lastBrewMethodId': lastBrewMethodId,
  };

  factory GuidedSettings.fromJson(Map<String, Object?> json) {
    double readDouble(String key, double fallback) {
      final Object? value = json[key];
      return value is num && value.isFinite ? value.toDouble() : fallback;
    }

    BrewEquipment? equipment;
    final Object? rawEq = json['lastEquipment'];
    if (rawEq is Map) {
      final BrewEquipment parsed = BrewEquipment.fromJson(<String, Object?>{
        for (final MapEntry<Object?, Object?> e in rawEq.entries)
          if (e.key is String) e.key! as String: e.value,
      });
      if (parsed.isNotEmpty) equipment = parsed;
    }
    final Object? rawMethod = json['lastBrewMethodId'];
    final Object? sound = json['soundOn'];
    return GuidedSettings(
      soundOn: sound is bool ? sound : true,
      gramsPerSpoon: clampGuidedGramsPerSpoon(
        readDouble('gramsPerSpoon', 5.0),
      ),
      mlPerMark: clampGuidedMlPerMark(readDouble('mlPerMark', 50.0)),
      lastEquipment: equipment,
      lastBrewMethodId: rawMethod is String && rawMethod.isNotEmpty
          ? rawMethod
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GuidedSettings &&
      other.soundOn == soundOn &&
      other.gramsPerSpoon == gramsPerSpoon &&
      other.mlPerMark == mlPerMark &&
      other.lastEquipment == lastEquipment &&
      other.lastBrewMethodId == lastBrewMethodId;

  @override
  int get hashCode => Object.hash(
    soundOn,
    gramsPerSpoon,
    mlPerMark,
    lastEquipment,
    lastBrewMethodId,
  );
}

/// One step line stored in a logbook entry.
class GuidedStepLog {
  const GuidedStepLog({
    required this.index,
    required this.targetGrams,
    required this.action,
    required this.outcome,
    this.atSec,
    this.tempC,
  });

  final int index;
  final int targetGrams;
  final String action;
  final GuidedPourOutcome? outcome;

  /// Optional step start clock (seconds) for full JPG recipe sharing.
  final int? atSec;

  /// Optional per-step water temperature (°C).
  final int? tempC;

  Map<String, Object?> toJson() => <String, Object?>{
    'index': index,
    'targetGrams': targetGrams,
    'action': action,
    'outcome': outcome?.code,
    if (atSec != null) 'atSec': atSec,
    if (tempC != null) 'tempC': tempC,
  };

  factory GuidedStepLog.fromJson(Map<String, Object?> json) {
    final Object? index = json['index'];
    final Object? target = json['targetGrams'];
    final Object? action = json['action'];
    final Object? outcome = json['outcome'];
    final Object? atSec = json['atSec'];
    final Object? tempC = json['tempC'];
    return GuidedStepLog(
      index: index is num ? index.toInt() : 0,
      targetGrams: target is num ? target.round() : 0,
      action: action is String ? action : '',
      outcome: outcome is String ? GuidedPourOutcome.fromCode(outcome) : null,
      atSec: atSec is num ? atSec.round() : null,
      tempC: tempC is num ? tempC.round() : null,
    );
  }
}

/// A saved brew entry in the on-device coffee journal.
///
/// All extended fields (`rating`, `brewMethodId`, `tempC`, `finalWeightGrams`,
/// `equipment`, `bean`, `flavor`, `source`) are optional so older saved logs
/// continue to load seamlessly.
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
    this.rating,
    this.brewMethodId,
    this.tempC,
    this.finalWeightGrams,
    this.equipment,
    this.bean,
    this.flavor,
    this.source,
    this.brewGear,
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

  /// Optional overall cup rating `1..10`.
  final int? rating;

  /// Optional [BrewMethod.id] (falls back to inferring from recipe name).
  final String? brewMethodId;

  /// Optional water temperature string, e.g. `92` or `92 → 80`.
  final String? tempC;

  /// Optional measured total beverage weight (real Bluetooth scale brews).
  final double? finalWeightGrams;

  /// Optional equipment / grinder / grind setting used for this cup.
  final BrewEquipment? equipment;

  /// Optional coffee bean / bag metadata.
  final BrewBeanInfo? bean;

  /// Optional 5-axis flavor radar profile.
  final FlavorProfile? flavor;

  /// Brew source badge: `'bluetooth'`, `'guided'`, or `'noscale'`.
  final String? source;

  /// Optional custom dripper / server / shower gear configuration used.
  final BrewGearConfig? brewGear;

  bool get isBluetooth => source == 'bluetooth';

  String get effectiveSource =>
      source ?? (noScale ? 'noscale' : 'guided');

  BrewMethod get brewMethod => brewMethodId != null && brewMethodId!.isNotEmpty
      ? BrewMethod.fromId(brewMethodId)
      : BrewMethod.inferFromDripper(recipeName);

  String get ratioText {
    if (doseGrams <= 0 || totalWaterGrams <= 0) {
      return '—';
    }
    return '1:${(totalWaterGrams / doseGrams).toStringAsFixed(1)}';
  }

  String? get finalRatioText {
    final double? yieldG = finalWeightGrams;
    if (doseGrams <= 0 || yieldG == null || yieldG <= 0) {
      return null;
    }
    return '1:${(yieldG / doseGrams).toStringAsFixed(1)}';
  }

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

  GuidedBrewEntry copyWith({
    GuidedTaste? taste,
    bool clearTaste = false,
    String? note,
    int? rating,
    bool clearRating = false,
    String? brewMethodId,
    String? tempC,
    double? finalWeightGrams,
    BrewEquipment? equipment,
    BrewBeanInfo? bean,
    FlavorProfile? flavor,
    String? source,
    BrewGearConfig? brewGear,
  }) {
    return GuidedBrewEntry(
      id: id,
      createdAt: createdAt,
      dateLabel: dateLabel,
      recipeId: recipeId,
      recipeName: recipeName,
      doseGrams: doseGrams,
      totalWaterGrams: totalWaterGrams,
      elapsedSeconds: elapsedSeconds,
      taste: clearTaste ? null : (taste ?? this.taste),
      note: note != null ? sanitizeJournalText(note, maxLen: kJournalNoteMaxLen) : this.note,
      noScale: noScale,
      gramsPerSpoon: gramsPerSpoon,
      mlPerMark: mlPerMark,
      steps: steps,
      rating: clearRating ? null : (rating ?? this.rating)?.clamp(1, 10),
      brewMethodId: brewMethodId ?? this.brewMethodId,
      tempC: tempC ?? this.tempC,
      finalWeightGrams: finalWeightGrams ?? this.finalWeightGrams,
      equipment: equipment ?? this.equipment,
      bean: bean ?? this.bean,
      flavor: flavor ?? this.flavor,
      source: source ?? this.source,
      brewGear: brewGear ?? this.brewGear,
    );
  }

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
    'note': sanitizeJournalText(note, maxLen: kJournalNoteMaxLen),
    'noScale': noScale,
    'gramsPerSpoon': gramsPerSpoon,
    'mlPerMark': mlPerMark,
    'steps': <Map<String, Object?>>[
      for (final GuidedStepLog step in steps) step.toJson(),
    ],
    if (rating != null) 'rating': rating,
    if (brewMethodId != null && brewMethodId!.isNotEmpty)
      'brewMethodId': brewMethodId,
    if (tempC != null && tempC!.isNotEmpty) 'tempC': tempC,
    if (finalWeightGrams != null) 'finalWeightGrams': finalWeightGrams,
    if (equipment != null && equipment!.isNotEmpty)
      'equipment': equipment!.toJson(),
    if (bean != null && bean!.isNotEmpty) 'bean': bean!.toJson(),
    if (flavor != null && flavor!.hasAny) 'flavor': flavor!.toJson(),
    if (source != null && source!.isNotEmpty) 'source': source,
    if (brewGear != null) 'brewGear': brewGear!.toJson(),
  };

  factory GuidedBrewEntry.fromJson(Map<String, Object?> json) {
    double readDouble(String key, double fallback) {
      final Object? value = json[key];
      return value is num && value.isFinite ? value.toDouble() : fallback;
    }

    String readString(String key, [int maxLen = kJournalShortMaxLen]) {
      final Object? value = json[key];
      return value is String ? sanitizeJournalText(value, maxLen: maxLen) : '';
    }

    Map<String, Object?>? readMap(String key) {
      final Object? raw = json[key];
      if (raw is! Map) return null;
      return <String, Object?>{
        for (final MapEntry<Object?, Object?> e in raw.entries)
          if (e.key is String) e.key! as String: e.value,
      };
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
    final Object? rawRating = json['rating'];
    final Object? rawMethod = json['brewMethodId'];
    final Object? rawTemp = json['tempC'];
    final Object? rawFinalW = json['finalWeightGrams'];
    final Object? rawSource = json['source'];
    final Map<String, Object?>? eqMap = readMap('equipment');
    final Map<String, Object?>? beanMap = readMap('bean');
    final Map<String, Object?>? flavorMap = readMap('flavor');
    final Map<String, Object?>? gearMap = readMap('brewGear');

    final BrewEquipment? equipment = eqMap == null
        ? null
        : BrewEquipment.fromJson(eqMap);
    final BrewBeanInfo? bean = beanMap == null
        ? null
        : BrewBeanInfo.fromJson(beanMap);
    final FlavorProfile? flavor = flavorMap == null
        ? null
        : FlavorProfile.fromJson(flavorMap);
    final BrewGearConfig? brewGear = gearMap == null
        ? null
        : BrewGearConfig.fromJson(gearMap);

    return GuidedBrewEntry(
      id: readString('id', 120),
      createdAt: readString('createdAt', 64),
      dateLabel: readString('dateLabel', 32),
      recipeId: readString('recipeId', 120),
      recipeName: readString('recipeName', 120),
      doseGrams: readDouble('doseGrams', 0),
      totalWaterGrams: total is num && total.isFinite ? total.round() : 0,
      elapsedSeconds: elapsed is num && elapsed.isFinite ? elapsed.round() : 0,
      taste: taste is String ? GuidedTaste.fromCode(taste) : null,
      note: readString('note', kJournalNoteMaxLen),
      noScale: noScale is bool && noScale,
      gramsPerSpoon: clampGuidedGramsPerSpoon(
        readDouble('gramsPerSpoon', 5.0),
      ),
      mlPerMark: clampGuidedMlPerMark(readDouble('mlPerMark', 50.0)),
      steps: List<GuidedStepLog>.unmodifiable(steps),
      rating: rawRating is num && rawRating.isFinite
          ? rawRating.round().clamp(1, 10)
          : null,
      brewMethodId: rawMethod is String && rawMethod.isNotEmpty
          ? sanitizeJournalText(rawMethod, maxLen: 40)
          : null,
      tempC: rawTemp is String && rawTemp.isNotEmpty
          ? sanitizeJournalText(rawTemp, maxLen: 32)
          : null,
      finalWeightGrams:
          rawFinalW is num && rawFinalW.isFinite && rawFinalW >= 0
          ? rawFinalW.toDouble()
          : null,
      equipment: equipment != null && equipment.isNotEmpty ? equipment : null,
      bean: bean != null && bean.isNotEmpty ? bean : null,
      flavor: flavor != null && flavor.hasAny ? flavor : null,
      source: rawSource is String && rawSource.isNotEmpty
          ? sanitizeJournalText(rawSource, maxLen: 24)
          : null,
      brewGear: brewGear,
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
  int? rating,
  String? brewMethodId,
  BrewEquipment? equipment,
  BrewBeanInfo? bean,
  FlavorProfile? flavor,
  BrewGearConfig? brewGear,
}) {
  final List<GuidedStepLog> steps = <GuidedStepLog>[
    for (final GuidedStepPlan step in plan.steps)
      GuidedStepLog(
        index: step.index,
        targetGrams: step.targetGrams,
        action: step.action,
        outcome: step.index < outcomes.length ? outcomes[step.index] : null,
        atSec: step.atSec,
        tempC: step.tempC,
      ),
  ];
  final String methodId =
      brewMethodId ?? BrewMethod.inferFromDripper(plan.recipe.dripper).id;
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
    note: sanitizeJournalText(note, maxLen: kJournalNoteMaxLen),
    noScale: noScale,
    gramsPerSpoon: settings.gramsPerSpoon,
    mlPerMark: settings.mlPerMark,
    steps: List<GuidedStepLog>.unmodifiable(steps),
    rating: rating?.clamp(1, 10),
    brewMethodId: methodId,
    tempC: plan.recipe.tempC,
    equipment: equipment != null && equipment.isNotEmpty ? equipment : null,
    bean: bean != null && bean.isNotEmpty ? bean : null,
    flavor: flavor != null && flavor.hasAny ? flavor : null,
    source: noScale ? 'noscale' : 'guided',
    brewGear: brewGear,
  );
}

/// Converts a completed real-scale [BrewHistoryRecord] into a rich
/// [GuidedBrewEntry] so it can be rated, annotated and shared as a JPG card.
GuidedBrewEntry buildEntryFromRealBrewRecord({
  required BrewHistoryRecord record,
  DripRecipe? recipe,
  GuidedSettings settings = const GuidedSettings(),
  GuidedTaste? taste,
  String note = '',
  int? rating,
  String? brewMethodId,
  BrewEquipment? equipment,
  BrewBeanInfo? bean,
  FlavorProfile? flavor,
  BrewGearConfig? brewGear,
}) {
  final double dose = record.doseGrams ?? recipe?.doseG ?? 0.0;
  final int targetWater = (record.targetGrams ?? recipe?.waterG ?? record.finalWeightGrams).round();
  final List<GuidedStepLog> steps = recipe == null
      ? const <GuidedStepLog>[]
      : <GuidedStepLog>[
          for (int i = 0; i < recipe.steps.length; i++)
            GuidedStepLog(
              index: i,
              targetGrams: recipe.steps[i].pourToG.round(),
              action: recipe.steps[i].action,
              outcome: null,
              atSec: recipe.steps[i].atSec,
              tempC: recipe.steps[i].tempC,
            ),
        ];
  final String methodId =
      brewMethodId ?? BrewMethod.inferFromDripper(recipe?.dripper ?? record.recipeName).id;
  final BrewEquipment? effectiveEq =
      (equipment != null && equipment.isNotEmpty)
      ? equipment
      : settings.lastEquipment;
  return GuidedBrewEntry(
    id: record.id,
    createdAt: record.finishedAt.toIso8601String(),
    dateLabel: formatGuidedThaiDate(record.finishedAt),
    recipeId: record.recipeId ?? 'free_brew',
    recipeName: record.recipeName,
    doseGrams: dose,
    totalWaterGrams: targetWater,
    elapsedSeconds: record.elapsed.inSeconds,
    taste: taste,
    note: sanitizeJournalText(note, maxLen: kJournalNoteMaxLen),
    noScale: false,
    gramsPerSpoon: settings.gramsPerSpoon,
    mlPerMark: settings.mlPerMark,
    steps: List<GuidedStepLog>.unmodifiable(steps),
    rating: rating?.clamp(1, 10),
    brewMethodId: methodId,
    tempC: recipe?.tempC,
    finalWeightGrams: record.finalWeightGrams,
    equipment: effectiveEq != null && effectiveEq.isNotEmpty ? effectiveEq : null,
    bean: bean != null && bean.isNotEmpty ? bean : null,
    flavor: flavor != null && flavor.hasAny ? flavor : null,
    source: 'bluetooth',
    brewGear: brewGear,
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
