# DROPA release log

Builds are versioned and never overwrite earlier APKs.

| Build | App version | Version code | APK file | Notes |
| --- | --- | --- | --- | --- |
| **v3** | **1.2.0** | **3** | `D:\DROPA\Dropa-v3.apk` | **Current release — time unit toggle (`วินาที` / `นาที:วิ`) in the custom profile editor.** Added a compact segmented toggle (`ProfileTimeInputUnit`: `วินาที` / `นาที:วิ`) in `lib/ui_v3/custom_profile_editor_page.dart` inside the "ขั้นการริน" section that applies to both total time and every pour step simultaneously. Seconds mode now displays live `mm:ss` conversion hints for values ≥ 60 s (e.g. `เวลารวม (วินาที) (02:40)`, `เวลา (วิ) (01:30)`); `นาที:วิ` mode splits input into side-by-side numeric `[ นาที ] : [ วินาที ]` fields with live seconds hints (e.g. `(90 วิ)`) and validates seconds `0–59`. Switching units converts values losslessly in both directions, `+ เพิ่มขั้น` adds 30 s in the active unit, and the chosen unit is persisted in `SharedPreferences` (`dropa_profile_time_unit_v1`). Stored `DripRecipe` fields (`atSec`, `totalSec`) remain integer seconds so the BLE scale, timer, voice coach and brew history are untouched. Added `test/ui_v3/custom_profile_editor_test.dart` (writes local-only captures to `build/profile_editor_preview/`). Bumped `pubspec.yaml` to `1.2.0+3`. Android release APK built (`54,889,865` bytes, SHA-256 `38F090DB8DA5894089749C078634655549E6A453F0DAE528F0060E2B724BEB32`), signed with the same debug certificate `CN=Android Debug`. |
| v2 | 1.1.0 | 2 | `D:\DROPA\Dropa-v2.apk` | Photorealistic Option C studio brew scene. The default Studio Black background now renders the bundled 864×1080 studio photograph `assets/images/brew_studio_option_c.jpg` (110,456 bytes) with Flutter-painted overlays calibrated to the same 360×450 scene: backlit amber coffee with ripples clipped to the glass server, flow-rate-driven stream/droplets from the V60 spout, 100/200/300 g markings, green dashed target line, and a smoked-glass OLED scale panel showing live time + weight (`lib/ui_v3/brew_studio_painter.dart`, `StudioOverlayPainter`). Added the compact top-right **สมจริง / ดั้งเดิม** pill (`brew-scene-style-toggle`) to switch between the photo scene and the classic vector scene, persisted via `BrewSceneStyleStore` / `SharedPreferencesBrewSceneStyleStore` (`brew_v3_studio_style`); other themes, gallery photos and custom colours automatically use the classic scene. Tapping the lamp dims the photo when off; `BackgroundLightPainter`, `LampPainter`, `GaugePainter`, `DevicePainter`, `BrewV3Scene` and `BrewV3View` gained `studioPhoto` / `useStudioPhoto` paths, and the voice toggle became more compact (tap height 40). Bumped `pubspec.yaml` to `1.1.0+2` and registered the image asset. Fixed one `unnecessary_const` lint in the new painter; sanitized the render preview test to write under ignored `build/studio_preview`, added to the suite (193 tests total). Updated regenerated UI screenshots (`docs/ui_v3/progress/`) and docs. `flutter analyze` clean, `flutter test --timeout 120s` 193 passed. Android release APK built (54,775,173 bytes, SHA-256 `5C4C7DDFF1EE92DAA97878D6CFA37699B30E24904A0A170E42914F4D9949DB04`); `aapt2`: package `com.dropa.dropa`, versionName `1.1.0`, versionCode `2`, label `DROPA`, minSdk 24, targetSdk 36, compileSdk 37; `apksigner`: same debug certificate `CN=Android Debug`. iOS not built locally (Windows); build from this commit via Codemagic/macOS and install with Sideloadly/TestFlight. |
| v1 | 1.0.0 | 1 | `D:\DROPA\Dropa-v1.apk` | First public release on GitHub (`jadawingga2020/dropa`). Single-screen drip companion with three scale modes (Bluetooth scale / plain scale / no scale approximate spoons & pitcher marks) selected on first launch and switchable from the top-left mode pill sheet; one Brew screen with water-level gauge, target/weight readout, active recipe plan panel, weight/flow or plan chart, Start/Stop, Reset, โปรไฟล์ดริป and Thai voice toggle controls; 6 curated World Brewers Cup recipes (`assets/recipes/dropa_recipes.json`) with sources and timing-estimated badges (`medina2023`, `winton2021`), automatic dose scaling 8–40 g, and a custom profile editor ("โปรไฟล์ของฉัน"); real BLE scale pipeline reading only `FFB0/FFB2` (firmware-update service `F000FFC0` hard-blocked, no automatic reads, no write/tare commands), auto-reconnect with 1/2/4/8 s backoff, link log, radar-style connect page with developer section and JSON export; `RealBrewEngine` (3 s countdown → Tare check at ±0.5 g → pour detection ≥ +1 g → timed steps → auto completion, wall-clock timer keeps running through disconnects without fabricating weight) with summary + history; ten background themes + gallery photo + custom colour (long-press background), tappable lamp; Thai TTS voice coach with persisted mute toggle; on-device logbook with delete and brew-again; Demo Mode; wakelock; **in-app updates** via GitHub Releases (silent hourly-cached startup check + manual "อัปเดตแอป" entry, Android download + SHA-256 verification + `MethodChannel`/`FileProvider` installer flow, iOS opens the release page). Bumped `pubspec.yaml` to `1.0.0+1`. Added `http`, `crypto`, `package_info_plus`, `url_launcher`; Android: `MainActivity.kt` updater channel, `android/app/src/main/res/xml/file_paths.xml`, manifest `INTERNET` + `REQUEST_INSTALL_PACKAGES` + FileProvider, `androidx.core:core-ktx:1.19.1`, `compileSdk = 37`. `flutter analyze` clean, `flutter test --timeout 120s` 192 passing. Android release APK built (54,516,687 bytes). |

## SHA-256

- v3 (`Dropa-v3.apk`): `38F090DB8DA5894089749C078634655549E6A453F0DAE528F0060E2B724BEB32` (`54,889,865` bytes)
- v2 (`Dropa-v2.apk`): `5C4C7DDFF1EE92DAA97878D6CFA37699B30E24904A0A170E42914F4D9949DB04` (`54,775,173` bytes)
- v1 (`Dropa-v1.apk`): `1E7B225A1E6469396FA97E36FFB37C6513CF37CFD6C3FF9EC7B4AD571E3E9580` (`54,516,687` bytes)

## Signing

- v1 and v2 APKs are signed with the debug signing config from
  `android/app/build.gradle.kts`: certificate `CN=Android Debug`,
  SHA-256 `674c0603db079234231c88a410b01a6d0919589ca5e0d7b9d50ee268d6ddd2a0`.
- Every future APK must be signed with this same keystore so it installs over
  v1/v2 via the in-app updater (otherwise users must uninstall/reinstall).

## Naming for the next builds

- v2 is published on GitHub Releases as tag `v2` with asset `Dropa-v2.apk`
  (published, not draft/pre-release); `v1` and its `Dropa-v1.apk` asset remain
  unchanged.
- v3: bump `version` in `pubspec.yaml` to e.g. `1.2.0+3` (always increase the
  build number after `+`), run `flutter analyze`, `flutter test --timeout 120s`,
  `flutter build apk --release` from the repository root, copy
  `build/app/outputs/flutter-apk/app-release.apk` to `D:\DROPA\Dropa-v3.apk`,
  compute SHA-256, and publish a GitHub Release tagged `v3` with asset
  `Dropa-v3.apk` (e.g. `gh release create v3 Dropa-v3.apk --title "DROPA v3 — 1.2.0" --notes-file ... --latest`).
- Keep every previous APK in place. Do not overwrite `Dropa-v1.apk`,
  `Dropa-v2.apk` or later files.
- Update this file, `README.md` (download table, version history, SHA-256),
  `docs/updates.md` examples, `docs/ios-build.md` version note and
  `PROJECT_AUDIT.md` for each build.

## iOS (IPA)

- iOS builds need macOS + Xcode; this workstation is Windows, so
  `flutter build ipa` cannot run here and no IPA was produced locally for v1
  or v2.
- Current app version for IPA builds from `main`: `1.2.0+3` (read by Xcode from
  `pubspec.yaml` via `$(FLUTTER_BUILD_NAME)` / `$(FLUTTER_BUILD_NUMBER)`).
- The iOS project is at the repository root (`ios/`, bundle identifier
  `com.dropa.dropa`, deployment target 15.0) and uses Flutter's Swift Package
  Manager integration (no `Podfile` checked in).
- `codemagic.yaml` at the repository root defines `ios-unsigned` (no Apple
  credentials; exports `build/ios/ipa/Dropa-unsigned.ipa`) and `ios-release`
  (App Store signing with `bundle_identifier: com.dropa.dropa`). See
  `docs/ios-build.md`.
- After building an IPA on Codemagic/macOS, record its SHA-256 here before
  sharing it.

## Preview images

- `docs/ui_v3/progress/theme_01_studio_black.png` … `theme_10_sakura.png` — 10 background themes (Studio Black and the recipe/extra renders that use it now show the v2 photorealistic Option C studio scene)
- `docs/ui_v3/progress/extra_theme_sheet.png`, `extra_theme_custom_color.png` — background sheet and custom colour editor
- `docs/ui_v3/progress/recipe_01_list.png` … `recipe_08_brewing_kasuya_light.png` — drip profile list/detail/active recipe plan
- `docs/ui_v3/progress/connect_01_scan.png` … `connect_13_bluetooth_off.png` — Bluetooth connect page states
- `docs/ui_v3/progress/extra_real_connected.png`, `extra_real_offline.png`, `extra_chart_demo.png`, `extra_chart_selected.png` — real-scale HUD/chart previews
- `docs/ui_v3/progress/guided_01_brew_entry.png` … `guided_12_logbook_detail.png` — guided/no-scale component renders (approximate targets, finish sheet, logbook)
- `docs/ui_v3/progress/step1_background_light.png` … `step4_background_image.png` — staged UI v3 milestones
- `test/ui_v3/render_studio_preview_test.dart` writes local-only studio preview captures to `build/studio_preview/` (ignored, not published)
