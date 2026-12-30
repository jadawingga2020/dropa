# DROPA ☕ — Smart Drip Coffee Companion

**ผู้ช่วยชงกาแฟดริปที่ทำงานร่วมกับตาชั่ง Bluetooth แบบเรียลไทม์ — หน้าจอเดียว ครบทั้งตาชั่ง บลูทูธ โหมดตวงประมาณ และหน้าชงสตูดิโอสมจริงที่สลับกับแบบดั้งเดิมได้**

![Version](https://img.shields.io/badge/version-1.4.2%20v9-E8603A)
![Platform](https://img.shields.io/badge/platform-Android%20%7C%20iOS-1F1B18)
![Flutter](https://img.shields.io/badge/Flutter-3.50.3-02569B?logo=flutter&logoColor=white)

DROPA คือแอปช่วยชงกาแฟดริปสำหรับคนที่อยากชงให้ได้รสชาติที่ทำซ้ำได้ ไม่ว่าจะมีตาชั่ง Bluetooth มีตาชั่งธรรมดา หรือมีแค่ช้อนกับเหยือกตวง แอปจะพาไปครบทุกขั้นตั้งแต่เลือกสูตรดริปของนักชงระดับโลก ตั้งเป้าน้ำหนักแต่ละขั้น รินตามจังหวะ จนถึงบันทึกผลชงไว้ดูย้อนหลัง — พร้อมหน้าชงสตูดิโอถ่ายสมจริงที่เห็นน้ำกาแฟ สายริน และจอตาชั่งมีชีวิต

---

## ดาวน์โหลด

| แพลตฟอร์ม | ไฟล์ | เวอร์ชัน | หมายเหตุ |
| --- | --- | --- | --- |
| **Android 7.0+** | [**Dropa-v9.apk**](https://github.com/jadawingga2020/dropa/releases/latest) | 1.4.2 (v9) | 60,331,077 bytes (~57.5 MB) อัปเดตทับ v4–v8 ในแอปได้ทันที |
| **iOS 15.0+** | build เอง (IPA unsigned) | 1.4.2 (v9) | ดู [docs/ios-build.md](docs/ios-build.md) |

> ดาวน์โหลดเวอร์ชันล่าสุดได้ที่หน้า **[Releases](https://github.com/jadawingga2020/dropa/releases/latest)** — เวอร์ชันก่อนหน้า `Dropa-v8.apk` (1.4.1), `Dropa-v7.apk` (1.4.0), `Dropa-v6.apk` (1.3.1), `Dropa-v5.apk` (1.3.0), `Dropa-v4.apk` (1.2.1), `Dropa-v3.apk` (1.2.0), `Dropa-v2.apk` (1.1.0) และ `Dropa-v1.apk` (1.0.0) ยังคงอยู่ในแท็ก `v8`, `v7`, `v6`, `v5`, `v4`, `v3`, `v2` และ `v1`

### ติดตั้งบน Android

1. **ผู้ใช้เดิม (v1/v2/v3):** ถอนการติดตั้งแอปเดิมก่อน **1 ครั้ง** *(เนื่องจาก v4+ เซ็นด้วย debug keystore ใหม่หลังลง Windows ใหม่ — ผู้ใช้ v4–v8 อัปเดตทับเป็น v9 ในแอปได้ทันที)*
2. ดาวน์โหลดไฟล์ `Dropa-v9.apk` จากหน้า Releases
3. เปิดไฟล์ที่ดาวน์โหลด แล้วกด **Install**
4. ถ้าเครื่องถาม ให้อนุญาต **Install unknown apps** ของแอปที่ใช้เปิดไฟล์ (เช่น Chrome หรือ Files)
5. เปิดแอป DROPA แล้วอนุญาตสิทธิ์ **Bluetooth** (Nearby devices) เมื่อจะใช้โหมดตาชั่งบลูทูธ
6. ครั้งแรกที่แอปจะอัปเดตเอง ระบบจะขออนุญาต **Install unknown apps** ของ DROPA — อนุญาตแล้วกลับมากดติดตั้งต่อ

### ติดตั้งบน iPhone

DROPA ทำงานบน iOS ได้ แต่ repo นี้ไม่ได้แจก IPA ที่เซ็นชื่อแล้ว:

- build ผ่าน **Codemagic** workflow `ios-unsigned` (ไม่ต้องมี Apple Developer account)
- ติดตั้งด้วย **Sideloadly** ผ่านสาย USB
- Apple ID ฟรี: แอปจะหมดอายุใน **7 วัน** แล้วต้องติดตั้งใหม่
- ครั้งแรกต้องเปิด **Developer Mode**: Settings → Privacy & Security → Developer Mode → เปิด แล้วรีสตาร์ทเครื่อง

ขั้นตอนละเอียดอยู่ใน [docs/ios-build.md](docs/ios-build.md)

> บน iPhone แอปจะแจ้งเตือนเมื่อมีเวอร์ชันใหม่ และเปิดหน้า Release ให้ดาวน์โหลด IPA ใหม่ (iOS ไม่อนุญาตให้แอปติดตั้ง IPA เอง)

---

## ภาพหน้าจอ

| หน้าชงโหมดสมจริง (ธีมสตูดิโอดำ) | โปรไฟล์ดริป + แผงแนะนำสูตร | เลือกพื้นหลัง 10 ธีม | หน้าเชื่อมต่อตาชั่ง Bluetooth |
| --- | --- | --- | --- |
| <img src="docs/ui_v3/progress/theme_01_studio_black.png" width="210" alt="DROPA photorealistic studio brew screen"> | <img src="docs/ui_v3/progress/recipe_05_ready_kasuya.png" width="210" alt="DROPA active drip recipe plan in studio scene"> | <img src="docs/ui_v3/progress/extra_theme_sheet.png" width="210" alt="DROPA background theme sheet"> | <img src="docs/ui_v3/progress/connect_04_connected.png" width="210" alt="DROPA Bluetooth connect page connected state"> |

ภาพหน้าจอทั้งหมด (ธีมทั้ง 10, สูตรทั้ง 6, หน้าเชื่อมต่อ 13 สถานะ, ธีมสว่าง/สีเอง ฯลฯ) อยู่ใน `docs/ui_v3/progress/` — สร้างจาก Flutter widget render harness แบบ headless (ไม่ใช่ภาพถ่ายจากมือถือจริง) และภาพของธีมสตูดิโอดำ/สูตรที่ใช้ธีมนี้แสดงหน้าชงโหมดสมจริงของ v2

---

## ฟีเจอร์หลัก

| ฟีเจอร์ | รายละเอียด |
| --- | --- |
| **เลือกโหมดตาชั่ง 3 แบบ** | เปิดแอปครั้งแรกเลือก **ตาชั่งบลูทูธ** (แอพอ่านน้ำหนักเอง) / **ตาชั่งธรรมดา** (ดูตาชั่งแล้วรินตามแอป) / **ไม่มีตาชั่ง (ตวงประมาณ)** — จำตัวเลือกไว้ เปลี่ยนได้จากป้ายโหมดมุมซ้ายบนของหน้าหลัก |
| **หน้าหลักหน้าเดียว (One-screen Brew)** | ทั้ง 3 โหมดใช้หน้าชงเดียว: หน้าชงสตูดิโอ (หรือแบบดั้งเดิม) + เกจระดับน้ำ + ตัวเลขใหญ่ + แผงสูตร + กราฟ + ปุ่ม Start/Stop, Reset, โปรไฟล์ดริป และปุ่มเปิด-ปิดเสียงผู้ช่วย |
| **หน้าชงสตูดิโอสมจริง (Option C)** 🆕 | ค่าเริ่มต้นของธีม **สตูดิโอดำ** ใช้ภาพพื้นหลังสตูดิโอถ่ายสมจริง `assets/images/brew_studio_option_c.jpg` (864×1080) แล้ว Flutter วาดทับเฉพาะส่วนที่มีชีวิตตามค่าจริง: น้ำกาแฟสีอำพันหลังแก้วเซิร์ฟเวอร์, สาย/หยดกาแฟตามอัตราการไหล, ขีดตวง 100/200/300 g, เส้นเป้าเขียว และจอ OLED ตาชั่งแสดงเวลาชง + น้ำหนัก; ปุ่ม **สมจริง / ดั้งเดิม** มุมขวาบนสลับไปหน้าชงเวกเตอร์คลาสสิกได้และจำค่าไว้ (`brew_v3_studio_style`); แตะโคมไฟเพื่อหรี่ภาพ; เลือกพื้นหลังธีมอื่น/รูปจากคลัง/สีเองจะกลับเป็นแบบดั้งเดิมอัตโนมัติ |
| **ตาชั่ง Bluetooth (BLE)** | ค้นหาและเชื่อมต่อผ่านหน้าเรดาร์พร้อมการ์ดอุปกรณ์, จำอุปกรณ์และต่อใหม่อัตโนมัติ (1 / 2 / 4 / 8 วินาที), หน้าหลักแสดงสถานะการเชื่อมต่อจริง; อ่านอย่างเดียวเท่านั้น — สมัครรับเฉพาะ service `FFB0` / characteristic `FFB2` และบล็อก service อัปเดตเฟิร์มแวร์ `F000FFC0` ไม่มีการอ่าน characteristic อื่นอัตโนมัติ และไม่มีคำสั่งเขียนหรือ Tare ไปที่ตาชั่ง |
| **ตัวจับเวลาชงจริง (Real Scale Mode)** | กด Start → นับถอยหลัง 3 วินาที → ตรวจน้ำหนักใกล้ 0 (±0.5 g) ถ้าไม่ใกล้จะบอก "กด Tare ที่ตาชั่ง" → ตรวจจับการรินต่อเนื่อง (≥ +1 g) แล้วเริ่มจับเวลาและพาเดินทีละขั้นตามเวลา → จบอัตโนมัติเมื่อครบเวลาและน้ำหนักนิ่ง พร้อมสรุปผลและบันทึกประวัติ; ถ้าตาชั่งหลุดกลางทาง เวลายังเดินต่อตามเวลาจริงพร้อมแจ้งเตือน และไม่สร้างน้ำหนักจำลอง |
| **โหมดตาชั่งธรรมดา** | Start ได้ทันทีเมื่อเลือกสูตร → นับถอยหลัง 3 วินาที → จับเวลาเองโดยไม่ต้องรอน้ำหนัก; ตัวเลขใหญ่คือ **เป้าน้ำหนักสะสม** ที่ต้องรินให้ถึง (ติดป้าย "เป้า" ชัดเจน) พร้อมคำแนะนำความเร็วรินและขั้นถัดไป |
| **โหมดไม่มีตาชั่ง (ตวงประมาณ)** | ใช้หน่วยช้อนและขีดของเหยือกตวง แสดงค่า "≈" พร้อมป้าย **ค่าประมาณ** และ "เป้า · ค่าประมาณ"; ตั้งค่าเองได้ทั้งกรัมต่อช้อน (1–50 g, ค่าเริ่มต้น 5 g) และ มล. ต่อขีด (5–500 มล., ค่าเริ่มต้น 50 มล.) |
| **แผนการริน (Plan Chart)** | ในโหมดธรรมดา/ไม่มีตาชั่ง กราฟด้านล่างแสดง **แผนการริน (ไม่ใช่น้ำหนักจริง)** เป็นเส้นเป้าสะสมแต่ละขั้นตามเวลา — ไม่หลอกว่าเป็นน้ำหนักที่วัดได้ |
| **กราฟน้ำหนัก / โฟลว์** | กราฟด้านล่างหน้าชงแสดงน้ำหนัก (g, แกนซ้าย) และโฟลว์ (g/s, แกนขวา) พร้อมเส้นเป้าหมาย แตะ/ลากเพื่อดูค่าย้อนหลัง; Demo Mode ใช้ข้อมูลจำลองที่ติดป้าย DEMO, Real Scale Mode ใช้ค่าที่ถอดรหัสจากแพ็กเก็ตจริง |
| **โปรไฟล์ดริป 6 สูตร** | สูตรดริปจากแชมป์ World Brewers Cup ในไฟล์ `assets/recipes/dropa_recipes.json` — ดูรายละเอียดนักชง รายการแข่งขัน ดริปเปอร์ อุณหภูมิ การบด และขั้นการรินทุกขั้น; สูตรที่เวลาเป็นค่าประมาณ (`medina2023`, `winton2021`) แสดงป้าย **เวลาโดยประมาณ** |
| **ปรับ dose อัตโนมัติ** | ในหน้าโปรไฟล์ดริป ปรับปริมาณกาแฟได้ 8–40 g แล้วน้ำรวมและเป้าน้ำหนักทุกขั้นสเกลตามสัดส่วนทันที; กด **ใช้สูตรนี้** เพื่อส่ง dose เป้า และขั้นการรินไปตั้งบนหน้าชง |
| **โปรไฟล์ของฉัน** | สร้าง / แก้ไข / คัดลอกจากสูตรสำเร็จรูป / ลบโปรไฟล์ของตัวเอง: ชื่อ, dose, น้ำรวม, อุณหภูมิ, เวลารวม, เบอร์บด, โน้ต และขั้นการริน (เวลา + เป้าสะสม + ข้อความ) โดยตรวจว่าเวลาและเป้าเพิ่มขึ้นตามลำดับ — เก็บไว้ในเครื่อง |
| **แผงแนะนำสูตรระหว่างชง** | แสดงสูตรที่ใช้อยู่ ขั้นปัจจุบัน x/y เป้าสะสม ขั้นถัดไปในอีกกี่วินาที เวลารวม อุณหภูมิ พร้อมที่มาและข้อความ disclaimer ของสูตร |
| **เสียงผู้ช่วยชงกาแฟ (TTS ไทย)** | `flutter_tts` ภาษา `th-TH` แจ้งนับถอยหลัง / "กด Tare ที่ตาชั่ง" / "เริ่มรินได้" / "รินถึง X กรัม" / "อีก 10 กรัม" / "พอแล้ว" / "ช้าลงหน่อย-เร่งขึ้นหน่อย" (เทียบโฟลว์กับขั้น อย่างน้อยทุก 5 วินาที) / "เตรียมรินรอบต่อไป" / "ชงเสร็จแล้ว" / "ตาชั่งหลุดการเชื่อมต่อ" — ปุ่มเปิด-ปิดเสียงอยู่มุมขวาบน เปิด-ปิดแล้วจำค่าได้ |
| **Demo Mode** | ป้าย `DEMO` ชัดเจน ใช้ `DemoBrewController` เดิมสร้างน้ำหนักจำลองสำหรับทดลองแอปโดยไม่ต้องมีตาชั่งจริง (ไม่ปนกับข้อมูลตาชั่งจริง) |
| **พื้นหลัง 10 ธีม + รูปจากคลัง + สีเอง** | กดค้างที่พื้นหลัง 600 ms (ขยับเกิน 12 px = ยกเลิก) เปิดชีต **เลือกพื้นหลัง**: สตูดิโอดำ (ค่าเริ่มต้น — ใช้หน้าชงสตูดิโอสมจริง), ดำดุดัน, Aurora, Matcha, Y2K Grid, ลาเต้, คั่วเข้ม, มหาสมุทร, ซันเซ็ต, ซากุระ (9 ธีมหลังเป็นแบบเวกเตอร์ดั้งเดิม); รองรับรูปจากคลัง (cover + ดำ 55%) และสีเอง (สลับตัวหนังสือเข้ม/สว่างอัตโนมัติ); ธีมสว่างใช้สีตัวหนังสือ `#2A1D14`; โคมไฟ/แสงสตูดิโอแตะเปิด-ปิดได้ทุกธีม และจำค่าที่เลือกไว้ |
| **สมุดบันทึกในเครื่อง** | เปิดจากป้ายโหมดมุมซ้ายบน: ดูรายการ ดูรายละเอียด ลบ และ **ชงซ้ำ** (ดึงสูตร/dose/โหมด/ค่าประมาณกลับไปตั้งต้นให้); การชงจบในโหมดธรรมดา/ไม่มีตาชั่งเปิดชีตให้คะแนนรส + โน้ตแล้วบันทึก; การชงจริงที่มีตาชั่งบันทึกประวัติและกราฟพร้อมสรุปผล |
| **ค่าเริ่มต้นสำหรับโหมดไม่มีตาชั่ง** | ตั้งค่าประมาณ กรัมต่อช้อน และ มล. ต่อขีด ได้จากชีตป้ายโหมดมุมซ้ายบน |
| **อัปเดตในแอป (In-app Updates)** | ตรวจเวอร์ชันใหม่จาก GitHub Releases อัตโนมัติแบบเงียบตอนเปิดแอป (แคช 1 ชั่วโมง) + ตรวจเองได้จาก **ป้ายโหมด → อัปเดตแอป**; Android ดาวน์โหลด APK พร้อมตรวจ SHA-256 แล้วส่งต่อตัวติดตั้งของระบบ, iOS เปิดหน้า Release — ดู [docs/updates.md](docs/updates.md) |
| **จอไม่ดับระหว่างใช้งาน** | ใช้ `wakelock_plus` คงหน้าจอให้สว่างขณะใช้งาน/ชง และปล่อยเมื่อแอปย้ายไปพื้นหลัง |

---

## สูตรดริปที่มาพร้อมแอป

| id | นักชง / รายการ | ดริปเปอร์ | กาแฟ : น้ำ | เวลา | หมายเหตุ |
| --- | --- | --- | --- | --- | --- |
| `jaafar2026` | Nas Jaafar (Malaysia) — WBrC 2026 | UFO V3 บนฐาน Hario Switch | 15 g : 200 g (1:13.3) | 130 วิ | 4 ขั้น |
| `peng2025` | George Jinyang Peng (China) — WBrC 2025 | SOLO Dripper | 15 g : 210 g (1:14.0) | 105 วิ | 3 ขั้น, 92 → 80 °C |
| `wolfl2024` | Martin Wölfl (Austria) — WBrC 2024 | OREA V4 (ก้น Fast) | 17 g : 270 g (1:15.9) | 140 วิ | 4 ขั้น |
| `medina2023` | Carlos Medina (Chile) — WBrC 2023 | ORIGAMI Air S | 15.5 g : 250 g (1:16.1) | 170 วิ | 5 ขั้น, **เวลาโดยประมาณ** |
| `winton2021` | Matt Winton (Switzerland) — WBrC 2021 | Hario V60 โลหะ | 20 g : 300 g (1:15.0) | 210 วิ | 5 ขั้น, **เวลาโดยประมาณ** |
| `kasuya2016` | Tetsu Kasuya (Japan) 4:6 — WBrC 2016 | Hario V60 | 20 g : 300 g (1:15.0) | 210 วิ | 5 ขั้น, 92 °C |

> ข้อมูลสูตร: "รวบรวมจากแหล่งออนไลน์ ไม่ได้รับการรับรองจากเจ้าของสูตร" — แต่ละสูตรมีลิงก์แหล่งที่มาแสดงในหน้าโปรไฟล์ดริป

---

## วิธีใช้งานเร็ว ๆ

1. **เปิดแอปครั้งแรก** — เลือกโหมด: **ตาชั่งบลูทูธ**, **ตาชั่งธรรมดา** หรือ **ไม่มีตาชั่ง (ตวงประมาณ)** (เปลี่ยนภายหลังได้จากป้ายโหมดมุมซ้ายบน)
2. **เลือกโปรไฟล์ดริป** — กด **โปรไฟล์ดริป** เลือกหนึ่งใน 6 สูตร หรือสร้าง **โปรไฟล์ของฉัน** แล้วกด **ใช้สูตรนี้** (ปรับ dose 8–40 g ได้ก่อนใช้)
3. **โหมดตาชั่งบลูทูธ** — แตะป้ายเชื่อมต่อมุมซ้ายบน → เลือกตาชั่ง → กลับมาหน้าหลัก → กด **Start** → นับถอยหลัง 3 วินาที → ถ้าน้ำหนักไม่ใกล้ 0 ให้กด Tare ที่ตาชั่ง → เริ่มรินเพื่อให้ตัวจับเวลาเริ่มทำงาน → ทำตามเป้าแต่ละขั้น → ระบบจบและสรุปผลให้อัตโนมัติ
4. **โหมดตาชั่งธรรมดา / ไม่มีตาชั่ง** — กด **Start** → นับถอยหลัง 3 วินาที → รินตาม **เป้า** ในแต่ละขั้น (ตัวเลขใหญ่คือเป้า ไม่ใช่น้ำหนักจริง) → กด **Stop** ถ้าต้องการพัก/ชงต่อ/ยกเลิก → เมื่อครบเวลาจะมีชีตให้คะแนนรสและบันทึก
5. **ดูย้อนหลัง** — เปิด **สมุดบันทึก** จากป้ายโหมดมุมซ้ายบน เพื่อดูรายการ ลบ หรือกด **ชงซ้ำ**
6. **เปลี่ยนธีมพื้นหลัง / สไตล์หน้าชง** — กดค้างที่พื้นหลัง 600 ms แล้วเลือกจาก 10 ธีม รูปจากคลัง หรือสีเอง; แตะปุ่ม **สมจริง / ดั้งเดิม** มุมขวาบนเพื่อสลับหน้าชงสตูดิโอถ่ายรูปกับแบบเวกเตอร์คลาสสิก (เฉพาะพื้นหลังสตูดิโอ)
7. **อัปเดตแอป** — ป้ายโหมดมุมซ้ายบน → **อัปเดตแอป** (หรือรอการแจ้งเตือนอัตโนมัติเมื่อมีเวอร์ชันใหม่)

---

## ความเข้ากันได้

- **Android:** 7.0 (API 24) ขึ้นไป — `minSdk 24`, `targetSdk 36`, `compileSdk 37` (pinned สำหรับ `androidx.core:core-ktx 1.19.1`)
- **iOS:** 15.0 ขึ้นไป — bundle ID `com.dropa.dropa`
- **ตาชั่ง Bluetooth:** อุปกรณ์ BLE ที่มี service `FFB0` และ characteristic `FFB2` (notify) ตามผลวิเคราะห์ใน [docs/BLUETOOTH_PROTOCOL.md](docs/BLUETOOTH_PROTOCOL.md)
- **ภาษา:** ไทย (UI และเสียงผู้ช่วยเป็นภาษาไทย)
- **ฟอนต์:** ใช้ฟอนต์ระบบของแพลตฟอร์ม (Android แสดงภาษาไทยด้วย Noto Sans Thai) ยังไม่ได้ฝังไฟล์ฟอนต์ในแอป

> **ข้อจำกัดที่ควรทราบ**
> - การเชื่อมต่อ/ถอดรหัสน้ำหนักตาชั่งผ่าน BLE ถูกตรวจด้วยชุดทดสอบ (fake gateway + เฟรมตัวอย่างจากผลวิเคราะห์) — ควรทดสอบกับตาชั่งจริงของท่านก่อนใช้ชงจริง
> - แอปไม่ส่งคำสั่งเขียนหรือ Tare ไปยังตาชั่ง การ Tare ต้องทำที่ตาชั่งเท่านั้น
> - ยังไม่ได้ build หรือทดสอบบนอุปกรณ์ iOS จริงในรอบนี้ (ต้องใช้ macOS/Xcode หรือ Codemagic)
> - ค่าในโหมดไม่มีตาชั่งเป็น **ค่าประมาณ** จากการตั้งค่าช้อน/ขีดของผู้ใช้ ไม่ใช่การวัด
> - APK ที่เผยแพร่ถูกเซ็นด้วย debug keystore ของเครื่อง build (ดู [docs/updates.md](docs/updates.md))
> - หน้าชงสตูดิโอสมจริงใช้ภาพถ่ายสตูดิโอที่ bundle ไว้ในแอป (`brew_studio_option_c.jpg`, 110,456 bytes) แล้ววาดเลเยอร์น้ำกาแฟ/สายริน/จอ OLED ทับด้วย Flutter ตามค่าจริง — ไม่ใช่ภาพถ่ายสด และยังไม่ได้ทดสอบบนอุปกรณ์จริง

---

## ความเป็นส่วนตัว

- ทำงานแบบออฟไลน์เป็นหลัก ไม่ต้องสมัครบัญชี ไม่มี analytics และไม่มีการโฆษณา
- ประวัติการชง สมุดบันทึก โปรไฟล์ของฉัน ค่าตั้งธีม/โหมด เก็บไว้ในเครื่องเท่านั้น (`SharedPreferences` + โฟลเดอร์เอกสารของแอป)
- ใช้เครือข่ายเฉพาะตอนตรวจหาอัปเดตจาก GitHub Releases (`api.github.com`) และดาวน์โหลด APK เมื่อผู้ใช้กดอัปเดตเท่านั้น
- ไฟล์ส่งออก diagnostic ของ Bluetooth (JSON) จะถูกสร้าง/แชร์ก็ต่อเมื่อผู้ใช้กด **ส่งออก** ในส่วน "ข้อมูลสำหรับนักพัฒนา" เท่านั้น

---

## โครงสร้างโปรเจกต์

```text
DROPA/
├─ lib/
│  ├─ main.dart                 # DropaApp + สร้าง UpdateController และ silent update check
│  ├─ ble/                      # BLE gateway/controller, scale packet decoder, export, link log
│  ├─ brew/                     # RealBrewEngine, voice coach, brew history store, scale mode
│  ├─ guided/                   # Guided brew engine/log/services (ฐานของโหมดตวงประมาณ + สมุดบันทึก)
│  ├─ recipes/                  # Drip recipe model/loader + custom profile store
│  ├─ state/                    # DemoBrewController (Demo Mode)
│  ├─ updates/                  # In-app update service/controller/dialog/prompt host
│  ├─ models/                   # Brew status model
│  └─ ui_v3/                    # หน้าชง (Brew), โปรไฟล์ดริป, หน้าเชื่อมต่อ, ธีมพื้นหลัง, สมุดบันทึก
├─ assets/
│  ├─ images/brew_studio_option_c.jpg  # ภาพพื้นหลังสตูดิโอสมจริง (Option C, 864×1080)
│  ├─ recipes/dropa_recipes.json
│  ├─ icon/                     # ไอคอนแอป
│  └─ reference/                # ภาพอ้างอิงเดิม (สำหรับประวัติ ไม่ได้ bundle เข้าแอป)
├─ test/                        # 214 tests (BLE, real brew engine, recipes, journal & JPG share, gear customizer, UI v3, themes, updates)
├─ android/                     # Android project (MainActivity.kt + FileProvider)
├─ ios/                         # iOS project (Swift Package Manager, bundle com.dropa.dropa)
├─ docs/                        # เอกสารออกแบบ, BLE protocol, updates, releases, ios-build
├─ codemagic.yaml               # CI workflow: ios-unsigned / ios-release
├─ PROJECT_AUDIT.md             # บันทึกการตัดสินใจและประวัติการพัฒนา
├─ pubspec.yaml                 # version: 1.4.2+9
└─ README.md
```

---

## Build จาก source

ต้องมี Flutter `3.50.3` (Dart `3.14.3`) ขึ้นไป:

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

- **Android:** ต้องมี JDK 17+ และ Android SDK (compileSdk 37) — ไฟล์ APK จะอยู่ที่ `build/app/outputs/flutter-apk/app-release.apk`
- **iOS:** ต้องใช้ macOS + Xcode หรือ build ผ่าน Codemagic workflow `ios-unsigned` (ดู [docs/ios-build.md](docs/ios-build.md))
- **เวอร์ชัน:** แก้ที่ `pubspec.yaml` (ปัจจุบัน `version: 1.4.2+9`) — ต้องเพิ่มเลข build หลัง `+` ทุกครั้งที่ออกรีลีสใหม่
- **อัปเดตผ่านอินเทอร์เน็ต:** ขั้นตอนออกรีลีสและข้อควรระวังเรื่องลายเซ็นอยู่ใน [docs/updates.md](docs/updates.md)

---

## การอัปเดตผ่านอินเทอร์เน็ต

DROPA ตรวจเวอร์ชันใหม่จาก GitHub Releases ของ `jadawingga2020/dropa` ให้อัตโนมัติตอนเปิดแอป (แคช 1 ชั่วโมง) และแจ้งเตือนเมื่อมีเวอร์ชันใหม่ — กด **ไว้ทีหลัง** เพื่อข้ามเวอร์ชันนั้น หรือกด **อัปเดตเป็น vN** เพื่อดาวน์โหลด APK ในแอป ตรวจ SHA-256 แล้วเปิดตัวติดตั้งของ Android ให้ผู้ใช้ยืนยัน (ไม่ติดตั้งเงียบ) ส่วน iOS จะเปิดหน้า Release ให้ไปดาวน์โหลด IPA เอง

ตรวจสอบเองได้ที่ **ป้ายโหมดมุมซ้ายบน → อัปเดตแอป** รายละเอียดทั้งหมดอยู่ใน [docs/updates.md](docs/updates.md)

---

## ประวัติเวอร์ชัน

| Build | Version | สรุป |
| --- | --- | --- |
| **v9** | **1.4.2** | **จัดกึ่งกลางจอ OLED ตาชั่ง + ลบถ้วยเล็ก 2 ใบออกจากชุดกาไก่ลำปางสีดำด้าน** — แก้ตำแหน่งจอ OLED (`scaleOledRect`) จาก `x=121..257` เป็น `x=116..244` (center `180.0`) พร้อมคำนวณเส้นแบ่ง/ตัวเลขแบบสัมพันธ์กับกรอบ เพื่อให้พอดีกลางหน้าตาชั่งทุกภาพสตูดิโอ 100%, และลบถ้วยเล็ก 2 ใบออกจาก `brew_studio_lampang_black.jpg` และ `lampang_black_assembled.png` (รวมปรับคำอธิบายเป็น `เหยือกเข้าชุด`) — อัปเดตทับ v4–v8 ในแอปได้ทันที |
| v8 | 1.4.1 | **แก้บัคภาพซ้อนหน้าชงหลัก & ยกระดับฉากหลังสตูดิโอ 4:5 แท้ครบทุกชุด** — แทนที่การวางกรอบดำทับ `brew_studio_option_c.jpg` ด้วยฉากหลังสตูดิโอ `864×1080` เฉพาะชุด 4 ภาพ (`brew_studio_lampang_black.jpg`, `brew_studio_lampang_cream.jpg`, `brew_studio_lampang_white.jpg`, `brew_studio_empty_scale.jpg`) ที่ตรงขอบโต๊ะหินและตาชั่งเป๊ะ ไม่มีกรอบดำหรือแก้ว V60/เสาเก่าโผล่ซ้อน, การ์ดย่อย 3 สีแสดงภาพประกอบห่วงไม้จริงเหมือนกันทั้งหมดไร้ขอบเหลี่ยม, และระดับน้ำในเหยือกแก้วโหมดดริปเปอร์ 10 แบบอิงน้ำหนักจริง (`0.0 g` แสดงเหยือกว่าง) — อัปเดตทับ v4–v7 ในแอปได้ทันที |
| v7 | 1.4.0 | **หน้าปรับแต่งดริปเปอร์และชาวเวอร์ + รุ่นพิเศษ "กาไก่ลำปาง" (ภาพถ่ายสตูดิโอเดียวพร้อมห่วงรองไม้วอลนัท)** — เพิ่มหน้า **ปรับแต่งดริปเปอร์และชาวเวอร์** (เข้าจากป้ายโหมดมุมซ้ายบน) ออฟไลน์ 100%, **รุ่นพิเศษกาไก่ลำปาง 3 สี** (ขาวด้านลายจุด / ครีมเคลือบเงาขอบหูจับแดง / ดำด้านหางสีทอง + ถ้วยเล็ก 2 ใบ) ถ่ายประกอบสำเร็จบนห่วงรองไม้วอลนัทจริงไร้โลโก้/ชื่อร้าน พร้อมมุมด้านข้างและด้านบน, **ดริปเปอร์ 10 แบบ** (ปรับวัสดุ สี ขนาด ร่อง รูก้น), **ชาวเวอร์ 10 แบบ** (ปรับจำนวนรู ขนาดรู รูปแบบ ความสูง + พรีวิวสายน้ำเคลื่อนไหว), ระบุชัดเจน **"ความเร็วไหลเป็นค่าจำลอง"**, บันทึก "ชุดของฉัน", แสดงบนหน้าชงหลัก และบันทึกลงสมุดบันทึก (`brewGear`) — อัปเดตทับ v4/v5/v6 ในแอปได้ทันที |
| v6 | 1.3.1 | **เสริมความปลอดภัย ระบบอัปเดต และความสะดวกในการค้นหา (Audit Fix Release)** — บังคับ `https://` และ allowlist โฮสต์ GitHub ในตัวอัปเดต พร้อมจำกัดขนาดดาวน์โหลด APK ไม่เกิน 250 MB, ตรวจ canonical path และนามสกุล `.apk` ใน `MainActivity.kt` ก่อนเปิด `FileProvider`, ปิด `allowBackup` และ `usesCleartextTraffic` ใน `AndroidManifest.xml`, ป้องกันชื่อไฟล์รูปพื้นหลังไม่ปลอดภัย (`BrewV3BackgroundStore`), แก้ปุ่ม "ลองอีกครั้ง" ในกล่องอัปเดตให้ติดตั้งไฟล์ที่ดาวน์โหลด/ตรวจ SHA-256 ผ่านแล้วได้ทันทีโดยไม่โหลดซ้ำ, เพิ่มปุ่มล้างคำค้นหา (`X`) ในสมุดบันทึกและหน้าเลือกอุปกรณ์ชง รวมถึงปุ่ม "ล้างตัวกรอง" — อัปเดตทับ v4/v5 ในแอปได้ทันที |
| v5 | 1.3.0 | **สมุดบันทึกกาแฟโฉมใหม่ & แชร์การ์ดสูตรชงเป็นไฟล์ JPG** — เพิ่มไอคอนอุปกรณ์ชงลายเส้น 16 แบบพร้อมหน้าค้นหา (`BrewMethod` / `BrewMethodIcon`), กราฟเรดาร์รสชาติ 5 แกน (กลิ่นหอม/หวาน/เปรี้ยว/ขม/บอดี้), ข้อมูลเมล็ดกาแฟ (โรงคั่ว/Origin/Process/ระดับคั่ว/ราคาต่อกรัม/Cupping/Taste notes) และอุปกรณ์/เบอร์บด (จำค่าล่าสุด), คะแนนรวม 1–10 ควบคู่คำแนะนำทีละอย่าง, รวมบันทึกบลูทูธ/มีตาชั่ง/ค่าประมาณพร้อมค้นหาและกรอง, แก้ไขบันทึกย้อนหลัง และสร้าง/แชร์ **การ์ดสูตรชงไฟล์ `.jpg` คุณภาพสูง** (3 สไตล์: สตูดิโอดำ/กระดาษครีม/มินิมอลขาว + เปิด-ปิดข้อมูลแต่ละส่วนได้) — อัปเดตทับ v4 ในแอปได้ทันที |
| v4 | 1.2.1 | **ลดดีเลย์ตัวเลขน้ำหนักตาชั่ง Bluetooth และเพิ่มความลื่นหน้าชง** — ขอ Android BLE `highPerformance` connection priority แบบ best-effort หลัง subscribe `FFB0/FFB2`, ผูก listener ก่อนเปิด CCCD, ตัดการอัปเดต UI ซ้ำ 2 รอบต่อ packet, แยก layer เกจ/ระดับน้ำ (60/120 fps) ออกจากตัวเลข/จอ OLED เพื่อลดการ layout ข้อความซ้ำ, ถอด `MaskFilter.blur` ออกจากโหมดสตูดิโอสมจริง, ปรับ `_kVisualSmoothTauSeconds` เป็น `0.022`, และเพิ่มสถิติความถี่รับแพ็กเก็ต (`packetsPerSecond` / `lastPacketIntervalMs` / `maxPacketIntervalMs`) ในหน้าข้อมูลสำหรับนักพัฒนา — **ทดสอบจริงบน Samsung SM_S928B + `MY_SCALE` แล้วผ่าน** *(ต้องถอน v1–v3 ก่อนลง v4 ครั้งเดียวเนื่องจากเปลี่ยน debug keystore)* |
| v3 | 1.2.0 | **เลือกหน่วยเวลา `วินาที` / `นาที:วิ` ในหน้าแก้ไขโปรไฟล์** — เพิ่มปุ่มสลับหน่วยเวลาในส่วน "ขั้นการริน" มีผลทั้งเวลารวมและเวลาแต่ละขั้น แปลงค่าไป–กลับอัตโนมัติ แสดงค่ากำกับ (`(01:30)` / `(90 วิ)`) ตรวจวินาที `0–59` จำหน่วยที่เลือกไว้ในเครื่อง และบันทึกเป็นจำนวนเต็ม (วินาที) เหมือนเดิมโดยไม่กระทบระบบตาชั่ง/timer/ประวัติการชง |
| v2 | 1.1.0 | **หน้าชงสตูดิโอสมจริง (Option C)** — ธีมสตูดิโอดำใช้ภาพพื้นหลังสตูดิโอถ่ายสมจริง `assets/images/brew_studio_option_c.jpg` แล้ววาดน้ำกาแฟ/สายริน/ขีดตวง/เส้นเป้า/จอ OLED ตามค่าจริงทับ; ปุ่ม **สมจริง / ดั้งเดิม** สลับหน้าชงเวกเตอร์คลาสสิกและจำค่าไว้; แตะโคมไฟเพื่อหรี่ภาพ; ธีมอื่นยังเป็นแบบดั้งเดิม; อัปเดตภาพหน้าจอและเอกสาร; ระบบอัปเดตในแอปตรวจพบ v2 (build 2) จาก v1 ได้ทันที |
| v1 | 1.0.0 | **รีลีสแรกบน GitHub** — รวมฟีเจอร์ครบ: เลือกโหมดตาชั่ง 3 แบบ (บลูทูธ / ธรรมดา / ไม่มีตาชั่ง), หน้าชงหน้าเดียว, RealBrewEngine จับเวลาชงจริงพร้อมตรวจ Tare และจบอัตโนมัติ, ตาชั่ง Bluetooth แบบอ่านอย่างเดียว (`FFB0/FFB2` เท่านั้น, บล็อก `F000FFC0`, ต่อใหม่อัตโนมัติ), โปรไฟล์ดริป 6 สูตรจาก WBrC + โปรไฟล์ของฉัน, กราฟน้ำหนัก/โฟลว์ & แผนการริน, เสียงผู้ช่วยภาษาไทย, ธีมพื้นหลัง 10 ธีม + รูปจากคลัง + สีเอง, สมุดบันทึกในเครื่อง และ **ระบบอัปเดตในแอป** |

ดูรายละเอียดทั้งหมดได้ที่ [docs/releases.md](docs/releases.md)

### SHA-256 ของ APK v9

```text
A1C65C5FA100396CD60C7D6D2628FC24F8F23C07B0B3AC0DAE5032F14C0E09FC
```

(`Dropa-v9.apk` · 60,331,077 bytes · debug signing certificate SHA-256 `270085e91c063c69023bb60b650a8af460f657b51e3177d289953d7e76b2981d` — ตรงกับ v4–v8)

APK รุ่นก่อนหน้า:
- v8 (`Dropa-v8.apk` · 60,532,809 bytes · SHA-256 `257C0867C6B71966D9FB96B120D611E18C60BD97A2C15B9CBB5B187CDCF83375`) อยู่ในแท็ก `v8`
- v7 (`Dropa-v7.apk` · 60,071,063 bytes · SHA-256 `705C69909ED52194978193F26771D2F1F3A78854BA9B0730BEC451E397DDC4E9`) อยู่ในแท็ก `v7`
- v6 (`Dropa-v6.apk` · 56,005,457 bytes · SHA-256 `192D31C7D1AFB83255D10C8CF2D270C6B5A8924BE5868D82DAD5D61ECC61EA45`) อยู่ในแท็ก `v6`
- v5 (`Dropa-v5.apk` · 56,005,345 bytes · SHA-256 `4DD71532EA01C50555A8488B6495A1597678F94D926F227D52247144F44A8DE7`) อยู่ในแท็ก `v5`
- v4 (`Dropa-v4.apk` · 54,889,865 bytes · SHA-256 `1DD3DB1A2387EB5B438BC9BE6713D4D3E8AFC215DD488B356A76411961F512A8`) อยู่ในแท็ก `v4`
- v3 (`Dropa-v3.apk` · 54,889,865 bytes · SHA-256 `38F090DB8DA5894089749C078634655549E6A453F0DAE528F0060E2B724BEB32`) อยู่ในแท็ก `v3`
- v2 (`Dropa-v2.apk` · 54,775,173 bytes · SHA-256 `5C4C7DDFF1EE92DAA97878D6CFA37699B30E24904A0A170E42914F4D9949DB04`) อยู่ในแท็ก `v2`
- v1 (`Dropa-v1.apk` · 54,516,687 bytes · SHA-256 `1E7B225A1E6469396FA97E36FFB37C6513CF37CFD6C3FF9EC7B4AD571E3E9580`) อยู่ในแท็ก `v1`

---

## เอกสารประกอบ

- [docs/updates.md](docs/updates.md) — ระบบอัปเดตในแอปและวิธีออกรีลีสใหม่
- [docs/releases.md](docs/releases.md) — ประวัติรุ่น, SHA-256 และแนวทางการตั้งชื่อ build ถัดไป
- [docs/ios-build.md](docs/ios-build.md) — วิธี build IPA (macOS หรือ Codemagic)
- [docs/DROPA_ONE_SCREEN_MODE.md](docs/DROPA_ONE_SCREEN_MODE.md) — ข้อกำหนดโหมดหน้าหลักหน้าเดียว
- [docs/DROPA_ROUND_SMOOTH_AUTOBREW.md](docs/DROPA_ROUND_SMOOTH_AUTOBREW.md) — ข้อกำหนดงานรอบปรับความลื่น + ชงอัตโนมัติจากตาชั่งจริง
- [docs/DROPA_THEMES.md](docs/DROPA_THEMES.md) — ข้อกำหนดธีมพื้นหลัง 10 ธีม
- [docs/BLUETOOTH_PROTOCOL.md](docs/BLUETOOTH_PROTOCOL.md) — ผลวิเคราะห์โปรโตคอล BLE (Confirmed / Inferred / Unknown)
- [docs/ui_v3/DROPA_UI_V3_SPEC.md](docs/ui_v3/DROPA_UI_V3_SPEC.md) — ข้อกำหนด UI v3
- [docs/guided/DROPA_GUIDED_MODE.md](docs/guided/DROPA_GUIDED_MODE.md) — ข้อกำหนดโหมดนำดริป (ที่มาของค่าโหมดตวงประมาณและสมุดบันทึก)
- [PROJECT_AUDIT.md](PROJECT_AUDIT.md) — บันทึกการตัดสินใจและผลการทดสอบทุกช่วง

---

## English summary

DROPA is a single-screen Flutter drip-coffee companion for Android and iOS. On first launch it lets you pick one of three scale modes — Bluetooth scale, plain scale (app keeps time and targets while you read your own scale), or no scale (approximate spoon/pitcher-mark mode) — and every mode shares one Brew screen with a large target/weight readout, water-level gauge, recipe plan panel, graph and Start/Stop/Reset controls. Version 1.1.0 (v2) adds a photorealistic Option C studio scene for the default Studio Black background: a bundled studio photograph is layered with Flutter-painted amber coffee, flow-driven stream/droplets, 100/200/300 g markings, target line and a live time + weight OLED scale display, with a persisted "สมจริง / ดั้งเดิม" toggle to switch back to the classic vector scene (other backgrounds stay classic; the lamp still dims the photo). It bundles six World Brewers Cup drip recipes (Jaafar 2026, Peng 2025, Wölfl 2024, Medina 2023, Winton 2021, Kasuya 2016) with sources, timing-estimated badges and automatic dose scaling (8–40 g), plus a custom profile editor. With a BLE scale it reads only `FFB0/FFB2` notifications (firmware-update service `F000FFC0` is hard-blocked, no automatic reads, no write or tare commands), auto-reconnects, logs disconnect reasons, runs a real brew state machine (3-second countdown, manual Tare check, pour detection, timed steps, auto completion, disconnect-safe timer) and records weight/flow history. Extras include a Thai device-TTS voice coach with a mute toggle, ten background themes plus gallery photo/custom colour, an on-device brew logbook, a labelled Demo Mode, a wake lock so the screen stays on, and an in-app updater that checks GitHub Releases (silent hourly-cached startup check + manual entry in the mode sheet), downloads and SHA-256-verifies the APK then hands it to the Android installer via a MethodChannel + FileProvider, while iOS opens the release page.

---

**DROPA** — แอปช่วยชงกาแฟดริป · Android / iOS · Bundle ID `com.dropa.dropa`
