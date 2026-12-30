import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show Color;

import '../journal/brew_journal_models.dart' show sanitizeJournalText;

/// Default label explicitly required on screen wherever simulated flow is shown.
const String kSimulatedFlowDisclaimer = 'ความเร็วไหลเป็นค่าจำลอง';

/// Clean empty matte-black digital scale studio photo (`864x1080`, 4:5)
/// matching `assets/images/brew_studio_option_c.jpg` so custom vector drippers
/// and wooden collars sit cleanly on the scale with zero old glass V60 behind.
const String kBrewStudioEmptyScaleAsset =
    'assets/images/gear/brew_studio_empty_scale.jpg';

/// Clear Glass Immersion Switch Dripper + Clear Glass Range Server assets.
const String kClearSwitchDripperSideAsset =
    'assets/images/gear/clear_switch_dripper_side.jpg';
const String kClearSwitchDripperTopAsset =
    'assets/images/gear/clear_switch_dripper_top.jpg';
const String kClearGlassServerAsset =
    'assets/images/gear/clear_glass_server.jpg';
const String kBrewStudioClearSwitchAsset =
    'assets/images/gear/brew_studio_clear_switch.jpg';

/// Colorways for the Special Edition "กาไก่ลำปาง" ceramic dripper set.
enum LampangRoosterColorway {
  whiteSpeckled(
    id: 'lampang_white',
    label: 'ขาวด้านลายจุด',
    shortLabel: 'ขาวลายจุด',
    subtitle: 'ไก่แดง หางดำ · เหยือกเข้าชุด',
    swatchColor: Color(0xFFECE7DD),
    accentColor: Color(0xFFC9342B),
    hasCups: false,
    dripperSideAsset: 'assets/images/gear/lampang_white_dripper_side.png',
    dripperTopAsset: 'assets/images/gear/lampang_white_dripper_top.png',
    serverAsset: 'assets/images/gear/lampang_white_server.png',
    assembledSideAsset: 'assets/images/gear/lampang_white_assembled.png',
    studioSceneAsset: 'assets/images/gear/brew_studio_lampang_white.jpg',
    cupAsset: null,
  ),
  creamGlossy(
    id: 'lampang_cream',
    label: 'ครีมเคลือบเงา',
    shortLabel: 'ครีมเงาขอบแดง',
    subtitle: 'ไก่แดง หางดำ ขอบหูจับแดง · เหยือกเข้าชุด',
    swatchColor: Color(0xFFF1E8D2),
    accentColor: Color(0xFFD14030),
    hasCups: false,
    dripperSideAsset: 'assets/images/gear/lampang_cream_dripper_side.png',
    dripperTopAsset: 'assets/images/gear/lampang_cream_dripper_top.png',
    serverAsset: 'assets/images/gear/lampang_cream_server.png',
    assembledSideAsset: 'assets/images/gear/lampang_cream_assembled.png',
    studioSceneAsset: 'assets/images/gear/brew_studio_lampang_cream.jpg',
    cupAsset: null,
  ),
  blackGold(
    id: 'lampang_black',
    label: 'ดำด้าน',
    shortLabel: 'ดำหางทอง',
    subtitle: 'ไก่แดง หางสีทอง · เหยือกเข้าชุด',
    swatchColor: Color(0xFF232426),
    accentColor: Color(0xFFD4AE5C),
    hasCups: false,
    dripperSideAsset: 'assets/images/gear/lampang_black_dripper_side.png',
    dripperTopAsset: 'assets/images/gear/lampang_black_dripper_top.png',
    serverAsset: 'assets/images/gear/lampang_black_server.png',
    assembledSideAsset: 'assets/images/gear/lampang_black_assembled.png',
    studioSceneAsset: 'assets/images/gear/brew_studio_lampang_black.jpg',
    cupAsset: 'assets/images/gear/lampang_black_cup.png',
  );

  const LampangRoosterColorway({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.subtitle,
    required this.swatchColor,
    required this.accentColor,
    required this.hasCups,
    required this.dripperSideAsset,
    required this.dripperTopAsset,
    required this.serverAsset,
    required this.assembledSideAsset,
    required this.studioSceneAsset,
    required this.cupAsset,
  });

  final String id;
  final String label;
  final String shortLabel;
  final String subtitle;
  final Color swatchColor;
  final Color accentColor;
  final bool hasCups;
  final String dripperSideAsset;
  final String dripperTopAsset;
  final String serverAsset;

  /// Cohesive single-shot studio photograph of the complete assembled set
  /// (carafe + dark-walnut wooden collar ring + conical dripper nested flush,
  /// plus the 2 matching tasting cups for Black Gold).
  final String assembledSideAsset;

  /// Full-bleed `864x1080` (4:5) studio Brew background photograph matching
  /// `brew_studio_option_c.jpg`'s exact stone table, warm amber glow, and
  /// blank matte-black digital scale position (zero seams or overlays).
  final String studioSceneAsset;
  final String? cupAsset;

  static LampangRoosterColorway fromId(String? id) {
    for (final LampangRoosterColorway c in LampangRoosterColorway.values) {
      if (c.id == id) return c;
    }
    return LampangRoosterColorway.creamGlossy;
  }
}

/// 10 original dripper silhouettes (designed fresh, not copying real brands).
enum DripperStyle {
  cone60Spiral(
    id: 'cone60_spiral',
    indexNumber: 1,
    label: 'กรวย 60° ร่องเกลียว',
    shortLabel: '60° เกลียว',
    description: 'ไหลลื่นสม่ำเสมอ คุมกลิ่นหอมชัด',
    defaultRib: DripperRibStyle.spiral,
    defaultHole: DripperHoleType.singleLarge,
    baseFlowFactor: 1.08,
  ),
  cone60Straight(
    id: 'cone60_straight',
    indexNumber: 2,
    label: 'กรวย 60° ร่องตรง',
    shortLabel: '60° ตรง',
    description: 'สมดุลระหว่างหวานและใส สกัดนิ่ง',
    defaultRib: DripperRibStyle.straight,
    defaultHole: DripperHoleType.singleLarge,
    baseFlowFactor: 1.00,
  ),
  coneNarrowDeep(
    id: 'cone_narrow_deep',
    indexNumber: 3,
    label: 'กรวยแคบ ทรงลึก',
    shortLabel: 'กรวยลึก',
    description: 'ชั้นกาแฟหนา สกัดได้บอดี้และหวานลึก',
    defaultRib: DripperRibStyle.straight,
    defaultHole: DripperHoleType.singleSmall,
    baseFlowFactor: 0.78,
  ),
  coneWideShallow(
    id: 'cone_wide_shallow',
    indexNumber: 4,
    label: 'กรวยกว้าง ทรงตื้น',
    shortLabel: 'กรวยกว้าง',
    description: 'ชั้นกาแฟบาง ระบายน้ำไว กลิ่นโปร่ง',
    defaultRib: DripperRibStyle.spiral,
    defaultHole: DripperHoleType.singleLarge,
    baseFlowFactor: 1.24,
  ),
  flat3Hole(
    id: 'flat_3hole',
    indexNumber: 5,
    label: 'ก้นแบน 3 รู',
    shortLabel: 'ก้นแบน 3 รู',
    description: 'ชั้นกาแฟเสมอกัน รสกลมกล่อมคงที่',
    defaultRib: DripperRibStyle.smooth,
    defaultHole: DripperHoleType.triple,
    baseFlowFactor: 0.90,
  ),
  flat1LargeHole(
    id: 'flat_1large',
    indexNumber: 6,
    label: 'ก้นแบน รูเดียวใหญ่',
    shortLabel: 'ก้นแบนรูใหญ่',
    description: 'ก้นแบนไหลไว ลดโอกาสสกัดเกิน',
    defaultRib: DripperRibStyle.smooth,
    defaultHole: DripperHoleType.singleLarge,
    baseFlowFactor: 1.22,
  ),
  wavePleated(
    id: 'wave_pleated',
    indexNumber: 7,
    label: 'ผนังจีบคลื่น',
    shortLabel: 'ผนังจีบคลื่น',
    description: 'อากาศแทรกข้างผนังได้ดี ช่วยไม่ให้กระดาษติด',
    defaultRib: DripperRibStyle.wave,
    defaultHole: DripperHoleType.singleLarge,
    baseFlowFactor: 1.15,
  ),
  wedge2Hole(
    id: 'wedge_2hole',
    indexNumber: 8,
    label: 'ทรงลิ่ม 2 รู',
    shortLabel: 'ลิ่ม 2 รู',
    description: 'หน่วงน้ำเล็กน้อย เพิ่มความเข้มและหวาน',
    defaultRib: DripperRibStyle.straight,
    defaultHole: DripperHoleType.dual,
    baseFlowFactor: 0.82,
  ),
  immersionValve(
    id: 'immersion_valve',
    indexNumber: 9,
    label: 'แช่แล้วปล่อย มีวาล์ว',
    shortLabel: 'มีวาล์วแช่',
    description: 'สลับแช่และปล่อยได้ เหมาะกับคั่วอ่อนถึงกลาง',
    defaultRib: DripperRibStyle.spiral,
    defaultHole: DripperHoleType.valve,
    baseFlowFactor: 0.92,
  ),
  meshFastFlow(
    id: 'mesh_fast_flow',
    indexNumber: 10,
    label: 'ก้นตะแกรง ไหลเร็ว',
    shortLabel: 'ตะแกรงเร็ว',
    description: 'แรงต้านต่ำมาก น้ำไหลผ่านไวและสะอาด',
    defaultRib: DripperRibStyle.smooth,
    defaultHole: DripperHoleType.mesh,
    baseFlowFactor: 1.40,
  );

  const DripperStyle({
    required this.id,
    required this.indexNumber,
    required this.label,
    required this.shortLabel,
    required this.description,
    required this.defaultRib,
    required this.defaultHole,
    required this.baseFlowFactor,
  });

  final String id;
  final int indexNumber;
  final String label;
  final String shortLabel;
  final String description;
  final DripperRibStyle defaultRib;
  final DripperHoleType defaultHole;
  final double baseFlowFactor;

  static DripperStyle fromId(String? id) {
    for (final DripperStyle s in DripperStyle.values) {
      if (s.id == id) return s;
    }
    return DripperStyle.cone60Spiral;
  }
}

/// Dripper wall materials affecting visual finish and heat styling.
enum DripperMaterial {
  ceramic('ceramic', 'เซรามิก', 0.96),
  glass('glass', 'แก้วใส', 0.36),
  metal('metal', 'โลหะ', 0.92),
  resin('resin', 'เรซิน', 0.72),
  clay('clay', 'ดินเผา', 0.98);

  const DripperMaterial(this.id, this.label, this.opacity);

  final String id;
  final String label;
  final double opacity;

  static DripperMaterial fromId(String? id) {
    for (final DripperMaterial m in DripperMaterial.values) {
      if (m.id == id) return m;
    }
    return DripperMaterial.glass;
  }
}

/// Dripper cup sizes.
enum DripperSize {
  small('small', 'S', '1–2 แก้ว', 0.90),
  medium('medium', 'M', '2–4 แก้ว', 1.00),
  large('large', 'L', '4–6 แก้ว', 1.12);

  const DripperSize(this.id, this.code, this.label, this.scale);

  final String id;
  final String code;
  final String label;
  final double scale;

  static DripperSize fromId(String? id) {
    for (final DripperSize s in DripperSize.values) {
      if (s.id == id) return s;
    }
    return DripperSize.medium;
  }
}

/// Internal rib geometry selectable per dripper.
enum DripperRibStyle {
  spiral('spiral', 'เกลียว', 1.08),
  straight('straight', 'ตรง', 1.00),
  wave('wave', 'คลื่น', 1.12),
  smooth('smooth', 'เรียบ', 0.88);

  const DripperRibStyle(this.id, this.label, this.flowFactor);

  final String id;
  final String label;
  final double flowFactor;

  static DripperRibStyle fromId(String? id) {
    for (final DripperRibStyle r in DripperRibStyle.values) {
      if (r.id == id) return r;
    }
    return DripperRibStyle.spiral;
  }
}

/// Bottom drainage hole configurations selectable per dripper.
enum DripperHoleType {
  singleSmall('single_small', '1 รูเล็ก', 0.78),
  singleLarge('single_large', '1 รูใหญ่', 1.12),
  dual('dual', '2 รู', 0.92),
  triple('triple', '3 รู', 0.96),
  mesh('mesh', 'ตะแกรง', 1.32),
  valve('valve', 'วาล์ว', 0.86);

  const DripperHoleType(this.id, this.label, this.flowFactor);

  final String id;
  final String label;
  final double flowFactor;

  static DripperHoleType fromId(String? id) {
    for (final DripperHoleType h in DripperHoleType.values) {
      if (h.id == id) return h;
    }
    return DripperHoleType.singleLarge;
  }
}

/// 10 water dispersion shower head patterns.
enum ShowerStyle {
  singleCenter(
    id: 'single_center',
    indexNumber: 1,
    label: 'รูเดียวกลาง',
    shortLabel: 'รูเดียว',
    description: 'สายน้ำรวมกลาง เจาะกึ่งกลางชั้นกาแฟ',
    defaultHoleCount: 1,
    spreadFactor: 0.25,
    flowBonus: 1.00,
  ),
  triangle3(
    id: 'triangle_3',
    indexNumber: 2,
    label: '3 รูสามเหลี่ยม',
    shortLabel: '3 รู',
    description: 'กระจาย 3 จุดสมมาตร กวนผงกาแฟเบา ๆ',
    defaultHoleCount: 3,
    spreadFactor: 0.45,
    flowBonus: 0.98,
  ),
  cross5(
    id: 'cross_5',
    indexNumber: 3,
    label: '5 รูกากบาท',
    shortLabel: '5 รู',
    description: 'ครอบคลุมกลางและรอบด้านอย่างสมดุล',
    defaultHoleCount: 5,
    spreadFactor: 0.60,
    flowBonus: 1.02,
  ),
  singleRing(
    id: 'single_ring',
    indexNumber: 4,
    label: 'วงแหวนเดียว',
    shortLabel: 'วงเดียว',
    description: 'หยดน้ำเป็นวงกลมเท่ากันรอบกึ่งกลาง',
    defaultHoleCount: 12,
    spreadFactor: 0.72,
    flowBonus: 1.05,
  ),
  doubleRing(
    id: 'double_ring',
    indexNumber: 5,
    label: 'สองวงซ้อน',
    shortLabel: 'สองวง',
    description: 'เปียกทั่วหน้ากาแฟพร้อมกันทั้งในและนอก',
    defaultHoleCount: 18,
    spreadFactor: 0.88,
    flowBonus: 1.08,
  ),
  spiral(
    id: 'spiral',
    indexNumber: 6,
    label: 'เกลียว',
    shortLabel: 'เกลียว',
    description: 'จำลองการเทวนเกลียวต่อเนื่องสม่ำเสมอ',
    defaultHoleCount: 16,
    spreadFactor: 0.82,
    flowBonus: 1.06,
  ),
  denseSpray(
    id: 'dense_spray',
    indexNumber: 7,
    label: 'รูถี่แบบฝักบัว',
    shortLabel: 'ฝักบัว',
    description: 'ฝนละเอียดทั่วทั้งหน้ากาแฟ ลดการขุดหลุม',
    defaultHoleCount: 32,
    spreadFactor: 0.96,
    flowBonus: 1.12,
  ),
  perimeterRing(
    id: 'perimeter_ring',
    indexNumber: 8,
    label: 'รูรอบขอบ',
    shortLabel: 'รอบขอบ',
    description: 'ชะผงกาแฟขอบกระดาษให้ลงมาสกัดพร้อมกัน',
    defaultHoleCount: 14,
    spreadFactor: 0.92,
    flowBonus: 1.04,
  ),
  radialSlots(
    id: 'radial_slots',
    indexNumber: 9,
    label: 'ร่องยาวรัศมี',
    shortLabel: 'ร่องรัศมี',
    description: 'น้ำไหลเป็นเส้นแฉกออกรอบทิศอย่างต่อเนื่อง',
    defaultHoleCount: 8,
    spreadFactor: 0.80,
    flowBonus: 1.16,
  ),
  rotating(
    id: 'rotating',
    indexNumber: 10,
    label: 'หมุนได้',
    shortLabel: 'หมุนได้',
    description: 'แขนจ่ายน้ำหมุนอัตโนมัติ กระจายทั่วทั้งเบด',
    defaultHoleCount: 6,
    spreadFactor: 0.95,
    flowBonus: 1.10,
  );

  const ShowerStyle({
    required this.id,
    required this.indexNumber,
    required this.label,
    required this.shortLabel,
    required this.description,
    required this.defaultHoleCount,
    required this.spreadFactor,
    required this.flowBonus,
  });

  final String id;
  final int indexNumber;
  final String label;
  final String shortLabel;
  final String description;
  final int defaultHoleCount;
  final double spreadFactor;
  final double flowBonus;

  static ShowerStyle fromId(String? id) {
    for (final ShowerStyle s in ShowerStyle.values) {
      if (s.id == id) return s;
    }
    return ShowerStyle.doubleRing;
  }
}

/// Curated palette swatches for custom dripper colors.
const List<Color> kDripperColorSwatches = <Color>[
  Color(0xFFE08A4E), // DROPA warm amber-orange
  Color(0xFFFFF0D7), // frosted cream glass
  Color(0xFF1F2024), // matte charcoal
  Color(0xFFE8E3D8), // stoneware white
  Color(0xFF9C4A32), // terracotta clay
  Color(0xFF3E5F52), // deep matcha green
  Color(0xFF3A526B), // slate blue
  Color(0xFFC8A96B), // brushed brass
];

/// Computed **simulated** drainage and coverage metrics for live preview only.
@immutable
class SimulatedFlowEstimate {
  const SimulatedFlowEstimate({
    required this.estimatedFlowMlPerSec,
    required this.normalizedSpeed,
    required this.coverageScore,
    required this.drainLabel,
    required this.coverageLabel,
  });

  /// Clearly labelled simulated flow rate (`ml/s`).
  final double estimatedFlowMlPerSec;

  /// Normalized `0..1` speed bar value.
  final double normalizedSpeed;

  /// Normalized `0..1` bed-coverage value.
  final double coverageScore;

  /// Human-readable Thai summary (`เร็ว`, `สมดุล`, `ช้า`).
  final String drainLabel;

  /// Human-readable Thai coverage summary.
  final String coverageLabel;

  bool get isSimulated => true;

  String get flowText => '${estimatedFlowMlPerSec.toStringAsFixed(1)} ml/s';
}

/// Complete dripper + server + shower customization configuration.
@immutable
class BrewGearConfig {
  const BrewGearConfig({
    this.isLampangEdition = false,
    this.isClearGlassEdition = false,
    this.lampangColorway = LampangRoosterColorway.creamGlossy,
    this.dripperStyle = DripperStyle.cone60Spiral,
    this.material = DripperMaterial.glass,
    this.colorValue = 0xFFE08A4E,
    this.size = DripperSize.medium,
    this.ribStyle = DripperRibStyle.spiral,
    this.holeType = DripperHoleType.singleLarge,
    this.showerEnabled = false,
    this.showerStyle = ShowerStyle.doubleRing,
    this.showerHoleCount = 18,
    this.showerHoleSizeMm = 1.4,
    this.showerHeightMm = 42.0,
    this.presetName,
  });

  /// Default gear matching DROPA's classic glass conical V60 look.
  static const BrewGearConfig defaults = BrewGearConfig();

  /// Convenience factory for the Clear Glass Immersion Switch dripper +
  /// Clear Glass Range Server pair.
  static const BrewGearConfig clearGlass = BrewGearConfig(
    isClearGlassEdition: true,
    isLampangEdition: false,
    dripperStyle: DripperStyle.cone60Spiral,
    material: DripperMaterial.glass,
    ribStyle: DripperRibStyle.spiral,
    holeType: DripperHoleType.singleLarge,
  );

  /// Convenience factory for one of the 3 Special Edition Lampang Rooster sets.
  factory BrewGearConfig.lampang(
    LampangRoosterColorway colorway, {
    bool showerEnabled = false,
    ShowerStyle showerStyle = ShowerStyle.doubleRing,
    int showerHoleCount = 18,
    double showerHoleSizeMm = 1.4,
    double showerHeightMm = 42.0,
  }) => BrewGearConfig(
    isLampangEdition: true,
    isClearGlassEdition: false,
    lampangColorway: colorway,
    dripperStyle: DripperStyle.cone60Spiral,
    material: DripperMaterial.ceramic,
    colorValue: colorway.swatchColor.toARGB32(),
    size: DripperSize.medium,
    ribStyle: DripperRibStyle.spiral,
    holeType: DripperHoleType.singleLarge,
    showerEnabled: showerEnabled,
    showerStyle: showerStyle,
    showerHoleCount: showerHoleCount,
    showerHoleSizeMm: showerHoleSizeMm,
    showerHeightMm: showerHeightMm,
  );

  final bool isLampangEdition;
  final bool isClearGlassEdition;
  final LampangRoosterColorway lampangColorway;
  final DripperStyle dripperStyle;
  final DripperMaterial material;
  final int colorValue;
  final DripperSize size;
  final DripperRibStyle ribStyle;
  final DripperHoleType holeType;
  final bool showerEnabled;
  final ShowerStyle showerStyle;
  final int showerHoleCount;
  final double showerHoleSizeMm;
  final double showerHeightMm;
  final String? presetName;

  Color get color => Color(colorValue);

  String get activeDripperName => isClearGlassEdition
      ? 'ดริปเปอร์แก้วใสสวิตช์'
      : (isLampangEdition
            ? 'กาไก่ลำปาง · ${lampangColorway.shortLabel}'
            : dripperStyle.label);

  String get shortSummary {
    if (isClearGlassEdition) {
      return 'ชุดแก้วใส (สวิตช์ + เหยือกแก้ว)';
    }
    if (isLampangEdition) {
      return 'กาไก่ลำปาง (${lampangColorway.shortLabel})';
    }
    return 'ชุดแก้วมาตรฐาน (V60 สตูดิโอ)';
  }

  String get detailSummary {
    if (isClearGlassEdition) {
      return 'ดริปเปอร์แก้วใสแบบสวิตช์ (ฐานซิลิโคนดำ) · เหยือกแก้วใสขีด 300/400/500';
    }
    if (isLampangEdition) {
      return '$activeDripperName · เซรามิกพู่กันไทย · ห่วงรองไม้วอลนัท · เหยือกเข้าชุด';
    }
    return 'ดริปเปอร์แก้วใส + เหยือกแก้วสตูดิโอ (ค่าเริ่มต้น)';
  }

  /// Deterministic **simulated** flow-rate estimator for interactive feedback.
  SimulatedFlowEstimate estimateSimulatedFlow() {
    final double baseDripper = isLampangEdition ? 1.12 : dripperStyle.baseFlowFactor;
    final double ribFactor = isLampangEdition ? 1.08 : ribStyle.flowFactor;
    final double holeFactor = isLampangEdition ? 1.10 : holeType.flowFactor;
    final double sizeFactor = isLampangEdition ? 1.0 : (size == DripperSize.large ? 1.06 : (size == DripperSize.small ? 0.94 : 1.0));

    final double showerFlow = showerEnabled
        ? (0.78 +
              (showerHoleCount.clamp(1, 40) / 40.0) * 0.24 +
              ((showerHoleSizeMm.clamp(0.6, 3.5) - 0.6) / 2.9) * 0.22) *
          showerStyle.flowBonus
        : 1.0;

    final double rawMlPerSec =
        2.95 * baseDripper * ribFactor * holeFactor * sizeFactor * showerFlow;
    final double clampedFlow = rawMlPerSec.clamp(1.2, 6.8);
    final double normSpeed = ((clampedFlow - 1.2) / (6.8 - 1.2)).clamp(0.0, 1.0);

    final double heightSpread =
        ((showerHeightMm.clamp(15.0, 85.0) - 15.0) / 70.0) * 0.16;
    final double holeSpread = (showerHoleCount.clamp(1, 40) / 40.0) * 0.18;
    final double coverage = showerEnabled
        ? (showerStyle.spreadFactor * 0.72 + heightSpread + holeSpread).clamp(0.15, 1.0)
        : 0.50;

    final String drainLabel = clampedFlow >= 4.2
        ? 'ไหลเร็ว'
        : clampedFlow >= 2.7
        ? 'สมดุล'
        : 'ไหลช้า';
    final String coverageLabel = !showerEnabled
        ? 'รินตรงด้วยกา'
        : coverage >= 0.78
        ? 'กระจายทั่ว'
        : coverage >= 0.50
        ? 'ปานกลาง'
        : 'รวมจุดกลาง';

    return SimulatedFlowEstimate(
      estimatedFlowMlPerSec: clampedFlow,
      normalizedSpeed: normSpeed,
      coverageScore: coverage,
      drainLabel: drainLabel,
      coverageLabel: coverageLabel,
    );
  }

  BrewGearConfig copyWith({
    bool? isLampangEdition,
    bool? isClearGlassEdition,
    LampangRoosterColorway? lampangColorway,
    DripperStyle? dripperStyle,
    DripperMaterial? material,
    int? colorValue,
    DripperSize? size,
    DripperRibStyle? ribStyle,
    DripperHoleType? holeType,
    bool? showerEnabled,
    ShowerStyle? showerStyle,
    int? showerHoleCount,
    double? showerHoleSizeMm,
    double? showerHeightMm,
    String? presetName,
    bool clearPresetName = false,
  }) {
    return BrewGearConfig(
      isLampangEdition: isLampangEdition ?? this.isLampangEdition,
      isClearGlassEdition: isClearGlassEdition ?? this.isClearGlassEdition,
      lampangColorway: lampangColorway ?? this.lampangColorway,
      dripperStyle: dripperStyle ?? this.dripperStyle,
      material: material ?? this.material,
      colorValue: colorValue ?? this.colorValue,
      size: size ?? this.size,
      ribStyle: ribStyle ?? this.ribStyle,
      holeType: holeType ?? this.holeType,
      showerEnabled: showerEnabled ?? this.showerEnabled,
      showerStyle: showerStyle ?? this.showerStyle,
      showerHoleCount: (showerHoleCount ?? this.showerHoleCount).clamp(1, 40),
      showerHoleSizeMm: (showerHoleSizeMm ?? this.showerHoleSizeMm).clamp(0.6, 3.5),
      showerHeightMm: (showerHeightMm ?? this.showerHeightMm).clamp(15.0, 85.0),
      presetName: clearPresetName ? null : (presetName ?? this.presetName),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'isLampangEdition': isLampangEdition,
    'isClearGlassEdition': isClearGlassEdition,
    'lampangColorway': lampangColorway.id,
    'dripperStyle': dripperStyle.id,
    'material': material.id,
    'colorValue': colorValue,
    'size': size.id,
    'ribStyle': ribStyle.id,
    'holeType': holeType.id,
    'showerEnabled': showerEnabled,
    'showerStyle': showerStyle.id,
    'showerHoleCount': showerHoleCount,
    'showerHoleSizeMm': double.parse(showerHoleSizeMm.toStringAsFixed(1)),
    'showerHeightMm': showerHeightMm.roundToDouble(),
    if (presetName != null && presetName!.isNotEmpty)
      'presetName': sanitizeJournalText(presetName, maxLen: 48),
  };

  factory BrewGearConfig.fromJson(Map<String, Object?> json) {
    int readInt(String key, int fallback, int minV, int maxV) {
      final Object? v = json[key];
      if (v is num && v.isFinite) {
        return math.max(minV, math.min(maxV, v.round()));
      }
      return fallback;
    }

    double readDouble(String key, double fallback, double minV, double maxV) {
      final Object? v = json[key];
      if (v is num && v.isFinite) {
        return v.toDouble().clamp(minV, maxV);
      }
      return fallback;
    }

    final Object? rawColor = json['colorValue'];
    final int colorVal = rawColor is int
        ? (rawColor | 0xFF000000)
        : defaults.colorValue;
    final Object? rawName = json['presetName'];
    final String name = sanitizeJournalText(
      rawName is String ? rawName : null,
      maxLen: 48,
    );

    return BrewGearConfig(
      isLampangEdition: json['isLampangEdition'] == true,
      isClearGlassEdition: json['isClearGlassEdition'] == true,
      lampangColorway: LampangRoosterColorway.fromId(
        json['lampangColorway'] as String?,
      ),
      dripperStyle: DripperStyle.fromId(json['dripperStyle'] as String?),
      material: DripperMaterial.fromId(json['material'] as String?),
      colorValue: colorVal,
      size: DripperSize.fromId(json['size'] as String?),
      ribStyle: DripperRibStyle.fromId(json['ribStyle'] as String?),
      holeType: DripperHoleType.fromId(json['holeType'] as String?),
      showerEnabled: json['showerEnabled'] == true,
      showerStyle: ShowerStyle.fromId(json['showerStyle'] as String?),
      showerHoleCount: readInt('showerHoleCount', 18, 1, 40),
      showerHoleSizeMm: readDouble('showerHoleSizeMm', 1.4, 0.6, 3.5),
      showerHeightMm: readDouble('showerHeightMm', 42.0, 15.0, 85.0),
      presetName: name.isEmpty ? null : name,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BrewGearConfig &&
      other.isLampangEdition == isLampangEdition &&
      other.isClearGlassEdition == isClearGlassEdition &&
      other.lampangColorway == lampangColorway &&
      other.dripperStyle == dripperStyle &&
      other.material == material &&
      other.colorValue == colorValue &&
      other.size == size &&
      other.ribStyle == ribStyle &&
      other.holeType == holeType &&
      other.showerEnabled == showerEnabled &&
      other.showerStyle == showerStyle &&
      other.showerHoleCount == showerHoleCount &&
      (other.showerHoleSizeMm - showerHoleSizeMm).abs() < 0.001 &&
      (other.showerHeightMm - showerHeightMm).abs() < 0.001 &&
      other.presetName == presetName;

  @override
  int get hashCode => Object.hash(
    isLampangEdition,
    isClearGlassEdition,
    lampangColorway,
    dripperStyle,
    material,
    colorValue,
    size,
    ribStyle,
    holeType,
    showerEnabled,
    showerStyle,
    showerHoleCount,
    showerHoleSizeMm.round(),
    showerHeightMm.round(),
    presetName,
  );
}

/// User-saved custom dripper + shower preset ("ชุดของฉัน").
@immutable
class SavedGearPreset {
  const SavedGearPreset({
    required this.id,
    required this.name,
    required this.config,
    required this.createdAt,
  });

  final String id;
  final String name;
  final BrewGearConfig config;
  final String createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'name': sanitizeJournalText(name, maxLen: 48),
    'config': config.toJson(),
    'createdAt': createdAt,
  };

  factory SavedGearPreset.fromJson(Map<String, Object?> json) {
    final Object? rawCfg = json['config'];
    final BrewGearConfig cfg = rawCfg is Map
        ? BrewGearConfig.fromJson(<String, Object?>{
            for (final MapEntry<Object?, Object?> e in rawCfg.entries)
              if (e.key is String) e.key! as String: e.value,
          })
        : BrewGearConfig.defaults;
    return SavedGearPreset(
      id: json['id'] is String && (json['id'] as String).isNotEmpty
          ? json['id'] as String
          : 'preset_${DateTime.now().millisecondsSinceEpoch}',
      name: sanitizeJournalText(
        json['name'] is String ? json['name'] as String : 'ชุดของฉัน',
        maxLen: 48,
      ),
      config: cfg,
      createdAt: json['createdAt'] is String ? json['createdAt'] as String : '',
    );
  }
}
