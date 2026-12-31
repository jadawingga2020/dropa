# DROPA – PROJECT AUDIT (PHASE 0)

- **วันที่ตรวจสอบ:** 2026-12-21
- **Workspace:** `D:\DROPA`
- **Platform ที่ใช้ตรวจ:** Windows 11 (win32)
- **สถานะ Phase 0:** ✅ เสร็จสมบูรณ์ — ผู้ใช้ยืนยันแนวทางแล้วเมื่อ 2026-12-21 (ดู §11)
- **สถานะ Phase 2 (Static BLE Analysis):** ✅ เสร็จสมบูรณ์ (static เท่านั้น) — `docs/BLUETOOTH_PROTOCOL.md` (ดู §12); ยังไม่ทดสอบกับตาชั่งจริง
- **สถานะโปรเจกต์ Flutter:** ✅ scaffold โปรเจกต์ใหม่แล้ว (`flutter create`, Android + iOS, package `dropa` / `com.dropa.dropa`) — ดู §13
- **สถานะ Phase 1 (Assets & Visual Design):** 🔄 **เปลี่ยนแนวทางเป็น UI v3 (2026-12-23)** — เจ้าของโปรเจกต์ยกเลิกกฎ "ห้ามสร้างภาพอุปกรณ์ทดแทน/ดัดแปลงรูปทรง" และ "Reference ใช้เพื่อ layout เท่านั้น"; สเปคปัจจุบันคือ `docs/ui_v3/DROPA_UI_V3_SPEC.md` (มีผลเหนือ `docs/DESIGN_SPEC.md` เดิม) — **B4 ถูกยกเลิกแล้ว**; อยู่ระหว่างสรุปแผน/ข้อขัดแย้งเพื่อรอผู้ใช้ยืนยันก่อนเขียนโค้ด v3 (ดู §16)

> เอกสารนี้อ้างอิงข้อเท็จจริงที่ตรวจพบใน workspace เท่านั้น ไม่มีการเดาโครงสร้างโปรเจกต์ UUID, Packet หรือ Assets

---

## 1. สรุปผู้บริหาร (Executive Summary)

| ประเด็น | ผลการตรวจสอบ |
| --- | --- |
| โครงสร้างโปรเจกต์ | **ไม่มีโปรเจกต์แอปอยู่ใน workspace** — มีไฟล์เดียวคือ `Nutridays_1.3.0_APKPure.apk` |
| Source code | ไม่มี (`pubspec.yaml`, `lib/`, `android/`, `ios/` ไม่มี) |
| Git repository | ไม่มี (`D:\DROPA` ไม่ใช่ git repo) |
| Assets รูปภาพ | ไม่มีไฟล์บนดิสก์; ภาพ Reference มีเฉพาะแนบในแชท |
| `assets/reference/dropa-drip-reference.png` | **ไม่พบ** |
| ไฟล์อุปกรณ์แยก (Dripper / Coffee Server) | **ไม่พบ** |
| `reference/scale-vendor.apk` | **ไม่พบ** — มีเพียง `Nutridays_1.3.0_APKPure.apk` ที่ต้องยืนยันว่าใช่ไฟล์เดียวกันหรือไม่ |
| Framework ที่ตรวจพบ | ไม่มีโปรเจกต์; เครื่องมี Flutter 3.50.3 + Dart 3.14.3 และ Android SDK 37 พร้อมใช้งาน |
| Build Android | เครื่องมือพร้อม แต่ยังไม่มีโปรเจกต์ให้ build |
| Build iOS | **ไม่สามารถ build บนเครื่องนี้ได้** (Windows, ไม่มี Xcode) ต้องใช้ macOS หรือ CI เช่น Codemagic |
| อุปกรณ์ทดสอบจริง | `adb devices` ไม่พบอุปกรณ์เชื่อมต่อ; ไม่มีข้อมูลว่ามีตาชั่ง Bluetooth จริงหรือไม่ |

**ข้อสรุปสำคัญ (อัปเดต 2026-12-21):** ผู้ใช้ยืนยันให้สร้างโปรเจกต์ใหม่ด้วย Flutter ใน `D:\DROPA`, ยืนยันว่า `Nutridays_1.3.0_APKPure.apk` เป็น vendor APK ที่ใช้วิเคราะห์ใน Phase 2, จะวางไฟล์ Assets ใน workspace เอง และมีตาชั่ง Bluetooth กับมือถือ Android สำหรับทดสอบจริง (ดูรายละเอียดใน §11)

**อัปเดต 2026-12-22 (Phase 2 + Scaffold):**
- วิเคราะห์ `Nutridays_1.3.0_APKPure.apk` แบบ static เสร็จแล้ว → `docs/BLUETOOTH_PROTOCOL.md` (UUID, GATT flow, frame format/checksum, encode/decode ของ protocol 110; ระบุ protocol 111/113 ทางเลือกที่ยังไม่ reverse) — **ยังไม่ทดสอบกับอุปกรณ์จริง**
- สร้างโปรเจกต์ Flutter ใหม่ใน `D:\DROPA` แล้ว (`android/` + `ios/`, `lib/main.dart` เป็นแอปเริ่มต้น) — `flutter analyze` ผ่าน, `flutter test` ผ่าน; ยังไม่ได้เพิ่ม dependency หรือ Assets อุปกรณ์
- APK ต้นฉบับไม่ถูกแก้ไข (SHA-256 ตรงกับค่าเดิม)
- พบไฟล์ `png/coffee_dripper_server_v4.png` (752×1144, mockup UI รวม Dripper/Coffee Server)
- **อัปเดต 2026-12-22 (หลังผู้ใช้ยืนยัน):** B3 ปลดแล้ว — ผู้ใช้ยอมรับ `png/coffee_dripper_server_v4.png` เป็น Reference และจะวาง PNG อุปกรณ์แยกเอง; คัดลอก Reference ไป `assets/reference/dropa-drip-reference.png` (hash ตรงกับต้นฉบับ) และร่าง `docs/DESIGN_SPEC.md` (Phase 1 บางส่วน); **B4 ยังเปิด** — ยังไม่มี PNG อุปกรณ์แยก จึงยังไม่เริ่ม implement UI

---

## 2. โครงสร้างโปรเจกต์ที่พบจริง

```text
D:\DROPA
└── Nutridays_1.3.0_APKPure.apk   28,945,292 bytes   (2026-12-11 20:26:01)
```

รายละเอียดไฟล์:

| รายการ | ค่า |
| --- | --- |
| ชื่อไฟล์ | `Nutridays_1.3.0_APKPure.apk` |
| ขนาด | 28,945,292 bytes (~27.6 MB) |
| SHA-256 | `44C83D53047A1917DF1BB659CBBF74EA4D57D71C6C96A8DB129C886376913D09` |
| สถานะ | ไม่ถูกแก้ไข เปลี่ยนแปลง หรือย้าย |

ไฟล์/โฟลเดอร์ที่แผนอ้างถึงแต่ **ไม่พบ** ใน workspace:

- `assets/reference/dropa-drip-reference.png`
- ไฟล์ PNG อุปกรณ์แยกสำหรับ Dripper และ Coffee Server
- `reference/scale-vendor.apk`
- `pubspec.yaml`, `lib/`, `android/`, `ios/`, `test/`, `docs/`
- `.git/`

หมายเหตุ:

- ภาพ Reference ที่ผู้ใช้แนบมาพร้อมคำสั่งมีเฉพาะในแชท ยังไม่ปรากฏเป็นไฟล์บนดิสก์
- มีโฟลเดอร์อื่นบน `D:\` ที่ชื่อเกี่ยวกับกาแฟ (เช่น `D:\Crema`, `D:\cofee`, `D:\drep coffee`) แต่อยู่นอก workspace และไม่ได้ถูกนำมาใช้ แก้ไข หรือถือเป็นส่วนหนึ่งของ DROPA

---

## 3. Framework, Language และ Dependencies

| หัวข้อ | สถานะในโปรเจกต์ DROPA | หมายเหตุ |
| --- | --- | --- |
| Framework | ไม่พบ | ไม่มีไฟล์โปรเจกต์ใด ๆ |
| Programming Language | ไม่พบ | ไม่มี source code |
| Dependencies ของแอป | ไม่พบ | ไม่มี `pubspec.yaml` / `pubspec.lock` / `build.gradle` |
| Navigation | ไม่พบ | ยังไม่มีแอป |
| Local Database | ไม่พบ | ยังไม่มี schema หรือ dependency |
| Bluetooth / BLE | ไม่พบ | ยังไม่มีโค้ดหรือโปรโตคอลที่ยืนยัน |
| Timer / Brewing Engine | ไม่พบ | ยังไม่มีโค้ด |
| Image Assets | ไม่พบบนดิสก์ | มีเฉพาะภาพแนบในแชท |
| Android Build | ยังไม่มีโปรเจกต์ | Toolchain พร้อม |
| iOS Build | ยังไม่มีโปรเจกต์ | Windows build ไม่ได้ |

**ทางเลือกด้านเทคโนโลยีที่เครื่องนี้พร้อมใช้ (ยังไม่ยืนยัน):** Flutter 3.50.3 / Dart 3.14.3 (ติดตั้งอยู่ที่ `C:\Users\jadaw\AppData\Local\flutter` แต่ยังไม่อยู่ใน `PATH`) รองรับ Android และ iOS จาก codebase เดียว

---

## 4. สภาพแวดล้อมและเครื่องมือที่ตรวจพบ

| เครื่องมือ | สถานะ | ตำแหน่ง / หมายเหตุ |
| --- | --- | --- |
| Flutter | ✅ 3.50.3 (stable) | `C:\Users\jadaw\AppData\Local\flutter\bin\flutter.bat` (ไม่อยู่ใน PATH) |
| Dart | ✅ 3.14.3 | มากับ Flutter |
| Android SDK | ✅ 37.0.0 | `C:\Users\jadaw\AppData\Local\Android\Sdk` |
| Android platforms | ✅ android-34, 35, 36, 37.0 | |
| Build-tools | ✅ 36.0.0, 37.0.0 | มี `aapt` / `aapt2` / `apksigner` ในโฟลเดอร์นี้ |
| JDK | ✅ OpenJDK 21.0.13.1 (Temurin) | `JAVA_HOME` ตั้งแล้ว |
| Android licenses | ✅ accepted | จาก `flutter doctor` |
| adb | ✅ | `...\Android\Sdk\platform-tools\adb.exe` — ไม่มีอุปกรณ์เชื่อมต่อ |
| Android Emulator | ❌ | ไม่พบโฟลเดอร์ `emulator/` หรือ system image ใน SDK |
| Visual Studio (Windows desktop) | ❌ | ไม่จำเป็นสำหรับ Android/iOS |
| Node.js / npm | ✅ Node v26.15.1 | npm ถูก block โดย PowerShell execution policy (ไม่เกี่ยวกับงานนี้) |
| Git | ✅ 2.56.1 | workspace ยังไม่เป็น git repo |
| Python | ❌ | มีเพียง Windows Store alias |
| JADX | ❌ | ไม่พบใน PATH |
| apktool | ❌ | ไม่พบใน PATH |
| apksigner / bundletool | ⚠️ | ไม่อยู่ใน PATH (มีใน build-tools) |
| Xcode / macOS | ❌ | เป็น Windows จึง build iOS ในเครื่องไม่ได้ |
| อุปกรณ์ Android จริง | ❌ | `adb devices` ว่าง |

---

## 5. ระบบที่มีอยู่แล้ว vs ระบบที่ยังไม่มี

### 5.1 ระบบที่มีอยู่แล้วใน workspace

- **ไม่มีระบบแอปใด ๆ ของ DROPA** — มีเพียงไฟล์ APK ภายนอก 1 ไฟล์ที่ยังไม่ได้ยืนยันว่าเป็น vendor APK ของตาชั่งที่ต้องการ
- มีเครื่องมือ build Android และ Flutter SDK ติดตั้งในเครื่อง (ไม่ใช่ส่วนหนึ่งของโปรเจกต์)

### 5.2 ระบบที่ยังไม่มี (ต้องพัฒนาตั้งแต่ต้นเมื่อได้รับอนุมัติ)

| ระบบ | สถานะ | อ้างอิง Phase |
| --- | --- | --- |
| โครงโปรเจกต์ Android + iOS | ไม่มี | ก่อน Phase 1 |
| Visual Design / Theme / Assets | ไม่มี | Phase 1 |
| เอกสารโปรโตคอล BLE จาก APK ผู้ผลิต | ไม่มี | Phase 2 |
| Bluetooth Scale Engine + หน้า Scale Connection | ไม่มี | Phase 3 |
| Brewing Engine (Timer, Flow Rate, Target, State) | ไม่มี | Phase 4 |
| Real-time Coffee Animation Layer | ไม่มี | Phase 5 |
| Brew Profile / Pouring Stages | ไม่มี | Phase 6 |
| Analytics & Brew History / Graphs | ไม่มี | Phase 7 |
| Main Navigation (Home, Brew, Recipes, Analytics, History, Settings) | ไม่มี | Phase 8 |
| Offline Database | ไม่มี | Phase 9 |
| Performance & Device Testing | ไม่มี | Phase 10 |
| Build Android APK / iOS / Release Notes | ไม่มี | Phase 11 |

---

## 6. ข้อสังเกตเบื้องต้นเกี่ยวกับ APK ที่พบ (ยังไม่ใช่ผลวิเคราะห์ Phase 2)

ตรวจเบื้องต้นด้วย `aapt2 dump badging` แบบอ่านอย่างเดียว:

| รายการ | ค่า |
| --- | --- |
| Package | `com.icomon.nutridays` |
| App label | `Nutridays` |
| Version | 1.3.0 (versionCode 55) |
| minSdk / targetSdk / compileSdk | 24 / 35 / 35 |
| Native libraries ที่พบ | `libICBleProtocol.so`, `libICBodyFatAlgorithms.so`, `libICLogger.so` (arm64-v8a, armeabi-v7a) |
| Assets ที่เกี่ยวกับตาชั่ง | `assets/animation/scale_kitchen_food_sync.json` |
| Bluetooth permissions ที่ประกาศ | `BLUETOOTH` / `BLUETOOTH_ADMIN` (maxSdk 30), `BLUETOOTH_SCAN` (`neverForLocation`), `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` |

ข้อสรุปเบื้องต้น:

- ลักษณะเป็นแอปใน ecosystem ของ Icomon (มีทั้งส่วน BLE และ body-fat algorithm) — **ยังไม่ยืนยันว่าเป็น "แอปต้นฉบับจากผู้ผลิตตาชั่ง" ตามแผนหรือไม่**
- ยังไม่มีการวิเคราะห์ Service UUID, Characteristic UUID, Packet Structure หรือ Data Parsing ในขั้นนี้
- **ห้ามนำ UUID หรือรูปแบบ Packet ใด ๆ ไปใช้จริงจนกว่าจะผ่าน Phase 2 และยืนยันกับตาชั่งจริง**

---

## 7. ปัญหาและอุปสรรคที่พบ (Blockers)

| ID | ระดับ | ปัญหา | ผลกระทบ | สิ่งที่ต้องได้รับ | สถานะ (2026-12-21) |
| --- | --- | --- | --- | --- | --- |
| B1 | Critical | ไม่มีโปรเจกต์ DROPA เดิมใน `D:\DROPA` | ไม่สามารถ "ต่อยอดจากโปรเจกต์เดิม" ได้ตามกฎ; ต้องยืนยันว่าจะให้สร้างโปรเจกต์ใหม่หรือมี source อยู่ที่อื่น | ยืนยันแนวทาง / ตำแหน่งโปรเจกต์เดิม | ✅ ปลดแล้ว — ผู้ใช้ยืนยันสร้างโปรเจกต์ใหม่ด้วย Flutter |
| B2 | Critical | ไม่พบ `reference/scale-vendor.apk`; มีเพียง `Nutridays_1.3.0_APKPure.apk` | Phase 2 (วิเคราะห์โปรโตคอล BLE) ยังเริ่มไม่ได้ | ยืนยันว่าใช้ Nutridays APK หรือให้ไฟล์ที่ถูกต้อง | ✅ ปลดแล้ว — ผู้ใช้ยืนยันใช้ `Nutridays_1.3.0_APKPure.apk` เป็น vendor APK |
| B3 | High | ไม่พบ `assets/reference/dropa-drip-reference.png` บนดิสก์ (พบ `png/coffee_dripper_server_v4.png` — mockup UI รวม Dripper/Coffee Server ขนาด 752×1144) | Phase 1 อ้างอิงภาพ Reference ไม่ได้ | ยืนยันให้ใช้ `png/coffee_dripper_server_v4.png` เป็น Reference | ✅ ปลดแล้ว 2026-12-22 — ผู้ใช้ยอมรับ; สำเนาไป `assets/reference/dropa-drip-reference.png` (SHA-256 `B1D34CB8...CFDE`) |
| B4 | Critical | ไม่พบไฟล์ภาพอุปกรณ์ Dripper และ Coffee Server แยกต่างหาก (มีเพียง mockup รวมใน `png/coffee_dripper_server_v4.png`) | ห้ามสร้าง/หารูปอื่นแทน; ไม่สามารถ implement Device Visual / Phase 5 ได้ | ไฟล์ PNG อุปกรณ์แยก (ผู้ใช้ยืนยันว่าจะวางเอง) | ✅ **ยกเลิกแล้ว 2026-12-23** — ผู้ใช้ยกเลิกกฎห้ามสร้าง/ดัดแปลงภาพอุปกรณ์ และให้ใช้ UI v3 (`docs/ui_v3/DROPA_UI_V3_SPEC.md`) ซึ่งวาดอุปกรณ์เป็น vector ด้วย `CustomPainter` ได้ (ดู §16) |
| B5 | High | ไม่มีอุปกรณ์ Android จริงเชื่อมต่อ และไม่ทราบว่ามีตาชั่ง Bluetooth จริงหรือไม่ | Phase 3+ ต้องยืนยันโปรโตคอลกับตาชั่งจริง; ห้ามรายงานผลทดสอบอุปกรณ์จริงหากไม่ได้ทดสอบ | ข้อมูลอุปกรณ์ทดสอบและแผนทดสอบจริง | ✅ ปลดแล้ว — ผู้ใช้มีตาชั่ง Bluetooth และมือถือ Android จริง |
| B6 | Medium | เป็น Windows ไม่มี Xcode/Codemagic config | ไม่สามารถ build/ทดสอบ iOS บนเครื่องนี้ได้ | ยอมรับการใช้ CI (เช่น Codemagic) หรือเครื่อง macOS สำหรับ iOS | ⏳ ตกลงแนวทางก่อน Phase 11 |

---

## 8. Dependencies ที่จำเป็น (ข้อเสนอ — ยังไม่ติดตั้ง)

> ทั้งหมดนี้เป็นข้อเสนอ preliminarily สมมติว่าใช้ Flutter (ต้องได้รับการยืนยันก่อน) จะไม่เพิ่ม dependency ใดจนกว่า Phase 1 จะเริ่ม

| หมวด | แพ็กเกจ / เครื่องมือ | วัตถุประสงค์ |
| --- | --- | --- |
| BLE | `flutter_blue_plus` | Scan, Connect, Notify, Write, Auto Reconnect (Android + iOS) |
| Permissions | `permission_handler` | ขอสิทธิ์ Bluetooth / Location ตามเวอร์ชัน OS |
| Database | `sqflite` หรือ `drift` | เก็บ Recipes, Brew History, Profile, Preferences แบบ Offline และรองรับ migration/sync ในอนาคต |
| Preferences | `shared_preferences` | การตั้งค่าเครื่องและค่า default เบื้องต้น |
| State Management | `flutter_riverpod` (หรือ `provider`) | แยก state ของ BLE / Brewing / Profiles |
| Charts | CustomPainter หรือ `fl_chart` | กราฟ Weight/Flow/Target ตามข้อมูลจริง |
| Utilities | `intl`, `uuid`, `path_provider`, `collection`, `wakelock_plus` | จัดรูปแบบเวลา, ID, path, กันหน้าจอดับระหว่างชง |
| Test | `flutter_test`, `integration_test` | Unit / Widget / Integration tests |
| APK Analysis | JADX หรือ apktool (ยังไม่ติดตั้ง) + `aapt2` ที่มีอยู่ | Static analysis สำหรับ Phase 2 |
| iOS Build | macOS + Xcode หรือ Codemagic | Build/ตรวจสอบ iOS |

หมายเหตุ: ต้องตรวจสอบเวอร์ชันที่เข้ากับ Flutter 3.50.3 / Dart 3.14.3 และ Android SDK 37 อีกครั้งตอนเริ่มพัฒนา

---

## 9. แผนการพัฒนาตาม Phase และเกณฑ์ผ่าน (Gates)

| Phase | งานหลัก | เกณฑ์ผ่าน / ต้องมีก่อนเริ่ม |
| --- | --- | --- |
| **0** | ตรวจสอบ workspace + จัดทำ Audit (เอกสารนี้) | ตรวจสภาพจริงครบ + ระบุ blocker ชัดเจน — **เสร็จแล้ว แต่รอปลด blocker** |
| **ปลด blocker** | ยืนยันโปรเจกต์เดิม/อนุมัติสร้างใหม่, ยืนยัน vendor APK, วาง Reference PNG + PNG อุปกรณ์, แจ้งอุปกรณ์ทดสอบ | ได้ข้อมูลครบทั้ง B1–B4 |
| **1** | Image Assets & Visual Design — Premium Dark Modern Minimal, ใช้เฉพาะ Assets ที่ผู้ใช้ให้, ออกแบบหน้า Brew ให้เห็นข้อมูลสำคัญโดยไม่ต้องเลื่อน | มีไฟล์ Assets ต้นฉบับ + Design Specification; ไม่มี stock/AI แทน |
| **2** | Static Analysis APK ผู้ผลิต → `docs/BLUETOOTH_PROTOCOL.md` (Confirmed / Inferred / Unknown) — ทำคู่ขนานกับ Phase 1 ได้ | เอกสารโปรโตคอลพร้อมตัวอย่าง Packet และแนวทางแปลงข้อมูล; ห้ามเดา UUID/Packet |
| **3** | Bluetooth Scale Engine + หน้า Scale Connection (Scan, Connect, Auto Reconnect, Weight, Tare, Battery ตามที่อุปกรณ์รองรับ) | ทดสอบกับตาชั่งจริงได้ หรือระบุชัดว่าส่วนใดยังรอทดสอบจริง |
| **4** | Brewing Engine: IDLE / READY / BREWING / PAUSED / COMPLETED, Timer, Flow Rate จากน้ำหนักและเวลาจริง, Target, Pause/Resume/Reset, กรองข้อมูลกระโดด/ซ้ำ/สัญญาณรบกวน | Unit test + ทดสอบกับข้อมูลจริง/ตาชั่งจริง |
| **5** | Real-time Coffee Animation Layer ซิงก์ Live Weight, Flow Rate, Timer, Target, Status; Demo Mode แยกจาก Real Scale Mode ชัดเจน | Animation ใช้ข้อมูลจริงเท่านั้นใน Real Mode; ระดับกาแฟระบุว่าเป็น Visual Approximation |
| **6** | Brew Profile System: Create/Edit/Duplicate/Delete/Set Default, Pouring Stages ไม่จำกัด, แจ้งเตือนตาม Stage | CRUD + persistence ผ่าน; ไม่กล่าวอ้างว่า detect การเทน้ำได้จากตาชั่งอย่างเดียว |
| **7** | Analytics & Brew History: บันทึกผลจริง, กราฟ Weight/Flow/Target/Stage Timeline, เปรียบเทียบการชง | ข้อมูลกราฟมาจากการชงจริง; ค้นหา/ดูย้อนหลังได้ |
| **8** | Main Navigation: HOME, BREW, RECIPES, ANALYTICS, HISTORY, SETTINGS | ครบทุกหน้าจอและเชื่อมต่อข้อมูลจริง |
| **9** | Offline Database: Recipes, Brew History, Preferences, Coffee Bean, ไม่บังคับสมัคร/อินเทอร์เน็ต, ออกแบบรองรับ Sync | ใช้งาน Offline ได้; schema มี version/migration |
| **10** | Performance & Testing: ทดสอบทุกกรณีในแผน (เชื่อมต่อสำเร็จ/ไม่สำเร็จ, หลุดกลางชง, ปิด-เปิดแอป, Pause/Resume/Reset, ถึง Target, ไม่มีข้อมูล, ข้อมูลผิดปกติ, สูตร, ประวัติ, Offline) ทั้ง Android และ iOS | ผลทดสอบแยก Android/iOS ตามจริง; ไม่รายงานผ่านหากไม่ได้ทดสอบจริง |
| **11** | Build & Release: Android APK + ติดตั้งตรวจสอบ, iOS ผ่าน CI/macOS, สิทธิ์, ไอคอน, Splash, Version, Release Notes | Build ผ่านและมีเอกสาร/ซอร์สพร้อมพัฒนาต่อ |

**หลักการทำงานทุก Phase:** สรุปสิ่งที่ทำ, ไฟล์ที่สร้าง/แก้ไข, ผลทดสอบ, ปัญหาที่เหลือ, ข้อมูลที่ต้องการจากผู้ใช้ ก่อนไป Phase ถัดไปเสมอ

**สถานะ Phase ณ 2026-12-23:** Phase 0 ✅ · Phase 2 ✅ (static, เอกสาร `docs/BLUETOOTH_PROTOCOL.md`; การยืนยันกับตาชั่งจริงเป็นงานของ Phase 3) · Scaffold โปรเจกต์ Flutter ✅ (§13) · Phase 1 🔄 เปลี่ยนแนวทางเป็น **UI v3** (`docs/ui_v3/DROPA_UI_V3_SPEC.md` มีผลเหนือ `docs/DESIGN_SPEC.md` เดิม; B4 ยกเลิกแล้ว; รอผู้ใช้ยืนยันแผน/ข้อขัดแย้งใน §16 ก่อนเขียนโค้ด) · Phase 3+ ยังไม่เริ่ม (ต้องรอยืนยันโปรโตคอลกับตาชั่งจริง; B6 ยังเปิดสำหรับ iOS build)

---

## 10. สรุปผลการตรวจสอบ Phase 0

### ผ่านเกณฑ์ Phase 0 แล้ว

- [x] ตรวจสอบโครงสร้าง workspace จริง
- [x] ตรวจสอบ Framework / Language / Dependencies ที่มีอยู่ (ไม่พบโปรเจกต์)
- [x] ตรวจสอบ Navigation / UI / Database / Bluetooth / Timer / Assets / Build (ไม่พบระบบเหล่านี้)
- [x] ตรวจสอบเครื่องมือและสภาพแวดล้อม Build
- [x] ตรวจสอบไฟล์ APK ที่มีอยู่เบื้องต้นและบันทึก hash
- [x] จัดทำ `PROJECT_AUDIT.md`
- [x] ผู้ใช้ยืนยันแนวทางและข้อมูลที่ขาดหายแล้ว (§11)

### สถานะ blocker หลังการยืนยัน (2026-12-21)

- [x] B1 — ผู้ใช้ยืนยันให้สร้างโปรเจกต์ใหม่ด้วย Flutter ใน `D:\DROPA` (สร้าง scaffold แล้ว 2026-12-22)
- [x] B2 — ผู้ใช้ยืนยันให้ใช้ `Nutridays_1.3.0_APKPure.apk` เป็น vendor APK (วิเคราะห์ Phase 2 เสร็จแล้ว 2026-12-22)
- [x] B3 — ผู้ใช้ยอมรับ `png/coffee_dripper_server_v4.png` เป็น Reference (2026-12-22); สำเนาไป `assets/reference/dropa-drip-reference.png` แล้ว (hash ตรงกัน)
- [x] B4 — **ยกเลิกแล้ว 2026-12-23** โดยเจ้าของโปรเจกต์ (ไม่ต้องรอ PNG อุปกรณ์แยก; กฎห้ามสร้าง/ดัดแปลงภาพอุปกรณ์ถูกยกเลิก — ดู §16)
- [x] B5 — ผู้ใช้มีตาชั่ง Bluetooth และมือถือ Android สำหรับทดสอบจริง
- [ ] B6 — ยังต้องตกลงแนวทาง iOS build (macOS / CI เช่น Codemagic) ก่อน Phase 11

### สิ่งที่ยังไม่ได้ทำ (โดยเจตนา)

- ไม่ได้สร้างหรือแก้ไข source code ของแอปเดิม (ไม่มีโปรเจกต์เดิม); scaffold Flutter ที่สร้างใหม่เป็นของ DROPA โดยตรง
- ไม่ได้สร้าง/เพิ่ม Assets อุปกรณ์หรือ dependency ของแอป (สำเนา Reference ที่ผู้ใช้ให้มาเข้า `assets/reference/` เท่านั้น; รอ B4)
- ไม่ได้แก้ไข แตกไฟล์ หรือย้าย `Nutridays_1.3.0_APKPure.apk` (แตกสำเนาเข้า `analysis/` เท่านั้น; SHA-256 ยังตรงเดิม)
- ไม่ได้สร้างหรือใช้ภาพทดแทนจาก Stock / Internet / AI
- ไม่ได้เดา UUID หรือ Packet — เอกสาร Phase 2 แยก Confirmed / Inferred / Unknown และเฟรมตัวอย่างระบุว่ามาจาก disassembly ยังไม่ทดสอบจริง
- ยังไม่ได้ implement UI/Theme หรือ Device Visual ใน Phase 1 (เริ่มเฉพาะ Reference + Design Spec; รอ B4)
- ไม่ได้ทดสอบบนอุปกรณ์จริง (ไม่มีอุปกรณ์เชื่อมต่อขณะทำงาน; iOS build บน Windows ไม่ได้)

---

## 11. ข้อมูลที่ต้องการจากผู้ใช้เพื่อปลด blocker (ได้รับการยืนยันแล้ว 2026-12-21)

| # | หัวข้อ | คำตอบของผู้ใช้ | ผลต่อการดำเนินการ |
| --- | --- | --- | --- |
| 1 | โปรเจกต์เดิม | สร้างใหม่ด้วย Flutter ใน `D:\DROPA` | สร้างโปรเจกต์ Flutter ใหม่ (Android + iOS) ด้วย Flutter 3.50.3; ไม่มีโปรเจกต์เดิมให้ทับ |
| 2 | Vendor APK | ใช่ — ใช้ `Nutridays_1.3.0_APKPure.apk` วิเคราะห์ | เริ่ม Phase 2 กับไฟล์นี้ได้; ห้ามแก้ APK ต้นฉบับ |
| 3 | Assets รูปภาพ | ผู้ใช้จะวางไฟล์ใน workspace เอง | **รอไฟล์จริงก่อนเริ่ม Phase 1**; ห้ามสร้างภาพทดแทน |
| 4 | อุปกรณ์ทดสอบ | มีทั้งตาชั่ง Bluetooth และมือถือ Android | ใช้สำหรับทดสอบจริงใน Phase 3–10 (ห้ามอ้างผลทดสอบหากไม่ได้ทดสอบจริง) |
| 5 | Reference & Device Assets (2026-12-22) | ใช้ `png/coffee_dripper_server_v4.png` เป็น Reference ได้; จะวาง PNG อุปกรณ์ Dripper / Coffee Server แยกเอง | B3 ปลดแล้ว; สำเนา Reference → `assets/reference/dropa-drip-reference.png`, ร่าง `docs/DESIGN_SPEC.md`; **B4 ยังรอไฟล์แยกก่อนเริ่ม UI** |

**สรุป:** Phase 0 เสร็จสมบูรณ์แล้ว — เริ่ม Phase 2 ได้ทันที ส่วน Phase 1 จะเริ่มเมื่อไฟล์ `assets/reference/dropa-drip-reference.png` และไฟล์ PNG อุปกรณ์ปรากฏใน workspace

---

## 12. สรุปผล Phase 2 — Static BLE Protocol Analysis (2026-12-22)

**เอกสารหลัก:** `docs/BLUETOOTH_PROTOCOL.md` (แยก Confirmed / Inferred / Unknown พร้อมตัวอย่างเฟรมที่คำนวณจาก disassembly)

### สิ่งที่ทำ

- แตกสำเนา APK เข้า `analysis/apktool-out/` และ decompile Java ด้วย JADX 1.5.7 → `analysis/jadx-out/sources/` (มี decompile error ~95 จุดใน third-party; โค้ด BLE อ่านได้)
- วิเคราะห์ `libICBleProtocol.so` (arm64-v8a) ด้วย `llvm-objdump` → `analysis/full_disasm.txt` (292,626 บรรทัด) และไฟล์เฉพาะฟังก์ชัน (`kitchen_init.txt`, `kitchen_encode.txt`, `kitchen_decode.txt`, `measure_clean_raw.txt`, `getproto_clean.txt`, `cmd_clean.txt`, `factory_decode2.txt`, `plt.txt`, `nm-demangled.txt`)
- ตรวจสอบเครื่องมือ: JADX 1.5.7 ที่ `analysis/tools/jadx/bin/jadx.bat`, apktool 2.11.1 ที่ `analysis/tools/apktool_2.11.1.jar`, NDK LLVM tools ที่ `C:\Users\jadaw\AppData\Local\Android\Sdk\ndk\28.2.13676358\toolchains\llvm\prebuilt\windows-x86_64\bin`

### ผลลัพธ์สำคัญ (Confirmed จากโค้ด/asm — ยังไม่ทดสอบกับตาชั่งจริง)

- **การจำแนกอุปกรณ์จาก scan:** manufacturer data ไบต์แรก `0xAC`/`0xCA`; ไบต์สอง category = `(b1 & 0x70) >> 4` (4 = KitchenScale), low nibble = `deviceSubType`; parser ตั้ง `scanInfo.subType = 2` เมื่อ category 4 + deviceSubType 0 → `ICKitchenScaleGeneralWorker` ซึ่งใช้ protocol **111** (deviceType 64); นอกนั้นเป็น `ICKitchenScaleWorker` (protocol **110**, deviceType 4) — **ดังนั้นห้าม assume ว่าเป็น 110 ก่อน scan ตาชั่งจริง** (ดู §8 ของ `docs/BLUETOOTH_PROTOCOL.md`)
- **GATT (protocol 110):** Service `0000FFB0-0000-1000-8000-00805F9B34FB`, Write Without Response `0000FFB1-...`, Notify `0000FFB2-...`; หลัง discover characteristics จะส่ง `updateUnit` (encode 3) → เปิด notify FFB2 → Connected
- **Frame 8 ไบต์:** `AC <device_type=04> <payload 5 ไบต์> <checksum>`, `checksum = (b2+b3+b4+b5+b6) & 0xFF` (Confirmed จาก `splitData` และ `getProtocolData`); `MStreamBuffer` อ่าน/เขียน integer แบบ big-endian
- **คำสั่งขาออก (encode types):** 1 setCommand (`value` 4B BE + `type`; เฉพาะ enum `Sugar` → 224, อื่น ๆ = 177+ordinal รวม TotalSugar→185), 2 tare (`FE 14 01 00 CC`), 3 updateUnit (`FE 06 <unit> 00 CC`), 4 powerOff (`FE 00 00 00 B0`), 5 setWeight (`AC 04 <low16 LE> 00 <sign> CA` + checksum เช่น −500 → `AC 04 0C FE 00 01 CA D5`; ความหมาย sign/CA ยัง Unknown); ตัวอย่างเฟรมพร้อม checksum อยู่ในเอกสาร
- **ข้อมูลขาเข้า:** `package_type` 202 = น้ำหนัก stable, 206 = unstable (ทั้งคู่ decode ด้วย `decodeMeasureData`), 204 = ตอบกลับ unit (`decodeCommandData` เทียบ `0xFE06` แล้วอ่าน unit; worker รับเฉพาะ unit ≤ 3 คือ G/Ml/Lb/Oz) — ดูรายละเอียดคีย์/สูตรในเอกสาร
- **ข้อจำกัด:** เฟรมตัวอย่างทั้งหมดเป็น derived จาก asm; ยังไม่มี raw notification จากตาชั่งจริง; multi-frame (`b2 == 0xFF`), ความหมาย `setWeight`/`setCommand`, battery/device info ของ protocol 110 และ protocol 111/113 ยัง Unknown

### ผลทดสอบ

- ไม่มีการทดสอบกับอุปกรณ์จริง (ไม่มีตาชั่ง/มือถือเชื่อมต่อ) — เอกสารระบุชัดทุกจุดว่าเป็น static analysis
- APK ต้นฉบับ SHA-256 ยังตรง: `44C83D53047A1917DF1BB659CBBF74EA4D57D71C6C96A8DB129C886376913D09`

### ไฟล์ที่สร้าง/แก้ไข

- สร้าง `docs/BLUETOOTH_PROTOCOL.md`
- สร้าง `analysis/**` (สำเนาแตก APK, JADX output, disassembly, tools)
- แก้ไข `PROJECT_AUDIT.md` (ส่วนนี้และ §1/§6/§7/§9/§10)

### ข้อมูลที่ต้องการจากผู้ใช้ / ต่อไป

- ยืนยัน Resources ตาม B3/B4 (ดู §7)
- ใน Phase 3: scan + GATT dump + HCI snoop log จากตาชั่งจริงเพื่อยืนยันว่าเป็น protocol 110 หรือ 111/113 และตรวจสอบเฟรมจริง

---

## 13. สรุปการสร้างโปรเจกต์ Flutter (Scaffold, 2026-12-22)

- **คำสั่ง:** `flutter create --project-name dropa --org com.dropa --platforms android,ios --description "DROPA - smart coffee brewing companion" .` (Flutter 3.50.3 / Dart 3.14.3)
- **ผลลัพธ์:** สร้าง 75 ไฟล์ — `lib/main.dart` (แอปตัวนับเริ่มต้นของ Flutter), `test/widget_test.dart`, `pubspec.yaml` (`name: dropa`, `environment: sdk ^3.14.3`), `android/` (applicationId `com.dropa.dropa`, namespace `com.dropa.dropa`), `ios/` (Runner), `.gitignore`, `.metadata`, `analysis_options.yaml`, `README.md`, `.idea/`
- **ผลทดสอบ:** `flutter analyze` → No issues found; `flutter test` → All tests passed (1 test)
- **ยังไม่ได้ทำ (โดยเจตนา):** ยังไม่เพิ่ม dependency สำหรับ BLE/state/database (`flutter_blue_plus`, `riverpod`, ฯลฯ — `pubspec.yaml` มีเฉพาะที่ template สร้าง: `flutter`, `material_ui`, `cupertino_icons`, `flutter_lints`), ยังไม่วาง Assets รูปภาพ/Device, ยังไม่สร้าง Android build (จะทำเมื่อเริ่ม Phase 1/3), ยังไม่แตะ `Nutridays_1.3.0_APKPure.apk`, `analysis/`, `png/`
- **หมายเหตุ:** `applicationId`/bundle id เป็น `com.dropa.dropa` (ค่าเริ่มต้นจาก `--org com.dropa` + project name) — หากต้องการ bundle id อื่น (เช่น `com.ddrpa.app` หรือชื่อบริษัท) แจ้งได้ก่อน Phase 11; ยังไม่มีการ build iOS (B6 ยังเปิด)

---

## 14. อัปเดต Phase 1 — Reference & Design Spec (2026-12-22, บางส่วน)

- **B3 ปลดแล้ว:** ผู้ใช้ยืนยันให้ใช้ `png/coffee_dripper_server_v4.png` (mockup UI รวม Dripper + Coffee Server, 752×1144) เป็น Reference และจะวาง PNG อุปกรณ์แยกเอง
- **คัดลอก Reference:** `png/coffee_dripper_server_v4.png` → `assets/reference/dropa-drip-reference.png` (สำเนาไบต์ต่อไบต์; ต้นฉบับไม่ถูกแก้ไข/ย้าย) — 107,397 bytes, SHA-256 `B1D34CB803868CC110E7CB23AB1F5F4D48FFF72924B860F4125F4E187DD5CFDE` ตรงกันทั้งต้นทางและปลายทาง
- **Design Spec ฉบับร่าง:** `docs/DESIGN_SPEC.md` — สกัด design tokens (สี `#191919`/`#252525`/`#1D9E75`/`#EFEFEF` ฯลฯ), typography/spacing โดยประมาณจาก Reference, องค์ประกอบหน้า Brew (Device Panel, Metric Cards `Extracted`/`Time`, แถว `Flow`/`Target`, ปุ่ม `Pause`/`Reset`), สถานะที่ยังไม่มีภาพ Reference, และรายการที่รอ B4
- **ยังไม่ได้ทำ (รอ B4):** implement Theme/UI จริง, เพิ่ม Device PNG หรือประกาศ assets ใน `pubspec.yaml`, กำหนด font asset (ยังไม่มีไฟล์และไม่สามารถระบุฟอนต์จากภาพ raster ได้), ทดสอบ UI บนอุปกรณ์จริง
- **ผลทดสอบ:** ยังไม่มีการทดสอบ UI/อุปกรณ์จริง; `flutter analyze` (No issues) และ `flutter test` (All tests passed, 1 test) ยังผ่านหลังการเปลี่ยนแปลงเอกสาร (ไม่ได้แก้โค้ด Flutter)
- **ไฟล์ที่สร้าง/แก้ไขรอบนี้:** `assets/reference/dropa-drip-reference.png` (สำเนาใหม่), `docs/DESIGN_SPEC.md` (ใหม่), `docs/BLUETOOTH_PROTOCOL.md` (ปรับปรุงความถูกต้องหลังตรวจทาน asm/Java), `PROJECT_AUDIT.md` (ส่วนนี้และสถานะ B3/B4)
- **ข้อมูลที่ต้องการจากผู้ใช้:** ไฟล์ PNG อุปกรณ์ Dripper และ Coffee Server แยก (B4) — เมื่อวางใน workspace แล้วจะเริ่ม implement Phase 1 ต่อได้ทันที; แจ้งชื่อไฟล์/ตำแหน่งที่วางได้

---

## 15. ทบทวนความสอดคล้อง Phase 1 — ลบต้นแบบเวกเตอร์ที่ขัดข้อกำหนด Assets (2026-12-22)

- **สิ่งที่พบ:** ในช่วงท้ายของการทำงานรอบนี้ มีการสร้าง Brew screen ต้นแบบที่วาดภาพ Dripper / Coffee Server ขึ้นมาเองด้วย `CustomPainter` (จาก `brew_screen_reference.html` ที่สร้างเอง) พร้อมข้อมูล mock — ไฟล์ที่เกี่ยวข้อง: `docs/BREW_SCREEN_SPEC.md`, `assets/reference/brew_screen_reference.html`, `lib/screens/brew_screen.dart`, `lib/widgets/brew_visual.dart`, `lib/theme/brew_theme.dart`, `test/_preview_test.dart`
- **ข้อขัดแย้ง:** ขัดกับกฎของผู้ใช้ที่ให้ใช้เฉพาะไฟล์ภาพอุปกรณ์ที่ผู้ใช้ให้มา ห้ามสร้างภาพอุปกรณ์ทดแทน/ดัดแปลงรูปทรง และ Reference ใช้เพื่อ layout/composition เท่านั้น; อีกทั้ง B4 ยังไม่ปลด (ยังไม่มี PNG อุปกรณ์แยก) — ต้นแบบดังกล่าวจึงไม่ใช่ Phase 1 ที่ผ่านเกณฑ์
- **การแก้ไข:** ลบไฟล์ต้นแบบทั้งหมดข้างต้น (เป็นไฟล์ที่สร้างในรอบนี้ ไม่ใช่ผลงานเดิมของผู้ใช้) และไม่นำภาพเวกเตอร์หรือข้อมูล mock ไปใช้เป็น UI จริง
- **สถานะโค้ดปัจจุบัน:** `lib/main.dart` เป็น placeholder shell อย่างง่ายที่ระบุว่ากำลังรอ PNG อุปกรณ์ (ไม่มี `Image`, `CustomPaint` หรือตัวเลข mock); `test/widget_test.dart` ทดสอบเฉพาะ shell นี้
- **ผลทดสอบล่าสุด:** `flutter analyze` → No issues found; `flutter test` → All tests passed (1 test) — ยังไม่มีการทดสอบ UI หรืออุปกรณ์จริง
- **ไฟล์ที่คงเหลือและสอดคล้องข้อกำหนด:** scaffold Flutter (`lib/main.dart`, `test/widget_test.dart`, `pubspec.yaml` ฯลฯ), `docs/DESIGN_SPEC.md` (layout/design tokens ที่สกัดจาก Reference), `docs/BLUETOOTH_PROTOCOL.md`, `assets/reference/dropa-drip-reference.png` (สำเนา Reference ของผู้ใช้)
- **ขั้นต่อไป:** ยังติด B4 — รอไฟล์ PNG Dripper และ Coffee Server แยกจากผู้ใช้ก่อนเริ่ม implement UI/Theme/Device Visual จริงใน Phase 1

---

## 16. เปลี่ยนแนวทาง UI เป็น v3 — ยกเลิกกฎภาพอุปกรณ์เดิม (2026-12-23)

**คำสั่งเจ้าของโปรเจกต์ (2026-12-23):** ยกเลิกกฎเดิม *"ห้ามสร้างภาพอุปกรณ์ทดแทน/ดัดแปลงรูปทรง"* และ *"Reference ใช้เพื่อ layout เท่านั้น"*; ให้อ่าน `docs/ui_v3/` ทั้ง 3 ไฟล์ แก้กฎเก่าในเอกสารโปรเจกต์ให้ตรงกัน; ก่อนเขียนโค้ดให้สรุปแผนและข้อที่ขัดกันเพื่อยืนยัน; จากนั้นทำทีละขั้น (1) พื้นหลังและไฟ (2) อุปกรณ์ (3) เกจและตัวเลข (4) เลือกรูปพื้นหลัง; จบแต่ละขั้นถ่าย screenshot เทียบกับภาพเป้าหมาย; **ห้ามแก้ Bluetooth, Brewing Engine และ Animation เดิม**

### 16.1 กฎที่มีผลบังคับใช้ (แทนที่กฎเดิมทั้งหมดเรื่อง UI)

- สเปคหลัก: `docs/ui_v3/DROPA_UI_V3_SPEC.md` — **มีผลเหนือ `docs/DESIGN_SPEC.md` และสเปค UI เก่าทั้งหมด**
- วาด Dripper, Server, ตาชั่ง, ขาตั้ง และโคมไฟ เป็น vector ด้วย `CustomPainter` ตามรูปทรง สี และสัดส่วนใน `docs/ui_v3/dropa_brew_ui_v3.html` ได้ (ผืนวาด 360×450)
- ภาพเป้าหมาย: `docs/ui_v3/dropa_brew_ui_v3.png`
- ห้ามลบไฟล์ UI ใหม่โดยไม่ถามก่อน
- องค์ประกอบ: พื้น `#050506`, ลำแสง `#FFF1D6`, เกจเส้นเดียว (น้ำหนัก/target, ส้ม `#FF5A1F`, เกินเป้า +5 g เป็น `#FF2D3D`), ตัวเลขน้ำหนักใหญ่, เวลา, อัตราส่วน (ซ้าย), flow (ขวา), เหยือกมีขีดทุก 50 g (เลข 100/200/300) และเส้น target สีเขียว
- พฤติกรรม: แตะโคม = ปิด/เปิดแสง (พื้นที่แตะ ≥48dp); กดค้างพื้นหลัง = เลือกรูปจากคลัง (`image_picker`), `BoxFit.cover` + ดำ 55%, มีตัวเลือกกลับพื้นดำ; จำรูปและสถานะไฟ (คัดลอกรูปเข้าโฟลเดอร์แอป + `shared_preferences`); ค่า 3.5 g/s, dose 16 g, target 250 g ในต้นแบบเป็น mock เท่านั้น แอพจริงรับจากระบบ
- ห้ามแก้: Bluetooth, Brewing Engine, และตรรกะ Animation เดิมที่ทำงานอยู่
- **B4 ปิด (ยกเลิก):** ไม่ต้องรอ PNG อุปกรณ์แยกอีกต่อไป; กฎ "Reference ใช้เพื่อ layout เท่านั้น" ถูกยกเลิก — `docs/DESIGN_SPEC.md` ถูกทำเครื่องหมาย SUPERSEDED และแก้กฎเก่าให้ชี้มายัง v3 แล้ว

### 16.2 ไฟล์ `docs/ui_v3/` (3 ไฟล์)

| ไฟล์ | ที่มา |
| --- | --- |
| `docs/ui_v3/DROPA_UI_V3_SPEC.md` | สำเนาไฟล์ที่ผู้ใช้แนบ (2,391 bytes) — ไม่แก้ไขเนื้อหา |
| `docs/ui_v3/dropa_brew_ui_v3.html` | สำเนาไฟล์ที่ผู้ใช้แนบ (7,397 bytes) — ไม่แก้ไขเนื้อหา |
| `docs/ui_v3/dropa_brew_ui_v3.png` | **สร้างใหม่จาก HTML** (430×592 px, SHA-256 `CCBB5B251A7F5D89EA66219715C32A2789BA075D9CDC8E52195E8790905DA2B2`) — ไฟล์ PNG ต้นฉบับไม่ได้แนบมาเป็นไฟล์บนดิสก์ (มีเฉพาะภาพในแชท) และก่อนหน้านี้ไม่มีโฟลเดอร์ `docs/ui_v3/` ใน workspace; render ด้วย Chrome headless ที่สถานะ `?w=131.4` (weight 131.4, target 250, time 00:00, ratio 1:8.2, flow 0.0, ปุ่ม Pause) แล้วครอปเฉพาะ `.w` (กว้าง 430) — เนื้อหาตรงกับภาพเป้าหมายที่ผู้ใช้แนบ หากผู้ใช้มีไฟล์ PNG ต้นฉบับสามารถวางทับได้ |

### 16.3 สถานะโค้ดปัจจุบัน (อัปเดต 2026-12-23 — ลงมือตามคำยืนยันแล้ว)

- **ลบไฟล์ UI เดิมตามคำยืนยัน C1 แล้ว:** `lib/screens/brew_screen.dart`, `lib/widgets/brew_device_panel.dart`, `lib/theme/dropa_theme.dart`, `lib/utils/brew_format.dart`, `assets/images/brew_device_base.png`, `tool/build_brew_assets.ps1`, `test/widget_test.dart` (และโฟลเดอร์ที่ว่าง); ลบ asset entry เดิมออกจาก `pubspec.yaml`
- **เก็บไว้ตาม C2:** `lib/state/demo_brew_controller.dart` (ไม่แก้ไข logic) และ `lib/models/brew_status.dart` (enum ที่ controller import)
- **สร้างใหม่ UI v3:** `lib/ui_v3/` (รายการไฟล์ใน §16.7), `lib/main.dart` ชี้มาที่ `BrewV3Screen`
- **Dependencies ที่เพิ่ม (ขั้น 4 ตาม C6):** `image_picker ^1.2.4`, `shared_preferences ^2.5.6`, `path_provider ^2.1.7`; iOS `Info.plist` เพิ่ม `NSPhotoLibraryUsageDescription`
- **ไม่มีการแก้ไข:** `docs/BLUETOOTH_PROTOCOL.md`, `analysis/`, `Nutridays_1.3.0_APKPure.apk`, `png/coffee_dripper_server_v4.png`, `assets/reference/dropa-drip-reference.png`, `docs/ui_v3/` ทั้ง 3 ไฟล์, `docs/DESIGN_SPEC.md`, `lib/state/demo_brew_controller.dart` — ไม่มี Brewing Engine หรือ BLE transport ในโค้ดแอป ณ ขณะนี้
- ไม่มี `AGENTS.md` ใน workspace (ไม่มีกฎเก่าในไฟล์นั้นให้แก้)

### 16.4 แผนงาน v3 ที่ลงมือทำ (ทั้ง 4 ขั้นเริ่มพร้อมกันในโค้ด แต่ถ่าย screenshot แยกทีละขั้น)

1. **ขั้น 1 — พื้นหลังและไฟ:** โครงหน้าจอ v3 ใหม่ (`lib/ui_v3/`), พื้น `#050506`, ลำแสงสองชั้น + สระแสง `#FFF1D6`, โคมไฟ + หลอดไฟ, แตะโคม (พื้นที่แตะ ≥48dp) เปิด/ปิดแสง + จำสถานะ
2. **ขั้น 2 — อุปกรณ์:** Dripper, Server/เหยือก (ที่จับ, ขีดบอกปริมาตร, เส้น target เขียว), ขาตั้ง, ตาชั่ง + จอแสดงผล, ฐาน, คลื่นผิวน้ำ, stream — วาดด้วย `CustomPainter` ตามพิกัด/สี/ลำดับใน HTML
3. **ขั้น 3 — เกจและตัวเลข:** เกจอาร์กเส้นเดียว (track + arc `#FF5A1F` / `#FF2D3D` เมื่อเกินเป้า +5 g), ตัวเลขน้ำหนักใหญ่, บรรทัด `g จาก 250 g · mm:ss`, อัตราส่วนซ้าย, flow ขวา, ปุ่ม `Pause`/`Play` / `Reset` / `พื้นดำ`
4. **ขั้น 4 — เลือกรูปพื้นหลัง:** กดค้างพื้นหลัง 600 ms เพื่อเลือกรูป (`image_picker`), แสดง `BoxFit.cover` + ดำ 55%, ปุ่มกลับพื้นดำ, คัดลอกรูปเข้าโฟลเดอร์เอกสารแอพ + จำด้วย `shared_preferences`, จำสถานะไฟด้วย `shared_preferences`

### 16.5 คำยืนยันของผู้ใช้ (2026-12-23) — แทนข้อเสนอเดิม C1–C7

| # | คำตอบ / ข้อสรุปที่ใช้ |
| --- | --- |
| C1 | **"ลบไฟล์ UI เดิมทั้งหมด"** — ลบไฟล์ UI Phase 1 เดิม (รายการ §16.3) แล้วสร้าง v3 ใหม่ทั้งหมด; `lib/state/demo_brew_controller.dart` เก็บไว้เพราะ C2 สั่งให้ใช้ตัวเดิม |
| C2 | **"ใช้ DemoBrewController เดิม + วาดแอนิเมชัน v3 ใหม่"** — ไม่แก้ logic ของ `demo_brew_controller.dart`, BLE, engine หรือ HTML; นำพฤติกรรมการวาด (arc, wave, stream dash, จับเวลา/phase) จาก HTML มาไว้ใน painter/หน้าจอ v3 |
| C3 | **"จริง = ค่าว่าง + Demo แยกป้าย"** — Real Scale Mode (ค่าเริ่มต้น) แสดงค่าว่างที่ซื่อตรง: น้ำหนัก `0.0`, จอตาชั่ง `--.-`, อัตราส่วน `--`, flow `--`, บรรทัดรอง `รอเชื่อมต่อตาชั่ง`, ปุ่ม Play/Reset กดไม่ได้, ไม่มี arc/ของเหลว/เส้น target; โหมด Demo แยกป้าย DEMO ชัดเจน ใช้ค่า 131.4 g / target 250 g / dose 16 g / 3.5 g/s สำหรับเทียบภาพ |
| C4 | ทำตามภาพเป้าหมาย: แถวปุ่ม 3 ปุ่ม `Pause`/`Play` · `Reset` · `พื้นดำ`; ไม่มีปุ่มสลับโหมดในแถวปุ่ม — ป้ายสลับโหมด `REAL · OFFLINE` / `DEMO` อยู่มุมซ้ายบน (pill badge) และแสดง `DEMO` เฉพาะตอนอยู่โหมด demo |
| C5 | **"Flutter render harness 430×592"** — ถ่าย screenshot ต่อขั้นด้วย `flutter test` ที่ 430×592 logical px โหลดฟอนต์จริง (ไม่ใช่ Ahem) แล้วบันทึกไฟล์ + เทียบกับภาพเป้าหมาย; **ไม่ใช่การทดสอบบนอุปกรณ์จริง** |
| C6 | **"เพิ่ม dependency ขั้น 4 + ใช้ฟอนต์ระบบ"** — เพิ่ม `image_picker`, `shared_preferences`, `path_provider`; ใช้ฟอนต์แพลตฟอร์ม (Android จะเรนเดอร์ Noto Sans Thai) จนกว่าจะมีไฟล์ฟอนต์ส่งมา |
| C7 | ภาพเป้าหมาย `docs/ui_v3/dropa_brew_ui_v3.png` สร้างจากการ render HTML (`?w=131.4`) เพราะไม่มีไฟล์ PNG บนดิสก์ — ถ้าผู้ใช้มีไฟล์ต้นฉบับวางทับได้ |

### 16.6 ไฟล์ v3 ที่สร้าง/แก้ (2026-12-23)

| ไฟล์ | หน้าที่ |
| --- | --- |
| `lib/ui_v3/brew_v3_tokens.dart` | สี (`BrewV3Colors`) และ text style (`BrewV3Typography`) ตาม HTML |
| `lib/ui_v3/brew_v3_state.dart` | `BrewViewState` (immutable presentation state) + สูตร/รูปแบบข้อความตาม HTML (`arcFraction`, `showArc`, `isOverTarget`, `liquidY`, `weightText`, `subtitle`, `ratioText`, `flowText`), `BrewViewState.realOffline()` |
| `lib/ui_v3/brew_v3_painters.dart` | `BackgroundLightPainter` (beam นอก opacity .6 + beam ใน + สระแสง), `LampPainter` (โคม + หลอด on/off), `GaugePainter` (track + arc + ข้อความทั้งหมด), `DevicePainter` (ฐาน/ตาชั่ง/จอ/ขาตั้ง/ที่จับ/เหยือก/ของเหลว/stream/เส้น target/ขีด/Dripper/ห่วงรองรับ) |
| `lib/ui_v3/brew_v3_view.dart` | `BrewV3Scene` (เลเยอร์ตามลำดับ HTML + hit area โคม ≥48dp + ป้ายโหมด), `BrewV3Controls` (3 ปุ่ม), `BrewV3View` (layout 360×450 กว้างสุด 430 + แถวปุ่ม), `BrewV3Layers` (สำหรับ screenshot แยกขั้น) |
| `lib/ui_v3/brew_v3_screen.dart` | `BrewV3Screen` — ต่อ `DemoBrewController` เดิม (ไม่แก้) + `AnimationController` สำหรับ phase คลื่น/stream, สลับ Real/Demo, แตะโคม, กดค้างพื้นหลัง 600 ms, ปุ่มพื้นดำ, โหลด/บันทึกสถานะ |
| `lib/ui_v3/brew_v3_background_store.dart` | `BrewBackgroundStore` (boundary) + `DeviceBrewBackgroundStore` (`image_picker`, `path_provider`, `shared_preferences`; คัดลอกรูปเข้าโฟลเดอร์เอกสารแอพ, ลบไฟล์เก่า, ตรวจไฟล์หาย) |
| `lib/main.dart` | ชี้ `home` ไปที่ `BrewV3Screen` (โหมดจริงเป็นค่าเริ่มต้น) |
| `pubspec.yaml`, `ios/Runner/Info.plist`, `android/gradle.properties` | เพิ่ม 3 dependencies, คำอธิบายสิทธิ์คลังรูปภาพ iOS, ปิด `kotlin.incremental` เป็น workaround ของ cache error บน Windows เครื่องนี้ |
| `test/ui_v3/test_support.dart` | โหลดฟอนต์จริงสำหรับ harness (Tahoma/Tahoma Bold + Consolas จาก Windows — ใช้เฉพาะเทสต์) |
| `test/ui_v3/render_screens_test.dart` | render harness 430×592 บันทึก PNG ต่อขั้น + สถานะโคมปิด/Real offline |
| `test/ui_v3/brew_v3_state_test.dart`, `test/ui_v3/brew_v3_screen_test.dart` | unit/widget tests (สี, สูตรเกจ, เกินเป้า +5 g, รูปแบบตัวเลข, ความซื่อตรง Real, การแยก Demo, โคม ≥48dp + จำสถานะ, กดค้าง 600 ms + cover + shade 55% + พื้นดำ + จำรูป) |
| `docs/ui_v3/progress/*.png` | screenshot ผลลัพธ์แต่ละขั้น (ผลจาก harness) |

### 16.7 ผลการทดสอบ (2026-12-23)

- `flutter analyze` → **No issues found**
- `flutter test test/ui_v3/brew_v3_state_test.dart test/ui_v3/brew_v3_screen_test.dart --timeout 60s` → **11 passed**
- `flutter test test/ui_v3/render_screens_test.dart --timeout 90s` → **5 passed**; ไฟล์ที่ได้ (430×592):
  - `docs/ui_v3/progress/step1_background_light.png` — ขั้น 1 (พื้นหลัง + ลำแสง + โคม + สระแสง)
  - `docs/ui_v3/progress/step2_device.png` — ขั้น 2 (เพิ่มอุปกรณ์ทุกชิ้น; ยังไม่มีเกจ/ตัวเลข/ปุ่ม ตามขั้น)
  - `docs/ui_v3/progress/step3_gauge_numbers.png` — ขั้น 3 (ครบทั้งหน้าจอ + ปุ่ม 3 ปุ่ม + ป้าย DEMO)
  - `docs/ui_v3/progress/step4_background_image.png` — ขั้น 4 (รูปทดสอบสังเคราะห์ + shade ดำ 55% + `BoxFit.cover`)
  - `docs/ui_v3/progress/extra_lamp_off.png`, `extra_real_offline.png` — สถานะโคมปิด และ Real Scale Mode ออฟไลน์
- `flutter test --timeout 90s` → **16 passed** (6 state + 5 widget/screen + 5 render harness)
- `flutter build apk --debug` → **สำเร็จ** `build\app\outputs\flutter-apk\app-debug.apk` (164 MB, debug)
  - ครั้งแรก build ล้มที่ `:image_picker_android:compileDebugKotlin` / `:shared_preferences_android:compileDebugKotlin` ด้วย `Could not close incremental caches ...` (ปัญหา Kotlin incremental cache บน Windows เครื่องนี้ ไม่ใช่โค้ดแอป) — แก้โดยเพิ่ม `kotlin.incremental=false` ใน `android/gradle.properties` (พร้อมคอมเมนต์อธิบาย) แล้ว `flutter build apk --debug` ผ่าน
- **หมายเหตุ:** `android/gradle.properties` ถูกแก้เพิ่ม 1 บรรทัด (`kotlin.incremental=false`) — ไม่เกี่ยวกับ BLE/engine/animation
- **ข้อจำกัดของ harness:** เป็น `flutter test` บน Windows ไม่ใช่การรันบนอุปกรณ์/emulator จริง; ฟอนต์ใน harness คือ Tahoma/Consolas (ไม่ใช่ Noto Sans Thai ของ Android) ตัวเลข/ตัวอักษรจึงต่างจากภาพเป้าหมายเล็กน้อย; ภาพ step 3–4 มีป้าย DEMO เพิ่มจากภาพเป้าหมายตาม C3/C4; รูปในขั้น 4 เป็นภาพสังเคราะห์ไว้ทดสอบ shade/cover ไม่ใช่รูปถ่ายจริง
- **ข้อจำกัดที่ยังไม่ได้ทดสอบจริง:** `image_picker` (เปิดคลังภาพจริง), `path_provider` + `shared_preferences` บน Android/iOS จริง, การแตะ/กดค้างบนหน้าจอสัมผัสจริง (ในเทสต์ใช้ gesture จำลองกับ fake store)

### 16.8 ข้อค้าง / ขั้นต่อไป

- รอทดสอบบนอุปกรณ์ Android จริง (B5): เปิดคลังภาพ, เลือกรูป, ปิด/เปิดแอพแล้วรูป+สถานะโคมยังอยู่, พื้นดำลบไฟล์จริง
- ยังไม่มี BLE transport / Brewing Engine จริง — Real Scale Mode แสดงค่าว่างตามเจตนา; ค่า dose 16 g และเพดานภาพ 300 g เป็นค่าต้นแบบของหน้าจอ v3 (ระบุใน `brew_v3_state.dart` ว่าต้องรับจากระบบเมื่อมี engine)
- B6 (build iOS ต้องมี macOS/CI) ยังเปิดอยู่
- หากต้องการให้ screenshot ตรงฟอนต์เป้าหมาย (Noto Sans Thai) ต้องมีไฟล์ฟอนต์ + สิทธิ์การใช้งาน; ปัจจุบันใช้ฟอนต์แพลตฟอร์ม

### 16.9 อัปเดตงาน 1 — หน้า Brew: กราฟประวัติ, ปุ่ม Start/Stop, จอเล็กเลื่อนลง (2026-12-23)

- **กราฟประวัติการชง** (`lib/ui_v3/brew_v3_chart.dart` ใหม่): การ์ด `BrewV3ChartCard` อยู่ใต้แถวปุ่ม (พื้นที่ว่างด้านล่าง) ไม่แตะ/ไม่ย้ายฉาก v3 เดิม
  - เส้นน้ำหนักสีส้ม `#FF5A1F` + พื้นไล่สีส้มอ่อนลงโปร่งใส อ่านแกนซ้าย `g`
  - เส้น flow สีเขียว `#3DDC97` อ่านแกนขวา `g/s`
  - เส้นเป้าหมาย dashed `target 250 g` (อ่านแกนซ้าย) + แกนเวลา `mm:ss`
  - แตะหรือลากแนวนอนบนกราฟเพื่อดูค่าย้อนหลัง (เวลา, น้ำหนัก g, flow g/s) พร้อมเส้น crosshair และจุด marker; แตะขวาสุดได้จุดล่าสุด
  - สถานะว่าง: Real = `ยังไม่มีข้อมูลการชง`; Demo ก่อนกด Start = `กด Start เพื่อเริ่มบันทึกกราฟ`
  - **ที่มาข้อมูล:** เฉพาะ Demo Mode บันทึกจาก `DemoBrewController` เดิม (ไม่แก้ controller) ทุก 250 ms + จุดหยุด/จบ/เริ่มต่อ; Reset ล้างประวัติ; Real Scale Mode ส่ง `BrewChartData.empty` เสมอ (ไม่มีข้อมูล demo หลุดเข้าจอจริง) — ยังไม่มีข้อมูลจริงจาก BLE/engine
- **ปุ่มหลักเป็น Start/Stop** (`brew_v3_state.dart`): `kBrewV3StartLabel = 'Start'`, `kBrewV3StopLabel = 'Stop'`; ระหว่างชงแสดง `Stop` นอกนั้นแสดง `Start` (รวม Real offline และสถานะหยุดชั่วคราว/จบการชง) — เปลี่ยนเฉพาะข้อความปุ่ม ไม่แตะ logic `DemoBrewController`
- **จอเล็กเลื่อนลง ไม่บีบอุปกรณ์** (`brew_v3_view.dart`): หน้าเป็น `SingleChildScrollView` เสมอ, ขนาดฉากยังคิดจากความกว้างอย่างเดียว (`360:450`, กว้างสุด 430) ไม่ขึ้นกับความสูงวิวพอร์ต จึงไม่ถูกบีบให้เตี้ยลง; เพิ่ม key `brew-scroll-view`, `brew-scene`; ปรับ legend กราฟให้ยืดหยุ่น (ไม่ล้นที่กว้าง 320)
- **ไฟล์ที่เพิ่ม/แก้:** `lib/ui_v3/brew_v3_chart.dart` (ใหม่), `brew_v3_screen.dart` (ต่อกราฟ + Start/Stop + reset), `brew_v3_state.dart` (ค่าคงที่/ป้าย Start/Stop), `brew_v3_view.dart` (กราฟ + scroll); เทสต์ `test/ui_v3/brew_v3_chart_test.dart` (ใหม่), `brew_v3_screen_test.dart`, `brew_v3_state_test.dart`, `render_screens_test.dart`
- **ผลทดสอบ (2026-12-23):**
  - `flutter analyze` → **No issues found**
  - `flutter test --timeout 90s` → **24 passed** (5 chart unit + 6 state + 7 widget/screen + 6 render harness)
  - `flutter build apk --debug` → **สำเร็จ** `build\app\outputs\flutter-apk\app-debug.apk` (191,684,537 bytes, debug)
  - screenshot ใหม่/อัปเดต: `docs/ui_v3/progress/extra_chart_demo.png` (430×840: ฉาก + ปุ่ม Start/Stop + กราฟมีข้อมูล demo สังเคราะห์), `extra_chart_selected.png` (430×300: แตะดูค่าย้อนหลัง `ที่ 00:33 · น้ำหนัก 115.5 g · flow 3.0 g/s`), `step3_gauge_numbers.png` / `step4_background_image.png` (ปุ่มเปลี่ยนเป็น Stop ตามที่สั่ง); `step1_background_light.png` / `step2_device.png` ไบต์เท่าเดิมทุกไฟล์ (ดีไซน์ส่วนอื่นไม่เปลี่ยน)
- **ยังไม่ทดสอบ:** การแตะ/ลากกราฟบนจอสัมผัสจริง, การเลื่อนบนมือถือจริง (เทสต์ใช้ gesture จำลอง; กราฟใช้ข้อมูล demo สังเคราะห์ใน harness)
- ไม่แก้ไข `demo_brew_controller.dart`, BLE, engine, animation logic เดิม หรือไฟล์ protected (ตรวจ SHA-256 เดิมครบ: protocol `3138CDFC899CFDD3`, APK `44C83D53047A1917`, v3 spec `DC146CE76644CC16`, html `8BAFB0A90AF8317F`, target png `CCBB5B251A7F5D89`, controller `6EF7A54AE0DFDC12`)

### 16.10 อัปเดตงาน 2 — Bluetooth Phase 3: ปุ่ม "เชื่อมต่อ", ขอสิทธิ์, รายการอุปกรณ์, services/characteristics และบันทึก raw packet ที่ส่งออกได้ (2026-12-23)

- **การตัดสินใจ dependency (เลี่ยงสัญญาอนุญาตเชิงพาณิชย์):** ไม่ใช้ `flutter_blue_plus 2.3.17` (ต้องซื้อlicense เพื่อ ব্যবহারเชิงพาณิชย์ และ `connect` บังคับพารามิเตอร์ `License`) และไม่ใช้ `permission_handler`; เปลี่ยนมาใช้ **`universal_ble ^3.5.1` (BSD-3-Clause)** สำหรับ BLE และ **`share_plus ^13.3.1`** สำหรับส่งออกไฟล์ (ใช้ `path_provider` เดิมเขียนไฟล์) — `pubspec.yaml`/`pubspec.lock` สะท้อนเฉพาะ dependency ชุดนี้
- **ปุ่ม "เชื่อมต่อ" แทนป้าย `REAL · OFFLINE`** (`lib/ui_v3/brew_v3_view.dart`): Real Scale Mode แสดงปุ่ม pill `เชื่อมต่อ` (จุดส้ม + ข้อความ; key `brew-connect-button`) เปิดหน้า Bluetooth; **คงปุ่ม `DEMO` เล็ก ๆ ข้างปุ่มเชื่อมต่อ** เพื่อไม่ให้ทางเข้า Demo Mode หายไป (ป้าย DEMO ชัดเจนเหมือนเดิม; ใน Demo Mode แสดงเฉพาะชิป `DEMO` เดิม แตะเพื่อกลับ Real) — เป็นการตีความคำสั่ง "แทนป้าย REAL · OFFLINE" โดยรักษาการเข้าถึง Demo ที่ผู้ใช้ยืนยันไว้ (C2/C3)
- **สถาปัตยกรรม BLE (ไม่มีการเขียนคำสั่งไปตาชั่ง):**
  - `lib/ble/ble_models.dart` — โมเดล `BleDeviceInfo`, `BleServiceInfo`, `BleCharacteristicInfo`, `BleRawPacket` (seq, เวลา, service/characteristic UUID, source, bytes + hex), probe/error, UUID helper
  - `lib/ble/ble_gateway.dart` — boundary `BleGateway` **ไม่มี method เขียน/ส่งคำสั่งใด ๆ** (มีแค่ scan, connect/disconnect, discoverServices, subscribe, readCharacteristic, streams)
  - `lib/ble/universal_ble_gateway.dart` — ตัวจริงผ่าน `universal_ble`: `subscribeNotifications`/`subscribeIndications` (CCCD มาตรฐานของ GATT เพื่อรับแจ้งเตือน) และ `read` แบบอ่านครั้งเดียว; ไม่มี write/command ใดในไฟล์
  - `lib/ble/ble_export.dart` — `BleExportStore` + `DeviceBleExportStore` เขียน JSON ที่ `app documents/ble_exports/dropa_ble_<ชื่ออุปกรณ์>_<เวลา>.json` แล้วเปิด share sheet ผ่าน `share_plus`; `buildBleExportJson` เก็บ device, services/characteristics/properties, packet ทุกตัว (hex/bytes/timestamp) และ note ว่าไม่มีการส่งคำสั่งเขียน/ยังไม่ตีความเป็นน้ำหนัก; ถ้า share ล้มเหลวจะยังรายงาน path ที่บันทึกไว้
  - `lib/ble/ble_connect_controller.dart` — `BleConnectController` (`ChangeNotifier`): ตรวจ/ขอสิทธิ์ → ตรวจ adapter → สแกน 15 วิ (หยุดเอง/กดหยุดได้) → เลือกอุปกรณ์ → connect (timeout 20 วิ) → discover services/characteristics → subscribe notify/indicate → ทดลองอ่านเฉพาะ characteristic ที่ `read` ได้ (read-only probe) → บันทึก packet; เก็บได้สูงสุด 5,000 packet ต่อ session แล้วนับ `droppedPackets`; รองรับ permission denied / Bluetooth off / unsupported / link lost / failed และ export/clear
  - `lib/ui_v3/ble_connect_page.dart` — หน้า "เชื่อมต่อตาชั่ง": safety note ว่า Real ยังไม่แสดงน้ำหนักจนยืนยัน packet และไม่ส่งคำสั่งเขียน; รายการอุปกรณ์ (ชื่อ, id, RSSI), สถานะ/ปุ่มลองใหม่/ขอสิทธิ์อีกครั้ง/สแกนอีกครั้ง; หน้าหลังเชื่อมต่อแสดง services/characteristics + property chips (`READ`, `NOTIFY`, `INDICATE`, `WRITE`, `WRITE NO RSP`, ฯลฯ) + สถานะสมัครรับ/อ่าน, ปุ่มตัดการเชื่อมต่อ/เชื่อมต่อใหม่, รายการ packet ดิบ (ลำดับ/เวลา/source/characteristic/ความยาว/hex), ปุ่มล้าง และปุ่ม `ส่งออก`
  - `lib/ui_v3/brew_v3_screen.dart` — เพิ่ม `_openBleConnect()` เปิดหน้า BLE; หน้า BLE เป็นเจ้าของ session (ออกจากหน้าจะตัดการเชื่อมต่อ) — **Real Scale Mode ยังคงเป็นค่าว่าง/placeholders เดิม ไม่นำ packet มาแสดงเป็นน้ำหนักหรือไหล**
- **สิทธิ์แพลตฟอร์ม:** `android/app/src/main/AndroidManifest.xml` เพิ่ม `BLUETOOTH_CONNECT`, `BLUETOOTH_SCAN` (`neverForLocation`), `BLUETOOTH`/`BLUETOOTH_ADMIN` (maxSdk 30), `ACCESS_COARSE_LOCATION` (maxSdk 28), `ACCESS_FINE_LOCATION` (maxSdk 30) และ `<uses-feature android:name="android.hardware.bluetooth_le" android:required="false"/>`; `ios/Runner/Info.plist` เพิ่ม `NSBluetoothAlwaysUsageDescription`, `NSBluetoothPeripheralUsageDescription` — ตรวจใน APK ที่ build แล้วด้วย `aapt dump permissions` พบสิทธิ์ Bluetooth ครบ
- **ไฟล์ที่เพิ่ม/แก้:** `lib/ble/{ble_models,ble_gateway,universal_ble_gateway,ble_export,ble_connect_controller}.dart` (ใหม่), `lib/ui_v3/ble_connect_page.dart` (ใหม่), `brew_v3_view.dart`, `brew_v3_screen.dart`, `AndroidManifest.xml`, `Info.plist`, `pubspec.yaml`, `pubspec.lock`; เทสต์ `test/ble/fake_ble_gateway.dart` (fake boundary + ข้อมูล GATT ตัวอย่าง), `test/ble/ble_connect_controller_test.dart` (ใหม่), `test/ui_v3/ble_connect_page_test.dart` (ใหม่), `brew_v3_screen_test.dart` (อัปเดตป้าย), `render_screens_test.dart` (capture เพิ่ม)
- **ผลทดสอบ (2026-12-23):**
  - `flutter analyze` → **No issues found**
  - `flutter test --timeout 90s` → **40 passed** (ชุดเดิม 24 = 5 chart + 6 state + 7 widget/screen + 6 render harness; ใหม่ 16 = 11 BLE controller unit + 4 หน้า BLE widget + 1 render harness)
  - `flutter build apk --debug` → **สำเร็จ** `build\app\outputs\flutter-apk\app-debug.apk` (198,233,881 bytes, debug, 2026-12-23 22:00:57)
  - screenshot ใน `docs/ui_v3/progress/`: `extra_real_offline.png` (อัปเดตtop-left เป็น `● เชื่อมต่อ` + `DEMO`), `extra_ble_scan_list.png` (430×840: safety note, สถานะพบ 2 อุปกรณ์, รายการ DROP Scale / อุปกรณ์ไม่ทราบชื่อ — fake gateway + ข้อมูลสังเคราะห์), `extra_ble_connected.png` (430×900: services/characteristics + property chips + packet log hex — fake gateway + synthetic bytes, ไม่ใช่ข้อมูลตาชั่งจริง); `step1_background_light.png`, `step2_device.png`, `extra_chart_demo.png`, `extra_chart_selected.png` ไบต์เดิม
- **ข้อจำกัด/ยังไม่ทดสอบบนอุปกรณ์จริง:** ยังไม่ได้ทดสอบกับตาชั่งจริงหรือมือถือจริง (need real Android/iOS device + scale: ตรวจ prompt สิทธิ์ Android 12+/iOS, การสแกนพบอุปกรณ์, การเชื่อมต่อ, services/characteristics จริง, รูปแบบ notification/indication จริง, การ export/share sheet จริง); ยังไม่ตีความ packet เป็นน้ำหนัก (ตามข้อกำหนด Real Scale Mode ต้องว่างจนยืนยันรูปแบบ packet จาก log จริง); `subscribeNotifications/Indications` ใช้การเขียน CCCD มาตรฐานของ GATT เท่านั้น ไม่มีคำสั่ง/ค่าที่เขียนลง characteristic ของตาชั่ง; หน้า BLE ปิดการเชื่อมต่อเมื่อออกจากหน้า; ตรวจ SHA-256 ไฟล์ protected เดิมครบ (protocol `3138CDFC899CFDD3`, APK `44C83D53047A1917`, v3 spec `DC146CE76644CC16`, html `8BAFB0A90AF8317F`, target png `CCBB5B251A7F5D89`, controller `6EF7A54AE0DFDC12`)

### 16.11 ไอคอนแอป (flutter_launcher_icons) และชื่อแอป DROPA (2026-12-23)

- **ไฟล์ไอคอนที่ผู้ให้มา:** บันทึกเป็น `assets/icon/dropa_icon_1024.png` (1024×1024) และ `assets/icon/dropa_icon_foreground.png` (1024×1024) จากไฟล์แนบของผู้ใช้; แปลงเป็น PNG แบบ lossless (ไฟล์แนบมาเป็น JPEG — พิกเซลตรงกับที่แนบ)
- **ตั้งค่าใน `pubspec.yaml`:** เพิ่ม dev dependency `flutter_launcher_icons ^0.14.4` และบล็อก `flutter_launcher_icons` ตามที่ระบุ: `image_path: assets/icon/dropa_icon_1024.png`, `adaptive_icon_background: "#0B0B0D"`, `adaptive_icon_foreground: assets/icon/dropa_icon_foreground.png` (เพิ่ม `android: true`, `ios: true`, `remove_alpha_ios: true`)
- **ผลการสร้าง (`flutter pub run flutter_launcher_icons`):**
  - Android: `mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png` ใหม่, `drawable-*/ic_launcher_foreground.png`, `mipmap-anydpi-v26/ic_launcher.xml` (adaptive icon ชี้ `@color/ic_launcher_background` + foreground inset 16%), `values/colors.xml` (`ic_launcher_background = #0B0B0D`); `AndroidManifest.xml` ใช้ `android:icon="@mipmap/ic_launcher"` เดิม
  - iOS: `ios/Runner/Assets.xcassets/AppIcon.appiconset/*` ทั้งชุดถูกสร้างใหม่ (รวม 1024×1024)
- **ชื่อแอป:** `android:label="DROPA"` ใน `AndroidManifest.xml`; `CFBundleDisplayName = DROPA` และ `CFBundleName = DROPA` ใน `ios/Runner/Info.plist` (MaterialApp title เป็น `DROPA` อยู่แล้ว)
- **ผลตรวจ (2026-12-23):**
  - `flutter analyze` → **No issues found**
  - `flutter build apk --debug` → **สำเร็จ** `build\app\outputs\flutter-apk\app-debug.apk` (198,239,862 bytes, 2026-12-23 22:28:17)
  - `aapt dump badging` → `application-label:'DROPA'`, `application: label='DROPA' icon='res/mipmap-anydpi-v26/ic_launcher.xml'`; ใน APK มี `mipmap-*/ic_launcher.png`, `drawable-*/ic_launcher_foreground.png`, `mipmap-anydpi-v26/ic_launcher.xml`
- **ไม่แก้ส่วนอื่น:** ไม่แตะโค้ด Dart, ดีไซน์, BLE, protected files (hash เดิมครบ); ยังไม่ได้ทดสอบการแสดงไอคอนบน launcher เครื่องจริง

### 16.12 ระบบพื้นหลัง 10 ธีม + รูปจากคลัง + สีเอง (กดค้างที่พื้นหลัง) (2026-12-23)

- **ข้อกำหนด:** `docs/DROPA_THEMES.md` (คัดลอกจากไฟล์ที่ผู้ใช้อัปโหลด, 3,228 bytes, SHA-256 ขึ้นต้น `3C11E3E2A4891F23`) — แทนพฤติกรรมเดิม "กดค้าง = เปิดแกลเลอรีทันที" และแทนปุ่ม `พื้นดำ`
- **ไฟล์ใหม่:**
  - `lib/ui_v3/brew_v3_themes.dart` — โมเดล/inpainter ของธีม: `BrewBackgroundTheme` + เลเยอร์ sealed (`solid`, `glow`, `linear`, `radialEllipse`, `grid`), `kBrewV3...` รายการ 10 ธีมตามลำดับสเปก, `BrewBackgroundPainter` (วาดด้วย Flutter gradients/CustomPainter ล้วน ไม่มีไฟล์รูป), `BrewBackgroundSelection` (`theme` / `image` / `custom`, ค่าเริ่มต้น `studioBlack` ธีม 1), `customColorUsesDarkText` (`0.3R + 0.59G + 0.11B > 140`), `kBrewV3LightTextColor = #2A1D14`
  - `lib/ui_v3/brew_v3_appearance.dart` — พาเลตต์ `BrewV3Appearance.dark` (เดิม) / `.light` (ตัวเลข/ป้าย/กราฟ/เส้นกริด/รางอาร์กเป็น `#2A1D14`, การ์ด/ปุ่ม/ชิปโทนสว่าง) / `.of(selection)` และ `BrewV3DeviceAppearance` (อุปกรณ์โทนเข้มบนธีมสว่างเพื่อให้มองเห็นชัด)
  - `lib/ui_v3/brew_v3_gestures.dart` — `BrewBackgroundLongPressRecognizer` หน่วง 600 ms และยกเลิกเมื่อขยับเกิน 12 px (`preAcceptSlopTolerance`)
  - `lib/ui_v3/brew_v3_background_sheet.dart` — บันทึก `เลือกพื้นหลัง`: หัวข้อ + ปุ่มปิด, ตาราง 5×2 ของ 10 ธีม (ธีมที่เลือกกรอบส้ม `#FF5A1F`), ปุ่ม `รูปจากคลัง` / `สีเอง` (ไฮไลต์เมื่อโหมดนั้นทำงานอยู่), ตัวแก้สีเอง (สไลเดอร์ R/G/B, ค่า hex, ตัวอย่างข้อความตามกฎ 140, ปุ่มย้อนกลับ/ใช้สีนี้)
- **ไฟล์ที่แก้:**
  - `lib/ui_v3/brew_v3_background_store.dart` — บันทึกโหมด (`brew_v3_background_mode`), ธีม (`brew_v3_background_theme`), สีเอง (`brew_v3_background_custom_color`), ไฟล์รูป (`brew_v3_background_file`) ผ่าน `shared_preferences`; คัดลอกรูปจากแกลเลอรีเข้า documents; เปลี่ยนโหมดแล้วลบไฟล์รูปเดิม; ไฟล์รูปหาย → กลับไปธีมเริ่มต้น (`สตูดิโอดำ`); รองรับ key เดิมแบบรูปอย่างเดียว
  - `lib/ui_v3/brew_v3_view.dart` — `BrewV3Background` เป็นพื้นหลังเต็มหน้าจอ (ธีม/สีเอง หรือ `Image.file` + `BoxFit.cover` + ฉากบัง `0x8C000000` 55%) อยู่หลังทั้งฉาก ปุ่ม และกราฟ; ครอบเนื้อหาทั้งหน้าด้วย `RawGestureDetector` (`brew-background-gesture`) ให้กดค้างที่ใดก็ได้; ลบปุ่ม `พื้นดำ` (เหลือ Start/Stop + Reset); ส่ง `appearance` ให้ฉาก/ปุ่ม/กราฟ; `BackgroundLightPainter` ปรับโทนแสงสำหรับธีมสว่าง
  - `lib/ui_v3/brew_v3_painters.dart` — `GaugePainter`/`DevicePainter` รับ `appearance` (สีข้อความ/รางอาร์ก/เข็ม/accent/อุปกรณ์) ค่าเริ่มต้นเป็น dark เดิม
  - `lib/ui_v3/brew_v3_chart.dart` — `BrewChartCard`/`BrewChartPainter` รับ `appearance` (สีกราฟ กริด แกน เส้นเป้าหมาย crosshair marker และการ์ด) ค่าเริ่มต้นเป็น dark เดิม
  - `lib/ui_v3/brew_v3_screen.dart` — state เป็น `BrewBackgroundSelection`; `_openBackgroundSheet()` เปิด `showModalBottomSheet` โปร่งใส; เลือกธีม/สีเอง → บันทึกและใช้ทันที; `รูปจากคลัง` → เรียก `pickAndSaveBackgroundImage()`; ข้อผิดพลาดแสดง SnackBar `เลือกรูปพื้นหลังไม่สำเร็จ`
- **รายการธีม 10 แบบ (ลำดับตามสเปก):** 1 สตูดิโอดำ (ค่าเริ่มต้น, มืด), 2 ดำดุดัน (มืด), 3 Aurora (มืด), 4 Matcha (สว่าง), 5 Y2K Grid (มืด; กริด 1 px `#6C7BFF` อัลฟา 25% ทุก 40 px), 6 ลาเต้ (สว่าง), 7 คั่วเข้ม (มืด), 8 มหาสมุทร (มืด), 9 ซันเซ็ต (มืด), 10 ซากุระ (สว่าง) — สีเอง/รูปจากคลังเป็นโหมดเพิ่มเติม; รูปจากคลังใช้ตัวหนังสือโทนสว่างบนฉากบัง 55%
- **ไฟล์ทดสอบ:** ใหม่ `test/ui_v3/brew_v3_themes_test.dart` (7), `test/ui_v3/brew_v3_background_store_test.dart` (5); อัปเดต `test/ui_v3/brew_v3_screen_test.dart` (เพิ่ม 3: กดค้าง/ชีต/Matcha/แกลเลอรี/สีเอง), `test/ui_v3/ble_connect_page_test.dart` (fake store), `test/ui_v3/render_screens_test.dart` (เลือก background ใน harness + 3 เทสต์เรนเดอร์ใหม่)
- **ผลตรวจ (2026-12-23):**
  - `flutter analyze` → **No issues found**
  - `flutter test --timeout 90s` → **58 passed** (เดิม 40 + ใหม่/ปรับปรุง 18: ธีม 7 + store 5 + หน้าจอ 3 + เรนเดอร์ 3)
  - `flutter build apk --debug` → **สำเร็จ** `build\app\outputs\flutter-apk\app-debug.apk` (198,281,801 bytes, debug, 2026-12-23 23:06:01)
  - screenshot ใน `docs/ui_v3/progress/`: `theme_01_studio_black.png` … `theme_10_sakura.png` (430×860 หน้าจอเต็มพร้อม Demo chart), `extra_theme_sheet.png` (ชีตเลือกพื้นหลัง เลือกธีม 5 Y2K Grid กรอบส้ม), `extra_theme_custom_color.png` (ตัวแก้สีเอง #FF5A1F ตัวหนังสือสว่าง)
- **Protected hashes ยังตรงเดิมทุกไฟล์:** protocol `3138CDFC899CFDD3`, APK ต้นฉบับ `44C83D53047A1917`, v3 spec `DC146CE76644CC16`, html `8BAFB0A90AF8317F`, target png `CCBB5B251A7F5D89`, controller `6EF7A54AE0DFDC12`; ไม่แตะ `lib/ble/*`, `lib/ui_v3/ble_connect_page.dart`, Brewing Engine หรือ animation logic เดิม (ไฟล์ BLE mtime เดิม 2026-12-23 21:48–21:55); `brew_v3_view.dart`/`brew_v3_chart.dart` เปลี่ยนตามงานนี้ (SHA-256 ใหม่ขึ้นต้น `8D3000424523A81E` / `C610ECDADF9F2BBD`)
- **ข้อจำกัด:** ยังไม่ได้ทดสอบบนมือถือจริง (gesture 600 ms/12 px, แกลเลอรีจริง, การคืนค่าหลังปิดแอป) — ตรวจด้วย widget test/unit test และภาพเรนเดอร์; ยังไม่มีฟอนต์ไทยฝังในแอป (ใช้ฟอนต์ระบบ)

### 16.13 แก้ปัญหา MY_SCALE เชื่อมต่อแล้วหลุดบ่อย: สมัครรับเฉพาะ FFB0/FFB2, ห้ามแตะ F000FFC0, ไม่อ่านค่าอัตโนมัติ, บันทึกเวลา+สาเหตุที่หลุด และต่อใหม่อัตโนมัติ (2026-12-24)

- **ข้อกำหนด:** ผู้ใช้รายงานตาชั่ง `MY_SCALE` เชื่อมต่อแล้วหลุดบ่อย จึงกำหนดว่า (1) สมัครรับเฉพาะ `FFB0/FFB2`, (2) ห้ามอ่าน/เขียน/สมัครรับ service `F000FFC0` (คาดว่าเป็น firmware update), (3) ไม่อ่าน characteristics อื่นอัตโนมัติ, (4) บันทึกเวลาและสาเหตุทุกครั้งที่หลุด + ทุกขั้นของการต่อใหม่อัตโนมัติ, (5) ยังคงไม่ส่งคำสั่งเขียนไปยังตาชั่ง
- **ไฟล์ที่แก้:**
  - `lib/ble/ble_models.dart` — เพิ่มประตูตรวจ UUID: `isBleScaleService` (`FFB0`), `isBleScaleNotifyCharacteristic` (`FFB0/FFB2`), `isBleFirmwareUpdateService` (บล็อกทุก UUID ขึ้นต้น `F000FFC` ทั้ง service `F000FFC0` และ characteristic `F000FFC1…`; ค่าคงที่ `kBleFirmwareUpdateServicePrefix = 'F000FFC'`), `bleSubscriptionAllowed` (อนุญาตเฉพาะ `FFB0/FFB2`), `bleReadAllowed(service, [characteristic])` (บล็อก `F000FFC*`); เพิ่ม `BleLinkLogKind` (`connected`, `linkLost`, `reconnectScheduled`, `reconnectAttempt`, `reconnectSucceeded`, `reconnectFailed`, `reconnectGaveUp`) และ `BleLinkLogEntry` (`timestamp`, `kind`, `reason`, `attempt`)
  - `lib/ble/ble_gateway.dart` — อัปเดตเอกสาร boundary: ยังไม่มี write API; `readCharacteristic` เป็น hook แบบอ่านเท่านั้นและ controller ไม่เรียกอัตโนมัติ; `subscribe` ต้องปฏิเสธทุกอย่างที่ไม่ใช่ `FFB0/FFB2`
  - `lib/ble/universal_ble_gateway.dart` — ด่านแข็งใน `subscribe` (ถ้าไม่ใช่ `FFB0/FFB2` โยน `BleGatewayException` ก่อนแตะ plugin; FFB2 ต้องมี notify/indicate) และ `readCharacteristic` (ถ้า service หรือ characteristic ขึ้นต้น `F000FFC` โยนก่อนแตะ plugin); `connect` ยกเลิก value-stream subscription เก่าของอุปกรณ์ก่อนเชื่อมต่อใหม่ เพื่อให้ `subscribe()` ผูก CCCD/listener ใหม่หลังต่อใหม่; ยังไม่มี method เขียนใด ๆ
  - `lib/ble/ble_connect_controller.dart` — ลบ `_readReadableCharacteristics()` และการอ่าน characteristic อัตโนมัติทั้งหมด (packet จาก read ไม่มีอีก); `_discoverAndSubscribe` เลือกเฉพาะ `FFB0/FFB2` (เดิมสมัครรับทุก notify/indicate และอ่านทุก readable) และสมัครรับครั้งเดียวต่อรอบ; ตัวกรอง packet รับเฉพาะ `FFB0/FFB2`; เพิ่มเฟส `reconnecting`, พารามิเตอร์ `reconnectDelays` (ค่าเริ่มต้น `kBleDefaultReconnectDelays` = 1, 2, 4, 8 วินาที → สูงสุด 4 ครั้ง; ลิสต์ว่าง = ปิดการต่อใหม่อัตโนมัติ) และ `linkLog` ที่บันทึกเวลา+สาเหตุ (`connected`, `linkLost` พร้อม error จาก gateway หรือข้อความสำรอง `อุปกรณ์รายงานว่าหลุดการเชื่อมต่อ (ไม่ระบุสาเหตุ)`, `reconnectScheduled`, `reconnectAttempt`, `reconnectSucceeded`, `reconnectFailed`, `reconnectGaveUp`); `disconnect()`/`dispose()` ยกเลิก timer ต่อใหม่; หลังครบครั้งที่กำหนดจะหยุดที่ `linkLost` และผู้ใช้กดเชื่อมต่อใหม่เองได้; ยกเลิก subscription แบบไม่ await ใน `disconnect()`/`connectDevice()` เพื่อไม่ให้ UI ค้างรอ stream cancel
  - `lib/ble/ble_export.dart` — `buildBleExportJson` เพิ่มพารามิเตอร์ `linkLog` (ไม่บังคับ) และเพิ่มคีย์ `linkLog` (`timestamp` UTC ISO-8601, `event`, `reason`, `attempt` ถ้ามี) ใน JSON `version: 2`; ปรับ `note` ระบุการสมัครรับเฉพาะ `FFB0/FFB2`, ห้ามแตะ `F000FFC0` และไม่อ่าน characteristic อื่นอัตโนมัติ
  - `lib/ui_v3/ble_connect_page.dart` — ข้อความ safety note ระบุ FFB0/FFB2 / F000FFC0 / ไม่อ่านอัตโนมัติ; ชิปและข้อความสถานะรองรับ `reconnecting` (`กำลังต่อใหม่อัตโนมัติ…`) และปุ่มยกเลิกระหว่างต่อใหม่; เพิ่มการ์ด `_LinkLogCard` (`ble-link-log-card`, ตัวเลข `ble-link-log-count`) แสดงเวลา `HH:MM:SS` + ป้ายชนิดเหตุการณ์ + สาเหตุ เรียงใหม่สุดก่อน (แสดง 50 รายการล่าสุดถ้ายาวกว่า) พร้อมข้อความว่ารวมอยู่ในไฟล์ส่งออก; การ์ด service ขึ้นป้าย `BLOCKED` และข้อความห้ามแตะสำหรับ `F000FFC0`; แถว characteristic แสดง `สมัครรับแล้ว (FFB0/FFB2)` เฉพาะ FFB2, อื่น ๆ แสดง `ไม่ได้สมัครรับ (สมัครรับเฉพาะ FFB0/FFB2)` / `ไม่อ่านอัตโนมัติ`, `F000FFC*` แสดง `ห้ามแตะ service F000FFC0 (ไม่อ่าน / ไม่เขียน / ไม่สมัครรับ)`; เพิ่มพารามิเตอร์ `reconnectDelays` (สำหรับเทสต์) ค่าเริ่มต้นเป็นค่าจริง; ยังไม่แสดงน้ำหนัก/ไม่ตีความ packet
- **ไฟล์ทดสอบ:** `test/ble/fake_ble_gateway.dart` เปลี่ยนผัง GATT ตัวอย่างเป็นแบบ MY_SCALE (`FFB0`: FFB2 notify + FFB1/FFB4 read/write ล่อ; `F000FFC0`: FFC1 read+notify+indicate + FFC2 read+write; `180F`: 2A19 read+indicate), ชื่ออุปกรณ์ `MY_SCALE`, เพิ่ม `subscribeError`; `test/ble/ble_connect_controller_test.dart` (14 เทสต์: สมัครรับเฉพาะ FFB2, ไม่อ่าน/ไม่เขียน/ไม่แตะ F000FFC0, packet นอก FFB2 ถูกทิ้ง, FFB2 สมัครไม่สำเร็จไม่ทำให้ล้ม, หลุดแล้วบันทึกเวลา+สาเหตุและต่อใหม่สำเร็จ, ต่อใหม่ครบ 4 ครั้งแล้วยอมแพ้, ยกเลิกระหว่างต่อใหม่, ลิสต์ว่างปิดการต่อใหม่อัตโนมัติ, export มี `linkLog` v2); ใหม่ `test/ble/ble_rules_test.dart` (10 เทสต์: UUID gates + `UniversalBleGateway` ปฏิเสธ subscribe/read F000FFC0 และ non-FFB2 ก่อนแตะ plugin); `test/ui_v3/ble_connect_page_test.dart` (6 เทสต์: หน้าจอเต็มรวม safety note, BLOCKED, link log, export, Real ยังว่าง; แสดงสถานะต่อใหม่อัตโนมัติ + ล้มเหลวครบแล้วมีปุ่มเชื่อมต่อใหม่/กลับรายการ; ยกเลิกระหว่างต่อใหม่); `test/ui_v3/render_screens_test.dart` อัปเดตภาพ BLE และเพิ่มภาพ `extra_ble_reconnect_log.png` ภายใต้เทสต์เดิม
- **ผลตรวจ (2026-12-24):**
  - `flutter analyze` → **No issues found** (7.4s)
  - `flutter test --timeout 90s` → **73 passed** (เดิม 58 + controller เพิ่ม 3 + rules ใหม่ 10 + page เพิ่ม 2 = +15)
  - `flutter build apk --debug` → **สำเร็จ** `build\app\outputs\flutter-apk\app-debug.apk` (198,301,424 bytes, debug, 2026-12-24 08:16:08)
  - screenshot ใน `docs/ui_v3/progress/`: `extra_ble_reconnect_log.png` ใหม่ (430×900: การ์ดบันทึกการเชื่อมต่อ/หลุด/ต่อใหม่อัตโนมัติ 5 รายการพร้อมเวลาและสาเหตุ, SERVICE FFB0 + `สมัครรับแล้ว (FFB0/FFB2)`, `FFB1`/`FFB4` ไม่อ่านอัตโนมัติ, `BLOCKED F000FFC0` + `F000FFC1`/`F000FFC2` ห้ามแตะ, `SERVICE 180F` ไม่สมัครรับ/ไม่อ่าน), `extra_ble_connected.png` และ `extra_ble_scan_list.png` เรนเดอร์ใหม่ (fake gateway + synthetic bytes, ไม่ใช่ข้อมูลตาชั่งจริง)
- **Protected hashes ยังตรงเดิมทุกไฟล์:** protocol `3138CDFC899CFDD3`, APK ต้นฉบับ `44C83D53047A1917`, v3 spec `DC146CE76644CC16`, html `8BAFB0A90AF8317F`, target png `CCBB5B251A7F5D89`, controller `6EF7A54AE0DFDC12`; ไม่แตะ Brewing Engine, `demo_brew_controller.dart`, animation logic เดิม, ธีม/พื้นหลัง หรือ `docs/BLUETOOTH_PROTOCOL.md`
- **ข้อจำกัด:** ยังไม่ได้ทดสอบกับตาชั่ง `MY_SCALE` ตัวจริง (เครื่องตาชั่งอยู่กับผู้ใช้); สาเหตุหลุดมาจาก error string ของ `universal_ble` (`connectionChangeStream`) ถ้าแพลตฟอร์มไม่ส่งมาจะบันทึกเป็นข้อความสำรองว่าไม่ระบุสาเหตุ; การต่อใหม่อัตโนมัติพึ่ง `connect` + `discoverServices` + `subscribe` ใหม่บน FFB2 เท่านั้น ยังไม่มีการปรับ MTU/พารามิเตอร์ connection; บันทึก link log เป็นรายเซสชัน (ล้างเมื่อออกจากเซสชัน) และไม่ครอบคลุมการตัดการเชื่อมต่อโดยผู้ใช้ที่จงใจออกจากหน้า; ยังไม่ทดสอบ build iOS; Real Scale Mode ยังคงว่างและไม่มีการตีความ packet/แสดงน้ำหนัก

### 16.14 ออกแบบหน้าจอเชื่อมต่อ Bluetooth ใหม่ทั้งหน้า ตาม `docs/ui_v3/dropa_connect_ui.html` (2026-12-24)

- **ข้อกำหนด:** เปลี่ยนเฉพาะ UI ของหน้าเชื่อมต่อ (ไม่แตะ logic BLE เดิม: สมัครรับเฉพาะ `FFB0/FFB2`, บล็อก `F000FFC0`, ไม่อ่านอัตโนมัติ, บันทึก link log + ต่อใหม่อัตโนมัติ) — หน้าหลักแสดงเฉพาะเรดาร์ + ไอคอนตาชั่ง, หัวข้อสถานะตัวใหญ่/คำอธิบายสั้น, การ์ดอุปกรณ์ และปุ่ม; ย้าย services, characteristics, packet log และ link log ไปไว้ในส่วน **“ข้อมูลสำหรับนักพัฒนา”** ที่ยุบไว้เป็นค่าเริ่มต้น พร้อมปุ่ม **ล้าง** และ **ส่งออก** ที่กดง่าย; ไม่แสดงข้อความ error ดิบบนหน้าหลัก (ใช้ข้อความไทยสั้น ๆ); พื้นหลังตามธีมที่ผู้ใช้เลือก; ปุ่มตัวอย่างสถานะด้านล่างของ HTML เป็น preview เท่านั้น ไม่ได้ใส่ในแอป
- **ไฟล์ที่แก้:**
  - `docs/ui_v3/dropa_connect_ui.html` — คัดลอกไฟล์ออกแบบที่อนุมัติจากผู้ใช้อัปโหลดมาเก็บในโปรเจกต์แบบไบต์ตรงเดิม (4,411 bytes, SHA-256 ขึ้นต้น `D427C4242242FFB5`, UTF-8 ภาษาไทยจริง)
  - `lib/ui_v3/ble_connect_page.dart` — เขียน UI ใหม่ทั้งหมด (ไม่แตะ `lib/ble/*`): เพิ่มพารามิเตอร์ `background` (`BrewBackgroundSelection`, ค่าเริ่มต้น `studioBlack`) แล้ววาด `BrewV3Background` + `Scaffold(backgroundColor: background.baseColor)` และสร้างชุดสีจาก `BrewV3Appearance.of(background)` (ธีมสว่าง → ตัวหนังสือ `#2A1D14`, การ์ดสว่าง;ธีมมืด → `#141417`/`#2A2A30` ตาม HTML); ไม่มี AppBar แล้ว เหลือปุ่มย้อนกลับ (`BackButton`, key `ble-back-button`) มุมซ้ายบน; เรดาร์ `_RadarRingsPainter` 3 วง 150 px เส้น `#FF5A1F` 2 px ขยาย 0.8→1.7 จาง 0.9→0 คาบ 2.4 วิ หน่วง 0/0.8/1.6 วิ (`AnimationController` เดียว, หยุดเมื่อไม่มีวง); แกน `.core` 120 px `#141417` ขอบ 2 px ตามสถานะ (เทา `#2A2A30` / ส้ม `#FF5A1F` / เขียว `#3DDC97` / แดง `#FF2D3D`) พร้อม `_ScaleGlyphPainter` วาดตาชั่ง 80×46 ตาม SVG; หัวข้อ 22 px w600 + คำอธิบาย 14 px `#9A9AA2`; การ์ดอุปกรณ์ `.card` (`ble-device-card-<id>`) พร้อม `_SignalBarsPainter` (3 แท่งเขียว + แท่งที่ 4 เทา `#3A3A40`), ชื่ออุปกรณ์, สถานะย่อย และปุ่มทรงแคปซูล (`_PillButton`: หลักพื้น `#FF5A1F` ตัวขาว, รองพื้น `#232328`) — ไม่มีที่เก็บชื่อย่อ/แก้ชื่อ จึงแสดงชื่ออุปกรณ์จริงกับข้อความสถานะสั้นแทน `✎ แตะเพื่อตั้งชื่อ`
  - **สถานะหน้าหลัก:** สแกน (`กำลังหาตาชั่ง…` / `เปิดตาชั่งและวางไว้ใกล้มือถือ` / วงเรดาร์ / การ์ดอุปกรณ์ + `เชื่อมต่อ` / `หยุดสแกน`), ไม่พบ (`ไม่พบตาชั่ง` / `เช็กว่าเปิดตาชั่ง Bluetooth และปิดแอพอื่นที่ต่ออยู่` / ไม่มีวง ไม่มีการ์ด / `สแกนใหม่`), กำลังเชื่อมต่อ (`กำลังเชื่อมต่อ…` / `รอสักครู่` / วง + แกนส้ม / การ์ด `ยกเลิก`), เชื่อมต่อแล้ว (`เชื่อมต่อแล้ว` / `ครั้งหน้าจะต่อให้อัตโนมัติ` / แกนเขียว ไม่มีวง / การ์ด `ตัดการเชื่อมต่อ` + `ลืมอุปกรณ์`), ผิดพลาด (`เชื่อมต่อไม่สำเร็จ` / `ลองเข้าใกล้ตาชั่งแล้วเชื่อมต่ออีกครั้ง` / แกนแดง / การ์ด `ลองอีกครั้ง` + `สแกนใหม่`), ต่อใหม่อัตโนมัติ (`กำลังเชื่อมต่อใหม่…` / `รอสักครู่` / วง + แกนส้ม / `ยกเลิก`), หลุดหลังต่อใหม่ครบ (`การเชื่อมต่อหลุด` / `ลองเชื่อมต่อตาชั่งอีกครั้ง` / แกนแดง / `ลองอีกครั้ง` + `สแกนใหม่`), ขอสิทธิ์ (`กำลังขอสิทธิ์ Bluetooth…`), ไม่ได้สิทธิ์ (`ยังไม่ได้รับสิทธิ์ Bluetooth` + `ขอสิทธิ์อีกครั้ง`), Bluetooth ปิด (`Bluetooth ปิดอยู่` + `เปิด Bluetooth แล้วลองอีกครั้ง` + `ลองอีกครั้ง`), ไม่รองรับ (`ไม่รองรับ Bluetooth LE`), พร้อมสแกน/idle (`พร้อมค้นหาตาชั่ง` + `สแกนใหม่`) — ทุกสถานะใช้ข้อความไทยสั้นบนหน้าหลัก ข้อความ error ดิบ (`connectionError`) และ `statusText` แสดงเฉพาะในส่วนนักพัฒนา; จำ `_lastDevice` ไว้ให้สถานะผิดพลาดแสดงการ์ดอุปกรณ์ที่เพิ่งลองพร้อมปุ่ม `ลองอีกครั้ง` (`ble-retry-button` → `connectDevice(lastDevice)`); `ลืมอุปกรณ์` (`ble-forget-button`) = `disconnect()` แล้ว `rescan()` (แอปไม่มีการเก็บ pairing จึงไม่มีการจดจำอุปกรณ์); `สแกนใหม่` (`ble-rescan-button`) = `disconnect()` ถ้ามีเซสชัน แล้ว `rescan()`; ปุ่มทั้งหมดใช้ key เดิม/ใหม่: `ble-disconnect-button`, `ble-reconnect-button`, `ble-rescan-button`, `ble-stop-scan-button`, `ble-retry-button`, `ble-retry-permission-button`, `ble-device-<id>`
  - **“ข้อมูลสำหรับนักพัฒนา”** (ยุบเริ่มต้น, `_devExpanded = false`, ปุ่มสลับ key `ble-dev-toggle`, เนื้อหา key `ble-dev-content`, หัวข้อมีไอคอนลูกศร): ประกอบด้วย `_SafetyNote` (`ble-safety-note`, `ble-safety-note-text` — ย้ายมาจากหน้าหลัก), การ์ดข้อมูลอุปกรณ์ (`ble-device-info`: MAC · dBm · สถานะ · ข้อผิดพลาดดิบ `ble-dev-raw-error` · `ble-devices-empty`), ปุ่ม **ล้าง** (`ble-clear-packets-button` → `controller.clearPackets()`, สูง 48 dp ครึ่งความกว้าง) และ **ส่งออก** (`ble-export-button` → `controller.exportLog()`, ระหว่างส่งออกแสดง `กำลังส่งออก…`; ปิดเมื่อไม่มีเซสชัน), ข้อความ export (`ble-export-message`), หมายเหตุ dropped packets, `_LinkLogCard` (`ble-link-log-card`, `ble-link-log-count`, `ble-link-log-$i`), `_ServicesSection`/`_ServiceCard`/`_CharacteristicRow`/`_PropertyChip` และ `_PacketLogSection`/`_PacketRow` (`ble-packet-count`, `ble-packets-empty`) — โค้ด helper เดิมถูกนำกลับมาใช้ ปรับเฉพาะชุดสี/ธีม; การล้าง packet ไม่ล้าง link log
  - `lib/ui_v3/brew_v3_screen.dart` — `_openBleConnect` ส่ง `background: _background` ไปยัง `BleConnectPage` (1 บรรทัด) เพื่อให้หน้าจอเชื่อมต่อใช้พื้นหลัง/ชุดสีเดียวกับหน้าจอ Brew
- **ไฟล์ทดสอบ:** `test/ble/fake_ble_gateway.dart` เพิ่ม `connectCompleter` (hold เฟส `connecting` สำหรับเทสต์/ภาพ); `test/ui_v3/ble_connect_page_test.dart` เขียนใหม่ 7 เทสต์ให้ตรวจ UI ใหม่ + กติกา BLE เดิมทั้งหมด (หน้าหลักเหลือเรดาร์/ไอคอนตาชั่ง/สถานะ/การ์ด/ปุ่ม + dev section ยุบ; ตรวจว่า `ble-dev-content`, safety note, link log, services, packet count ไม่ถูกสร้างตอนยุบ; FFB2 สมัครครั้งเดียว ไม่อ่าน/ไม่เขียน/ไม่แตะ F000FFC0; หลุดแล้วสถานะต่อใหม่ไม่มี error ดิบบนหน้าหลัก + link log 5 รายการใน dev + ต่อใหม่ครบแล้วมี `ลองอีกครั้ง`/`สแกนใหม่`; ยกเลิกยกเลิก timer ต่อใหม่; ขอสิทธิ์/Bluetooth ปิด/ไม่พบตาชั่ง; ผิดพลาดดิบอยู่ใน dev เท่านั้น + ปุ่ม `ลองอีกครั้ง` ต่อกับอุปกรณ์เดิม; ธีม Matcha วาดบนหน้าเชื่อมต่อ + `ลืมอุปกรณ์` = disconnect + fresh scan; export JSON v2 + ล้าง packet; ออกจากหน้าแล้ว Real ยังว่าง); `test/ui_v3/render_screens_test.dart` แทนที่เทสต์ BLE เดิมด้วย `extra — connect page states (fake gateway, approved design)` เก็บภาพ 13 สถานะ (fake gateway + synthetic bytes, ไม่แตะ Bluetooth จริง); `test/ui_v3/test_support.dart` โหลดฟอนต์ `MaterialIcons` จาก Flutter SDK ในเทสต์เพื่อให้ภาพเรนเดอร์แสดงไอคอนถูกต้อง (เฉพาะเทสต์)
- **ผลตรวจ (2026-12-24):**
  - `flutter analyze` → **No issues found** (7.2s)
  - `flutter test --timeout 90s` → **74 passed** (ble controller 14 + rules 10 + หน้าเชื่อมต่อ 7 + อื่น ๆ และ render harness; เดิม 73, render BLE ยังนับ 1 เทสต์แต่เก็บภาพ 13 สถานะ)
  - `flutter build apk --debug` → **สำเร็จ** `build\app\outputs\flutter-apk\app-debug.apk` (198,318,960 bytes, debug, 2026-12-24 08:48:28)
  - screenshot ใหม่ใน `docs/ui_v3/progress/` (430×900, fake gateway): `connect_01_scan.png` (เรดาร์ + การ์ด MY_SCALE/อุปกรณ์ไม่ทราบชื่อ + `เชื่อมต่อ` + `หยุดสแกน`), `connect_02_none.png` (`ไม่พบตาชั่ง` + `สแกนใหม่`), `connect_03_connecting.png` (แกนส้ม + วง + `ยกเลิก`), `connect_04_connected.png` (แกนเขียว + `ตัดการเชื่อมต่อ` + `ลืมอุปกรณ์`), `connect_05_error.png` (แกนแดง + `เชื่อมต่อไม่สำเร็จ` + `ลองอีกครั้ง` + `สแกนใหม่`), `connect_06_developer.png` (เปิด dev: safety note, MAC/dBm, ปุ่ม `ล้าง`/`ส่งออก` ใหญ่, link log), `connect_07_developer_logs.png` (FFB0/FFB2 + BLOCKED F000FFC0 + packet log hex), `connect_08_reconnecting.png`, `connect_09_link_lost.png`, `connect_10_theme_matcha.png` (ธีม Matcha สว่าง ตัวหนังสือเข้ม การ์ดสว่าง), `connect_11_theme_ocean.png` (ธีมมหาสมุทร มืด), `connect_12_permission.png`, `connect_13_bluetooth_off.png`
- **Protected hashes ยังตรงเดิมทุกไฟล์:** protocol `3138CDFC899CFDD3`, APK ต้นฉบับ `44C83D53047A1917`, v3 spec `DC146CE76644CC16`, html ต้นแบบ Brew `8BAFB0A90AF8317F`, target png `CCBB5B251A7F5D89`, controller `6EF7A54AE0DFDC12`; ไฟล์ logic BLE ไม่ถูกแตะ: `ble_models.dart BDB4F5450F289216`, `ble_gateway.dart A35BAFF62B22EAFF`, `universal_ble_gateway.dart 57DEA8503C58448D`, `ble_export.dart AEC5C6885051534B`, `ble_connect_controller.dart 97D365DF1E584BD6`; HTML ต้นแบบหน้าเชื่อมต่อ `docs/ui_v3/dropa_connect_ui.html D427C4242242FFB5`
- **ข้อจำกัด:** ยังไม่ได้ทดสอบบนมือถือ/ตาชั่งจริง (ภาพทั้งหมดมาจาก fake gateway + synthetic bytes; แอนิเมชันเรดาร์ตรวจด้วย `pump` แบบกำหนดเวลา ไม่ได้วัด framerate บนอุปกรณ์); ไม่มีที่เก็บชื่อเล่นอุปกรณ์/pairing จึงไม่มีฟีเจอร์ `✎ แตะเพื่อตั้งชื่อ` และ `ลืมอุปกรณ์` ทำงานเป็นตัดการเชื่อมต่อ + สแกนใหม่; ปุ่มตัวอย่าง 5 สถานะด้านล่างของ HTML ไม่ได้ใส่ในแอปตามที่กำหนด; ยังไม่ทดสอบ build iOS; Real Scale Mode ยังคงว่างและไม่แสดงน้ำหนัก

### 16.15 หน้า “โปรไฟล์ดริป” และแผงแนะนำสูตรระหว่างชง (2026-12-24)

- **ข้อกำหนด:** เพิ่มหน้า “โปรไฟล์ดริป” ที่อ่านข้อมูลจาก `assets/recipes/dropa_recipes.json`; เลือกสูตรแล้วตั้ง dose, target และขั้นการรินบนหน้าชงให้อัตโนมัติ; ระหว่างชงแสดงขั้นปัจจุบัน เป้าน้ำหนักสะสม อุณหภูมิ นับถอยหลังไปขั้นถัดไป และเส้นเป้าบนกราฟ; แสดงที่มา ป้าย **“เวลาโดยประมาณ”** เฉพาะสูตรที่ `timing_estimated: true` และข้อความ `disclaimer_th`; **ยังไม่ส่งคำสั่งเขียนไปที่ตาชั่ง** และไม่แตะ logic BLE / Brewing Engine / `demo_brew_controller.dart` / animation logic เดิม
- **ไฟล์ใหม่:**
  - `assets/recipes/dropa_recipes.json` — คัดลอกไฟล์สูตรที่ผู้ใช้อนุมัติมาแบบไบต์ตรงเดิม (7,156 bytes, SHA-256 ขึ้นต้น `27B2DF3A69345559`, `version: 1`, `checked: 2026-12-24`, 6 สูตร); ลงทะเบียนใน `pubspec.yaml` แล้ว (`assets/recipes/dropa_recipes.json`) และตรวจว่ามีอยู่ใน APK (`assets/flutter_assets/assets/recipes/dropa_recipes.json`)
  - `lib/recipes/drip_recipe.dart` — โมเดล `DripRecipeStep`/`DripRecipe`/`DripRecipeBook`/`DripRecipeSelection`, `DripBrewProgress` (คำนวณขั้นปัจจุบัน/ขั้นถัดไป/เป้าสะสม/อุณหภูมิ/นับถอยหลัง/สถานะ จากเวลาที่มีจริงเท่านั้น), `DripBrewPhase`, ตัวจัดรูปแบบ `formatDripGrams`, `formatDripClock`, `dripSourceHost` (ตัด `www.`) และ `DripRecipeBook.parse` ตรวจข้อมูลเข้มงวด (version 1, id ไม่ซ้ำ, ตัวเลขบวก/จำกัดช่วง, `timing_estimated` เป็น bool, `sources` ไม่ว่าง, ขั้นแรก `at_sec = 0`, เวลาเพิ่มขึ้น strict และ `< total_sec`, `pour_to_g` ไม่ลดลงและขั้นสุดท้าย = `water_g`, `temp_c` เป็น int หรือ null) โยน `FormatException` พร้อม path ของฟิลด์; `loadDripRecipeBookFromAsset()` โหลดผ่าน `rootBundle`
  - `lib/ui_v3/drip_profiles_page.dart` — หน้า “โปรไฟล์ดริป” (`DripProfilesPage`) ใช้ `BrewV3Background` + `BrewV3Appearance.of(background)` ตามธีมเดียวกับหน้าชง: สถานะกำลังโหลด (`recipe-loading`) / ผิดพลาด (`recipe-error`, ปุ่ม `recipe-retry-button`, ไม่โชว์ error ดิบ) / รายการการ์ด 6 สูตร (`recipe-card-<id>`, สรุป dose · water · ratio, อุณหภูมิ, เวลา, การบด, จำนวนขั้น, ป้าย `ใช้อยู่`, ป้าย `เวลาโดยประมาณ` เฉพาะ `medina2023`/`winton2021`, `recipe-estimated-badge-<id>`) + การ์ดที่มา/ disclaimer ท้ายรายการ / หน้ารายละเอียด (`recipe-detail`: สรุปสูตร, ขั้นการรินทุกขั้น `recipe-step-<i>` พร้อม `เป้าสะสม … g`, อุณหภูมิขั้น (`recipe-step-temp-<i>`), คำอธิบาย, หมายเหตุ `recipe-note-text`, ที่มาและเครดิต `recipe-source-<i>` แสดงชื่อโฮสต์ + URL เต็ม, disclaimer `recipe-disclaimer`, วันที่ตรวจ `2026-12-24`) และปุ่มลอย `ใช้สูตรนี้` (`recipe-apply-button`) ที่ส่ง `DripRecipeSelection` (สูตร + disclaimer + วันที่ตรวจ) กลับผ่าน `Navigator.pop`; ปุ่มย้อนกลับ `recipe-back-button` (ออกจากหน้า) / `recipe-detail-back` (กลับรายการ); ไม่มีการเชื่อมต่อหรือคำสั่งไปตาชั่ง
  - `lib/ui_v3/brew_v3_recipe_panel.dart` — `DripEstimatedBadge` (ข้อความ “เวลาโดยประมาณ”) และ `BrewRecipePanel` (`brew-recipe-panel`) แสดงชื่อนักชง (`brew-recipe-name`), ป้ายประมาณถ้ามี (`brew-recipe-estimated-badge`), สถานะ (`brew-recipe-status`: `รอเชื่อมต่อตาชั่ง` / `พร้อมเริ่ม` / `กำลังชง` / `หยุดชั่วคราว` / `ชงเสร็จแล้ว`), `ขั้น k/N` (`brew-recipe-step`), การกระทำขั้นนี้ (`brew-recipe-action`), นาฬิกาที่ผ่านไป (`brew-recipe-clock`), 3 การ์ด: **เป้าสะสม** (`brew-recipe-target`, `รวม … g`), **อุณหภูมิ** (`brew-recipe-temp`, ใช้ `temp_c` ของขั้นนั้นหรืออุณหภูมิสูตร), **ขั้นถัดไป** (`brew-recipe-countdown` `mm:ss` / `—` / `เสร็จสิ้น`, คำบรรยาย `ขั้น N · mm:ss` หรือ `จบ · mm:ss` หรือ `ยังไม่มีตัวจับเวลา`), บรรทัดที่มา (`brew-recipe-sources`), ปุ่ม `เปลี่ยนสูตร` (`brew-recipe-change`) / `ล้างสูตร` (`brew-recipe-clear`) และข้อความ disclaimer (`brew-recipe-disclaimer`); รองรับทั้งธีมมืด/สว่าง
- **ไฟล์ที่แก้:**
  - `lib/ui_v3/brew_v3_view.dart` — `BrewV3View` รับ `recipeProgress`, `onOpenRecipes`, `onClearRecipe`; `BrewV3Controls` เพิ่มปุ่มที่สาม **โปรไฟล์ดริป** (`brew-recipes-button`, สัดส่วน 3/2/3 เมื่อมีปุ่มนี้ เพื่อให้ Start/Stop, Reset และโปรไฟล์ดริปพอดีจอ 320–430 px) และวาง `BrewRecipePanel` ระหว่างแถวปุ่มกับกราฟเฉพาะเมื่อมีสูตรใช้งาน (เมื่อไม่มีสูตรจะไม่มีแผงนี้ และกราฟ/ตัวเลขเป็นรูปแบบเดิม โดยมีเพียงปุ่ม `โปรไฟล์ดริป` เพิ่มในแถวปุ่ม)
  - `lib/ui_v3/brew_v3_screen.dart` — เก็บ `_recipeSelection` (สถานะในเซสชัน ยังไม่บันทึกลงเครื่อง), `_openRecipes()` เปิดหน้าและรับสูตรที่เลือก, `_applyRecipe()` ตั้ง target/flow ของ Demo ตามสูตรแล้ว `reset` ประวัติกราฟ, `_clearRecipe()` คืนค่าเริ่มต้น Demo (250 g, 3.5 g/s) และล้างกราฟ; `_demoState()` ใช้ `dose_g` จากสูตร (ไม่มีสูตรใช้ 16 g เดิม); Real Scale Mode ใช้ `BrewViewState.realOffline(plannedDoseGrams:, plannedTargetGrams:)` โดย `weightGrams/elapsed/flowGramsPerSecond` ยังเป็น `null` และ Start/Reset ยังกดไม่ได้; `_chartData()` ส่ง `stepTargets` ทุกขั้น + `plannedSeconds` ให้กราฟทั้งสองโหมด แต่ sample จาก Demo ถูกส่งเฉพาะโหมด Demo (Real ไม่มี sample เลย `hasData == false`); `_recipeProgress()` ส่ง `elapsedSeconds` จาก `_demo.elapsed` เฉพาะโหมด Demo ส่วน Real ส่ง `null`; เพิ่ม guard ใน `_recordChartSample()` ไม่ให้การตั้ง target/flow ก่อนเริ่มชงสร้างประวัติกราฟหลอก; รับพารามิเตอร์เสริม `recipeBook`/`recipeLoader` สำหรับเทสต์/เรนเดอร์ (ค่าเริ่มต้นโหลด asset ในหน้าโปรไฟล์ดริป)
  - `lib/ui_v3/brew_v3_state.dart` — `BrewViewState.realOffline` รับ `plannedDoseGrams`/`plannedTargetGrams` (ค่าแผนจากสูตร ไม่ใช่ค่าที่วัดได้) เพื่อแสดง dose/target บนหน้าจอ
  - `lib/ui_v3/brew_v3_chart.dart` — เพิ่ม `BrewChartStepTarget`, `BrewChartData.stepTargets` + `plannedSeconds`; `BrewChartGeometry.resolve` คิดแกนเวลา/น้ำหนักให้ครอบคลุมแผนสูตรแม้ยังไม่มี sample; `BrewChartPainter._paintTargets` วาดเส้นเป้าแบบเส้นประต่อขั้น (จากเวลาเริ่มขั้นถึงขั้นถัดไป ขั้นสุดท้ายถึงขอบขวาพร้อม `target … g`) โดยยังคงเส้นเป้าเดิมเมื่อไม่มีสูตร และวาดได้แม้ไม่มี sample; เพิ่มสัญลักษณ์ `เป้าสะสม` (`brew-chart-step-legend`) ใน legend เมื่อมีสูตร
- **กลไก Demo/Real:** Demo จำลองการไหลคงที่ `water_g / total_sec` g/s (ตรวจด้วย node แล้วว่าไหลถึงเป้าที่ `total_sec` หรือช้ากว่าไม่เกินรอบ tick 50 ms เช่น 200/130, 210/105, 270/140, 250/170 จบที่ `total_sec + 50 ms`, 300/210 จบที่ 210,000 ms พอดี) และเลื่อนขั้นตามเวลาจริงของ `DemoBrewController`; Real Scale Mode แสดงแผนขั้นที่ 1 พร้อม `รอเชื่อมต่อตาชั่ง` / `—` / `ยังไม่มีตัวจับเวลา` ไม่สร้างนาฬิกา น้ำหนัก หรือ flow ขึ้นเอง; ไม่มี API เขียนบน `BleGateway` และเส้นทางสูตรไม่เรียกใช้ BLE เลย (ทดสอบด้วย `FakeBleGateway` ว่า `calls` ว่าง)
- **ไฟล์ทดสอบ:** ใหม่ `test/recipes/drip_recipe_test.dart` (7 เทสต์: parse ไฟล์จริงครบ 6 สูตร/ค่าที่ตรวจ, validation 17 กรณีพร้อม path, ตัวจัดรูปแบบ, ความคืบหน้า/นับถอยหลัง/อุณหภูมิขั้น, pause/หลายอุณหภูมิ, ไม่มีตัวจับเวลา, โหลด asset ผ่าน `rootBundle`); ใหม่ `test/ui_v3/drip_profiles_page_test.dart` (5 เทสต์: รายการ+ป้ายประมาณเฉพาะสูตรที่ตั้ง+disclaimer+รายละเอียดขั้น/ที่มา/หมายเหตุ, ป้าย `ใช้อยู่`+ส่งสูตรที่เลือก+ปุ่มย้อนกลับ, route pop, loading/error/retry, ธีม Matcha สว่าง); ใหม่ `test/ui_v3/brew_v3_recipe_screen_test.dart` (6 เทสต์: Real เลือก Kasuya ได้ dose 20 g/target 300 g/แผน 5 ขั้นแต่ค่าจริงว่างและ Start ไม่ทำงาน + ไม่มี BLE call, Demo ชงจริงตามขั้น/เป้าสะสม/อุณหภูมิ/นับถอยหลัง/กราฟ/หยุด/เสร็จ, Medina แสดงป้าย “เวลาโดยประมาณ”+ที่มา+disclaimer แล้วล้างสูตรคืนค่าเริ่มต้น, สลับ Demo↔Real ไม่ให้ค่าจริงรั่ว, เปลี่ยนสูตรกลางการชง reset Demo/กราฟ + ออกจากหน้าโดยไม่เลือกคงสูตรเดิม, แผงสูตรตามธีมสว่าง); แก้ `test/ui_v3/brew_v3_chart_test.dart` เพิ่ม 2 เทสต์ (แกนกราฟกับ step targets, painter วาดเส้นเป้าได้ทั้งมี/ไม่มี sample); แก้ `test/ui_v3/render_screens_test.dart` (ภาพชุดสูตร + ปุ่ม `โปรไฟล์ดริป` ในภาพหน้าชง/ธีมทั้งหมด)
- **ผลตรวจ (2026-12-24):**
  - `flutter analyze` → **No issues found** (9.7s)
  - `flutter test --timeout 120s` → **95 passed** (00:22) = เดิม 74 + 21 ใหม่ (unit 7 + หน้าโปรไฟล์ 5 + หน้าชงกับสูตร 6 + chart 2 + render harness 1 เทสต์ที่เก็บภาพ 8 ภาพ)
  - `flutter build apk --debug` → **สำเร็จ** `build\app\outputs\flutter-apk\app-debug.apk` (198,383,219 bytes, debug, 2026-12-24 09:48:29); ตรวจใน APK พบ `assets/flutter_assets/assets/recipes/dropa_recipes.json`
  - screenshot ใหม่ใน `docs/ui_v3/progress/` (430 px wide, ฟอนต์ไทยจริง, headless render): `recipe_01_list.png` (รายการ 6 สูตร ป้าย `ใช้อยู่` + `เวลาโดยประมาณ` 2 สูตร + disclaimer), `recipe_02_detail_estimated.png` (รายละเอียด Medina: ป้ายประมาณ+คำอธิบาย, 5 ขั้นพร้อมเป้าสะสม/อุณหภูมิ, ปุ่ม `ใช้สูตรนี้`), `recipe_03_detail_sources.png` (หมายเหตุ, ที่มา/เครดิต 2 URL, disclaimer, วันที่ตรวจ), `recipe_04_list_light_matcha.png` (ธีมสว่าง), `recipe_05_ready_kasuya.png` (Demo พร้อมเริ่ม: dose 20 g/target 300 g, ขั้น 1/5, เป้าสะสม 60 g, 92 °C, นับถอยหลัง 00:45, กราฟเส้นเป้า 5 เส้นยังไม่มี sample), `recipe_06_brewing_medina_demo.png` (Demo กำลังชง 01:03: ขั้น 3/5 เป้าสะสม 150 g, 91 °C, นับถอยหลัง 00:27, ป้ายประมาณ, ที่มา, กราฟ sample + เส้นเป้า), `recipe_07_real_plan_medina.png` (Real: ค่าจริงว่าง/Start-Reset เทาอ่อน, แผนขั้น 1, `—`/ยังไม่มีตัวจับเวลา, กราฟเฉพาะเส้นเป้า), `recipe_08_brewing_kasuya_light.png` (Demo กำลังชง 01:40 บนธีม Matcha สว่าง: ขั้น 3/5 เป้าสะสม 180 g, 92 °C, นับถอยหลัง 00:35); ภาพ `theme_*.png`, `extra_chart_demo.png`, `extra_real_offline.png`, `step4_background_image.png`, `extra_theme_sheet.png` ถูกเรนเดอร์ใหม่ให้มีแถวปุ่ม 3 ปุ่มตามแอปจริง
- **Protected hashes ยังตรงเดิมทุกไฟล์:** protocol `3138CDFC899CFDD3`, APK ต้นฉบับ `44C83D53047A1917`, v3 spec `DC146CE76644CC16`, html ต้นแบบ Brew `8BAFB0A90AF8317F`, target png `CCBB5B251A7F5D89`, controller `6EF7A54AE0DFDC12`; ไฟล์ logic BLE ไม่ถูกแตะ: `ble_models.dart BDB4F5450F289216`, `ble_gateway.dart A35BAFF62B22EAFF`, `universal_ble_gateway.dart 57DEA8503C58448D`, `ble_export.dart AEC5C6885051534B`, `ble_connect_controller.dart 97D365DF1E584BD6`; HTML หน้าเชื่อมต่อ `D427C4242242FFB5`; ไฟล์สูตร `assets/recipes/dropa_recipes.json 27B2DF3A69345559` (ไบต์ตรงกับไฟล์แนบเดิม)
- **ข้อจำกัด:** สูตรที่เลือกเป็นสถานะในเซสชัน ยังไม่บันทึกลงเครื่อง (ปิด/เปิดแอปใหม่กลับไปค่าเริ่มต้น ไม่มีสูตรใช้งาน: dose 16 g, target 250 g, flow 3.5 g/s); Demo ใช้การไหลเฉลี่ยคงที่ `water_g / total_sec` ไม่ได้จำลองฟิสิกส์การรินหรือน้ำหนักจริง และการเลื่อนขั้น/นับถอยหลังทำงานเฉพาะโหมด Demo เพราะโหมด Real ยังไม่มีตัวจับเวลาหรือข้อมูลจากตาชั่ง; อุณหภูมิเป็นค่าอ้างอิงจากสูตร ไม่ได้ควบคุมกาต้มน้ำ; URL ที่มาแสดงเป็นข้อความ (ยังไม่เปิดเบราว์เซอร์เมื่อแตะ); ยังไม่ได้ทดสอบบนมือถือจริง/ตาชั่งจริงหรือ build iOS (ภาพเรนเดอร์และเทสต์เป็น headless ที่ความกว้าง 430 px; แถวปุ่มถูกออกแบบเผื่อจอ 320 px แต่ยังไม่ได้ถ่ายภาพที่ 320 px); ไม่มีการส่งคำสั่งเขียนไปที่ตาชั่ง

### 16.16 แก้ไขเซสชัน Bluetooth หลุดเมื่อออกจากหน้าเชื่อมต่อ + แสดงสถานะเชื่อมต่อจริงบนหน้าชง (2026-12-24)

- **อาการเดิม:** `BleConnectPage` สร้างและเป็นเจ้าของ `BleConnectController` เอง (`initState` เรียก `start()` และ `dispose` ตอนออกจากหน้า) เมื่อผู้ใช้กดย้อนกลับจากหน้าเชื่อมต่อขณะที่ตาชั่งยังเชื่อมอยู่ controller ถูกทำลาย/ตัดการเชื่อมต่อ ทำให้กลับมาหน้า Brew แล้วต้องสแกนและเชื่อมใหม่ทุกครั้ง และสถานะการเชื่อมต่อบนหน้าชงไม่สะท้อนสถานะจริง
- **การแก้ (UI/state เท่านั้น — ไม่แตะ `lib/ble/*`):**
  - `lib/main.dart` — `DropaApp` สร้าง `BleConnectController` ตัวเดียวระดับแอป (มีอายุเท่าแอป, `dispose` ตอนปิดแอป) ส่งเข้า `BrewV3Screen(bleController: ...)`; เพิ่มพารามิเตอร์เสริม `bleGateway`/`bleExportStore` สำหรับเทสต์
  - `lib/ui_v3/brew_v3_screen.dart` — รับ `bleController` (ถ้าไม่ส่งมา เช่น ถูก mount ตรงในเทสต์ จะสร้างเองพร้อม `bleGateway`/`bleExportStore` และ dispose เอง), ฟัง `Listenable.merge([_demo, _bleController])`, แสดงสถานะการเชื่อมต่อจริงบนหน้าชง, ส่ง controller เดิมเข้า `BleConnectPage` ทุกครั้งที่เปิดหน้าเชื่อมต่อ (ไม่สร้างใหม่) และไม่เริ่มสแกนใหม่เมื่อกลับจากหน้าเชื่อมต่อทั้งที่ยังเชื่อมอยู่
  - `lib/ui_v3/ble_connect_page.dart` — เป็น pure observer ของ controller ที่ส่งเข้ามาเท่านั้น; เลื่อน `controller.start()` ไปหลังเฟรมแรก (`addPostFrameCallback`) เพื่อไม่ให้ notify ระหว่าง build; ยังคง UI ตามแบบ `docs/ui_v3/dropa_connect_ui.html` เดิมทุกอย่าง
  - `lib/ble/ble_connect_controller.dart` / `ble_gateway.dart` / `ble_models.dart` / `universal_ble_gateway.dart` / `ble_export.dart` — **ไม่ถูกแก้ไข** (hash เดิมทุกไฟล์): ยังคงสมัครรับเฉพาะ `FFB0/FFB2`, บล็อก `F000FFC0`, ไม่อ่านอัตโนมัติ, มี link log + ต่อใหม่อัตโนมัติ 1/2/4/8 s, export JSON v2 และไม่มี write API
- **เทสต์:** `test/ui_v3/ble_connect_page_test.dart` ผ่านทั้ง 8 เทสต์ รวม “app-level BLE session survives leaving the connect page: connected → back → connected without re-scan”, “manual cancel stops a pending automatic reconnect”, “Bluetooth off and empty scan results are shown honestly” และเทสต์ BLE เดิมที่เคยล้ม 3 เทสต์ผ่านทั้งหมด (`test/ble/ble_connect_controller_test.dart` 14 เทสต์, `test/ble/ble_rules_test.dart` 10 เทสต์)
- **ข้อจำกัด:** ยังไม่ได้ทดสอบกับตาชั่ง MY_SCALE จริง (เป็น headless test + fake gateway); เมื่อปิดแอป/ถูก kill เซสชัน BLE จบตามเดิม

### 16.17 โหมดนำดริป “นำดริป” Guided Drip Mode ตาม `docs/guided/DROPA_GUIDED_MODE.md` (2026-12-24)

- **ข้อกำหนด (ตามเอกสารต้นแบบ):** (1) ก่อนชงเลือกสูตร ปรับ dose 8–40 g ปรับเป้าน้ำหนักทุกขั้นตามสัดส่วน checklist เตรียมของ อุณหภูมิ/การบด; (2) ระหว่างชงเป้าน้ำหนักสะสมตัวใหญ่ที่ขยับตามเวลา (~5 g/s, หยุดก่อนขั้นถัดไป ≥ 3 วิ) + แถบนับถอยหลัง; (3) เสียงไทย + การสั่นตอนเริ่มขั้น, ก่อนเปลี่ยนขั้น 3 วิ และตอนจบ (ปิดเสียง = งดเฉพาะเสียง การสั่นยังทำงาน) + หน้าจอไม่ดับ; (4) หยุด/ต่อ/ยกเลิกได้ ไม่มีความคลาดเคลื่อนเวลาเมื่อสลับแอป; (5) บันทึกผลต่อขั้น น้อยไป/พอดี/เกิน โดยเปลี่ยนเฉพาะผลประเมิน ไม่เปลี่ยนเป้าน้ำหนักรวม; (6) หลังชงให้คะแนนรส + คำแนะนำปรับครั้งละ 1 อย่าง + โน้ต; (7) สมุดบันทึกเก็บในเครื่อง ดู/ลบ/“ชงซ้ำ”; (8) โหมดไม่มีตาชั่งใช้ช้อน/ขีดกาและติดป้าย “ค่าประมาณ” ชัดเจน พร้อมตั้งค่า g ต่อช้อน / มล. ต่อขีดเอง
- **กฎสำคัญที่ยึดตามเอกสาร:** ตัวเลขที่ขยับคือ **เป้า** ไม่ใช่น้ำหนักจริง และติดป้าย “เป้าน้ำหนักสะสม” ตลอด; **ไม่วาดกราฟน้ำหนัก/การไหลจริง** (`BrewV3ChartCard` ไม่ปรากฏในโหมดนำดริป); สูตรที่ `timing_estimated: true` (`medina2023`, `winton2021`) แสดง “เวลาโดยประมาณ”; **ไม่แก้ BLE, Brewing Engine (`DemoBrewController`), `lib/state/demo_brew_controller.dart` หรือแอนิเมชันเดิม**; ไม่มีคำสั่งเขียนไปตาชั่ง และไม่สร้างน้ำหนัก/เวลา/โฟลว์ขึ้นเอง; ใช้ชุดสี/พื้นหลังตามธีมที่ผู้ใช้เลือก (`BrewBackgroundSelection` + `BrewV3Appearance`) ทั้งธีมมืด/สว่าง
- **เอกสารต้นแบบ (คัดลอกไบต์ตรง, ไม่ถูกแก้):** `docs/guided/DROPA_GUIDED_MODE.md` (SHA-256 ขึ้นต้น `8D700CC29CC3CF19`), `docs/guided/dropa_guided_mode.html` (`7CA013ADAC097363`)
- **ไฟล์ใหม่:**
  - `lib/guided/guided_brew_engine.dart` — โมเดล/เอนจินบริสุทธิ์ (ไม่ผูกกับ widget/BLE): `GuidedPlan.scale(recipe, doseGrams)` ปรับเป้าสะสมทุกขั้น=`round(pour_to_g × dose/recipe.doseG)`, เป้าไม่ลดลง, กรอบเวลาริน `[atSec, atSec + min(max(delta/5, 5), nextAt − atSec − 3)]` เมื่อ delta > 0 และเหลือที่พอ, ขั้นที่ delta = 0 (เช่น ขั้นปิดวาล์วของ `jaafar2026`) มีช่วงเวลา 0 และไม่ริน; `GuidedBrewSession({plan, clock})` รับนาฬิกาแบบ injectable (`DateTime Function()`) คิดเวลาจากผนัง (`accumulated + now − segmentStart`) ไม่สะสม drift, Timer ของ UI แค่สั่งวาดใหม่; `advance(now)` คืนเหตุการณ์ `stepStarted` / `prepareWarning` (เมื่อเหลือ ≤ 3 วิ) / `finished` ครั้งเดียวต่อเหตุการณ์, ข้าม backlog เก่าหลังสลับแอป (ประกาศเฉพาะขั้นปัจจุบัน), `pause(now)`/`resume(now)`/`cancel()`, และเมื่อครบเวลาจะปิดเซสชันเป็น `completed` โดยตรึงเวลาไว้ที่ `totalSec`; `outcomes` เป็น `List<GuidedPourOutcome?>` (`under`/`justRight`/`over` → น้อยไป/พอดี/เกิน) แยกจากการประเมินผล ไม่แก้เป้าน้ำหนัก; `GuidedTaste` (balanced/sour/bitter/weak/strong/none → พอดี/เปรี้ยวไป/ขมไป/จางไป/เข้มไป/ไม่ได้ให้คะแนน) พร้อม `guidedTasteAdvice` ครั้งละ 1 อย่าง (พอดี→“เก็บสูตรนี้ไว้ได้เลย”, เปรี้ยวไป→“แก้วหน้าบดละเอียดขึ้น 1 ระดับ”, ขมไป→“แก้วหน้าบดหยาบขึ้น 1 ระดับ”, จางไป→“แก้วหน้าลดน้ำ หรือเพิ่มผงกาแฟ 1 g”, เข้มไป→“แก้วหน้าเพิ่มน้ำเล็กน้อย”, ไม่ได้ให้คะแนน→“ไม่ได้ระบุรสชาติ จึงยังไม่มีคำแนะนำ”); ค่าคงที่ `kGuidedMinDoseGrams=8`, `kGuidedMaxDoseGrams=40`, `kGuidedPourRateGramsPerSecond=5`, `kGuidedMinPourSeconds=5`, `kGuidedStopBeforeNextStepSeconds=3`, `kGuidedWarningLeadSeconds=3`, `kGuidedScaleTargetLabel='เป้าน้ำหนักสะสม'`, `kGuidedApproxLabel='ค่าประมาณ'`; `clampGuidedDose`, `clampGuidedGramsPerSpoon` (1–50, ค่าเริ่มต้น 5 g), `clampGuidedMlPerMark` (5–500, ค่าเริ่มต้น 50 มล.), `formatGuidedEstimate` (ทศนิยม 1 ตำแหน่ง), `guidedSpoonsText` (“≈ N ช้อน”), `guidedMarksText` (“≈ N ขีด”), `formatGuidedThaiDate` (dd/MM/yyyy+543), `formatGuidedDripClock`
  - `lib/guided/guided_log.dart` — `GuidedStepLog`, `GuidedBrewEntry` (id, createdAt, recipeId/name, dose, water, elapsed, noScale, settings, outcomes, taste, note, `timingEstimated`), `buildGuidedBrewEntry`, JSON encode/decode, `GuidedSettings` (gramsPerSpoon, mlPerMark), `GuidedStore` abstraction, `GuidedBrewAgainRequest` (คำขอ “ชงซ้ำ” ส่งกลับหน้าแรก)
  - `lib/guided/guided_services.dart` — นามธรรมสำหรับเทสต์: `GuidedSpeaker` (`FlutterTtsGuidedSpeaker` ภาษา `th-TH`, rate 0.5), `GuidedVibrator` (`HapticGuidedVibrator`), `GuidedWakeLock` (`WakelockPlusGuidedWakeLock`), `GuidedServices` (best-effort — ถ้าเสียงหรือ wake lock ล้มเหลวไม่ทำให้การชงพัง; `announce` สั่นเสมอและพูดเฉพาะเมื่อ `soundOn`), `SharedPreferencesGuidedStore` (คีย์ `guided_brew_log_v1` / `guided_settings_v1`)
  - `lib/ui_v3/guided_widgets.dart` — ชุด widget กลางตามธีม: `GuidedPageFrame` (พื้นหลัง `BrewV3Background` + palette ตามธีม), `GuidedCard`, `GuidedButton`, `GuidedChoiceChip`, `GuidedBadge`, ตัวจัดการช่องกรอก/สี
  - `lib/ui_v3/guided_home_page.dart` — หน้าเตรียมชง: เลือกสูตรจาก 6 สูตร (`guided-recipe-dropdown`), dose 8–40 g พร้อมปุ่ม ±0.5 และตรวจช่วง (ข้อความ “รับได้ 8–40 g” เมื่อผิด, ปุ่มเริ่มถูกปิด), แสดงเป้ารวม/สัดส่วนและตารางเป้าสะสมทุกขั้นตาม dose, checklist 4 ข้อ (`guided-checklist-N` + ตัวนับ `guided-checklist-count`), อุณหภูมิ/การบดจากสูตร, ป้าย “เวลาโดยประมาณ” (`guided-estimated-badge`) เฉพาะสูตรที่ระบุ, disclaimer จากไฟล์สูตร, ปุ่มสลับมีตาชั่ง/ไม่มีตาชั่ง (`guided-mode-scale`/`guided-mode-noscale`), ตั้งค่า g/ช้อน (`guided-grams-per-spoon`) และ มล./ขีด (`guided-ml-per-mark`) พร้อมปุ่ม ± และ validate (‘รับได้ 1–50 g ต่อช้อน’ / ‘รับได้ 5–500 มล. ต่อขีด’), แผง “ค่าประมาณ” (`guided-approx-badge`/`guided-approx-summary`/`guided-approx-example`), แสดงตัวอย่างสมุดบันทึก + เปิดหน้าสมุดบันทึก (`guided-open-logbook`), รับ `GuidedBrewAgainRequest` เพื่อ prefill สูตร/dose/โหมด/ค่าแปลง แล้วแจ้ง SnackBar ‘ตั้งค่า … พร้อมเริ่มชง’, เริ่มชง (`guided-start-button`) ไปหน้า `GuidedBrewPage` และเมื่อกลับมาจะโหลดรายการบันทึกใหม่
  - `lib/ui_v3/guided_brew_page.dart` — หน้าระหว่างชง: ใช้ `Timer.periodic` 100 ms แค่สั่งวาดใหม่ + `WidgetsBindingObserver` เรียก `advance(now)` ทันทีเมื่อกลับจากพื้นหลัง; เปิด `GuidedWakeLock` ระหว่างชงและปิดเมื่อออก (รวมถึงตอน dispose); เล่นเสียง/สั่นผ่าน `services.announce` ตามเหตุการณ์จาก `advance` (เริ่มขั้น/เตือน 3 วิ/จบ) — ปุ่มปิดเสียง (`guided-sound-toggle`, ข้อความ `guided-sound-toggle-label` = ‘เสียงเปิด’/‘เสียงปิด’) งดเฉพาะเสียง; แสดง **เป้าน้ำหนักสะสม** ตัวใหญ่ (`guided-big-target` + หน่วย `guided-target-unit`, ป้าย `guided-target-pill`/`guided-target-label`, คำบรรยาย `guided-target-caption` ว่าเป็นเป้าไม่ใช่น้ำหนักจริง), ขั้น `k/N` (`guided-step-label`), การกระทำขั้นนี้ (`guided-step-action`), ข้อมูลสูตร (`guided-brew-info`, ป้ายประมาณถ้ามี), แถบนับถอยหลัง (`guided-countdown-bar`) + ตัวเลข (`guided-next-countdown`), เวลาที่ผ่านไป (`guided-elapsed`), ข้อความหยุด (`guided-paused-note`), ปุ่มประเมินผลต่อขั้น (`guided-feedback-under`/`guided-feedback-justRight`/`guided-feedback-over` + `guided-feedback-status`), ปุ่มหยุด/ต่อ (`guided-pause-button`), ปุ่มยกเลิก (`guided-cancel-button`) เปิด dialog ‘ยกเลิกการชง?’ (`guided-cancel-keep`/`guided-cancel-confirm` — ยืนยันแล้วไม่บันทึก หยุดเสียง/ปล่อย wake lock และ pop ออก), ปุ่ม back/gesture (`PopScope`) ก็ถามยืนยันเช่นกัน; การ์ดรายการทุกขั้น (`guided-steps-card`); โหมดไม่มีตาชั่งแสดงเป้าเป็น “≈ N ขีด” พร้อมป้าย “ค่าประมาณ” และข้อมูลช้อน/ขีด; **ไม่มีกราฟ**; เมื่อจบเปิดหน้า `GuidedFinishPage` อัตโนมัติและส่ง entry กลับเมื่อบันทึก
  - `lib/ui_v3/guided_finish_page.dart` — หน้าจบ: สรุปสูตร/เวลา/ปริมาณ, ผลประเมินทุกขั้น (`guided-summary-outcome-N`), ป้าย “เวลาโดยประมาณ” ถ้าสูตรประมาณ (`guided-finish-estimated-badge`), ป้าย/ข้อความ “ค่าประมาณ” + สรุปช้อน/ขีดถ้าโหมดไม่มีตาชั่ง (`guided-finish-approx-badge`/`guided-finish-approx-text`), เลือกคะแนนรส (`guided-taste-{code}`), แสดงคำแนะนำครั้งละ 1 อย่าง (`guided-advice`), ช่องโน้ต (`guided-note-field`), ปุ่มบันทึก (`guided-save-button` — บันทึกผ่าน `GuidedStore` แล้ว pop กลับพร้อม entry) และปุ่มทิ้ง (`guided-finish-discard-button`)
  - `lib/ui_v3/guided_logbook_page.dart` — สมุดบันทึกในเครื่อง: รายการเรียงใหม่สุดก่อน (`guided-log-entry-N`, แตะที่ `guided-log-entry-tap-N`), หน้ารายละเอียด (`guided-log-detail*` — สูตร, วันที่แบบไทย พ.ศ., dose/น้ำรวม/เวลา, ผลทุกขั้น, คะแนนรส+คำแนะนำ, โน้ต, ป้ายประมาณถ้าไม่มีตาชั่ง), ปุ่ม “ชงซ้ำ” (`guided-log-again` pop กลับพร้อม `GuidedBrewAgainRequest.fromEntry`), ปุ่มลบ (`guided-log-delete` + dialog ยืนยัน `guided-log-delete-confirm`/`guided-log-delete-cancel`), สถานะว่าง (`guided-log-empty`)
- **ไฟล์ที่แก้:**
  - `lib/ui_v3/brew_v3_view.dart` — เพิ่ม `onOpenGuided` ใน `BrewV3View`/`BrewV3Scene`; ปุ่ม **“นำดริป”** (`brew-guided-button`, ข้อความ `brew-guided-button-label`, semantics ‘เปิดโหมดนำดริป (ไม่ต้องใช้บลูทูธ)’) วางมุม**ขวาบน** แยกจากแถวซ้าย (เชื่อมต่อ + DEMO) เพื่อไม่ให้ทับ hotspot หลอดไฟ 48dp+ กลางด้านบน (พบจากเทสต์ว่าถ้าวางต่อท้ายแถวซ้ายจะบังหลอดไฟในจอ 430 px) — ใช้งานได้ทั้งโหมด Real และ Demo และไม่แตะ BLE
  - `lib/ui_v3/brew_v3_screen.dart` — เพิ่มพารามิเตอร์เสริม `guidedStore`, `guidedServices`, `guidedClock` (สำหรับเทสต์/เรนเดอร์), สร้าง store/services แบบ lazy (ถ้าสร้างเองจะ dispose/หยุดเสียงเองเมื่อออก), `_openGuided()` เปิด `GuidedHomePage` พร้อมธีมปัจจุบัน สูตรที่เลือกอยู่ (ถ้ามี) และหยุดเสียงเมื่อกลับ
  - `pubspec.yaml` / `pubspec.lock` — เพิ่ม `flutter_tts ^4.2.5` (Apache-2.0) และ `wakelock_plus ^1.8.2` (BSD-3-Clause) ผ่าน `flutter pub add` (ได้ `package_info_plus 10.2.2` ฯลฯ ตาม dependency)
  - `android/app/src/main/AndroidManifest.xml` — เพิ่ม `<queries>` intent `android.intent.action.TTS_SERVICE` สำหรับ Android 11+ package visibility ของ TTS (ไม่เพิ่ม permission อื่น)
- **ไฟล์ทดสอบ:** ใหม่ `test/guided/guided_test_support.dart` (โหลดสูตรจริง, `GuidedFakeClock`, speaker/vibrator/wake lock ปลอมที่บันทึกเหตุการณ์, `GuidedMemoryStore`, `GuidedTestRig`); ใหม่ `test/guided/guided_brew_engine_test.dart` (21 เทสต์: การปรับสัดส่วน dose, เป้าไม่ลดลง, กรอบเวลาริน/ขั้น delta 0, ลำดับเหตุการณ์เริ่ม/เตือน 3 วิ/จบ, pause/resume, กระโดดข้ามเวลาหลังสลับแอป, cancel, ผลต่อขั้น, คะแนนรส→คำแนะนำ, JSON round trip, clamp การตั้งค่า, brew-again request); ใหม่ `test/ui_v3/guided_mode_test.dart` (15 เทสต์: ปุ่มนำดริปไม่แตะ BLE + ไม่ทับหลอดไฟ, ปุ่มในโหมด Demo, หน้าแรกเลือกสูตร/ปรับ dose 8–40/clamp/checklist/ป้ายประมาณ, โหลดสูตรล้มเหลว+retry, เป้า/นับถอยหลัง/เสียง+สั่น/ปิดเสียงเฉพาะเสียง/wake lock, หยุด-ต่อไม่คลาดเคลื่อน, สลับแอปแล้วจบเปิดหน้าจบ, ยกเลิก+ยืนยันไม่บันทึก, ป้ายประมาณระหว่างชง, back gesture ยืนยันยกเลิก, บันทึกผลต่อขั้น+จบ+รส+คำแนะนำ+โน้ต+บันทึกครบ, ไม่ให้คะแนนบันทึกตรงไปตรงมา, สมุดบันทึก ดู/ลบ/ชงซ้ำ, ชงซ้ำ prefill จากหน้าแรก, ตั้งค่า g/ช้อน-มล./ขีดและข้อความ approximate); ใหม่ `test/ui_v3/guided_render_test.dart` (4 เทสต์ เก็บภาพ 12 ภาพ; ใช้ฟอนต์ไทยจริง + fake clock/services/store; ไม่มี TTS/BLE จริง)
- **ผลตรวจ (2026-12-24):**
  - `flutter analyze` → **No issues found!** (15.5s)
  - `flutter test --timeout 120s` → **138 passed** (00:41) = เดิม 95 + BLE fix/หน้าเชื่อมต่อ + guided ใหม่ (`guided_brew_engine_test.dart` 21, `guided_mode_test.dart` 15, `guided_render_test.dart` 4, `ble_connect_page_test.dart` 8 ฯลฯ)
  - `flutter build apk --debug` → **สำเร็จ** `build\app\outputs\flutter-apk\app-debug.apk` (**198,568,860 bytes**, debug, 2026-12-24 21:01:39); ตรวจใน APK พบ `assets/flutter_assets/assets/recipes/dropa_recipes.json`
  - screenshot ใหม่ใน `docs/ui_v3/progress/` (430 px wide, ฟอนต์ไทยจริง, headless render): `guided_01_brew_entry.png` (ปุ่ม “นำดริป” มุมขวาบนของหน้าชงจริงคู่กับปุ่มเชื่อมต่อ/ป้าย DEMO), `guided_02_home_kasuya.png` (หน้าแรกนำดริป Kasuya 20 g โหมดตาชั่ง ธีมสตูดิโอดำ: สูตร/dose/เป้ารวม 300 g/ตาราง 5 ขั้น/checklist/อุณหภูมิ-การบด), `guided_03_home_medina_light.png` (Medina บนธีม Matcha สว่าง พร้อมป้าย “เวลาโดยประมาณ” + disclaimer), `guided_04_home_noscale.png` (โหมดไม่มีตาชั่ง: ป้าย “ค่าประมาณ”, ตั้งค่า 5 g/ช้อน · 50 มล./ขีด, ตัวอย่าง ≈ ช้อน/≈ ขีด และเป้าต่อขั้นแบบประมาณ), `guided_05_brew_pouring.png` (กำลังริน 3 วิ: เป้าน้ำหนักสะสม 15 g / เป้าขั้น 60 g, ป้าย “เป้าน้ำหนักสะสม”, นับถอยหลัง, ปุ่มผลต่อขั้น, ไม่มีกราฟ), `guided_06_brew_light_feedback.png` (ธีม Matcha สว่าง 50 วิ ขั้น 2/5 พร้อมผล “พอดี”), `guided_07_brew_noscale.png` (โหมดไม่มีตาชั่ง: เป้า “≈ 0.3 ขีด” + ป้าย “ค่าประมาณ” + ข้อมูลช้อน/ขีด), `guided_08_brew_medina_estimated.png` (Medina ระหว่างชงพร้อมป้าย “เวลาโดยประมาณ”), `guided_09_finish.png` (หน้าจบ: ผลต่อขั้น น้อยไป/พอดี/เกิน/ไม่ได้ระบุ, รส “ขมไป” → คำแนะนำ “แก้วหน้าบดหยาบขึ้น 1 ระดับ”, โน้ต), `guided_10_finish_noscale.png` (หน้าจบโหมดไม่มีตาชั่ง: ป้าย “ค่าประมาณ” + สรุปช้อน/ขีด, รส “จางไป” → คำแนะนำ), `guided_11_logbook_list.png` (สมุดบันทึก 3 รายการ เรียงใหม่สุดก่อน), `guided_12_logbook_detail.png` (รายละเอียดรายการไม่มีตาชั่ง: วันที่ไทย พ.ศ., ผลทุกขั้น, คำแนะนำ, ปุ่ม “ชงซ้ำ”/ลบ)
  - Protected hashes ยังตรงเดิมทุกไฟล์: protocol `3138CDFC899CFDD3`, APK ต้นฉบับ `44C83D53047A1917`, v3 spec `DC146CE76644CC16`, html ต้นแบบ Brew `8BAFB0A90AF8317F`, target png `CCBB5B251A7F5D89`, controller `6EF7A54AE0DFDC12`; ไฟล์ logic BLE ไม่ถูกแตะ: `ble_models.dart BDB4F5450F289216`, `ble_gateway.dart A35BAFF62B22EAFF`, `universal_ble_gateway.dart 57DEA8503C58448D`, `ble_export.dart AEC5C6885051534B`, `ble_connect_controller.dart 97D365DF1E584BD6`; HTML หน้าเชื่อมต่อ `D427C4242242FFB5`; ไฟล์สูตร `assets/recipes/dropa_recipes.json 27B2DF3A69345559`; เอกสาร guided `8D700CC29CC3CF19` / `7CA013ADAC097363`
- **ข้อจำกัด:** เสียงไทยใช้ `flutter_tts` (th-TH) และการสั่นใช้ `HapticFeedback` — ยังไม่ได้ทดสอบเสียง/การสั่น/การคงหน้าจอจริงบนอุปกรณ์ (เทสต์ตรวจเฉพาะว่าเรียก speaker/vibrator/wake lock ถูกจังหวะและปิดเสียงแล้วไม่เรียกเสียงแต่ยังสั่น); ยังไม่ได้ทดสอบกับตาชั่งจริงหรือมีโหมดอ่านน้ำหนักจริงใน guided (โหมดนำดริปทำงานด้วยเวลาล้วน ๆ ไม่มีคำสั่งเขียนและไม่ถอดรหัสแพ็กเก็ต); โหมดไม่มีตาชั่งเป็นการประมาณด้วยช้อน/ขีดตามที่ผู้ใช้ตั้งค่า ไม่ใช่การวัด; ถ้าแอปถูก kill ระหว่างชง เซสชันจะหายและไม่มีการกู้คืน (บันทึกเฉพาะเมื่อผู้ใช้กดบันทึกในหน้าจบ); การปิดเสียงบันทึกเป็นส่วนหนึ่งของ `GuidedSettings` (`soundOn`) ลงเครื่องผ่าน `guided_settings_v1`; ยังไม่ build iOS (ต้องใช้ macOS/CI); ภาพเรนเดอร์เป็น headless ที่ความกว้าง 430 px ไม่ใช่การทดสอบบนมือถือจริง

## 17. โหมดหน้าหลักหน้าเดียว, ชงอัตโนมัติจากตาชั่งจริง, โปรไฟล์ของฉัน, ระบบอัปเดตในแอป และการเผยแพร่ v1 บน GitHub (2026-12-27)

- **สรุปการเปลี่ยนแปลงหลัง §16.17:** เปลี่ยนแนวทางเป็นหน้าชงหน้าเดียว (`docs/DROPA_ONE_SCREEN_MODE.md`) — หน้าเลือกโหมดตอนเปิดแอปครั้งแรก 3 ตัวเลือก (ตาชั่งบลูทูธ / ตาชั่งธรรมดา / ไม่มีตาชั่งตวงประมาณ), ยุบโหมดนำดริปเดิมเข้าเป็นพฤติกรรมในหน้าหลัก (ตัวเลขใหญ่ = **เป้า** ไม่ใช่น้ำหนักจริง, กราฟ = แผนการริน, ปุ่มStop เปิด dialog พัก/ชงต่อ/ยกเลิก, ชีตจบคะแนนรส+โน้ตโดยไม่มีผลรายขั้น), เพิ่มปุ่มเปิด-ปิดเสียงผู้ช่วยมุมขวาบน, ปุ่ม `นำดริป` เดิมถูกถอดออกจากหน้าหลัก; หน้า `GuidedHomePage`/`GuidedBrewPage`/`GuidedFinishPage` และ `guided_*` tests ยังคงอยู่ใน repo ในฐานะคอมโพเนนต์/ชุดทดสอบ แต่เส้นทางหลักของผู้ใช้คือหน้าหลักหน้าเดียว (บันทึกในสมุดบันทึกและค่า g/ช้อน-มล./ขีด ใช้ร่วมกัน)
- **ชงอัตโนมัติจากตาชั่งจริง (`docs/DROPA_ROUND_SMOOTH_AUTOBREW.md`):** `lib/brew/real_brew_engine.dart` — state machine `idle → countdown (3 วิ) → needsTare / readyToPour → brewing → completed / stopped`; ตรวจ Tare ±0.5 g โดยไม่ส่งคำสั่งไปตาชั่ง, ตรวจจับการรินต่อเนื่อง ≥ +1 g (2 แพ็กเก็ต), จับเวลาแบบผนังเวลาและเดินต่อเมื่อตาชั่งหลุดโดยไม่สร้างน้ำหนักปลอม, จบอัตโนมัติเมื่อครบเวลาและน้ำหนักนิ่ง, บันทึก samples ลงกราฟ + บันทึกประวัติ (`brew-summary-dialog`), เสียงผู้ช่วยไทย (`lib/brew/brew_voice_coach.dart`) ตามเหตุการณ์; ฝั่ง UI ใช้ `Ticker` วาดลื่นขึ้น + แยก `RepaintBoundary`; หน้าเชื่อมต่อ BLE ยังคงอ่านอย่างเดียว (`FFB0/FFB2`, บล็อก `F000FFC0`, ไม่มี write/tare)
- **โปรไฟล์ของฉัน:** `lib/recipes/custom_profile_store.dart` (SharedPreferences) + `lib/ui_v3/custom_profile_editor_page.dart` + ส่วน "โปรไฟล์ของฉัน" ใน `drip_profiles_page.dart` — สร้าง/แก้ไข/คัดลอกจากสูตร/ลบ, ตรวจเวลาและเป้าสะสมต้องเพิ่มขึ้นตามลำดับ, เก็บในเครื่อง
- **ระบบอัปเดตในแอป (เหมือนแนวทาง Crema):**
  - `lib/updates/app_update.dart` — `UpdateInfo`/`ReleaseAsset` จาก GitHub Releases API, `parseSemanticVersion`, `isNewerRelease` (เทียบ build number ก่อนจาก tag/ชื่อไฟล์ APK แล้วค่อยเทียบ semver), `AppUpdateService.fetchLatest` + `downloadApk` (เขียน `.part` ในโฟลเดอร์ temp `updates/`, ตรวจ SHA-256 จาก asset `digest`, rename เมื่อผ่าน), `MethodChannelUpdatePlatform` (channel `com.dropa.dropa/updater`), `ApkInstallResult { started, permissionRequired, failed }`
  - `lib/updates/update_controller.dart` — `UpdateStatus`, `checkForUpdate({silent})` (เงียบ + แคช 1 ชม. ด้วยคีย์ `dropa.update.lastCheck`; manual ข้ามแคชและแสดงผล up-to-date/error ผ่าน dialog), `downloadAndInstall`, `installDownloaded`, `openInstallPermissionSettings`, `openReleasePage`, `dismissPrompt` (คีย์ `dropa.update.dismissedVersion`), `shouldAutoPrompt`/`shouldShowPrompt`
  - `lib/updates/update_dialog.dart` + `lib/updates/update_prompt_host.dart` — dialog ธีมตาม `BrewV3Appearance` ของพื้นหลังปัจจุบัน; host ฟัง controller ครอบ `home` ใน `MaterialApp` (เรียก `scheduleFrame()` เพื่อให้ post-frame callback ทำงานตอน idle)
  - `lib/main.dart` — `main()` อ่าน `PackageInfo` (fallback `1.0.0`/`1`), สร้าง `UpdateController` + `AppUpdateService()` + `MethodChannelUpdatePlatform()`, ส่งเข้า `DropaApp(updateController: ...)` และเรียก `checkForUpdate(silent: true)`; `DropaApp`/`BrewV3Screen` รับ `updateController` แบบ optional (null = ปิดฟีเจอร์อัปเดตสำหรับเทสต์เดิม) และมี `onBackgroundChanged` เพื่อให้ dialog ใช้ธีมเดียวกับหน้าชง
  - `lib/ui_v3/scale_mode_pages.dart` + `lib/ui_v3/brew_v3_screen.dart` — เพิ่ม `ScaleModeSheetOpenUpdates` และรายการ **"อัปเดตแอป"** (`sheet-check-updates`) ในชีตป้ายโหมด แสดงเวอร์ชันที่ติดตั้ง (`ติดตั้งอยู่ 1.0.0 · v1`)
  - Android native: `MainActivity.kt` (method channel `canRequestPackageInstalls`, `openInstallPermissionSettings`, `installApk` ผ่าน `FileProvider` + `ACTION_VIEW` package-archive, คืน `permission_required` ถ้ายังไม่ได้รับอนุญาต), `res/xml/file_paths.xml` (`updates/` ใต้ cache/files/external-files), `AndroidManifest.xml` (`INTERNET`, `REQUEST_INSTALL_PACKAGES`, provider `${applicationId}.fileprovider`), `android/app/build.gradle.kts` (`androidx.core:core-ktx:1.19.1`, `compileSdk = 37` เพราะ dependency ต้องใช้ API 37; targetSdk ยังเป็น 36, minSdk 24)
  - deps ใหม่ใน `pubspec.yaml`: `http ^1.6.0`, `crypto ^3.0.8`, `package_info_plus ^10.2.2`, `url_launcher ^6.3.2` (เดิมเป็น transitive ทั้งหมด)
  - iOS ไม่ต้องแก้โค้ดเนทีฟ (dialog เปิดหน้า Release ผ่าน `url_launcher`); ยังไม่ได้ build iOS บนเครื่องนี้
- **เอกสาร/รีลีส:** เขียน `README.md` ใหม่ให้ครบรายละเอียดแอป (แบบเดียวกับ Crema), เพิ่ม `docs/updates.md`, `docs/releases.md`, `docs/ios-build.md`, `codemagic.yaml` (workflows `ios-unsigned`/`ios-release`, bundle `com.dropa.dropa`, project อยู่ที่ root), เขียน `.gitignore` ใหม่ (ไม่รวม `analysis/`, `Nutridays_*.apk`, `png/`, `build/`, `.dart_tool/`, `Dropa-v*.apk`, keystore/secret ฯลฯ)
- **ผลตรวจ (2026-12-27):**
  - `flutter analyze` → **No issues found!**
  - `flutter test --timeout 120s` → **192 passed** (167 เดิม + 25 ใหม่ใน `test/updates/app_update_test.dart`: release parsing, version comparison, fetch/download/SHA-256, controller, dialog, DropaApp auto-prompt + mode-sheet entry)
  - `flutter build apk --release` → **สำเร็จ** `build/app/outputs/flutter-apk/app-release.apk` → คัดลอกเป็น `D:\DROPA\Dropa-v1.apk` (**54,516,687 bytes**, SHA-256 `1E7B225A1E6469396FA97E36FFB37C6513CF37CFD6C3FF9EC7B4AD571E3E9580`), ตรวจด้วย `aapt2`: package `com.dropa.dropa`, versionName `1.0.0`, versionCode `1`, label `DROPA`, minSdk 24, targetSdk 36, compileSdk 37, สิทธิ์ `INTERNET` + `REQUEST_INSTALL_PACKAGES`; `apksigner`: เซ็นด้วย debug cert `CN=Android Debug` SHA-256 `674c0603db079234231c88a410b01a6d0919589ca5e0d7b9d50ee268d6ddd2a0`
  - GitHub repo `jadawingga2020/dropa` (public) — push branch `main`, tag `v1`, GitHub Release **v1** (published) แนบ asset `Dropa-v1.apk`; ระบบอัปเดตในแอปเรียก `https://api.github.com/repos/jadawingga2020/dropa/releases/latest`
  - ไม่แตะ: `analysis/` (447 MB), `Nutridays_1.3.0_APKPure.apk` (SHA-256 `44C83D53047A1917DF1BB659CBBF74EA4D57D71C6C96A8DB129C886376913D09`), ไฟล์ logic BLE (`lib/ble/*`) และไฟล์เอกสารต้นแบบ
- **ข้อจำกัด:** ยังไม่ได้ทดสอบ build v1 บนอุปกรณ์ Android/iOS จริงกับตาชั่งจริง; APK เซ็นด้วย debug keystore (ต้องใช้ keystore เดิมทุกครั้งที่ออกรุ่นถัดไป มิฉะนั้นผู้ใช้ต้องถอน/ติดตั้งใหม่); การอัปเดตต้องมี release ที่ publish แล้วและมี asset `.apk`; iOS ต้อง build IPA ผ่าน macOS/Codemagic และติดตั้งผ่าน Sideloadly/TestFlight

## 18. v2 — หน้าชงสตูดิโอสมจริง (Option C), ปุ่มสลับสมจริง/ดั้งเดิม และการเผยแพร่ v2 (2026-12-27)

- **สรุป:** เพิ่มหน้าชงแบบภาพถ่ายสตูดิโอสมจริง (Option C) สำหรับพื้นหลัง **สตูดิโอดำ** โดยค่าเริ่มต้น — ภาพพื้นหลังเป็นภาพถ่ายสตูดิโอถ่ายของจริง (แก้ว V60 ตั้งบนขาตั้งและเซิร์ฟเวอร์แก้วเปล่าบนตาชั่งดำ) แล้ว Flutter วาดเฉพาะเลเยอร์มีชีวิตทับตามค่าจริง: น้ำกาแฟสีอำพันหลังแก้วเซิร์ฟเวอร์พร้อมระลอก, สาย/หยดกาแฟตามอัตราการไหล, ขีดตวง 100/200/300 g, เส้นเป้าเขียว, และจอ OLED ตาชั่งแสดงเวลาชง + น้ำหนัก; เพิ่มปุ่ม **สมจริง / ดั้งเดิม** มุมขวาบนเพื่อสลับกับหน้าชงเวกเตอร์คลาสสิกและจำค่าที่เลือก; ธีมอื่น/รูปจากคลัง/สีเองยังใช้แบบดั้งเดิม; แก้ lint และเพิ่มเทสต์เรนเดอร์ชุดพรีวิว; อัปเดตภาพหน้าจอ เอกสาร และออกรีลีส **v2 (1.1.0+2)**
- **ไฟล์ใหม่:**
  - `assets/images/brew_studio_option_c.jpg` — ภาพพื้นหลังสตูดิโอ Option C (864×1080, 110,456 bytes) ลงทะเบียนใน `pubspec.yaml` (`assets:`) และถูก bundle ใน APK จริง (`assets/flutter_assets/assets/images/brew_studio_option_c.jpg`)
  - `lib/ui_v3/brew_studio_painter.dart` — ค่าคงที่ `kBrewStudioOptionCAsset = 'assets/images/brew_studio_option_c.jpg'`, `BrewStudioGeometry` (พิกัดมาตรฐาน 360×450 เดียวกับ `BrewV3Scene`: จุดปล่อยสายใต้ V60, แองเคอร์ระดับน้ำในแก้วเซิร์ฟเวอร์แบบ taper, เส้นรอบในแก้ว, กรอบจอ OLED ตาชั่ง), `StudioOverlayPainter.paintMoving` (น้ำกาแฟ/เงาสะท้อน/ระลอก/สายและหยด/ขีดตวง/เส้นเป้า/เวลา-น้ำหนักบน OLED) และ `paintStaticFront` (รายละเอียดหน้าจอ/ขอบแก้ว) — ไม่แตะ logic BLE, `RealBrewEngine` หรือ `DemoBrewController`
  - `test/ui_v3/render_studio_preview_test.dart` — เทสต์เรนเดอร์พรีวิว Option C 5 ภาพ (เทียบสถานะชงจริง/หยดช้า/ออฟไลน์/ปิดโคมไฟ/โหมดดั้งเดิมธีม Aurora) เขียนไฟล์ลง `build/studio_preview/` ที่ถูก ignore (ปรับจาก path scratch เดิมให้ portable)
- **ไฟล์ที่แก้:**
  - `lib/ui_v3/brew_v3_background_store.dart` — เพิ่ม `BrewSceneStyleStore` (`loadUseStudioStyle`/`saveUseStudioStyle`) และ `SharedPreferencesBrewSceneStyleStore` คีย์ `brew_v3_studio_style`
  - `lib/ui_v3/brew_v3_screen.dart` — รับ `sceneStyleStore` (inject สำหรับเทสต์), โหลด/บันทึกสไตล์ฉาก, ค่าเริ่มต้นเป็นโหมดสมจริงเมื่อพื้นหลังเป็น `BrewBackgroundSelection.studioBlack`, `_applyBackground` ตั้ง `_useStudioStyle` ตามธีมและบันทึกค่า, เลือกรูปจากคลังตั้งเป็นแบบดั้งเดิม (`false`), ส่ง `useStudioPhoto` + `onToggleSceneStyle` ลง `BrewV3View`
  - `lib/ui_v3/brew_v3_view.dart` — `BrewV3Scene`/`BrewV3View` รับ `useStudioPhoto` (ค่าเริ่มต้น true เฉพาะ `studioBlack`) และ `onToggleSceneStyle`; แสดง `Image.asset(kBrewStudioOptionCAsset, key: Key('brew-studio-photo'), fit: BoxFit.fill)` พร้อม vignette; ใช้ `effectiveBackground` เป็นสีเข้มเดียวกับภาพในโหมดสมจริง; เพิ่มปุ่ม `brew-scene-style-toggle` (`สมจริง`/`ดั้งเดิม`) ใต้ปุ่มเสียงมุมขวาบน; ปรับปุ่มเสียงเป็น tapHeight 40 และ hotspot คำบรรยาย BLE เป็น top 78
  - `lib/ui_v3/brew_v3_painters.dart` — `BackgroundLightPainter`/`LampPainter`/`GaugePainter`/`DevicePainter` รับ `studioPhoto` (ปิดไฟ = หรี่ภาพถ่าย, ซ่อนโคมไฟการ์ตูน, เลื่อนเกจขึ้นเป็น 14, ส่งต่อให้ `StudioOverlayPainter`, อัปเดต `shouldRepaint`)
  - `lib/ui_v3/brew_studio_painter.dart` — แก้ lint `unnecessary_const` ที่ `stops` (analyze ผ่านสะอาด)
  - `pubspec.yaml` — เพิ่ม asset ภาพสตูดิโอ และ bump `version: 1.1.0+2`
  - `docs/ui_v3/progress/` — ภาพที่เรนเดอร์ใหม่ 10 ไฟล์จาก `render_screens_test` (หน้าชงธีมสตูดิโอ/สูตร/กราฟ/guided ที่ใช้ธีมนี้แสดงโหมดสมจริง)
  - `README.md`, `docs/releases.md`, `docs/updates.md`, `docs/ios-build.md` — อัปเดตเป็น v2: ฟีเจอร์หน้าชงสมจริง, ตารางดาวน์โหลด `Dropa-v2.apk`, SHA-256/ขนาด APK, ประวัติเวอร์ชัน, ตัวอย่างการออกรุ่นถัดไปเป็น v3 (`1.2.0+3`), เวอร์ชันสำหรับ build IPA (`1.1.0+2`)
- **ผลตรวจ (2026-12-27):**
  - `flutter analyze` → **No issues found!**
  - `flutter test --timeout 120s` → **193 passed** (192 เดิม + `render_studio_preview_test.dart` 1)
  - `flutter build apk --release` → **สำเร็จ** `build/app/outputs/flutter-apk/app-release.apk` → คัดลอกเป็น `D:\DROPA\Dropa-v2.apk` (**54,775,173 bytes**, SHA-256 `5C4C7DDFF1EE92DAA97878D6CFA37699B30E24904A0A170E42914F4D9949DB04`); `aapt2`: package `com.dropa.dropa`, versionName `1.1.0`, versionCode `2`, label `DROPA`, compileSdk 37, targetSdk 36; พบ `assets/flutter_assets/assets/images/brew_studio_option_c.jpg` ใน APK; `apksigner`: debug cert `CN=Android Debug` SHA-256 `674c0603db079234231c88a410b01a6d0919589ca5e0d7b9d50ee268d6ddd2a0` (ตัวเดียวกับ v1 → อัปเดตทับ v1 ได้)
  - GitHub repo `jadawingga2020/dropa` — push commit v2 ขึ้น `main`, tag `v2`, GitHub Release **v2** (published, ไม่ใช่ draft/pre-release) แนบ asset `Dropa-v2.apk`; `releases/latest` ชี้ที่ v2 และ `digest` ของ asset ตรงกับ SHA-256 ด้านบน; asset ของ v1 ไม่ถูกแก้ไข
  - ไม่แตะ: `analysis/` (447 MB), `Nutridays_1.3.0_APKPure.apk` (SHA-256 `44C83D53047A1917DF1BB659CBBF74EA4D57D71C6C96A8DB129C886376913D09`), ไฟล์ logic BLE (`lib/ble/*`) และ asset/สูตรเดิม
- **ข้อจำกัด:** หน้าชงโหมดสมจริงยังไม่ได้ทดสอบบนอุปกรณ์ Android/iOS จริงหรือกับตาชั่งจริง; ภาพพื้นหลังเป็นภาพถ่ายที่ bundle ไว้ (~110 KB) ส่วนน้ำกาแฟ/สายริน/จอ OLED เป็นเลเยอร์วาดตามค่าจริง ไม่ใช่ภาพถ่ายสด; ภาพถูกออกแบบสำหรับธีมสตูดิโอดำเท่านั้น (ธีมอื่นยังเป็นเวกเตอร์ดั้งเดิม); v2 ยังเซ็นด้วย debug keystore เดิมและยังไม่ได้ build IPA บนเครื่องนี้ (ต้อง build ผ่าน macOS/Codemagic — `pubspec.yaml` พร้อมที่ `1.1.0+2`)

## 19. v4 — ลดดีเลย์ตัวเลขน้ำหนักตาชั่ง Bluetooth และเพิ่มความลื่นหน้าชง (2026-12-29)

- **ปัญหาที่รายงาน:** สมาชิกกลุ่มทดสอบแจ้งว่าตอนดริปจริง ตัวเลขน้ำหนักบนจอแอปดีเลย์จากหน้าจอตาชั่งจริงราว 1–2 วินาที ทำให้เทน้ำเลยเป้า
- **ไฟล์ที่แก้:**
  - `lib/ble/universal_ble_gateway.dart` — ผูก `characteristicValueStream` ก่อนเปิด CCCD (`subscribeNotifications`/`subscribeIndications`) และยกเลิก listener หาก subscribe พลาด; เพิ่ม `requestConnectionPriority(deviceId, BleConnectionPriority.highPerformance, timeout: 2s)` เฉพาะ Android แบบ best-effort หลัง subscribe (เป็นคำแนะนำ link parameter ระดับ OS เท่านั้น — ยังคงอ่านอย่างเดียว `FFB0/FFB2`, บล็อก `F000FFC0`, ไม่มีคำสั่งเขียน/Tare)
  - `lib/ble/ble_connect_controller.dart` — เพิ่มตัววัดความถี่รับแพ็กเก็ต `FFB2` (`packetsPerSecond`, `lastPacketIntervalMs`, `maxPacketIntervalMs`) และรีเซ็ตเมื่อตัด/หลุดการเชื่อมต่อ
  - `lib/ui_v3/ble_connect_page.dart` — แสดงบรรทัด `อัตรารับน้ำหนักจริง` (`Key('ble-packet-rate-stats')`) ในส่วนข้อมูลสำหรับนักพัฒนา
  - `lib/ui_v3/brew_v3_screen.dart` — ตัดการอัปเดต `_liveState`/`_visuals`/กราฟซ้ำ 2 รอบต่อ 1 packet (ให้ `_handleRealEngineChanged()` จัดการรอบเดียวและข้าม repaint เมื่อเป็น frame ที่ไม่เปลี่ยนค่า); ปรับ `_kVisualSmoothTauSeconds` จาก `0.032` → `0.022`
  - `lib/ui_v3/brew_v3_painters.dart` — เพิ่ม `GaugePaintMode` (`arc`/`text`) และ `DevicePaintMode` (`movingLiquid`/`display`) เพื่อแยก layer แอนิเมชัน 60/120 fps ออกจากตัวเลข/จอ OLED (ลด `TextPainter` layout ต่อเฟรม)
  - `lib/ui_v3/brew_studio_painter.dart` — เพิ่ม `paintMovingLiquid`/`paintDisplay`, ถอด `MaskFilter.blur` ออกจากเงาแก้ว/สายน้ำ/หยดกาแฟ/จุดสถานะ OLED, และใช้ `TextPainter` เดียวพร้อม `TextStyle.shadows`
  - `lib/ui_v3/brew_v3_view.dart` — ครอบภาพสตูดิโอ Option C + vignette ด้วย `RepaintBoundary` และแยก `RepaintBoundary` สำหรับ `brew-gauge-arc-layer`, `brew-gauge-layer`, `brew-device-layer`, `brew-device-display-layer`
  - `test/ble/ble_real_scale_test.dart` — เพิ่มการตรวจ `lastPacketIntervalMs`, `maxPacketIntervalMs`, `packetsPerSecond`
  - `pubspec.yaml` — bump `version: 1.2.1+4`
- **ผลตรวจและทดสอบกับฮาร์ดแวร์จริง (2026-12-29):**
  - `flutter analyze` → **No issues found!**
  - `flutter test --timeout 120s` → **195 passed**
  - `flutter build apk --release` (JDK 21) → **สำเร็จ** `D:\DROPA\Dropa-v4.apk` (`54,889,865` bytes, SHA-256 `1DD3DB1A2387EB5B438BC9BE6713D4D3E8AFC215DD488B356A76411961F512A8`, `versionName=1.2.1`, `versionCode=4`, `minSdk 24`, `targetSdk 36`)
  - ลายเซ็น APK (`apksigner`): `CN=Android Debug`, SHA-256 `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (debug keystore ใหม่หลังลง Windows ใหม่ — ผู้ใช้เดิม v1–v3 ต้องถอนก่อนติดตั้ง v4 ครั้งเดียว)
  - ทดสอบจริงบน **Samsung Galaxy S24 Ultra (`SM_S928B`) + `MY_SCALE`**: `BTA_GATTC_NOTIF_EVT` เข้าทุก `117–183 ms` (~7.5 packets/วิ) หลังตาชั่งขอปรับ `interval=48, latency=2` กลับจาก `interval=12, latency=1`; `dumpsys gfxinfo` แสดง p50 `5 ms`, GPU p95 `9 ms`; ผู้ใช้ยืนยันทดสอบผ่านแล้ว
- **หมายเหตุ:** เครื่องที่เพิ่งลง Windows ใหม่ติดตั้งเครื่องมือใหม่ทั้งหมด (`Flutter 3.50.3`, `Dart 3.14.3`, `Android SDK 34/35/36/37`, `CMake 3.22.1`, `JDK 21`, `MinGit`, `gh`); ควรสำรอง `C:\Users\jadaw\.android\debug.keystore` ชุดนี้ไว้เพื่อให้ v5+ อัปเดตทับ v4 ได้ตลอด

## 20. v5 — สมุดบันทึกกาแฟโฉมใหม่, ไอคอนอุปกรณ์ชง 16 แบบ, เรดาร์รส 5 แกน และแชร์การ์ด JPG (2026-12-30)

- **ที่มา:** วิเคราะห์ภาพตัวอย่างแอปจดบันทึกกาแฟ 6 ภาพที่ผู้ใช้ส่งมา แล้วออกแบบและพัฒนาฟีเจอร์ให้ครบและดีกว่าเดิมเข้ากับธีมมืด/สว่างของ DROPA พร้อมแชร์สูตรชงออกเป็นไฟล์ **`.jpg`** แท้
- **ไฟล์ใหม่:**
  - `lib/journal/brew_journal_models.dart` — `BrewMethod` (16 วิธีชง + `inferFromDripper`), `BrewRoastLevel`, `kCommonCoffeeProcesses`, `FlavorProfile` (5 แกน 0–5), `BrewEquipment`, `BrewBeanInfo` (`originSummary`, `pricePerGramText`, `costForDoseText`), `sanitizeJournalText`, `safeJournalFileToken`
  - `lib/journal/brew_card_exporter.dart` — แปลงภาพจาก `RepaintBoundary` เป็น **JPEG แท้** (`encodeRgbaToJpeg` ผ่าน isolate ด้วย `image: ^4.14.0` ที่ยกระดับเป็น direct dependency) บันทึกเฉพาะโฟลเดอร์ `brew_cards/` พร้อมชื่อไฟล์ที่ sanitize แล้วและแชร์ `image/jpeg` ผ่าน `SharePlus`
  - `lib/ui_v3/brew_method_icons.dart` — ไอคอนลายเส้นเวกเตอร์ 16 แบบ (`BrewMethodIcon` / `BrewMethodIconPainter`) และ `BrewMethodPickerSheet` แบบกริด 3 คอลัมน์พร้อมช่องค้นหา
  - `lib/ui_v3/flavor_radar_chart.dart` — `FlavorRadarChart` + `FlavorRadarPainter` (5 แกน: กลิ่นหอม/หวาน/เปรี้ยว/ขม/บอดี้) และ `FlavorRadarEditor` สไลเดอร์สด
  - `lib/ui_v3/brew_share_card_page.dart` — หน้าตัวอย่าง & ส่งออกการ์ด `.jpg` (`BrewShareCardWidget` 3 สไตล์: สตูดิโอดำ/กระดาษครีม/มินิมอลขาว + สวิตช์เปิด-ปิด เมล็ด/อุปกรณ์/ขั้นตอนริน/เรดาร์รส/โน้ต)
  - `lib/ui_v3/brew_journal_editor_sheet.dart` — ชีตบันทึก/แก้ไขไอคอนอุปกรณ์ชง, คะแนนรวม 1–10, รสชาติ, เรดาร์ 5 แกน, อุปกรณ์/เบอร์บด, ข้อมูลเมล็ดกาแฟ และโน้ต
  - `test/journal/brew_journal_and_share_test.dart` — 10 tests (model/inference, path-traversal/sanitization, legacy JSON compatibility, JPEG magic header `FF D8 FF`, widget tests สำหรับ `BrewShareCardPage` / `GuidedLogbookPage`, และ render preview ลง `build/journal_preview/`)
- **ไฟล์ที่แก้:** `lib/guided/guided_log.dart` (ฟิลด์เสริมแบบ backward-compatible + `buildEntryFromRealBrewRecord`), `lib/ui_v3/guided_logbook_page.dart` (ค้นหา/กรอง บลูทูธ/มีตาชั่ง/ค่าประมาณ/8+ ★, การ์ดเมล็ด/อุปกรณ์/เรดาร์, แก้ไข, แชร์ JPG), `lib/ui_v3/scale_mode_pages.dart` (`GuidedFinishSheet`: คะแนน 1–10, ปุ่มเพิ่มรายละเอียด, ปุ่มแชร์ JPG), `lib/ui_v3/brew_v3_screen.dart` (จำอุปกรณ์ล่าสุด + บันทึก real-scale brew ลงสมุดแบบ non-blocking + ปุ่มแชร์ JPG ใน `brew-summary-dialog`), `pubspec.yaml` (`image: ^4.14.0`, `version: 1.3.0+5`), เอกสาร `README.md`, `docs/releases.md`, `docs/ios-build.md`
- **ผลตรวจความปลอดภัย / บัค / UX (2026-12-30):**
  - สแกนโค้ด & `AndroidManifest.xml`: ไม่มี API key/secret ฝังในโค้ด, ไม่มี cleartext HTTP, `FileProvider` ตั้ง `exported="false"`, `BLUETOOTH_SCAN` มี `neverForLocation`, BLE ยังอ่านอย่างเดียว `FFB0/FFB2` และบล็อก `F000FFC0`
  - แก้จุดที่พบระหว่างตรวจ: (1) ย้ายการบันทึกสมุดหลังชงบลูทูธเป็น `unawaited` ไม่บล็อก dialog สรุปผล, (2) ป้องกัน path traversal ในชื่อไฟล์ JPG และ sanitize/cap ข้อความ JSON, (3) ลดความเข้มลายน้ำ V60 และขยับระยะป้ายข้อความแกนเรดาร์ซ้าย–ขวาให้โปร่งสวย
  - `flutter analyze` → **No issues found!**
  - `flutter test --timeout 120s` → **205 passed**
  - `flutter build apk --release` → **`D:\DROPA\Dropa-v5.apk`** (`56,005,345` bytes, SHA-256 `4DD71532EA01C50555A8488B6495A1597678F94D926F227D52247144F44A8DE7`), ลายเซ็น `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (**ตรงกับ v4** — อัปเดตในแอปได้ทันที)

## 21. v6 — ตรวจสอบความปลอดภัย บัค และ UX/UI (2026-12-30)

- **ขอบเขต:** ตรวจสอบความปลอดภัย (Android manifest, FileProvider, updater URL/size, local file path handling), บัคในการจัดการสถานะ/ข้อผิดพลาด และ UX/UI ของช่องค้นหา/ตัวกรองใน DROPA โดยคงหลักการ BLE อ่านอย่างเดียว (`FFB0/FFB2` เท่านั้น, บล็อก `F000FFC0`, ไม่มีคำสั่งเขียน/Tare)
- **การแก้ไขทั้ง 6 จุด:**
  1. `lib/updates/app_update.dart` — เพิ่ม `isTrustedUpdateUrl(rawUrl, {allowObjectHosts})` บังคับ `https://` และ allowlist โฮสต์ GitHub (`github.com`, `api.github.com`, `objects.githubusercontent.com`, `*.githubusercontent.com`) ใช้ทั้งใน `downloadApk` และ `openUrl` พร้อมจำกัดขนาดดาวน์โหลด `maxApkBytes = 250 * 1024 * 1024` (250 MB)
  2. `android/app/src/main/kotlin/com/dropa/dropa/MainActivity.kt` — เพิ่มการตรวจ `File(path).canonicalFile` ก่อนเปิด `FileProvider` ให้แน่ใจว่าอยู่ภายใต้ `cacheDir/updates`, `filesDir/updates` หรือ `externalCacheDir/updates` และลงท้าย `.apk`
  3. `android/app/src/main/AndroidManifest.xml` — ตั้ง `android:allowBackup="false"` และ `android:usesCleartextTraffic="false"`
  4. `lib/ui_v3/brew_v3_background_store.dart` — เพิ่ม `_isSafeSingleFileName()` ปฏิเสธชื่อไฟล์ว่าง, `.`, `..`, `/`, `\` ใน `_existingImagePath` และ `_deletePreviousImage`
  5. `lib/updates/update_dialog.dart` — แก้ปุ่มหลักสถานะ error ("ลองอีกครั้ง") ให้เรียก `update.installDownloaded` เมื่อ `update.downloadedPath != null` แทนการดาวน์โหลดไฟล์ที่ตรวจ SHA-256 ผ่านแล้วซ้ำ
  6. `lib/ui_v3/guided_logbook_page.dart` และ `lib/ui_v3/brew_method_icons.dart` — เพิ่ม `TextEditingController _searchCtrl` (dispose ครบถ้วน) และปุ่มล้างคำค้นหา (`X`) ในช่องค้นหา (รวมปุ่ม "ล้างตัวกรอง" เมื่อผลกรองว่างใน `GuidedLogbookPage`, key `guided-log-search-clear` และ `guided-log-clear-filter`)
- **การทดสอบและเวอร์ชัน:**
  - `test/updates/app_update_test.dart` — เปลี่ยน URL ทดสอบเป็นโดเมน GitHub ที่เชื่อถือได้ และเพิ่มเทสต์ `isTrustedUpdateUrl enforces HTTPS and GitHub hosts`
  - `pubspec.yaml` — bump `version: 1.3.1+6`
- **ผลตรวจ (2026-12-30):**
  - `flutter analyze` → **No issues found!**
  - `flutter test --timeout 120s` → **206 passed**
  - `flutter build apk --release` → **`D:\DROPA\Dropa-v6.apk`** (`56,005,457` bytes, SHA-256 `192D31C7D1AFB83255D10C8CF2D270C6B5A8924BE5868D82DAD5D61ECC61EA45`), ลายเซ็น `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (**ตรงกับ v4 และ v5** — อัปเดตในแอปได้ทันที)

## 22. v7 — หน้าปรับแต่งดริปเปอร์และชาวเวอร์ + รุ่นพิเศษ "กาไก่ลำปาง" (2026-12-30)

- **ฟีเจอร์ใหม่:** เพิ่มหน้า **"ปรับแต่งดริปเปอร์และชาวเวอร์"** เข้าจากป้ายโหมดมุมซ้ายบน (`ScaleModeSheet`), ทำงานออฟไลน์ 100%, ไม่กระทบ BLE (`FFB0/FFB2`, บล็อก `F000FFC0`), สูตรดริป หรือกราฟเดิม
- **รุ่นพิเศษ "กาไก่ลำปาง" (ไร้โลโก้/ชื่อร้าน):**
  - 3 สี: (1) ขาวด้านลายจุด ไก่แดง หางดำ, (2) ครีมเคลือบเงา ไก่แดง หางดำ ขอบหูจับแดง, (3) ดำด้าน ไก่แดง หางสีทอง + ถ้วยเล็ก 2 ใบ
  - หลังผู้ใช้ทักว่าภาพตัดแปะแยกชิ้นทับห่วงไม้เวกเตอร์ไม่สมจริง ได้เปลี่ยนมาใช้ **ภาพถ่ายสตูดิโอเดียวจริง ๆ (single-shot)** ที่ประกอบสำเร็จบน **ห่วงรองไม้วอลนัทจริง** (`lampang_white_assembled.png`, `lampang_cream_assembled.png`, `lampang_black_assembled.png`) เพื่อให้มุมกล้อง แสงเงา และรอยต่อเนียนเป็นธรรมชาติ 100% (สีขาว/ครีมตัดพื้นหลังโปร่งใสทะลุช่องหูจับ)
  - มีทั้งมุมด้านข้างและมุมด้านบน (เห็นร่องเกลียวโค้งภายใน)
- **ดริปเปอร์ 10 แบบ & ชาวเวอร์ 10 แบบ:**
  - `lib/gear/dripper_shower_models.dart` — 10 ดริปเปอร์ (กรวย 60° เกลียว/ตรง, แคบลึก, กว้างตื้น, ก้นแบน 3 รู/รูใหญ่, ผนังจีบคลื่น, ทรงลิ่ม 2 รู, วาล์วแช่, ตะแกรงเร็ว) ปรับวัสดุ/สี/ขนาด/ร่อง/รูก้น; 10 ชาวเวอร์ (รูเดียว, 3 รู, 5 รู, วงเดียว, สองวง, เกลียว, ฝักบัว, รอบขอบ, ร่องรัศมี, หมุนได้) ปรับจำนวนรู/ขนาดรู/รูปแบบ/ความสูง
  - `lib/gear/dripper_shower_store.dart` — เก็บชุดที่ใช้อยู่และ "ชุดของฉัน" ในเครื่องด้วย `SharedPreferences`
  - `lib/ui_v3/dripper_shower_painters.dart` — พรีวิวสด + สายน้ำเคลื่อนไหว + `WoodenCollarStandPainter` สำหรับดริปเปอร์เวกเตอร์
  - `lib/ui_v3/dripper_shower_customizer_page.dart` — แท็บ `ดริปเปอร์` / `ชาวเวอร์`, สลับมุมด้านข้าง/ด้านบน, ระบุชัด `ความเร็วไหลเป็นค่าจำลอง`, ปุ่มรีเซ็ต / บันทึกชุดของฉัน / ใช้กับการชง
- **เชื่อมหน้าชงหลักและสมุดบันทึก:**
  - `lib/ui_v3/brew_v3_view.dart` / `lib/ui_v3/brew_v3_painters.dart` / `lib/ui_v3/brew_v3_screen.dart` — แสดงชุดที่เลือกบนหน้าชงหลัก (จัดระยะชุดสีดำไม่ให้บังป้าย `อัตราส่วน` และ `ไหล g/s`)
  - `lib/guided/guided_log.dart` / `lib/ui_v3/guided_logbook_page.dart` — เพิ่มฟิลด์ optional `brewGear` แบบ backward-compatible และแสดงการ์ดชุดอุปกรณ์ในสมุดบันทึก
- **การทดสอบและเวอร์ชัน:**
  - `test/gear/dripper_shower_models_test.dart`, `test/gear/dripper_shower_ui_test.dart` (8 tests)
  - `pubspec.yaml` — bump `version: 1.4.0+7`
- **ผลตรวจ (2026-12-30):**
  - `flutter analyze --no-pub` → **No issues found!**
  - `flutter test --no-pub --timeout 120s` → **214 passed**
  - `flutter build apk --release --no-pub` → **`D:\DROPA\Dropa-v7.apk`** (`60,071,063` bytes, SHA-256 `705C69909ED52194978193F26771D2F1F3A78854BA9B0730BEC451E397DDC4E9`), ลายเซ็น `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (**ตรงกับ v4, v5 และ v6** — อัปเดตในแอปได้ทันที)

## 23. v8 — แก้บัคกรอบดำ/แก้ว V60 เก่าซ้อนด้านหลัง + ฉากหลังสตูดิโอ 4:5 แท้ครบทุกชุด (2026-12-30)

- **บัคที่พบจากภาพและวีดีโอผู้ใช้จริง (v7):**
  1. ในโหมด "สมจริง" บนหน้าชงหลัก มีกรอบสี่เหลี่ยมสีดำทับพื้นโต๊ะหินและเห็นแก้ว V60 / กระดาษกรองขาว / เสาเหล็กเก่าโผล่ซ้อนด้านหลัง (เพราะยังใช้ `brew_studio_option_c.jpg` แล้วแปะ radial gradient สีดำบัง)
  2. การ์ดย่อย 3 สีในกล่องรุ่นพิเศษยังแสดงภาพจานฐานเดิมแทนชุดประกอบห่วงไม้ และขอบภาพสีดำด้านมีรอยสี่เหลี่ยมจาง ๆ
  3. ระดับน้ำกาแฟในเหยือกแก้วโหมดดริปเปอร์ 10 แบบบนหน้าชงหลักยังไม่ผูกกับน้ำหนักจริง (`0.0 g`)
- **การแก้ไข:**
  - เพิ่มฉากหลังสตูดิโอ `864×1080` (4:5) เฉพาะชุดที่จัดขอบโต๊ะหินตรง `brew_studio_option_c.jpg` (`horizon=840`) 4 ภาพภายใต้ `assets/images/gear/`: `brew_studio_lampang_black.jpg`, `brew_studio_lampang_cream.jpg`, `brew_studio_lampang_white.jpg`, `brew_studio_empty_scale.jpg`
  - `lib/gear/dripper_shower_models.dart` — เพิ่ม `kBrewStudioEmptyScaleAsset` และ `LampangRoosterColorway.studioSceneAsset`
  - `lib/ui_v3/brew_v3_view.dart` — สลับภาพพื้นหลังสตูดิโอจริงตามชุดที่เลือก (ตัดกรอบดำทิ้ง 100%), ผูก `PreviewGlassServerPainter.fillFraction` กับน้ำหนักจริง (`liveState` + null-safe `targetGrams`)
  - `lib/ui_v3/dripper_shower_customizer_page.dart` & `lib/ui_v3/dripper_shower_painters.dart` — การ์ดย่อย 3 สีใช้ `assembledSideAsset` พร้อม `ClipRRect`, ใช้พื้น `#060608` ไร้ขอบเหลี่ยมรอบภาพสีดำด้าน และเพิ่มระยะหายใจด้านบนของพรีวิว
  - `test/gear/dripper_shower_ui_test.dart` — เรนเดอร์ตรวจครบทั้ง 3 สีรุ่นพิเศษ + ดริปเปอร์ #7 บนตาชั่งสตูดิโอว่างจริง (`06`–`09`)
  - `pubspec.yaml` — bump `version: 1.4.1+8`
- **ผลตรวจ (2026-12-30):**
  - `flutter analyze --no-pub` → **No issues found!**
  - `flutter test --no-pub --timeout 120s` → **214 passed**
  - `flutter build apk --release --no-pub` → **`D:\DROPA\Dropa-v8.apk`** (`60,532,809` bytes, SHA-256 `257C0867C6B71966D9FB96B120D611E18C60BD97A2C15B9CBB5B187CDCF83375`), ลายเซ็น `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (**ตรงกับ v4–v7** — อัปเดตในแอปได้ทันที)

## 24. v9 — จัดกึ่งกลางจอ OLED ตาชั่ง + ลบถ้วยเล็ก 2 ใบออกจากชุดดำด้าน (2026-12-30)

- **รายการแก้ไขตามที่ผู้ใช้วงในภาพ:**
  1. **วงสีแดง (จอ OLED ตาชั่งเยื้องขวาเลยขอบตาชั่ง):** ปรับ `BrewStudioGeometry.scaleOledRect` ใน `lib/ui_v3/brew_studio_painter.dart` จาก `Rect.fromLTWH(121.0, 382.8, 136.0, 18.4)` เป็น `Rect.fromLTWH(116.0, 383.5, 128.0, 18.0)` (center `180.0`) และคำนวณตำแหน่งเส้นแบ่ง/เวลา/น้ำหนัก/หน่วยแบบสัมพันธ์กับ `panel` → พอดีกลางกรอบหน้าตาชั่งครบทั้ง 5 ภาพสตูดิโอ
  2. **วงสีม่วง (ลบถ้วยเล็ก 2 ใบออกจากชุดกาไก่ลำปางดำด้าน):** แทนที่ `assets/images/gear/brew_studio_lampang_black.jpg` และ `assets/images/gear/lampang_black_assembled.png` ด้วยภาพถ่ายสตูดิโอชุดดำด้านหางทองที่ไม่มีถ้วยเล็ก 2 ใบ (จัดสมมาตรกึ่งกลาง) ปรับ `LampangRoosterColorway.blackGold` (`hasCups: false`, subtitle `'ไก่แดง หางสีทอง · เหยือกเข้าชุด'`) และครอบ `ClipRRect` มุมมนในหน้าพรีวิวปรับแต่ง
- **ผลตรวจ (2026-12-30):**
  - `flutter analyze --no-pub` → **No issues found!**
  - `flutter test --no-pub --timeout 120s` → **214 passed**
  - `flutter build apk --release --no-pub` → **`D:\DROPA\Dropa-v9.apk`** (`60,331,077` bytes, SHA-256 `A1C65C5FA100396CD60C7D6D2628FC24F8F23C07B0B3AC0DAE5032F14C0E09FC`), ลายเซ็น `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (**ตรงกับ v4–v8** — อัปเดตในแอปได้ทันที)

## 25. v10 — ปรับหน้า "ดริปเปอร์และเหยือกดริปกาแฟ" ใหม่หมด (2026-12-30)

- **รายการแก้ไขตามที่ผู้ใช้กำหนด:**
  1. **ลบ "ดริปเปอร์ 10 แบบ" และสไลเดอร์ทั้งหมดออก** — แท็บ **`ดริปเปอร์`** แสดงเฉพาะรุ่นพิเศษ **กาไก่ลำปาง 3 สี** (ด้านข้าง/ด้านบน) และปุ่มกลับไปใช้ชุดแก้วมาตรฐาน V60 สตูดิโอ
  2. **เปลี่ยนแท็บ "ชาวเวอร์" เป็น "เหยือกดริปกาแฟ"** — แสดงเฉพาะเหยือกรุ่นพิเศษ **กาไก่ลำปาง 3 แบบ** (`ขาวลายจุด`, `ครีมเงาขอบแดง`, `ดำหางทอง`) กดเลือกแล้วสลับคู่สีดริปเปอร์และหน้าชงหลักให้อัตโนมัติ (ไม่มีหัวชาวเวอร์/สายน้ำ/สไลเดอร์)
  3. **ตัด overlay ชาวเวอร์ออกจากหน้าชงหลัก** (`lib/ui_v3/brew_v3_view.dart`), ปรับชื่อเมนูใน `lib/ui_v3/scale_mode_pages.dart`, ปรับสรุปอุปกรณ์ใน `lib/gear/dripper_shower_models.dart`, และปรับ `Material.animationDuration` เป็น `120 ms` เพื่อไม่ให้กรอบเลือกค้างระหว่างสลับเร็ว
  4. **รวมงานแก้จาก v9** — จอ OLED ตาชั่งกึ่งกลางกรอบพอดีครบทุกภาพสตูดิโอ และไร้ถ้วยเล็ก 2 ใบในชุดดำด้าน
- **ผลตรวจ (2026-12-30):**
  - `flutter analyze --no-pub` → **No issues found!**
  - `flutter test --no-pub --timeout 120s` → **214 passed**
  - `flutter build apk --release --no-pub` → **`D:\DROPA\Dropa-v10.apk`** (`60,085,241` bytes, SHA-256 `BB70698C15324113861E9B3D016AE37CA71DA155D736A47044FCF923FBB9FAB7`), ลายเซ็น `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (**ตรงกับ v4–v9** — อัปเดตในแอปได้ทันที)

## 26. v11 — เพิ่มชุด "แบบใส" (ดริปเปอร์แก้วใสสวิตช์ + เหยือกแก้วใสขีด 300/400/500 ml) (2026-12-30)

- **รายการเพิ่มเติมตามภาพต้นฉบับของผู้ใช้:**
  1. **ดริปเปอร์แก้วใสแบบสวิตช์ (`clear_switch_dripper_side.jpg` / `clear_switch_dripper_top.jpg`):** กรวยแก้วบอโรซิลิเกตร่องเกลียวโค้ง ฐานซิลิโคนดำด้านทรงนาฬิกาทราย พร้อมก้านสวิตช์ใส (มุมด้านบนเห็นลูกบอลวาล์วสเตนเลสตรงกลาง)
  2. **เหยือกแก้วใส (`clear_glass_server.jpg`):** ทรงคางหมูฐานกว้าง ปากเทซ้าย หูจับแก้วเหลี่ยมตรง พร้อมขีด `300/400/500 ml` ไร้ลายน้ำ
  3. **ฉากหน้าชงสตูดิโอ (`brew_studio_clear_switch.jpg`):** จัดระยะ `864×1080` (`horizon=844`, `rim=366`) เว้นระยะสวยงามใต้ `g จาก 300 g` และจอ OLED กึ่งกลางกรอบตาชั่ง (`center=180.6`)
  4. **โมเดลและ UI:** เพิ่ม `BrewGearConfig.clearGlass` / `isClearGlassEdition` (backward-compatible JSON), เพิ่มการ์ด `_ClearGlassOptionCard` ทั้ง 2 แท็บ (`gear-dripper-clear-glass` / `gear-carafe-clear-glass`)
- **ผลตรวจ (2026-12-30):**
  - `flutter analyze --no-pub` → **No issues found!**
  - `flutter test --no-pub --timeout 120s` → **214 passed**
  - `flutter build apk --release` → **`D:\DROPA\Dropa-v11.apk`** (`60,414,860` bytes, SHA-256 `D2956EC4A9F8C3DCE035FFD3B6F48112A2AAC868A4D452F105BB887FA12784B7`), ลายเซ็น `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (**ตรงกับ v4–v10** — อัปเดตในแอปได้ทันที)

## 27. v12 — ของขวัญปีใหม่ 2027: อนิเมะชั่นครบทุกชุด 25 แบบ, สวิตช์ใส่ผงกาแฟ, จับคู่อิสระ & ตรวจความปลอดภัย (2026-12-31)

- **รายการพัฒนาและแก้ไขครบตามที่ผู้ใช้ร้องขอ:**
  1. **เติมกระดาษกรองและผงกาแฟในดริปเปอร์แก้วใสแบบสวิตช์:** อัปเดต `brew_studio_clear_switch.jpg` และเพิ่ม `clear_switch_dripper_filled.png` (เห็นกระดาษกรองสีขาวและผงกาแฟคั่วเปียกผ่านร่องเกลียวแก้วใสอย่างสมจริง เหยือกด้านล่างว่างเพื่อให้อนิเมะชั่นวาดทับ)
  2. **แยกเลือกดริปเปอร์และเหยือกดริปกาแฟอิสระ (`5 × 5 = 25` แบบ):** เพิ่ม `DripperOption` และ `ServerOption` ใน `lib/gear/dripper_shower_models.dart` (`BrewGearConfig.pair`, `withDripper`, `withServer`, backward-compatible JSON สำหรับ v7–v11) พร้อมภาพตัดขอบสะอาด: `lampang_*_cone.png` (ไม่มีจานฐาน), `walnut_collar.png`, `clear_glass_server_cutout.png` (ไร้ฝ้ากรอบ), `standard_v60_dripper_cutout.png`, `standard_glass_server_cutout.png` และสร้าง `lampang_black_assembled.png` โปร่งใสใหม่
  3. **ใส่อนิเมะชั่นชงสดครบทุกดริปเปอร์และเหยือก (ทั้งโหมดสมจริง, ดั้งเดิม และหน้าเลือก):**
     - `lib/ui_v3/brew_studio_painter.dart` — เพิ่ม `ServerLiquidProfile` (`optionC`, `clearSwitchStudio`, `clearGlassCutout`, `standardGlassCutout`), `paintCeramicLevelGauge` (หลอดแก้ววัดระดับสีอำพัน `100/200/300 g` + เส้นเป้าเขียว + หยดกาแฟเคลื่อนไหวสำหรับเหยือกเซรามิกกาไก่) และ `paintSteamWisps` (ไอน้ำร้อนลอยเหนือดริปเปอร์)
     - `lib/ui_v3/brew_v3_view.dart` — ผูกอนิเมะชั่นกับทั้ง `visuals` (60/120 fps ใน `BrewV3Screen`) และ `phaseTurns`
     - `lib/ui_v3/dripper_shower_customizer_page.dart` — `_AnimatedPreviewStage` แสดงอนิเมะชั่นสดทุกคู่และรองรับ `MediaQuery.disableAnimationsOf`
  4. **ตรวจสอบความปลอดภัย & แก้บัค/UX:**
     - `lib/updates/app_update.dart` — บังคับตรวจ redirect hop ทุกขั้น (สูงสุด 5 hop) ด้วย `isTrustedUpdateUrl` และตัดจุดนำหน้าชื่อไฟล์ `_safeFileName`
     - `lib/brew/brew_history_store.dart` — ป้องกันรายการประวัติเสีย 1 รายการทำให้หายทั้งลิสต์, ตรวจ `isFinite` และจำกัดขนาด `samples` ≤ 5,000
     - `lib/ui_v3/brew_v3_background_store.dart` — ตรวจ `_isSafeSingleFileName` ตอน `saveBackground` และจำกัดขนาดไฟล์ภาพพื้นหลัง 25 MB
     - `lib/journal/brew_card_exporter.dart` — ตรวจ `brew_cards` containment และจำกัดขนาด capture ≤ 4096×4096 px
     - แก้ป้าย `"ชุดดริปเปอร์และชาวเวอร์"` ที่ค้างใน `lib/ui_v3/guided_logbook_page.dart`, แก้คำบรรทัดตกใน `dripper_shower_customizer_page.dart`, และปรับ subtitle ใน `lib/ui_v3/scale_mode_pages.dart`
  5. **การทดสอบ & Release:**
     - `test/gear/dripper_shower_models_test.dart`, `test/gear/dripper_shower_ui_test.dart` (ทดสอบครบ 25 แบบ, migration และเรนเดอร์ตรวจ 12 ภาพ) และ `test/updates/app_update_test.dart` (redirect block test)
     - `pubspec.yaml` — bump `version: 1.6.0+12`
     - `flutter analyze --no-pub --no-version-check` → **No issues found!**
     - `flutter test --no-pub --no-version-check --timeout 120s` → **216 passed!**
     - `flutter build apk --release --no-pub --no-version-check` → **`D:\DROPA\Dropa-v12.apk`** (`61,256,426` bytes, SHA-256 `E03BC14E44B5E41AE672C0D76F7E7595C440E2EFF84A28F02827150F6D32FC33`), ลายเซ็น `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (**ตรงกับ v4–v11** — อัปเดตในแอปได้ทันที)

## 28. v13 — ทดสอบจริงบน Samsung Galaxy S24 Ultra (`SM_S928B`) และแก้บัคครบทั้ง 3 จุด (2026-12-31)

- **ผลการทดสอบจริงผ่าน USB (v12 → v13):**
  - อัปเกรดทับ `1.5.1 (11)` → `1.6.0 (12)` → `1.6.1 (13)` สำเร็จ ข้อมูลเดิม (ชุดที่เลือก สมุดบันทึก โหมดตาชั่ง) อยู่ครบ
  - รันบน `Impeller (Vulkan)`, ไม่มี crash/exception ใน logcat, ทดสอบอนิเมะชั่นขยับจริง (`delta 0.530`), live GitHub update check ขึ้น `"คุณใช้เวอร์ชันล่าสุดแล้ว"`
- **บัคที่พบและแก้ไขใน v13:**
  1. `lib/ui_v3/brew_v3_painters.dart` & `lib/ui_v3/brew_v3_view.dart` — ซ่อนเหยือก/หูจับ/เสา/สเกล `300 g` เวกเตอร์เก่าในโหมด "ดั้งเดิม" เมื่อใช้ชุดรูปถ่าย (`hideServerLiquid: true`) หมดปัญหาภาพ/สเกลซ้อน
  2. `assets/images/gear/lampang_white_dripper_top.png` & `lampang_cream_dripper_top.png` — ล้างจุดเงาเทาใต้ขอบดริปเปอร์มุมด้านบนเกลี้ยงหมด
  3. `lib/ui_v3/dripper_shower_customizer_page.dart` — ย่อหัวข้อรองไม่ให้ตัดคำ (`จับคู่ดริปเปอร์และเหยือกอิสระ 25 แบบ`), ลดความสูงพรีวิว `266 → 224` พร้อม scale สัดส่วนให้เห็นการ์ดกาไก่ครบทั้ง 3 สีเต็มกรอบเหนือขอบจอ และเพิ่ม `tooltip: 'ย้อนกลับ'` สำหรับ Accessibility
- **ผลตรวจ:**
  - `flutter analyze --no-pub --no-version-check` → **No issues found!**
  - `flutter test --no-pub --no-version-check --timeout 120s` → **216 passed!**
  - `flutter build apk --release --no-pub --no-version-check` → **`D:\DROPA\Dropa-v13.apk`** (`61,239,354` bytes, SHA-256 `FFAFB70792BCDDCA66BF8334F2E048444107BC45EA8C4E64CAA1BE33FB215420`), ลายเซ็น `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (**ตรงกับ v4–v12** — อัปเดตในแอปได้ทันที)

## 29. v14 — กู้คืนชุดมาตรฐานพร้อมขาตั้ง + โหมดเวกเตอร์ "ดั้งเดิม" + ล็อกคู่จริง 5 ชุดตรงรุ่น (2026-12-31)

- **รายการแก้ไขตามที่ผู้ใช้แจ้งและตรวจพบจากวีดีโอ/ภาพถ่าย:**
  1. **กู้คืนดริปเปอร์และขาตั้งดั้งเดิมทั้ง 2 โหมด** — `สมจริง` ค่าเริ่มต้น (`brew_studio_option_c.jpg` พร้อมขาตั้งเหล็กสีดำ) และ `ดั้งเดิม` (ธีม Sunset ฯลฯ โคมไฟ ฐานไม้ ขาตั้ง เหยือกแก้ว สเกล `300 g / 200 / 100`) โดยจำกัด `hideDefaultDripper` / `hideServerLiquid` เฉพาะเมื่อ `useStudioPhoto && hasCustomGear`
  2. **ล็อกการจับคู่ตรงรุ่น 100% ทั้ง 5 ชุดจริง** (`BrewGearConfig.matchedServerFor` / `matchedDripperFor` / `pair` / `withDripper` / `withServer` / `fromJson`):
     - มาตรฐาน V60 (+ ขาตั้งเหล็กสีดำ) ↔ เหยือกแก้ว V60 มาตรฐาน
     - แก้วใสแบบสวิตช์ ↔ เหยือกแก้วใสขีด `300/400/500 ml` เท่านั้น
     - กาไก่ลำปาง 3 สี (`ขาวลายจุด`, `ครีมเงาขอบแดง`, `ดำหางทอง`) ↔ เหยือกกาไก่ลายเดียวกันเท่านั้น (ภาพสตูดิโอเดียวบนห่วงไม้วอลนัทจริง)
  3. **ซ่อมคัตเอาต์และ UI:** ซ่อมรูขาดฐานซิลิโคนดำของ `clear_switch_dripper_filled.png` ให้ทึบสนิท 100%, สร้างคัตเอาต์ `clear_glass_server_cutout.png` / `standard_glass_server_cutout.png` ใหม่ไร้แท่งเทาขุ่น, ล้างจุดดำบน `standard_v60_dripper_cutout.png`, เพิ่มภาพย่อ `standard_v60_stand_thumb.jpg` / `standard_glass_server_thumb.jpg`, ตรึงพรีวิวการ์ดไว้ด้านบน และลบสายกาแฟลอยในแท็บ `เหยือกดริปกาแฟ`
  4. **อัปเกรดข้อมูลเก่าอัตโนมัติ:** ค่าผสมเก่าที่เซฟไว้จาก v12/v13 จะถูก normalize เป็นชุดตรงรุ่นทันทีที่เปิดแอป
- **ผลตรวจ:**
  - `flutter analyze --no-pub --no-version-check` → **No issues found!**
  - `flutter test --no-pub --no-version-check --timeout 120s` → **216 passed!**
  - **ทดสอบจริงบน Samsung Galaxy S24 Ultra (`SM_S928B`):** อัปเกรดทับ v13 → v14 สำเร็จ (`Impeller Vulkan`), ชุดผสมเก่าปรับอัตโนมัติเป็นภาพสตูดิโอตรงรุ่นทันที, ไม่มี crash/exception
  - `flutter build apk --release --no-pub --no-version-check` → **`D:\DROPA\Dropa-v14.apk`** (`61,347,159` bytes, SHA-256 `26C391613AD844C779573AD1277D2E9A3AC8E548F81A33A8901FD693DFAAE95C`), ลายเซ็น `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` (**ตรงกับ v4–v13** — อัปเดตในแอปได้ทันที)
