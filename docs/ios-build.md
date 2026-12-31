# Building the iOS app (IPA)

Flutter cannot compile an iOS app on Windows: `flutter build ipa` needs macOS,
Xcode and the iOS toolchain. The iOS project at the repository root (`ios/`) is
already set up for release builds:

- Bundle Identifier: `com.dropa.dropa`
- Test Target Bundle ID: `com.dropa.dropa.RunnerTests`
- Display Name: `DROPA`
- App Version / Build Number: read from `pubspec.yaml` at the repository root
  (current `main` / v14: `1.6.2+14`; tag `v13`: `1.6.1+13`; tag `v12`: `1.6.0+12`; tag `v11`: `1.5.1+11`; tag `v10`: `1.5.0+10`; tag `v9`: `1.4.2+9`; tag `v8`: `1.4.1+8`; tag `v7`: `1.4.0+7`; tag `v6`: `1.3.1+6`; tag `v5`: `1.3.0+5`; tag `v4`: `1.2.1+4`; tag `v3`: `1.2.0+3`; tag `v2`: `1.1.0+2`; tag `v1`: `1.0.0+1`) via
  `$(FLUTTER_BUILD_NAME)` / `$(FLUTTER_BUILD_NUMBER)`
- iOS Deployment Target: `15.0`
- Flutter / Dart tested on: Flutter `3.50.3` (stable) / Dart `3.14.3`
- Permissions in `Info.plist`: `NSBluetoothAlwaysUsageDescription`,
  `NSBluetoothPeripheralUsageDescription`, `NSPhotoLibraryUsageDescription`
  (photo picked from the library is used as the Brew screen background)
- Project layout: single Flutter project at the repository root (no `app/`
  folder); the Xcode project uses Flutter's **Swift Package Manager**
  integration (`FlutterGeneratedPluginSwiftPackage`) and there is **no
  committed `Podfile`** — run `pod install` only if you later add a Podfile
- In-app updates on iOS: the update dialog opens the GitHub release page
  (`url_launcher`); no native iOS code changes are needed for updates

## Option A — Mac with Xcode (signed IPA)

1. Install Flutter, Xcode (with an iOS SDK) and Xcode command line tools.
2. From the repository root:

   ```bash
   flutter pub get
   flutter analyze
   flutter test
   open ios/Runner.xcworkspace
   ```

3. In Xcode select the **Runner** target → **Signing & Capabilities** and pick
   your Apple Developer team.
4. Build the IPA (archive from Xcode, or):

   ```bash
   flutter build ipa --release
   ```

   The signed IPA is written to `build/ios/ipa/`. Copy it to e.g.
   `D:\DROPA\Dropa-v2.ipa` (or a Mac/CI artifact store) — for the current v2
   build the IPA should report version `1.1.0` (build `2`) — and record its
   SHA-256 in `docs/releases.md`.

## Option B — Codemagic Cloud CI/CD (no Mac needed)

1. Push this repository to GitHub (`jadawingga2020/dropa`).
2. In Codemagic choose **Add application** and connect the repository.
   Codemagic reads `codemagic.yaml` from the repository root.
3. Workflows configured in `codemagic.yaml`:
   - **`ios-unsigned`** — runs `flutter pub get` (plus `pod install` only if
     `ios/Podfile` exists), `flutter analyze`, `flutter test`, builds
     `flutter build ios --release --no-codesign`, saves
     `build-ios-unsigned.log` and packages `Payload/Runner.app` into
     `build/ios/ipa/Dropa-unsigned.ipa`. Does not require Apple credentials.
   - **`ios-release`** — runs the same checks, applies code signing via
     `xcode-project use-profiles` (which writes
     `/Users/builder/export_options.plist`), builds
     `flutter build ipa --release --export-options-plist=/Users/builder/export_options.plist`
     (Flutter does not allow `--export-method` together with
     `--export-options-plist`), saves `build-ios-release.log` and exports the
     signed `.ipa` for TestFlight / App Store.

### Credentials required for `ios-release` (TestFlight)

Configure these securely in the **Codemagic UI** (never commit them to Git or
paste them into source code):

1. Active **Apple Developer Program** membership
2. **App Store Connect API Key** (Issuer ID, Key ID, `.p8` file) connected under
   Codemagic *Teams → Integrations*
3. **App Store Connect App record** matching bundle ID `com.dropa.dropa`
4. **Apple Distribution Certificate** (`.p12` + password) or automatic signing
   via App Store Connect API Key
5. **App Store Provisioning Profile** for `com.dropa.dropa`
6. Explicit approval from the project owner before uncommenting the
   `publishing.app_store_connect.submit_to_testflight: true` block in
   `codemagic.yaml`

## Installing on iPhone (unsigned IPA)

- Use **Sideloadly** over USB with a free Apple ID (the app expires after
  7 days) or a paid developer account (longer validity).
- Enable **Developer Mode** on first use: Settings → Privacy & Security →
  Developer Mode → on → restart.
- In-app updates on iOS only open the GitHub release page; download the new
  IPA and reinstall it with Sideloadly/TestFlight. Local app data stays in
  place when reinstalling the same bundle ID.

## Important

Both Android and iOS read the version from `pubspec.yaml` at the repository
root (currently `1.6.1+13` for v13; build from `main`, or check out tags `v12`–`v1` to
rebuild older releases). Always let `flutter pub get` regenerate
`ios/Flutter/Generated.xcconfig`
and the Swift package on the macOS build machine; do not copy Windows paths
(`.dart_tool/`, `ios/Flutter/ephemeral/`) to macOS or commit them.
