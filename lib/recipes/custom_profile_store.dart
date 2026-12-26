import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'drip_recipe.dart';

/// Persistence boundary for user-created drip profiles ("โปรไฟล์ของฉัน").
abstract class CustomProfileStore {
  Future<List<DripRecipe>> loadProfiles();
  Future<void> saveProfiles(List<DripRecipe> profiles);
}

/// On-device store backed by `shared_preferences`.
class SharedPreferencesCustomProfileStore implements CustomProfileStore {
  const SharedPreferencesCustomProfileStore();

  static const String storageKey = 'dropa_custom_profiles_v1';

  @override
  Future<List<DripRecipe>> loadProfiles() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) {
        return <DripRecipe>[];
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <DripRecipe>[];
      }
      final List<DripRecipe> out = <DripRecipe>[];
      for (final Object? item in decoded) {
        if (item is Map) {
          final Map<String, Object?> map = <String, Object?>{
            for (final MapEntry<Object?, Object?> e in item.entries)
              if (e.key is String) e.key! as String: e.value,
          };
          final DripRecipe recipe = DripRecipe.fromJson(map);
          if (validateCustomRecipe(recipe) == null) {
            out.add(recipe);
          }
        }
      }
      return out;
    } catch (_) {
      return <DripRecipe>[];
    }
  }

  @override
  Future<void> saveProfiles(List<DripRecipe> profiles) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(<Map<String, Object?>>[
      for (final DripRecipe p in profiles) p.toJson(),
    ]);
    await prefs.setString(storageKey, encoded);
  }
}

/// Validates a custom profile draft and returns a Thai error message when
/// invalid, or `null` when valid.
///
/// Checks:
///  * name, temperature and grind are non-empty;
///  * dose, total water and total time are positive;
///  * at least 1 pour step; first step starts at `00:00`;
///  * step times strictly increase and stay below `totalSec`;
///  * cumulative targets strictly increase (except when staying level for a
///    pause step is explicitly avoided — must be strictly > previous? The spec
///    states "ตรวจว่าเวลาและเป้าเพิ่มขึ้นตามลำดับ" so targets must increase)
///    and stay `<= waterG`; last step reaches `waterG`.
String? validateCustomRecipe(DripRecipe recipe) {
  if (recipe.brewerName.trim().isEmpty) {
    return 'กรุณาใส่ชื่อโปรไฟล์';
  }
  if (!recipe.doseG.isFinite || recipe.doseG <= 0) {
    return 'ปริมาณผงกาแฟ (dose) ต้องมากกว่า 0 g';
  }
  if (!recipe.waterG.isFinite || recipe.waterG <= 0) {
    return 'ปริมาณน้ำรวมต้องมากกว่า 0 g';
  }
  if (recipe.tempC.trim().isEmpty) {
    return 'กรุณาใส่อุณหภูมิน้ำ';
  }
  if (recipe.grind.trim().isEmpty) {
    return 'กรุณาใส่เบอร์บด';
  }
  if (recipe.totalSec <= 0) {
    return 'เวลารวมต้องมากกว่า 0 วินาที';
  }
  if (recipe.steps.isEmpty) {
    return 'ต้องมีขั้นการรินอย่างน้อย 1 ขั้น';
  }
  int prevAt = -1;
  double prevTarget = 0;
  for (int i = 0; i < recipe.steps.length; i++) {
    final DripRecipeStep step = recipe.steps[i];
    final int n = i + 1;
    if (i == 0 && step.atSec != 0) {
      return 'ขั้นที่ 1 ต้องเริ่มที่ 0 วินาที';
    }
    if (step.atSec <= prevAt) {
      return 'เวลาของขั้นที่ $n ต้องมากกว่าขั้นก่อนหน้า';
    }
    if (step.atSec >= recipe.totalSec) {
      return 'เวลาของขั้นที่ $n ต้องน้อยกว่าเวลารวม (${recipe.totalSec} วิ)';
    }
    if (!step.pourToG.isFinite || step.pourToG <= 0) {
      return 'เป้าสะสมของขั้นที่ $n ต้องมากกว่า 0 g';
    }
    if (i > 0 && step.pourToG < prevTarget - 1e-6) {
      return 'เป้าสะสมของขั้นที่ $n ต้องไม่น้อยกว่าขั้นก่อนหน้า';
    }
    if (step.pourToG > recipe.waterG + 1e-6) {
      return 'เป้าสะสมของขั้นที่ $n เกินปริมาณน้ำรวม';
    }
    if (step.action.trim().isEmpty) {
      return 'กรุณาใส่ข้อความแนะนำของขั้นที่ $n';
    }
    prevAt = step.atSec;
    prevTarget = step.pourToG;
  }
  if ((recipe.steps.last.pourToG - recipe.waterG).abs() > 0.05) {
    return 'เป้าสะสมของขั้นสุดท้ายต้องเท่ากับน้ำรวม (${formatDripGrams(recipe.waterG)} g)';
  }
  return null;
}

/// Generates a unique ID for a new custom profile.
String newCustomProfileId(DateTime now) =>
    'custom_${now.microsecondsSinceEpoch}';
