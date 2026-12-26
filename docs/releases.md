# DROPA release log

Builds are versioned and never overwrite earlier APKs.

| Build | App version | Version code | APK file | Notes |
| --- | --- | --- | --- | --- |
| v1 | 1.0.0 | 1 | `D:\DROPA\Dropa-v1.apk` | First public release on GitHub (`jadawingga2020/dropa`). Single-screen drip companion with three scale modes (Bluetooth scale / plain scale / no scale approximate spoons & pitcher marks) selected on first launch and switchable from the top-left mode pill sheet; one Brew screen with water-level gauge, target/weight readout, active recipe plan panel, weight/flow or plan chart, Start/Stop, Reset, โปรไฟล์ดริป and Thai voice toggle controls; 6 curated World Brewers Cup recipes (`assets/recipes/dropa_recipes.json`) with sources and timing-estimated badges (`medina2023`, `winton2021`), automatic dose scaling 8–40 g, and a custom profile editor ("โปรไฟล์ของฉัน"); real BLE scale pipeline reading only `FFB0/FFB2` (firmware-update service `F000FFC0` hard-blocked, no automatic reads, no write/tare commands), auto-reconnect with 1/2/4/8 s backoff, link log, radar-style connect page with developer section and JSON export; `RealBrewEngine` (3 s countdown → Tare check at ±0.5 g → pour detection ≥ +1 g → timed steps → auto completion, wall-clock timer keeps running through disconnects without fabricating weight) with summary + history; ten background themes + gallery photo + custom colour (long-press background), tappable lamp; Thai TTS voice coach with persisted mute toggle; on-device logbook with delete and brew-again; Demo Mode; wakelock; **in-app updates** via GitHub Releases (silent hourly-cached startup check + manual "อัปเดตแอป" entry, Android download + SHA-256 verification + `MethodChannel`/`FileProvider` installer flow, iOS opens the release page). Bumped `pubspec.yaml` to `1.0.0+1`. Added `http`, `crypto`, `package_info_plus`, `url_launcher`; Android: `MainActivity.kt` updater channel, `android/app/src/main/res/xml/file_paths.xml`, manifest `INTERNET` + `REQUEST_INSTALL_PACKAGES` + FileProvider, `androidx.core:core-ktx:1.19.1`, `compileSdk = 37`. `flutter analyze` clean, `flutter test --timeout 120s` 192 passing (167 existing + 25 update tests). Android release APK built (54,516,687 bytes). iOS not built locally (Windows); rebuild `ios-unsigned` on Codemagic from this commit and install with Sideloadly. |

## SHA-256

- v1 (`Dropa-v1.apk`): `1E7B225A1E6469396FA97E36FFB37C6513CF37CFD6C3FF9EC7B4AD571E3E9580` (`54,516,687` bytes)

## Signing

- v1 (`Dropa-v1.apk`) is signed with the debug signing config from
  `android/app/build.gradle.kts`: certificate `CN=Android Debug`,
  SHA-256 `674c0603db079234231c88a410b01a6d0919589ca5e0d7b9d50ee268d6ddd2a0`.
- Every future APK must be signed with this same keystore so it installs over
  v1 via the in-app updater (otherwise users must uninstall/reinstall).

## Naming for the next builds

- v1 is the first public release (`1.0.0+1`), published on GitHub Releases as
  tag `v1` with asset `Dropa-v1.apk` (published, not draft/pre-release) and the
  in-app updater already included.
- v2: bump `version` in `pubspec.yaml` to e.g. `1.1.0+2` (always increase the
  build number after `+`), run `flutter analyze`, `flutter test`,
  `flutter build apk --release` from the repository root, copy
  `build/app/outputs/flutter-apk/app-release.apk` to `D:\DROPA\Dropa-v2.apk`,
  compute SHA-256, and publish a GitHub Release tagged `v2` with asset
  `Dropa-v2.apk` (e.g. `gh release create v2 Dropa-v2.apk --title "DROPA v2 — 1.1.0" --notes "..."`).
- Keep every previous APK in place. Do not overwrite `Dropa-v1.apk` or later
  `Dropa-vN.apk` files.
- Update this file, `README.md` (download table, version history, SHA-256) and
  `PROJECT_AUDIT.md` for each build.

## iOS (IPA)

- iOS builds need macOS + Xcode; this workstation is Windows, so
  `flutter build ipa` cannot run here and no IPA was produced locally for v1.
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

- `docs/ui_v3/progress/theme_01_studio_black.png` … `theme_10_sakura.png` — 10 background themes
- `docs/ui_v3/progress/extra_theme_sheet.png`, `extra_theme_custom_color.png` — background sheet and custom colour editor
- `docs/ui_v3/progress/recipe_01_list.png` … `recipe_08_brewing_kasuya_light.png` — drip profile list/detail/active recipe plan
- `docs/ui_v3/progress/connect_01_scan.png` … `connect_13_bluetooth_off.png` — Bluetooth connect page states
- `docs/ui_v3/progress/extra_real_connected.png`, `extra_real_offline.png`, `extra_chart_demo.png`, `extra_chart_selected.png` — real-scale HUD/chart previews
- `docs/ui_v3/progress/guided_01_brew_entry.png` … `guided_12_logbook_detail.png` — guided/no-scale component renders (approximate targets, finish sheet, logbook)
- `docs/ui_v3/progress/step1_background_light.png` … `step4_background_image.png` — staged UI v3 milestones
