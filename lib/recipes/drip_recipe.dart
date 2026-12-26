import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

/// Asset path of the curated drip recipe book bundled with the app.
const String kDripRecipesAsset = 'assets/recipes/dropa_recipes.json';

/// Loads a recipe book (from the bundled asset or an injected fake in tests).
typedef DripRecipeBookLoader = Future<DripRecipeBook> Function();

/// Loads the bundled `assets/recipes/dropa_recipes.json` recipe book.
Future<DripRecipeBook> loadDripRecipeBookFromAsset() =>
    DripRecipeBook.loadFromAsset();

/// `15`, `15.5` — whole grams stay integers, otherwise one decimal.
String formatDripGrams(double grams) {
  if (!grams.isFinite) {
    return '0';
  }
  return (grams - grams.round()).abs() < 0.05
      ? grams.round().toString()
      : grams.toStringAsFixed(1);
}

/// `mm:ss` clock used by recipe steps, countdowns and the total time.
String formatDripClock(int seconds) {
  final int safe = seconds < 0 ? 0 : seconds;
  final String minutes = (safe ~/ 60).toString().padLeft(2, '0');
  final String rest = (safe % 60).toString().padLeft(2, '0');
  return '$minutes:$rest';
}

/// Domain of a source URL (`www.` removed); falls back to the raw string when
/// the entry is not a parseable URL with a host.
String dripSourceHost(String url) {
  final Uri? uri = Uri.tryParse(url.trim());
  final String host = uri?.host ?? '';
  if (host.isEmpty) {
    return url.trim();
  }
  return host.startsWith('www.') ? host.substring(4) : host;
}

/// One pour step of a recipe.
///
/// [pourToG] is the **cumulative** water weight target at [atSec] (the JSON
/// field `pour_to_g`), not an increment. [tempC] is null for steps without a
/// temperature change (e.g. closing/opening a valve).
class DripRecipeStep {
  const DripRecipeStep({
    required this.atSec,
    required this.pourToG,
    required this.tempC,
    required this.action,
  });

  final int atSec;
  final double pourToG;
  final int? tempC;
  final String action;

  Map<String, Object?> toJson() => <String, Object?>{
    'at_sec': atSec,
    'pour_to_g': pourToG,
    'temp_c': tempC,
    'action': action,
  };

  factory DripRecipeStep.fromJson(Map<String, Object?> map) => DripRecipeStep(
    atSec: (map['at_sec'] as num).round(),
    pourToG: (map['pour_to_g'] as num).toDouble(),
    tempC: (map['temp_c'] as num?)?.round(),
    action: (map['action'] as String?) ?? '',
  );
}

/// One curated drip recipe from `assets/recipes/dropa_recipes.json`.
class DripRecipe {
  const DripRecipe({
    required this.id,
    required this.brewerName,
    required this.event,
    required this.dripper,
    required this.doseG,
    required this.waterG,
    required this.ratio,
    required this.tempC,
    required this.totalSec,
    required this.grind,
    required this.timingEstimated,
    required this.steps,
    required this.noteTh,
    required this.sources,
    this.isCustom = false,
  });

  final String id;
  final String brewerName;
  final String event;
  final String dripper;
  final double doseG;
  final double waterG;

  /// Second number of the ratio (`13.3` -> `1:13.3`).
  final double ratio;

  /// Temperature as written in the source, e.g. `92` or `96 → 80`.
  final String tempC;
  final int totalSec;
  final String grind;

  /// True when the recipe's timing in the source is approximate (the UI shows
  /// the "เวลาโดยประมาณ" badge).
  final bool timingEstimated;
  final List<DripRecipeStep> steps;
  final String noteTh;
  final List<String> sources;

  /// True for user-created/duplicated profiles stored on device. Curated
  /// recipes (`false`) are read-only and edited by copying first.
  final bool isCustom;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'brewer_name': brewerName,
    'event': event,
    'dripper': dripper,
    'dose_g': doseG,
    'water_g': waterG,
    'ratio': ratio,
    'temp_c': tempC,
    'total_sec': totalSec,
    'grind': grind,
    'timing_estimated': timingEstimated,
    'steps': <Map<String, Object?>>[
      for (final DripRecipeStep step in steps) step.toJson(),
    ],
    'note_th': noteTh,
    'sources': sources,
    'is_custom': isCustom,
  };

  factory DripRecipe.fromJson(Map<String, Object?> map) {
    final List<Object?> rawSteps = (map['steps'] as List<Object?>?) ?? const <Object?>[];
    final List<Object?> rawSources = (map['sources'] as List<Object?>?) ?? const <Object?>[];
    return DripRecipe(
      id: map['id']! as String,
      brewerName: map['brewer_name']! as String,
      event: (map['event'] as String?) ?? 'สูตรของฉัน',
      dripper: (map['dripper'] as String?) ?? 'V60',
      doseG: (map['dose_g']! as num).toDouble(),
      waterG: (map['water_g']! as num).toDouble(),
      ratio: (map['ratio']! as num).toDouble(),
      tempC: (map['temp_c']! as String),
      totalSec: (map['total_sec']! as num).round(),
      grind: (map['grind'] as String?) ?? 'ปานกลาง',
      timingEstimated: (map['timing_estimated'] as bool?) ?? false,
      steps: List<DripRecipeStep>.unmodifiable(<DripRecipeStep>[
        for (final Object? s in rawSteps)
          if (s is Map)
            DripRecipeStep.fromJson(<String, Object?>{
              for (final MapEntry<Object?, Object?> e in s.entries)
                if (e.key is String) e.key! as String: e.value,
            }),
      ]),
      noteTh: (map['note_th'] as String?) ?? '',
      sources: List<String>.unmodifiable(<String>[
        for (final Object? src in rawSources)
          if (src is String) src,
      ]),
      isCustom: (map['is_custom'] as bool?) ?? true,
    );
  }

  /// Creates an editable custom copy with a fresh [newId].
  DripRecipe copyAsCustom({
    required String newId,
    String? brewerName,
    String? event,
    String? dripper,
    double? doseG,
    double? waterG,
    String? tempC,
    int? totalSec,
    String? grind,
    List<DripRecipeStep>? steps,
    String? noteTh,
  }) {
    final double d = doseG ?? this.doseG;
    final double w = waterG ?? this.waterG;
    return DripRecipe(
      id: newId,
      brewerName: brewerName ?? this.brewerName,
      event: event ?? 'โปรไฟล์ของฉัน',
      dripper: dripper ?? this.dripper,
      doseG: d,
      waterG: w,
      ratio: d > 0 ? w / d : ratio,
      tempC: tempC ?? this.tempC,
      totalSec: totalSec ?? this.totalSec,
      grind: grind ?? this.grind,
      timingEstimated: false,
      steps: List<DripRecipeStep>.unmodifiable(steps ?? this.steps),
      noteTh: noteTh ?? this.noteTh,
      sources: const <String>['โปรไฟล์ของผู้ใช้'],
      isCustom: true,
    );
  }

  /// Final target water weight in grams.
  double get targetGrams => waterG;
  double get doseGrams => doseG;

  String get ratioText => '1:${ratio.toStringAsFixed(1)}';

  /// Recipe-level temperature with the unit, e.g. `92 °C` or `96 → 80 °C`.
  String get tempLabel => tempC.contains('°') ? tempC : '$tempC °C';

  /// Step-agnostic clock of the whole recipe: `02:10`.
  String get totalClock => formatDripClock(totalSec);

  List<String> get sourceHosts =>
      sources.map(dripSourceHost).toList(growable: false);

  /// Average flow used ONLY by the clearly-labelled Demo simulation so the
  /// simulated weight reaches the recipe target at the recipe's total time.
  /// Real Scale Mode never uses this value.
  double get demoFlowGramsPerSecond => waterG / totalSec;

  /// First step whose `at_sec` is at or before [elapsedSeconds].
  int stepIndexAt(double elapsedSeconds) {
    int index = 0;
    for (int i = 0; i < steps.length; i++) {
      if (steps[i].atSec <= elapsedSeconds + 1e-9) {
        index = i;
      } else {
        break;
      }
    }
    return index;
  }
}

/// A recipe chosen on the "โปรไฟล์ดริป" page together with the book-level
/// attribution fields that must stay visible with it.
class DripRecipeSelection {
  const DripRecipeSelection({
    required this.recipe,
    required this.disclaimerTh,
    required this.checked,
  });

  final DripRecipe recipe;
  final String disclaimerTh;
  final String checked;
}

/// Phase of the recipe guidance while brewing.
enum DripBrewPhase {
  /// No scale / elapsed timer is available (Real Scale Mode today): the plan
  /// is shown without a current-step countdown.
  unavailable,

  /// Timer ready at 00:00, not started.
  ready,
  brewing,
  paused,
  completed,
}

/// Recipe guidance computed from the current brew time.
///
/// The elapsed time comes only from a real timer/measurement source; when
/// none exists (`elapsedSeconds == null`, e.g. Real Scale Mode) the panel
/// shows the recipe plan for step 1 and no countdown instead of inventing a
/// clock.
class DripBrewProgress {
  const DripBrewProgress({
    required this.recipe,
    required this.disclaimerTh,
    required this.elapsedSeconds,
    required this.isBrewing,
    required this.isCompleted,
  });

  final DripRecipe recipe;
  final String disclaimerTh;

  /// Seconds since the brew started, or null when no timer exists.
  final double? elapsedSeconds;
  final bool isBrewing;
  final bool isCompleted;

  bool get hasTimer => elapsedSeconds != null;

  DripBrewPhase get phase {
    final double? elapsed = elapsedSeconds;
    if (elapsed == null) {
      return DripBrewPhase.unavailable;
    }
    if (isCompleted) {
      return DripBrewPhase.completed;
    }
    if (isBrewing) {
      return DripBrewPhase.brewing;
    }
    return elapsed > 1e-9 ? DripBrewPhase.paused : DripBrewPhase.ready;
  }

  String get statusLabel {
    switch (phase) {
      case DripBrewPhase.unavailable:
        return 'รอเชื่อมต่อตาชั่ง';
      case DripBrewPhase.ready:
        return 'พร้อมเริ่ม';
      case DripBrewPhase.brewing:
        return 'กำลังชง';
      case DripBrewPhase.paused:
        return 'หยุดชั่วคราว';
      case DripBrewPhase.completed:
        return 'ชงเสร็จแล้ว';
    }
  }

  double get _elapsed => elapsedSeconds ?? 0.0;

  /// Current step: the latest step whose start time has been reached. Without a
  /// timer this is the first step of the plan.
  int get currentStepIndex => recipe.stepIndexAt(_elapsed);

  DripRecipeStep get currentStep => recipe.steps[currentStepIndex];

  String get stepCounterText =>
      'ขั้น ${currentStepIndex + 1}/${recipe.steps.length}';

  /// Next step that has not started yet, or null on the last step.
  int? get nextStepIndex {
    if (!hasTimer) {
      return null;
    }
    for (int i = 0; i < recipe.steps.length; i++) {
      if (recipe.steps[i].atSec > _elapsed + 1e-9) {
        return i;
      }
    }
    return null;
  }

  /// Seconds until the next step starts; on the last step, seconds until the
  /// recipe's total time. Null without a timer.
  int? get countdownSeconds {
    if (!hasTimer) {
      return null;
    }
    if (isCompleted) {
      return 0;
    }
    final int? next = nextStepIndex;
    final double target = next != null
        ? recipe.steps[next].atSec.toDouble()
        : recipe.totalSec.toDouble();
    final double remaining = target - _elapsed;
    if (remaining <= 0) {
      return 0;
    }
    return remaining.ceil();
  }

  /// Big value of the "next step" tile.
  String get countdownValueText {
    if (!hasTimer) {
      return '—';
    }
    if (phase == DripBrewPhase.completed) {
      return 'เสร็จสิ้น';
    }
    return formatDripClock(countdownSeconds ?? 0);
  }

  /// Caption under the countdown: which step comes next and when, or that the
  /// brew finishes at the total time on the last step.
  String get countdownCaptionText {
    if (!hasTimer) {
      return 'ยังไม่มีตัวจับเวลา';
    }
    if (phase == DripBrewPhase.completed) {
      return 'ใช้เวลา ${formatDripClock(_elapsed.floor())}';
    }
    final int? next = nextStepIndex;
    if (next != null) {
      return 'ขั้น ${next + 1} · ${formatDripClock(recipe.steps[next].atSec)}';
    }
    return 'จบ · ${formatDripClock(recipe.totalSec)}';
  }

  /// Current step's cumulative water target (`pour_to_g`).
  double get cumulativeTargetG => currentStep.pourToG;

  /// Temperature of the current step, or the recipe temperature when the step
  /// does not specify one.
  String get temperatureValueText {
    final int? stepTemp = currentStep.tempC;
    return stepTemp != null ? '$stepTemp °C' : recipe.tempLabel;
  }

  /// Elapsed / total clock while a timer is running, else null.
  String? get elapsedClockText => hasTimer
      ? '${formatDripClock(_elapsed.floor())} / ${formatDripClock(recipe.totalSec)}'
      : null;
}

/// The parsed contents of `assets/recipes/dropa_recipes.json`.
class DripRecipeBook {
  const DripRecipeBook({
    required this.version,
    required this.checked,
    required this.disclaimerTh,
    required this.recipes,
  });

  final int version;

  /// Date the recipes were checked against their sources (`YYYY-MM-DD`).
  final String checked;

  /// Attribution disclaimer shown with every recipe.
  final String disclaimerTh;
  final List<DripRecipe> recipes;

  DripRecipe? byId(String? id) {
    if (id == null) {
      return null;
    }
    for (final DripRecipe recipe in recipes) {
      if (recipe.id == id) {
        return recipe;
      }
    }
    return null;
  }

  DripRecipeSelection selectionFor(DripRecipe recipe) =>
      DripRecipeSelection(
        recipe: recipe,
        disclaimerTh: disclaimerTh,
        checked: checked,
      );

  static Future<DripRecipeBook> loadFromAsset([AssetBundle? bundle]) async {
    final String raw = await (bundle ?? rootBundle).loadString(
      kDripRecipesAsset,
    );
    return parse(raw);
  }

  /// Parses and validates the recipe JSON. Throws [FormatException] with the
  /// offending field path when a required value is missing or invalid.
  static DripRecipeBook parse(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('Invalid recipe JSON: ${error.message}');
    }
    final Map<String, Object?> root = _expectMap(decoded, r'$');
    final int version = _expectInt(root, 'version', r'$');
    if (version != 1) {
      throw FormatException(
        r'$.version: unsupported version '
        '$version (expected 1)',
      );
    }
    final String checked = _expectNonEmptyString(root, 'checked', r'$');
    final String disclaimer = _expectNonEmptyString(
      root,
      'disclaimer_th',
      r'$',
    );
    final List<Object?> rawRecipes = _expectList(root, 'recipes', r'$');
    if (rawRecipes.isEmpty) {
      throw const FormatException(r'$.recipes: must not be empty');
    }
    final List<DripRecipe> recipes = <DripRecipe>[];
    final Set<String> ids = <String>{};
    for (int i = 0; i < rawRecipes.length; i++) {
      final String path = '\$.recipes[$i]';
      final DripRecipe recipe = _parseRecipe(
        _expectMap(rawRecipes[i], path),
        path,
      );
      if (!ids.add(recipe.id)) {
        throw FormatException('$path.id: duplicate id "${recipe.id}"');
      }
      recipes.add(recipe);
    }
    return DripRecipeBook(
      version: version,
      checked: checked,
      disclaimerTh: disclaimer,
      recipes: List<DripRecipe>.unmodifiable(recipes),
    );
  }
}

DripRecipe _parseRecipe(Map<String, Object?> map, String path) {
  final String id = _expectNonEmptyString(map, 'id', path);
  final String brewerName = _expectNonEmptyString(map, 'brewer_name', path);
  final String event = _expectNonEmptyString(map, 'event', path);
  final String dripper = _expectNonEmptyString(map, 'dripper', path);
  final double doseG = _expectPositiveNumber(map, 'dose_g', path);
  final double waterG = _expectPositiveNumber(map, 'water_g', path);
  final double ratio = _expectPositiveNumber(map, 'ratio', path);
  final String tempC = _expectNonEmptyString(map, 'temp_c', path);
  final int totalSec = _expectInt(map, 'total_sec', path);
  if (totalSec <= 0) {
    throw FormatException('$path.total_sec: must be > 0');
  }
  final String grind = _expectNonEmptyString(map, 'grind', path);
  final bool timingEstimated = _expectBool(map, 'timing_estimated', path);
  final String noteTh = _expectString(map, 'note_th', path);
  final List<Object?> rawSteps = _expectList(map, 'steps', path);
  if (rawSteps.isEmpty) {
    throw FormatException('$path.steps: must not be empty');
  }
  final List<DripRecipeStep> steps = <DripRecipeStep>[];
  int previousAt = -1;
  double previousPour = 0;
  for (int i = 0; i < rawSteps.length; i++) {
    final String stepPath = '$path.steps[$i]';
    final Map<String, Object?> stepMap = _expectMap(rawSteps[i], stepPath);
    final int atSec = _expectInt(stepMap, 'at_sec', stepPath);
    if (i == 0 && atSec != 0) {
      throw FormatException('$stepPath.at_sec: the first step must start at 0');
    }
    if (atSec <= previousAt) {
      throw FormatException(
        '$stepPath.at_sec: steps must be in strictly increasing time order',
      );
    }
    if (atSec >= totalSec) {
      throw FormatException(
        '$stepPath.at_sec: must be earlier than total_sec ($totalSec)',
      );
    }
    final double pourToG = _expectNumber(stepMap, 'pour_to_g', stepPath);
    if (pourToG < 0) {
      throw FormatException('$stepPath.pour_to_g: must be >= 0');
    }
    if (pourToG > waterG + 1e-6) {
      throw FormatException(
        '$stepPath.pour_to_g: must not exceed water_g ($waterG)',
      );
    }
    if (i > 0 && pourToG < previousPour - 1e-6) {
      throw FormatException(
        '$stepPath.pour_to_g: cumulative target must not decrease',
      );
    }
    final int? tempC = _optionalInt(stepMap, 'temp_c', stepPath);
    final String action = _expectNonEmptyString(stepMap, 'action', stepPath);
    steps.add(
      DripRecipeStep(
        atSec: atSec,
        pourToG: pourToG,
        tempC: tempC,
        action: action,
      ),
    );
    previousAt = atSec;
    previousPour = pourToG;
  }
  if ((steps.last.pourToG - waterG).abs() > 1e-6) {
    throw FormatException(
      '$path.steps: the last step must reach water_g ($waterG)',
    );
  }
  final List<Object?> rawSources = _expectList(map, 'sources', path);
  if (rawSources.isEmpty) {
    throw FormatException('$path.sources: must not be empty');
  }
  final List<String> sources = <String>[];
  for (int i = 0; i < rawSources.length; i++) {
    final Object? value = rawSources[i];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException(
        '$path.sources[$i]: expected a non-empty source string',
      );
    }
    sources.add(value.trim());
  }
  return DripRecipe(
    id: id,
    brewerName: brewerName,
    event: event,
    dripper: dripper,
    doseG: doseG,
    waterG: waterG,
    ratio: ratio,
    tempC: tempC,
    totalSec: totalSec,
    grind: grind,
    timingEstimated: timingEstimated,
    steps: List<DripRecipeStep>.unmodifiable(steps),
    noteTh: noteTh,
    sources: List<String>.unmodifiable(sources),
  );
}

Map<String, Object?> _expectMap(Object? value, String path) {
  if (value is Map) {
    final Map<String, Object?> result = <String, Object?>{};
    for (final MapEntry<Object?, Object?> entry in value.entries) {
      final Object? key = entry.key;
      if (key is! String) {
        throw FormatException('$path: object keys must be strings');
      }
      result[key] = entry.value;
    }
    return result;
  }
  throw FormatException('$path: expected an object');
}

List<Object?> _expectList(Map<String, Object?> map, String key, String path) {
  final Object? value = map[key];
  if (value is List) {
    return value.cast<Object?>();
  }
  throw FormatException('$path.$key: expected a list');
}

String _expectString(Map<String, Object?> map, String key, String path) {
  final Object? value = map[key];
  if (value is String) {
    return value;
  }
  throw FormatException('$path.$key: expected a string');
}

String _expectNonEmptyString(
  Map<String, Object?> map,
  String key,
  String path,
) {
  final String value = _expectString(map, key, path);
  if (value.trim().isEmpty) {
    throw FormatException('$path.$key: must not be empty');
  }
  return value;
}

bool _expectBool(Map<String, Object?> map, String key, String path) {
  final Object? value = map[key];
  if (value is bool) {
    return value;
  }
  throw FormatException('$path.$key: expected true or false');
}

int _expectInt(Map<String, Object?> map, String key, String path) {
  final Object? value = map[key];
  if (value is int) {
    return value;
  }
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw FormatException('$path.$key: expected an integer');
}

int? _optionalInt(Map<String, Object?> map, String key, String path) {
  final Object? value = map[key];
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw FormatException('$path.$key: expected an integer or null');
}

double _expectNumber(Map<String, Object?> map, String key, String path) {
  final Object? value = map[key];
  if (value is num && value.isFinite) {
    return value.toDouble();
  }
  throw FormatException('$path.$key: expected a finite number');
}

double _expectPositiveNumber(
  Map<String, Object?> map,
  String key,
  String path,
) {
  final double value = _expectNumber(map, key, path);
  if (value <= 0) {
    throw FormatException('$path.$key: must be > 0');
  }
  return value;
}
