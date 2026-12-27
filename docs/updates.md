# In-app updates (อัปเดตผ่านอินเทอร์เน็ต)

DROPA ตรวจสอบเวอร์ชันใหม่จาก GitHub Releases ของ repo
`jadawingga2020/dropa` โดยตรง และอัปเดตแอปได้จากในหน้าจอ โดยไม่ต้องเปิด
browser ไปดาวน์โหลดเอง

## ทำงานอย่างไร

- ตอนเปิดแอป `main()` สร้าง `UpdateController` (ใช้ `PackageInfo` อ่าน
  `version` / `buildNumber` จาก APK ที่ติดตั้งอยู่ เช่น `1.0.0` · `1`) แล้วเรียก
  `https://api.github.com/repos/jadawingga2020/dropa/releases/latest`
  แบบเงียบ (`checkForUpdate(silent: true)`) — เก็บเวลาที่เช็กไว้ใน
  `SharedPreferences` คีย์ `dropa.update.lastCheck` และข้ามการเช็กเงียบภายใน
  1 ชั่วโมง; ถ้าเช็กเงียบล้มเหลวจะไม่รบกวนผู้ใช้
- การเช็กเองทำได้จาก **ป้ายโหมดมุมซ้ายบน → อัปเดตแอป** (มีทุกโหมด) —
  รายการจะแสดงเวอร์ชันที่ติดตั้งอยู่ เช่น `ติดตั้งอยู่ 1.0.0 · v1` และการเช็ก
  แบบ manual จะเรียก GitHub API ทุกครั้ง (ข้ามแคช 1 ชั่วโมง) พร้อมแสดง dialog
  ทั้งกรณีมีอัปเดต, ใช้เวอร์ชันล่าสุดแล้ว และข้อผิดพลาด
- เปรียบเทียบเวอร์ชันจาก `version+build` ใน `pubspec.yaml` กับ release:
  - ใช้เลข build จาก tag (`v1` → build `1`) หรือชื่อไฟล์ APK (`Dropa-v1.apk`)
    หรือชื่อ release ก่อน
  - ถ้าไม่มีเลข build จะเทียบ semantic version (`1.1.0` > `1.0.0`) แทน
- ถ้ามีเวอร์ชันใหม่ จะมี dialog **"มีอัปเดต · vN"** ให้เลือก **ไว้ทีหลัง**
  หรือ **อัปเดตเป็น vN**; กด "ไว้ทีหลัง" แล้วจะไม่เด้งซ้ำสำหรับเวอร์ชันนั้น
  (`dropa.update.dismissedVersion`) แต่การกดเช็กเองจะล้างการข้ามเวอร์ชันนั้น
  และแสดง dialog อีกครั้ง
- dialog ใช้ธีม/สีเดียวกับพื้นหลังที่ผู้ใช้เลือกบนหน้าชง (`BrewV3Appearance`)

### Android

1. ดาวน์โหลด APK จาก asset ของ release ล่าสุดภายในแอป (เลือกไฟล์ `universal`
   ถ้ามี, ไม่งั้น `arm64` หรือไฟล์ `.apk` แรก)
2. เขียนไฟล์ลงโฟลเดอร์ `updates/` ใต้ temp ของแอปเป็นไฟล์ `.part`
   พร้อมรายงานความคืบหน้า แล้วตรวจ SHA-256 กับ `digest` ของ GitHub release
   asset (ถ้ามีให้มา) — ตรงแล้วจึงเปลี่ยนชื่อเป็นไฟล์จริง; ไม่ตรงจะลบ `.part`
   และแจ้งข้อผิดพลาด
3. เปิดตัวติดตั้งของ Android ผ่าน `MethodChannel`
   (`com.dropa.dropa/updater`) + `FileProvider`
   (`com.dropa.dropa.fileprovider`, `res/xml/file_paths.xml`) ให้ผู้ใช้กด
   ยืนยันติดตั้งเอง
4. ครั้งแรก Android จะขออนุญาต **Install unknown apps** ให้ DROPA
   (Settings → Apps → DROPA → Install unknown apps) dialog จะพาไปหน้า
   ตั้งค่า (`openInstallPermissionSettings`) จากนั้นกลับมากด **ติดตั้งอัปเดต**
   อีกครั้ง

แอปไม่ติดตั้งแบบเงียบ — ต้องมีการยืนยันในหน้าตัวติดตั้งของ Android เสมอ
และ Android จะตรวจลายเซ็นของ APK ใหม่ให้ตรงกับแอปที่ติดตั้งอยู่

### iOS

iOS ไม่อนุญาตให้แอปติดตั้งไฟล์ IPA เอง (โดยเฉพาะ IPA ที่ไม่ได้เซ็นผ่าน
App Store/TestFlight/Enterprise) ดังนั้นบน iPhone DROPA จะ:

- แจ้งว่ามีเวอร์ชันใหม่ (dialog ปุ่ม **เปิดหน้า Release**)
- เปิดหน้า GitHub Release ให้ดาวน์โหลด IPA ใหม่ แล้วติดตั้งด้วย Sideloadly
  (หรือ TestFlight / App Store ถ้าเผยแพร่ผ่านช่องทางนั้น)

ไม่มีการแก้โค้ดเนทีฟ iOS สำหรับระบบอัปเดต (ใช้ `url_launcher` เปิดหน้า
Release เท่านั้น)

> **หมายเหตุ:** ทั้ง v1 และ v2 มีระบบอัปเดตอยู่ในตัวแล้ว — ผู้ใช้ v1 (1.0.0 · build 1)
> จะเห็น release `v2` (build 2) ผ่าน `/releases/latest` และอัปเดตเป็น v2 ได้จากในแอป;
> ผู้ใช้ v2 จะได้รับการแจ้งเตือนสำหรับ v3, v4, ... ต่อไป

## วิธีออกรีลีสใหม่ (เช่น v3)

1. แก้ `pubspec.yaml` ที่ root ของ repo (v2 ปัจจุบันคือ `1.1.0+2`):
   ```yaml
   version: 1.2.0+3
   ```
   — **ต้องเพิ่มเลข build หลัง `+` ทุกครั้ง** ไม่อย่างนั้นแอปจะเข้าใจว่า
   ยังเป็นเวอร์ชันเดิม (`PackageInfo.buildNumber`) และไม่แจ้งอัปเดต
   (ดู `isNewerRelease` ใน `lib/updates/app_update.dart`)
2. Build และตรวจ:
   ```bash
   flutter pub get
   flutter analyze
   flutter test
   flutter build apk --release
   ```
   (ต้องมี `compileSdk = 37` ใน `android/app/build.gradle.kts` เพราะ
   `androidx.core:core-ktx:1.19.1` ที่ใช้กับ `FileProvider`)
3. สร้าง GitHub Release:
   - tag เป็นเลข build เช่น `v3` (หรือมี `v3` ในชื่อ release/ชื่อไฟล์)
   - อัปโหลด APK เป็น asset ชื่อ `Dropa-v3.apk` (ห้ามเป็น draft; ต้อง
     publish แล้ว และไม่ใช่ pre-release)
   - GitHub จะคำนวณ `digest` SHA-256 ของ asset ให้ แอปจะใช้ตรวจก่อนติดตั้ง
4. คัดลอกไฟล์ไปเก็บไว้ที่ `D:\DROPA\Dropa-v3.apk`, คำนวณ SHA-256 และอัปเดต
   `docs/releases.md` / `README.md` ตามเดิม
   ตัวอย่างคำสั่ง:
   ```bash
   gh release create v3 Dropa-v3.apk \
     --title "DROPA v3 — 1.2.0" \
     --notes-file release-notes.md --latest
   ```
   ตรวจว่าหน้า `/releases/latest` คืน release ที่ publish แล้ว (ไม่ใช่ draft หรือ
   pre-release) เพราะ API ที่แอปเรียกคือ `releases/latest`

## ข้อควรระวังเรื่องลายเซ็น (สำคัญมาก)

Android จะติดตั้งทับแอปเดิมได้เฉพาะเมื่อ APK ใหม่เซ็นด้วย keystore
**ตัวเดียวกับที่ใช้เซ็นแอปที่ติดตั้งอยู่** เท่านั้น

- ปัจจุบัน `android/app/build.gradle.kts` ใช้ `signingConfigs.debug`
  สำหรับ release build (ค่าเริ่มต้นของโปรเจกต์นี้)
- `Dropa-v1.apk` และ `Dropa-v2.apk` ถูกเซ็นด้วย debug certificate `CN=Android Debug`,
  SHA-256 `674c0603db079234231c88a410b01a6d0919589ca5e0d7b9d50ee268d6ddd2a0`
  (debug keystore เดียวกับที่ใช้ build Crema บนเครื่องนี้)
- ดังนั้น build จากเครื่องเดิมจะอัปเดตทับ v1/v2 ได้ผ่านในแอป
- ถ้า build บนเครื่องอื่น/CI ที่ใช้ debug keystore คนละตัว ผู้ใช้จะเจอ
  "App not installed" และต้องถอนแอปเดิม (ข้อมูลในเครื่องจะหาย)
  → ควรย้ายไปใช้ release keystore ถาวรก่อนแจกจ่ายวงกว้าง และต้องทำการ
  ติดตั้งใหม่แบบ manual หนึ่งครั้งตอนเปลี่ยนลายเซ็น
- **อย่าเปลี่ยน keystore** หลังเริ่มใช้ in-app update แล้ว

## ข้อจำกัด

- ต้องมีอินเทอร์เน็ตเพื่อเช็ก/ดาวน์โหลด; GitHub API แบบไม่ล็อกอินมี limit
  ประมาณ 60 requests/ชั่วโมงต่อ IP (แอปจึงแคชการเช็กอัตโนมัติ 1 ชั่วโมง
  และการเช็กแบบ manual จะข้ามแคช)
- ต้องมี asset `.apk` ใน release (ถ้าไม่มี จะไม่มีการดาวน์โหลดและ dialog
  จะเปิดหน้า Release ให้แทน)
- การติดตั้งต้องให้ผู้ใช้ยืนยันในตัวติดตั้งของ Android
- iOS ต้องติดตั้งผ่าน Sideloadly/TestFlight/App Store เหมือนเดิม
- ต้องให้ release ผ่าน `/releases/latest` (publish แล้ว ไม่ใช่ draft/pre-release)

## ไฟล์ที่เกี่ยวข้อง

- `lib/updates/app_update.dart` — เรียก GitHub API, เลือก asset, ดาวน์โหลด,
  ตรวจ SHA-256, bridge ไปยัง platform (`MethodChannelUpdatePlatform`,
  channel `com.dropa.dropa/updater`)
- `lib/updates/update_controller.dart` — สถานะการตรวจ/ดาวน์โหลด/ติดตั้ง
  (`UpdateStatus`) และคีย์ `SharedPreferences`
  (`dropa.update.dismissedVersion`, `dropa.update.lastCheck`)
- `lib/updates/update_dialog.dart` — dialog แจ้งอัปเดต (ธีมตามพื้นหลัง)
- `lib/updates/update_prompt_host.dart` — ตัวแสดง dialog อัตโนมัติ/ตามผล
  การเช็กเอง ครอบ `home` ของ `MaterialApp` ใน `lib/main.dart`
- `lib/main.dart` — สร้าง `UpdateController`, ส่งเข้า `DropaApp`, เรียก
  `checkForUpdate(silent: true)`
- `lib/ui_v3/scale_mode_pages.dart` — รายการ **อัปเดตแอป** ในชีตป้ายโหมด
  (`sheet-check-updates`)
- `lib/ui_v3/brew_v3_screen.dart` — เรียก `checkForUpdate()` เมื่อผู้ใช้แตะ
  รายการอัปเดตในชีต
- `android/app/src/main/kotlin/com/dropa/dropa/MainActivity.kt` — method
  channel `canRequestPackageInstalls`, `openInstallPermissionSettings`,
  `installApk` (คืน `started` / `permission_required`)
- `android/app/src/main/res/xml/file_paths.xml`, `AndroidManifest.xml` —
  `FileProvider` (`${applicationId}.fileprovider`), สิทธิ์ `INTERNET` /
  `REQUEST_INSTALL_PACKAGES`
- `android/app/build.gradle.kts` — `androidx.core:core-ktx:1.19.1` และ
  `compileSdk = 37`
- `test/updates/app_update_test.dart` — 25 tests (release parsing, version
  comparison, fetch/download/checksum, controller, dialog, DropaApp prompt
  host + mode-sheet entry)
