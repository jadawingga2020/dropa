import 'package:dropa/gear/dripper_shower_models.dart';
import 'package:dropa/gear/dripper_shower_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('catalogs have 3 Lampang colorways, 10 drippers, and 10 showers', () {
    expect(LampangRoosterColorway.values.length, 3);
    expect(LampangRoosterColorway.blackGold.hasCups, isFalse);
    expect(LampangRoosterColorway.whiteSpeckled.hasCups, isFalse);
    expect(LampangRoosterColorway.creamGlossy.hasCups, isFalse);

    expect(DripperOption.values.length, 5);
    expect(ServerOption.values.length, 5);
    expect(DripperStyle.values.length, 10);
    expect(ShowerStyle.values.length, 10);
  });

  test('dripper and server mix freely across all 25 combinations', () {
    int count = 0;
    for (final DripperOption d in DripperOption.values) {
      for (final ServerOption s in ServerOption.values) {
        final BrewGearConfig cfg = BrewGearConfig.pair(dripper: d, server: s);
        expect(cfg.activeDripper, d);
        expect(cfg.activeServer, s);
        final BrewGearConfig restored = BrewGearConfig.fromJson(cfg.toJson());
        expect(restored.activeDripper, d);
        expect(restored.activeServer, s);
        expect(restored.studioSceneAsset, isNotEmpty);
        count++;
      }
    }
    expect(count, 25);

    // Changing only dripper keeps server unchanged; changing only server keeps dripper.
    final BrewGearConfig start = BrewGearConfig.lampang(
      LampangRoosterColorway.whiteSpeckled,
    );
    final BrewGearConfig withGlass = start.withServer(ServerOption.clearGlass);
    expect(withGlass.activeDripper, DripperOption.lampangWhite);
    expect(withGlass.activeServer, ServerOption.clearGlass);
    expect(withGlass.isMixedSet, isTrue);
    expect(withGlass.hasGlassServer, isTrue);
    expect(withGlass.shortSummary, contains('ขาวลายจุด'));
    expect(withGlass.shortSummary, contains('เหยือกแก้วใส'));

    final BrewGearConfig switchOnBlack = withGlass.withDripper(
      DripperOption.clearSwitch,
    ).withServer(ServerOption.lampangBlack);
    expect(switchOnBlack.activeDripper, DripperOption.clearSwitch);
    expect(switchOnBlack.activeServer, ServerOption.lampangBlack);
    expect(switchOnBlack.hasGlassServer, isFalse);

    // Legacy v11 JSON without dripperOption/serverOption migrates cleanly.
    final BrewGearConfig legacyClear = BrewGearConfig.fromJson(
      <String, Object?>{'isClearGlassEdition': true},
    );
    expect(legacyClear.activeDripper, DripperOption.clearSwitch);
    expect(legacyClear.activeServer, ServerOption.clearGlass);
    expect(legacyClear.isClearSwitchPair, isTrue);

    final BrewGearConfig legacyLampang = BrewGearConfig.fromJson(
      <String, Object?>{
        'isLampangEdition': true,
        'lampangColorway': 'lampang_black',
      },
    );
    expect(legacyLampang.activeDripper, DripperOption.lampangBlack);
    expect(legacyLampang.activeServer, ServerOption.lampangBlack);
    expect(legacyLampang.isMatchedLampangPair, isTrue);
  });

  test('simulated flow changes meaningfully with dripper and shower settings', () {
    final SimulatedFlowEstimate slow = const BrewGearConfig(
      dripperStyle: DripperStyle.coneNarrowDeep,
      ribStyle: DripperRibStyle.smooth,
      holeType: DripperHoleType.singleSmall,
      showerEnabled: true,
      showerStyle: ShowerStyle.singleCenter,
      showerHoleCount: 1,
      showerHoleSizeMm: 0.8,
    ).estimateSimulatedFlow();

    final SimulatedFlowEstimate fast = const BrewGearConfig(
      dripperStyle: DripperStyle.meshFastFlow,
      ribStyle: DripperRibStyle.wave,
      holeType: DripperHoleType.mesh,
      showerEnabled: true,
      showerStyle: ShowerStyle.denseSpray,
      showerHoleCount: 32,
      showerHoleSizeMm: 2.6,
    ).estimateSimulatedFlow();

    expect(slow.isSimulated, isTrue);
    expect(fast.isSimulated, isTrue);
    expect(fast.estimatedFlowMlPerSec, greaterThan(slow.estimatedFlowMlPerSec));
    expect(fast.coverageScore, greaterThan(slow.coverageScore));
  });

  test('JSON round-trip preserves values and clamps malformed inputs', () {
    final BrewGearConfig original = BrewGearConfig.lampang(
      LampangRoosterColorway.blackGold,
      showerEnabled: true,
      showerStyle: ShowerStyle.rotating,
      showerHoleCount: 6,
      showerHoleSizeMm: 1.8,
      showerHeightMm: 55,
    ).copyWith(presetName: 'ชุดกาไก่ดำยามเช้า');

    final BrewGearConfig restored = BrewGearConfig.fromJson(original.toJson());
    expect(restored, original);
    expect(restored.lampangColorway, LampangRoosterColorway.blackGold);
    expect(restored.detailSummary, contains('เหยือกเข้าชุด'));

    final BrewGearConfig clamped = BrewGearConfig.fromJson(<String, Object?>{
      'showerHoleCount': 999,
      'showerHoleSizeMm': 0.01,
      'showerHeightMm': 999,
      'presetName': 'bad\u0000name\u0007',
    });
    expect(clamped.showerHoleCount, 40);
    expect(clamped.showerHoleSizeMm, 0.6);
    expect(clamped.showerHeightMm, 85.0);
    expect(clamped.presetName, 'badname');
  });

  test('MemoryBrewGearStore saves active config and presets offline', () async {
    final MemoryBrewGearStore store = MemoryBrewGearStore();
    expect(await store.loadActive(), BrewGearConfig.defaults);

    final BrewGearConfig chosen = BrewGearConfig.lampang(
      LampangRoosterColorway.creamGlossy,
    );
    await store.saveActive(chosen);
    expect(await store.loadActive(), chosen);

    final SavedGearPreset preset = SavedGearPreset(
      id: 'p1',
      name: 'ชุดกาไก่ครีม',
      config: chosen,
      createdAt: '2026-12-30T18:45:00Z',
    );
    await store.savePresets(<SavedGearPreset>[preset]);
    final List<SavedGearPreset> loaded = await store.loadPresets();
    expect(loaded.length, 1);
    expect(loaded.first.name, 'ชุดกาไก่ครีม');
    expect(loaded.first.config, chosen);
  });
}
