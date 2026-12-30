# DROPA release log

Builds are versioned and never overwrite earlier APKs.

| Build | App version | Version code | APK file | Notes |
| --- | --- | --- | --- | --- |
| **v6** | **1.3.1** | **6** | `D:\DROPA\Dropa-v6.apk` | **Current release — security hardening, update retry bug fix & search UX polish.** Enforced `https://` and GitHub host allowlist via `isTrustedUpdateUrl` in `lib/updates/app_update.dart` (used in `downloadApk` and `openUrl`) plus a `250 MB` (`maxApkBytes`) APK download cap. Hardened `installApk` in `android/app/src/main/kotlin/com/dropa/dropa/MainActivity.kt` to verify `canonicalFile` resides inside `cacheDir/updates`, `filesDir/updates`, or `externalCacheDir/updates` and ends with `.apk` before calling `FileProvider`. Added `android:allowBackup="false"` and `android:usesCleartextTraffic="false"` in `android/app/src/main/AndroidManifest.xml`. Added `_isSafeSingleFileName()` path-traversal guard in `lib/ui_v3/brew_v3_background_store.dart`. Fixed `lib/updates/update_dialog.dart` error-state retry ("ลองอีกครั้ง") to call `update.installDownloaded` when `update.downloadedPath != null` instead of re-downloading a verified APK. Added disposed `TextEditingController`s and clear (`X`) buttons to search fields in `lib/ui_v3/guided_logbook_page.dart` (plus "ล้างตัวกรอง" button on empty filter state) and `lib/ui_v3/brew_method_icons.dart`. Updated `test/updates/app_update_test.dart` with trusted GitHub URLs and host-allowlist tests. Bumped `pubspec.yaml` to `1.3.1+6`. `flutter analyze` clean, `flutter test --timeout 120s` 206 passed. Android release APK built (`56,005,457` bytes, SHA-256 `192D31C7D1AFB83255D10C8CF2D270C6B5A8924BE5868D82DAD5D61ECC61EA45`), signed with the **same** debug certificate as v4 & v5 (`270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d`) so v4/v5 users can update in-app seamlessly. |
| v5 | 1.3.0 | 5 | `D:\DROPA\Dropa-v5.apk` | Upgraded Coffee Journal, 16 vector brewer icons, 5-axis flavor radar chart, bean/equipment metadata & JPG share card export. Added `lib/journal/brew_journal_models.dart` (`BrewMethod` with 16 handcrafted vector icons, `BrewRoastLevel`, `FlavorProfile` 0–5, `BrewEquipment`, `BrewBeanInfo` with `฿/g` & per-cup cost, strict text/filename sanitizers), `lib/ui_v3/brew_method_icons.dart` (vector painter + searchable `BrewMethodPickerSheet`), `lib/ui_v3/flavor_radar_chart.dart` (pentagonal radar chart + interactive slider editor), `lib/journal/brew_card_exporter.dart` (isolate-encoded genuine JPEG via promoted `image: ^4.14.0`, path-traversal-safe filenames under `brew_cards/`, `SharePlus` `image/jpeg`), `lib/ui_v3/brew_share_card_page.dart` (3 card themes: studio dark / warm cream / clean white + section toggle filters), and `lib/ui_v3/brew_journal_editor_sheet.dart`. Extended `GuidedBrewEntry` & `GuidedSettings` with optional backward-compatible fields (rating 1–10, brewer method, equipment memory, bean card, flavor radar, step `atSec`/`tempC`, real Bluetooth brew conversion). Upgraded `GuidedLogbookPage` (unified search/filter, brewer icons, score badges, bean/equipment/radar cards, edit, share JPG), `GuidedFinishSheet` (1–10 rating, rich editor & share JPG), and real-scale summary dialog (`บันทึกกราฟและสมุดบันทึกแล้ว` + share JPG, non-blocking async journal append). Bumped `pubspec.yaml` to `1.3.0+5`. `flutter analyze` clean, `flutter test --timeout 120s` 205 passed. Android release APK built (`56,005,345` bytes, SHA-256 `4DD71532EA01C50555A8488B6495A1597678F94D926F227D52247144F44A8DE7`), signed with the **same** debug certificate as v4 (`270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d`) so v4 users can update in-app cleanly. |
| v4 | 1.2.1 | 4 | `D:\DROPA\Dropa-v4.apk` | Reduced BLE weight display latency & smoother Brew scene rendering. Updated `lib/ble/universal_ble_gateway.dart` to attach `characteristicValueStream` before enabling CCCD notifications (preventing early frame drops) and request Android `BleConnectionPriority.highPerformance` best-effort after subscribe (link-parameter hint only; still read-only on `FFB0/FFB2`, `F000FFC0` hard-blocked, no writes/tare). Deduplicated per-packet UI sync in `lib/ui_v3/brew_v3_screen.dart` (single path via `_handleRealEngineChanged()`, skipping repaints on unchanged/invalid frames) and tightened `_kVisualSmoothTauSeconds` from `0.032` to `0.022` (~66 ms to 95%). Split animated layers from text layout in `lib/ui_v3/brew_v3_painters.dart` (`GaugePaintMode.arc`/`text`, `DevicePaintMode.movingLiquid`/`display`), wrapped the Option C studio photo in a `RepaintBoundary` in `lib/ui_v3/brew_v3_view.dart`, and removed per-frame `MaskFilter.blur` passes in `lib/ui_v3/brew_studio_painter.dart` (layered strokes + single `TextPainter` with `TextStyle.shadows`). Added live packet arrival diagnostics (`packetsPerSecond`, `lastPacketIntervalMs`, `maxPacketIntervalMs`) in `lib/ble/ble_connect_controller.dart` and the developer section of `lib/ui_v3/ble_connect_page.dart`, with test coverage in `test/ble/ble_real_scale_test.dart`. Verified on real hardware (**Samsung Galaxy S24 Ultra `SM_S928B` + `MY_SCALE`**): `BTA_GATTC_NOTIF_EVT` arrives every `117–183 ms` (~7.5 packets/s) after the scale renegotiates `interval=48, latency=2`, `dumpsys gfxinfo` shows p50 `5 ms` / GPU p95 `9 ms`, and live testing passed. Bumped `pubspec.yaml` to `1.2.1+4`. `flutter analyze` clean, `flutter test --timeout 120s` 195 passed. Android release APK built (`54,889,865` bytes, SHA-256 `1DD3DB1A2387EB5B438BC9BE6713D4D3E8AFC215DD488B356A76411961F512A8`), signed with the new debug certificate SHA-256 `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (users upgrading from v1–v3 must uninstall once before installing v4). |
| v3 | 1.2.0 | 3 | `D:\DROPA\Dropa-v3.apk` | Time unit toggle (`วินาที` / `นาที:วิ`) in the custom profile editor. Added a compact segmented toggle (`ProfileTimeInputUnit`: `วินาที` / `นาที:วิ`) in `lib/ui_v3/custom_profile_editor_page.dart` inside the "ขั้นการริน" section that applies to both total time and every pour step simultaneously. Seconds mode now displays live `mm:ss` conversion hints for values ≥ 60 s (e.g. `เวลารวม (วินาที) (02:40)`, `เวลา (วิ) (01:30)`); `นาที:วิ` mode splits input into side-by-side numeric `[ นาที ] : [ วินาที ]` fields with live seconds hints (e.g. `(90 วิ)`) and validates seconds `0–59`. Switching units converts values losslessly in both directions, `+ เพิ่มขั้น` adds 30 s in the active unit, and the chosen unit is persisted in `SharedPreferences` (`dropa_profile_time_unit_v1`). Stored `DripRecipe` fields (`atSec`, `totalSec`) remain integer seconds so the BLE scale, timer, voice coach and brew history are untouched. Added `test/ui_v3/custom_profile_editor_test.dart` (writes local-only captures to `build/profile_editor_preview/`). Bumped `pubspec.yaml` to `1.2.0+3`. Android release APK built (`54,889,865` bytes, SHA-256 `38F090DB8DA5894089749C078634655549E6A453F0DAE528F0060E2B724BEB32`), signed with the previous debug certificate `CN=Android Debug`. |
| v2 | 1.1.0 | 2 | `D:\DROPA\Dropa-v2.apk` | Photorealistic Option C studio brew scene. The default Studio Black background now renders the bundled 864×1080 studio photograph `assets/images/brew_studio_option_c.jpg` (110,456 bytes) with Flutter-painted overlays calibrated to the same 360×450 scene: backlit amber coffee with ripples clipped to the glass server, flow-rate-driven stream/droplets from the V60 spout, 100/200/300 g markings, green dashed target line, and a smoked-glass OLED scale panel showing live time + weight (`lib/ui_v3/brew_studio_painter.dart`, `StudioOverlayPainter`). Added the compact top-right **สมจริง / ดั้งเดิม** pill (`brew-scene-style-toggle`) to switch between the photo scene and the classic vector scene, persisted via `BrewSceneStyleStore` / `SharedPreferencesBrewSceneStyleStore` (`brew_v3_studio_style`); other themes, gallery photos and custom colours automatically use the classic scene. Tapping the lamp dims the photo when off; `BackgroundLightPainter`, `LampPainter`, `GaugePainter`, `DevicePainter`, `BrewV3Scene` and `BrewV3View` gained `studioPhoto` / `useStudioPhoto` paths, and the voice toggle became more compact (tap height 40). Bumped `pubspec.yaml` to `1.1.0+2` and registered the image asset. Fixed one `unnecessary_const` lint in the new painter; sanitized the render preview test to write under ignored `build/studio_preview`, added to the suite (193 tests total). Updated regenerated UI screenshots (`docs/ui_v3/progress/`) and docs. `flutter analyze` clean, `flutter test --timeout 120s` 193 passed. Android release APK built (54,775,173 bytes, SHA-256 `5C4C7DDFF1EE92DAA97878D6CFA37699B30E24904A0A170E42914F4D9949DB04`); `aapt2`: package `com.dropa.dropa`, versionName `1.1.0`, versionCode `2`, label `DROPA`, minSdk 24, targetSdk 36, compileSdk 37; `apksigner`: same debug certificate `CN=Android Debug`. iOS not built locally (Windows); build from this commit via Codemagic/macOS and install with Sideloadly/TestFlight. |
| v1 | 1.0.0 | 1 | `D:\DROPA\Dropa-v1.apk` | First public release on GitHub (`jadawingga2020/dropa`). Single-screen drip companion with three scale modes (Bluetooth scale / plain scale / no scale approximate spoons & pitcher marks) selected on first launch and switchable from the top-left mode pill sheet; one Brew screen with water-level gauge, target/weight readout, active recipe plan panel, weight/flow or plan chart, Start/Stop, Reset, โปรไฟล์ดริป and Thai voice toggle controls; 6 curated World Brewers Cup recipes (`assets/recipes/dropa_recipes.json`) with sources and timing-estimated badges (`medina2023`, `winton2021`), automatic dose scaling 8–40 g, and a custom profile editor ("โปรไฟล์ของฉัน"); real BLE scale pipeline reading only `FFB0/FFB2` (firmware-update service `F000FFC0` hard-blocked, no automatic reads, no write/tare commands), auto-reconnect with 1/2/4/8 s backoff, link log, radar-style connect page with developer section and JSON export; `RealBrewEngine` (3 s countdown → Tare check at ±0.5 g → pour detection ≥ +1 g → timed steps → auto completion, wall-clock timer keeps running through disconnects without fabricating weight) with summary + history; ten background themes + gallery photo + custom colour (long-press background), tappable lamp; Thai TTS voice coach with persisted mute toggle; on-device logbook with delete and brew-again; Demo Mode; wakelock; **in-app updates** via GitHub Releases (silent hourly-cached startup check + manual "อัปเดตแอป" entry, Android download + SHA-256 verification + `MethodChannel`/`FileProvider` installer flow, iOS opens the release page). Bumped `pubspec.yaml` to `1.0.0+1`. Added `http`, `crypto`, `package_info_plus`, `url_launcher`; Android: `MainActivity.kt` updater channel, `android/app/src/main/res/xml/file_paths.xml`, manifest `INTERNET` + `REQUEST_INSTALL_PACKAGES` + FileProvider, `androidx.core:core-ktx:1.19.1`, `compileSdk = 37`. `flutter analyze` clean, `flutter test --timeout 120s` 192 passing. Android release APK built (54,516,687 bytes). |

## SHA-256

- v6 (`Dropa-v6.apk`): `192D31C7D1AFB83255D10C8CF2D270C6B5A8924BE5868D82DAD5D61ECC61EA45` (`56,005,457` bytes)
- v5 (`Dropa-v5.apk`): `4DD71532EA01C50555A8488B6495A1597678F94D926F227D52247144F44A8DE7` (`56,005,345` bytes)
- v4 (`Dropa-v4.apk`): `1DD3DB1A2387EB5B438BC9BE6713D4D3E8AFC215DD488B356A76411961F512A8` (`54,889,865` bytes)
- v3 (`Dropa-v3.apk`): `38F090DB8DA5894089749C078634655549E6A453F0DAE528F0060E2B724BEB32` (`54,889,865` bytes)
- v2 (`Dropa-v2.apk`): `5C4C7DDFF1EE92DAA97878D6CFA37699B30E24904A0A170E42914F4D9949DB04` (`54,775,173` bytes)
- v1 (`Dropa-v1.apk`): `1E7B225A1E6469396FA97E36FFB37C6513CF37CFD6C3FF9EC7B4AD571E3E9580` (`54,516,687` bytes)

## Signing

- **v4 and future builds** are signed with the new debug signing config from this
  Windows installation (`C:\Users\jadaw\.android\debug.keystore`): certificate
  `CN=Android Debug`, SHA-256
  `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d`.
  **Back up this keystore** so v5+ can always update over v4 via the in-app
  updater.
- v1, v2 and v3 APKs were signed with the previous debug certificate SHA-256
  `674c0603db079234231c88a410b01a6d0919589ca5e0d7b9d50ee268d6ddd2a0` (lost
  during Windows reinstall). Users on v1–v3 must uninstall once before
  installing v4.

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
- Current app version for IPA builds from `main`: `1.3.1+6` (read by Xcode from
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
