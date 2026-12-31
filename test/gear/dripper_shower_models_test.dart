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

  test('strict matched pairing enforces authentic real-studio sets', () {
    for (final DripperOption d in DripperOption.values) {
      final ServerOption expected = BrewGearConfig.matchedServerFor(d);
      final BrewGearConfig cfg = BrewGearConfig.pair(dripper: d);
      expect(cfg.activeDripper, d);
      expect(cfg.activeServer, expected);
      expect(cfg.isMixedSet, isFalse);
      expect(cfg.studioSceneAsset, isNotEmpty);

      final BrewGearConfig restored = BrewGearConfig.fromJson(cfg.toJson());
      expect(restored.activeDripper, d);
      expect(restored.activeServer, expected);
    }

    // Attempted cross-mixes automatically snap to each dripper's matching carafe.
    final BrewGearConfig lampangWhite = BrewGearConfig.lampang(
      LampangRoosterColorway.whiteSpeckled,
    );
    expect(
      lampangWhite.withServer(ServerOption.clearGlass).activeDripper,
      DripperOption.clearSwitch,
    );
    expect(
      lampangWhite.withServer(ServerOption.clearGlass).activeServer,
      ServerOption.clearGlass,
    );
    expect(
      BrewGearConfig.pair(
        dripper: DripperOption.clearSwitch,
        server: ServerOption.lampangBlack,
      ).activeServer,
      ServerOption.clearGlass,
    );
    expect(
      BrewGearConfig.pair(
        dripper: DripperOption.lampangBlack,
        server: ServerOption.clearGlass,
      ).activeServer,
      ServerOption.lampangBlack,
    );

    // Legacy mixed v12/v13 JSON auto-normalizes cleanly to its dripper's set.
    final BrewGearConfig legacyMixed = BrewGearConfig.fromJson(
      <String, Object?>{
        'dripperOption': 'lampang_white',
        'serverOption': 'clear_glass',
      },
    );
    expect(legacyMixed.activeDripper, DripperOption.lampangWhite);
    expect(legacyMixed.activeServer, ServerOption.lampangWhite);
    expect(legacyMixed.isMatchedLampangPair, isTrue);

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
