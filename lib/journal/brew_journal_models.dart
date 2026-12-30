import 'package:flutter/foundation.dart';

/// Maximum lengths applied when parsing/saving user-entered journal text so
/// corrupted or oversized JSON payloads cannot degrade rendering or storage.
const int kJournalShortMaxLen = 80;
const int kJournalNoteMaxLen = 600;

/// Trims control characters and caps length for safe local storage/display.
String sanitizeJournalText(String? raw, {int maxLen = kJournalShortMaxLen}) {
  if (raw == null || raw.isEmpty) {
    return '';
  }
  final String cleaned = raw
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '')
      .trim();
  if (cleaned.length <= maxLen) {
    return cleaned;
  }
  return cleaned.substring(0, maxLen).trimRight();
}

/// Safe filename token for generated JPEG cards (blocks path traversal).
String safeJournalFileToken(String raw, {int maxLen = 28}) {
  final String cleaned = raw
      .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final String token = cleaned.isEmpty ? 'brew' : cleaned;
  return token.length > maxLen ? token.substring(0, maxLen) : token;
}

/// Supported brewing methods with minimal handcrafted vector line icons.
///
/// Covers every method used by DROPA's curated WBrC recipes plus the most
/// popular pour-over & immersion brewers worldwide.
enum BrewMethod {
  v60('v60', 'Hario V60', 'กรวยเกลียว 60°', 'Pour-over'),
  origami('origami', 'Origami', 'กรวยจีบ 20 ร่อง', 'Pour-over'),
  harioSwitch('hario_switch', 'Hario Switch', 'ดริปเปอร์วาล์วแช่', 'Hybrid'),
  kalitaWave('kalita_wave', 'Kalita Wave', 'ก้นแบน 3 รู', 'Flat-bed'),
  kalita('kalita', 'Kalita', 'ทรงคางหมูคลาสสิก', 'Pour-over'),
  orea('orea', 'OREA V4', 'ก้นแบนไหลเร็ว', 'Flat-bed'),
  soloFlat('solo', 'SOLO Dripper', 'ก้นแบนควบคุมไหล', 'Flat-bed'),
  ufo('ufo', 'UFO Dripper', 'กรวยมุมกว้าง', 'Pour-over'),
  chemex('chemex', 'Chemex', 'เหยือกแก้วกระดาษหนา', 'Pour-over'),
  clever('clever', 'Clever Dripper', 'แช่แล้วปล่อยผ่านกระดาษ', 'Hybrid'),
  aeropress('aeropress', 'AeroPress', 'แรงดันมือแบบปกติ', 'Immersion'),
  aeropressInverted(
    'aeropress_inverted',
    'AeroPress Inverted',
    'แรงดันมือแบบคว่ำ',
    'Immersion',
  ),
  frenchPress('french_press', 'French Press', 'แช่กรองตะแกรงโลหะ', 'Immersion'),
  mokaPot('moka_pot', 'Moka Pot', 'หม้อต้มแรงดันไอน้ำ', 'Stovetop'),
  woodneck('woodneck', 'Woodneck', 'ถุงกรองผ้าคอตตอน', 'Pour-over'),
  custom('custom', 'ดริปเปอร์อื่น', 'กำหนดเอง', 'Other');

  const BrewMethod(this.id, this.label, this.subtitle, this.category);

  final String id;
  final String label;
  final String subtitle;
  final String category;

  static BrewMethod fromId(String? id) {
    if (id == null || id.isEmpty) {
      return BrewMethod.v60;
    }
    for (final BrewMethod method in BrewMethod.values) {
      if (method.id == id) {
        return method;
      }
    }
    return BrewMethod.v60;
  }

  /// Picks the closest icon from a recipe's `dripper` text.
  static BrewMethod inferFromDripper(String? dripper) {
    final String text = (dripper ?? '').toLowerCase();
    if (text.contains('switch')) return BrewMethod.harioSwitch;
    if (text.contains('ufo')) return BrewMethod.ufo;
    if (text.contains('solo')) return BrewMethod.soloFlat;
    if (text.contains('orea')) return BrewMethod.orea;
    if (text.contains('origami')) return BrewMethod.origami;
    if (text.contains('wave')) return BrewMethod.kalitaWave;
    if (text.contains('kalita')) return BrewMethod.kalita;
    if (text.contains('chemex')) return BrewMethod.chemex;
    if (text.contains('clever')) return BrewMethod.clever;
    if (text.contains('inverted')) return BrewMethod.aeropressInverted;
    if (text.contains('aeropress') || text.contains('aero press')) {
      return BrewMethod.aeropress;
    }
    if (text.contains('french')) return BrewMethod.frenchPress;
    if (text.contains('moka')) return BrewMethod.mokaPot;
    if (text.contains('woodneck') || text.contains('nel')) {
      return BrewMethod.woodneck;
    }
    if (text.contains('v60')) return BrewMethod.v60;
    return BrewMethod.v60;
  }
}

/// Common coffee roast levels shown in bean cards and share sheets.
enum BrewRoastLevel {
  light('light', 'คั่วอ่อน'),
  mediumLight('medium_light', 'คั่วอ่อน-กลาง'),
  medium('medium', 'คั่วกลาง'),
  mediumDark('medium_dark', 'คั่วกลาง-เข้ม'),
  dark('dark', 'คั่วเข้ม');

  const BrewRoastLevel(this.code, this.label);

  final String code;
  final String label;

  static BrewRoastLevel? fromCode(String? code) {
    for (final BrewRoastLevel level in BrewRoastLevel.values) {
      if (level.code == code) {
        return level;
      }
    }
    return null;
  }
}

/// Quick processing suggestions for the bean info form.
const List<String> kCommonCoffeeProcesses = <String>[
  'Washed',
  'Natural',
  'Honey',
  'Anaerobic',
  'Wet Hulled',
  'Carbonic Maceration',
];

/// 5-axis flavor profile (0.0–5.0 each) rendered as a pentagonal radar chart.
@immutable
class FlavorProfile {
  const FlavorProfile({
    this.aroma = 0,
    this.sweetness = 0,
    this.acidity = 0,
    this.bitterness = 0,
    this.body = 0,
  });

  static const double minScore = 0.0;
  static const double maxScore = 5.0;

  /// Aroma / กลิ่นหอม (top axis).
  final double aroma;

  /// Sweetness / ความหวาน (upper-right).
  final double sweetness;

  /// Acidity / ความเปรี้ยว (lower-right).
  final double acidity;

  /// Bitterness / ความขม (lower-left).
  final double bitterness;

  /// Body / บอดี้ (upper-left).
  final double body;

  bool get hasAny =>
      aroma > 0 || sweetness > 0 || acidity > 0 || bitterness > 0 || body > 0;

  List<double> get values => <double>[
    aroma,
    sweetness,
    acidity,
    bitterness,
    body,
  ];

  static const List<String> labelsTh = <String>[
    'กลิ่นหอม',
    'หวาน',
    'เปรี้ยว',
    'ขม',
    'บอดี้',
  ];

  static double _clamp(double v) =>
      v.isFinite ? v.clamp(minScore, maxScore).toDouble() : 0.0;

  FlavorProfile copyWith({
    double? aroma,
    double? sweetness,
    double? acidity,
    double? bitterness,
    double? body,
  }) {
    return FlavorProfile(
      aroma: _clamp(aroma ?? this.aroma),
      sweetness: _clamp(sweetness ?? this.sweetness),
      acidity: _clamp(acidity ?? this.acidity),
      bitterness: _clamp(bitterness ?? this.bitterness),
      body: _clamp(body ?? this.body),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'aroma': _clamp(aroma),
    'sweetness': _clamp(sweetness),
    'acidity': _clamp(acidity),
    'bitterness': _clamp(bitterness),
    'body': _clamp(body),
  };

  factory FlavorProfile.fromJson(Map<String, Object?> json) {
    double read(String key) {
      final Object? v = json[key];
      return v is num && v.isFinite ? _clamp(v.toDouble()) : 0.0;
    }

    return FlavorProfile(
      aroma: read('aroma'),
      sweetness: read('sweetness'),
      acidity: read('acidity'),
      bitterness: read('bitterness'),
      body: read('body'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FlavorProfile &&
      other.aroma == aroma &&
      other.sweetness == sweetness &&
      other.acidity == acidity &&
      other.bitterness == bitterness &&
      other.body == body;

  @override
  int get hashCode => Object.hash(aroma, sweetness, acidity, bitterness, body);
}

/// Brewing equipment and grind settings recorded with a brew.
@immutable
class BrewEquipment {
  const BrewEquipment({
    this.grinder = '',
    this.grindSetting = '',
    this.kettle = '',
    this.filterPaper = '',
  });

  final String grinder;
  final String grindSetting;
  final String kettle;
  final String filterPaper;

  bool get isEmpty =>
      grinder.isEmpty &&
      grindSetting.isEmpty &&
      kettle.isEmpty &&
      filterPaper.isEmpty;

  bool get isNotEmpty => !isEmpty;

  /// Compact one-line summary for share cards, e.g. `Comandante C40 · 24 clicks`.
  String get grinderSummary {
    if (grinder.isEmpty) return grindSetting;
    if (grindSetting.isEmpty) return grinder;
    return '$grinder · $grindSetting';
  }

  BrewEquipment copyWith({
    String? grinder,
    String? grindSetting,
    String? kettle,
    String? filterPaper,
  }) {
    return BrewEquipment(
      grinder: sanitizeJournalText(grinder ?? this.grinder),
      grindSetting: sanitizeJournalText(grindSetting ?? this.grindSetting),
      kettle: sanitizeJournalText(kettle ?? this.kettle),
      filterPaper: sanitizeJournalText(filterPaper ?? this.filterPaper),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'grinder': sanitizeJournalText(grinder),
    'grindSetting': sanitizeJournalText(grindSetting),
    'kettle': sanitizeJournalText(kettle),
    'filterPaper': sanitizeJournalText(filterPaper),
  };

  factory BrewEquipment.fromJson(Map<String, Object?> json) {
    String read(String key) {
      final Object? v = json[key];
      return v is String ? sanitizeJournalText(v) : '';
    }

    return BrewEquipment(
      grinder: read('grinder'),
      grindSetting: read('grindSetting'),
      kettle: read('kettle'),
      filterPaper: read('filterPaper'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BrewEquipment &&
      other.grinder == grinder &&
      other.grindSetting == grindSetting &&
      other.kettle == kettle &&
      other.filterPaper == filterPaper;

  @override
  int get hashCode => Object.hash(grinder, grindSetting, kettle, filterPaper);
}

/// Optional coffee bean / bag metadata shown on journal details & JPG cards.
@immutable
class BrewBeanInfo {
  const BrewBeanInfo({
    this.name = '',
    this.roastery = '',
    this.origin = '',
    this.region = '',
    this.altitude = '',
    this.process = '',
    this.varietal = '',
    this.roastLevel,
    this.flavorNotes = '',
    this.roastDate = '',
    this.bagWeightGrams,
    this.priceBaht,
    this.cuppingScore,
  });

  final String name;
  final String roastery;
  final String origin;
  final String region;
  final String altitude;
  final String process;
  final String varietal;
  final BrewRoastLevel? roastLevel;
  final String flavorNotes;
  final String roastDate;
  final double? bagWeightGrams;
  final double? priceBaht;
  final double? cuppingScore;

  bool get isEmpty =>
      name.isEmpty &&
      roastery.isEmpty &&
      origin.isEmpty &&
      region.isEmpty &&
      altitude.isEmpty &&
      process.isEmpty &&
      varietal.isEmpty &&
      roastLevel == null &&
      flavorNotes.isEmpty &&
      roastDate.isEmpty &&
      bagWeightGrams == null &&
      priceBaht == null &&
      cuppingScore == null;

  bool get isNotEmpty => !isEmpty;

  /// Joined origin subtitle, e.g. `Ethiopia · Yirgacheffe · 1,900 m`.
  String get originSummary {
    return <String>[origin, region, altitude]
        .where((String s) => s.trim().isNotEmpty)
        .join(' · ');
  }

  /// Price per gram formatted in Thai Baht (null if missing).
  String? get pricePerGramText {
    final double? w = bagWeightGrams;
    final double? p = priceBaht;
    if (w == null || p == null || w <= 0 || p <= 0) {
      return null;
    }
    return '฿${(p / w).toStringAsFixed(2)}/g';
  }

  /// Estimated cost for a single [doseGrams] cup.
  String? costForDoseText(double doseGrams) {
    final double? w = bagWeightGrams;
    final double? p = priceBaht;
    if (w == null || p == null || w <= 0 || p <= 0 || doseGrams <= 0) {
      return null;
    }
    return '฿${((p / w) * doseGrams).toStringAsFixed(1)}/แก้ว';
  }

  BrewBeanInfo copyWith({
    String? name,
    String? roastery,
    String? origin,
    String? region,
    String? altitude,
    String? process,
    String? varietal,
    BrewRoastLevel? roastLevel,
    bool clearRoastLevel = false,
    String? flavorNotes,
    String? roastDate,
    double? bagWeightGrams,
    bool clearBagWeight = false,
    double? priceBaht,
    bool clearPrice = false,
    double? cuppingScore,
    bool clearCupping = false,
  }) {
    return BrewBeanInfo(
      name: sanitizeJournalText(name ?? this.name),
      roastery: sanitizeJournalText(roastery ?? this.roastery),
      origin: sanitizeJournalText(origin ?? this.origin),
      region: sanitizeJournalText(region ?? this.region),
      altitude: sanitizeJournalText(altitude ?? this.altitude),
      process: sanitizeJournalText(process ?? this.process),
      varietal: sanitizeJournalText(varietal ?? this.varietal),
      roastLevel: clearRoastLevel ? null : (roastLevel ?? this.roastLevel),
      flavorNotes: sanitizeJournalText(
        flavorNotes ?? this.flavorNotes,
        maxLen: 160,
      ),
      roastDate: sanitizeJournalText(roastDate ?? this.roastDate, maxLen: 32),
      bagWeightGrams: clearBagWeight ? null : (bagWeightGrams ?? this.bagWeightGrams),
      priceBaht: clearPrice ? null : (priceBaht ?? this.priceBaht),
      cuppingScore: clearCupping ? null : (cuppingScore ?? this.cuppingScore),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'name': sanitizeJournalText(name),
    'roastery': sanitizeJournalText(roastery),
    'origin': sanitizeJournalText(origin),
    'region': sanitizeJournalText(region),
    'altitude': sanitizeJournalText(altitude),
    'process': sanitizeJournalText(process),
    'varietal': sanitizeJournalText(varietal),
    'roastLevel': roastLevel?.code,
    'flavorNotes': sanitizeJournalText(flavorNotes, maxLen: 160),
    'roastDate': sanitizeJournalText(roastDate, maxLen: 32),
    'bagWeightGrams': bagWeightGrams,
    'priceBaht': priceBaht,
    'cuppingScore': cuppingScore,
  };

  factory BrewBeanInfo.fromJson(Map<String, Object?> json) {
    String readStr(String key, [int maxLen = kJournalShortMaxLen]) {
      final Object? v = json[key];
      return v is String ? sanitizeJournalText(v, maxLen: maxLen) : '';
    }

    double? readPosDouble(String key, {double max = 1000000}) {
      final Object? v = json[key];
      if (v is num && v.isFinite && v > 0 && v <= max) {
        return v.toDouble();
      }
      return null;
    }

    final Object? roast = json['roastLevel'];
    return BrewBeanInfo(
      name: readStr('name'),
      roastery: readStr('roastery'),
      origin: readStr('origin'),
      region: readStr('region'),
      altitude: readStr('altitude'),
      process: readStr('process'),
      varietal: readStr('varietal'),
      roastLevel: roast is String ? BrewRoastLevel.fromCode(roast) : null,
      flavorNotes: readStr('flavorNotes', 160),
      roastDate: readStr('roastDate', 32),
      bagWeightGrams: readPosDouble('bagWeightGrams', max: 50000),
      priceBaht: readPosDouble('priceBaht', max: 1000000),
      cuppingScore: readPosDouble('cuppingScore', max: 100),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BrewBeanInfo &&
      other.name == name &&
      other.roastery == roastery &&
      other.origin == origin &&
      other.region == region &&
      other.altitude == altitude &&
      other.process == process &&
      other.varietal == varietal &&
      other.roastLevel == roastLevel &&
      other.flavorNotes == flavorNotes &&
      other.roastDate == roastDate &&
      other.bagWeightGrams == bagWeightGrams &&
      other.priceBaht == priceBaht &&
      other.cuppingScore == cuppingScore;

  @override
  int get hashCode => Object.hash(
    name,
    roastery,
    origin,
    region,
    altitude,
    process,
    varietal,
    roastLevel,
    flavorNotes,
    roastDate,
    bagWeightGrams,
    priceBaht,
    cuppingScore,
  );
}
