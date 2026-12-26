import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dropa/ui_v3/brew_v3_background_store.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory docsDir;
  late DeviceBrewBackgroundStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    docsDir = await Directory.systemTemp.createTemp('dropa_bg_store_test');
    store = DeviceBrewBackgroundStore(documentsDirectory: () async => docsDir);
  });

  tearDown(() async {
    if (await docsDir.exists()) {
      await docsDir.delete(recursive: true);
    }
  });

  test('fresh install: nothing saved yet', () async {
    expect(await store.loadBackground(), isNull);
    expect(await store.loadLightOn(), isNull);
  });

  test('theme and custom colour selections persist via shared_preferences', () async {
    await store.saveBackground(const BrewBackgroundSelection.theme(4));
    expect(
      await store.loadBackground(),
      const BrewBackgroundSelection.theme(4),
    );

    await store.saveBackground(const BrewBackgroundSelection.theme(10));
    expect(
      await store.loadBackground(),
      const BrewBackgroundSelection.theme(10),
    );

    const BrewBackgroundSelection bright = BrewBackgroundSelection.custom(
      Color.fromARGB(255, 255, 255, 31),
    );
    await store.saveBackground(bright);
    expect(await store.loadBackground(), bright);

    const BrewBackgroundSelection dark = BrewBackgroundSelection.custom(
      Color(0xFF101010),
    );
    await store.saveBackground(dark);
    expect(await store.loadBackground(), dark);

    // Unknown stored theme ids fall back to theme 1 via the lookup helper.
    await store.saveBackground(const BrewBackgroundSelection.theme(99));
    final BrewBackgroundSelection? loaded = await store.loadBackground();
    expect(loaded, const BrewBackgroundSelection.theme(99));
    expect(loaded!.theme.id, 1);

    // Lamp state keeps using its own key.
    await store.saveLightOn(false);
    expect(await store.loadLightOn(), isFalse);
  });

  test('image selection persists while the file exists; switching away deletes the copy', () async {
    final File photo = File('${docsDir.path}${Platform.pathSeparator}photo.png');
    photo.writeAsBytesSync(<int>[1, 2, 3, 4]);
    final BrewBackgroundSelection image = BrewBackgroundSelection.image(
      photo.path,
    );

    await store.saveBackground(image);
    expect(await store.loadBackground(), image);

    // Switching to a theme removes the copied photo from disk.
    await store.saveBackground(const BrewBackgroundSelection.theme(1));
    expect(photo.existsSync(), isFalse);
    expect(
      await store.loadBackground(),
      BrewBackgroundSelection.studioBlack,
    );
  });

  test('missing copied photo falls back to the default theme', () async {
    // Point at a file that does not exist on disk.
    final String missingPath =
        '${docsDir.path}${Platform.pathSeparator}missing.png';
    await store.saveBackground(BrewBackgroundSelection.image(missingPath));

    final BrewBackgroundSelection? loaded = await store.loadBackground();
    expect(loaded, BrewBackgroundSelection.studioBlack);
    // The fallback is cleaned up so the next read is still the default theme,
    // and the stale file key is forgotten.
    expect(await store.loadBackground(), BrewBackgroundSelection.studioBlack);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(DeviceBrewBackgroundStore.backgroundFileKey), isNull);
    expect(prefs.getString(DeviceBrewBackgroundStore.modeKey), 'theme');
    expect(prefs.getInt(DeviceBrewBackgroundStore.themeKey), 1);
  });

  test('legacy photo-only preference migrates to an image selection', () async {
    final File legacy = File('${docsDir.path}${Platform.pathSeparator}legacy.jpg');
    legacy.writeAsBytesSync(<int>[9, 8, 7]);
    SharedPreferences.setMockInitialValues(<String, Object>{
      DeviceBrewBackgroundStore.backgroundFileKey: 'legacy.jpg',
    });

    expect(
      await store.loadBackground(),
      BrewBackgroundSelection.image(legacy.path),
    );
  });
}
