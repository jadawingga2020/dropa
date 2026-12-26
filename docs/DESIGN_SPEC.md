# DROPA — Visual Design Specification (Phase 1, ฉบับร่าง)

> ⛔ **ถูกแทนที่แล้ว (SUPERSEDED) — 2026-12-23**
> เจ้าของโปรเจกต์ยกเลิกกฎ *"ห้ามสร้างภาพอุปกรณ์ทดแทน/ดัดแปลงรูปทรง"* และ *"Reference ใช้เพื่อ layout เท่านั้น"* แล้ว
> **สเปค UI ที่มีผลบังคับใช้คือ [`docs/ui_v3/DROPA_UI_V3_SPEC.md`](ui_v3/DROPA_UI_V3_SPEC.md)** (ภาพเป้าหมาย `docs/ui_v3/dropa_brew_ui_v3.png`, ผืนวาดอ้างอิง `docs/ui_v3/dropa_brew_ui_v3.html`) ซึ่งมีผลเหนือเอกสารนี้และสเปค UI เก่าทั้งหมด
> เอกสารนี้เก็บไว้เป็นบันทึก design tokens/layout ของ Reference เดิม (`png/coffee_dripper_server_v4.png`) เท่านั้น — กฎเก่าที่ขัดกับ v3 ถูกปรับให้ชี้ไปยัง v3 แล้ว; Bluetooth / Brewing Engine / Animation เดิมไม่ถูกแก้ไข

- **วันที่:** 2026-12-22 (อัปเดตสถานะ 2026-12-23: superseded by UI v3)
- **สถานะ:** ⛔ **Superseded** — ใช้ `docs/ui_v3/DROPA_UI_V3_SPEC.md` แทน; **B4 ถูกยกเลิกแล้ว** (ไม่ต้องรอ PNG อุปกรณ์แยก เพราะ v3 ให้วาด Dripper / Server / ตาชั่ง / ขาตั้ง / โคมไฟ เป็น vector ด้วย `CustomPainter` ตาม HTML ได้)
- **Reference เดิม (เก็บเป็นประวัติ):** `assets/reference/dropa-drip-reference.png`
  - เป็นสำเนาไบต์ต่อไบต์จาก `png/coffee_dripper_server_v4.png` (ไฟล์ต้นฉบับไม่ถูกแก้ไข/ย้าย)
  - ขนาด 752×1144 px, 107,397 bytes, SHA-256 `B1D34CB803868CC110E7CB23AB1F5F4D48FFF72924B860F4125F4E187DD5CFDE`
  - ผู้ใช้อนุมัติเป็น Reference เมื่อ 2026-12-22 — ต่อมาวันที่ 2026-12-23 ผู้ใช้เปลี่ยนแนวทาง UI เป็น v3 (ดู `docs/ui_v3/`)
- **ข้อจำกัดของเอกสารนี้:** ค่าสีและสัดส่วนทั้งหมดอ่าน/วัดจากภาพ Reference เดิม (raster) โดยตรง; ไม่มีภาพทดแทนจาก Stock / Internet / AI; **แต่ข้อจำกัด "ห้ามวาดภาพอุปกรณ์เอง" ถูกยกเลิกแล้ว** — ดู v3

---

## 1. หลักการออกแบบที่สกัดจาก Reference

- **Mood:** Premium Dark Modern Minimal — พื้นหลังเข้มเกือบดำ, การ์ดสีเทาเข้ม, ตัวเลขเด่นชัด, สีเขียวใช้เน้นเฉพาะข้อมูลสำคัญ (target / live pulse)
- **Hierarchy:** ภาพอุปกรณ์ชงกาแฟเป็นพระเอกของหน้าจอ; ข้อมูลสำคัญ (Extracted, Time) อยู่ในการ์ดตัวเลขขนาดใหญ่; ค่าควบคุม (Flow, Target) และปุ่ม(action) อยู่ด้านล่าง
- **Brew screen อ่านได้โดยไม่ต้องเลื่อน:** ภาพอุปกรณ์ + Extracted + Time + Flow + Target + ปุ่ม Pause/Reset อยู่ในหน้าเดียวตาม Reference
- **ข้อมูลจริงเท่านั้นในโหมดจริง:** ตัวเลข/กราฟ/animation ต้องมาจากข้อมูลตาชั่งหรือ Brewing Engine จริง; โหมด Demo ต้องแยกป้ายให้ชัด (Phase 5)
- **Device visuals (กฎเดิม — ยกเลิก 2026-12-23):** เดิมต้องใช้ไฟล์ PNG อุปกรณ์ที่ผู้ใช้ให้มาเท่านั้น — ห้ามวาด/สร้าง/หารูปแทน; ระหว่างรอ B4 จะไม่สร้างภาพอุปกรณ์จำลองในแอป
- **Device visuals (กฎปัจจุบัน — v3):** วาด Dripper, Server, ตาชั่ง, ขาตั้ง และโคมไฟเป็น vector ด้วย `CustomPainter` ตามรูปทรง สี และสัดส่วนใน `docs/ui_v3/dropa_brew_ui_v3.html` ได้; ห้ามลบไฟล์ UI ใหม่โดยไม่ถามก่อน (รายละเอียดใน `docs/ui_v3/DROPA_UI_V3_SPEC.md`)

---

## 2. Design Tokens (อ่านจาก Reference)

> สีด้านล่างเป็นค่าที่พบในภาพ (sampled/นับความถี่จาก pixel) — ใช้เป็นจุดเริ่มต้นของ Theme; อาจปรับ rounding ของสีได้เมื่อเริ่ม implement จริง

### 2.1 Colors

| Token (ข้อเสนอ) | Hex | แหล่งที่มา / การใช้งานใน Reference |
| --- | --- | --- |
| `bg` | `#191919` | พื้นหลังนอกการ์ด (outer background) และพื้นปุ่ม |
| `surface` | `#252525` | การ์ดภาพอุปกรณ์และกำรดตัวเลข (Extracted / Time) |
| `surfaceRaised` | `#2B2B2B` | พื้นแถบ/pulse track ใต้ภาพอุปกรณ์ |
| `border` | `#474747` | เส้นขอบปุ่ม (Pause/Reset) และขอบ slider thumb |
| `track` | `#303030` | เส้น slider (Flow / Target) |
| `thumb` | `#1F1F1F` | ตัว slider thumb |
| `textPrimary` | `#EFEFEF` | ตัวเลขหลัก (`86.0 g`, `00:24`) และข้อความสำคัญ |
| `textSecondary` | `#9C9C9C` | label รอง (`Extracted`, `Time`, `Flow`, `Target`) |
| `accent` | `#1D9E75` | badge เป้าหมาย `250 g` และเส้นเป้าหมายสีเขียว |
| `accentBright` | `#3DDC97` | จุด pulse ใต้ภาพอุปกรณ์ |
| `illustrationOrange` | `#B8693B` | สีส้มของ Dripper (ห่วงด้านบน/ที่จับ/ฐาน) |
| `illustrationCoffee` | `#3E1C0B` | สีน้ำกาแฟใน Server |
| `illustrationSteel` | `#8FA0AB` | เส้นขอบกระจก/ขีดบอกระดับ |
| `illustrationCone` | `#927D6A` | สีกรวย Dripper (ไล่เฉดกับ `#7D6B5D`) |
| `illustrationCream` | `#B9A685` | ไล่เฉดสีอ่อนในกรวย |
| `illustrationDarkSteel` | `#373B3D` | เงา/ขอบมืดของอุปกรณ์ |
| `illustrationMuted` | `#78746D` | ไล่เฉดเทาอุ่นของกรวย/เงา |

> หมายเหตุ (historical): สี illustration ทั้งหมดเป็นสีที่พบในภาพ mockup รวม (Dripper + Coffee Server) ของ Reference เดิม — ถูกแทนที่ด้วย palette ใน `docs/ui_v3/dropa_brew_ui_v3.html` (v3) แล้ว

### 2.2 Typography (ข้อสังเกต; ยังไม่ยืนยัน font family)

- Reference เป็นภาพ raster — **ไม่สามารถระบุชื่อฟอนต์ได้**; ลักษณะเป็น sans-serif อ่านง่าย น้ำหนักปานกลาง–หนา
- แนวทางชั่วคราว: ใช้ฟอนต์ sans-serif ของแพลตฟอร์ม (Roboto บน Android / SF บน iOS) หรือฟอนต์ที่ผู้ใช้ให้เพิ่มภายหลัง
- ลำดับความสำคัญ (เทียบกับ canvas 752 px):
  - Metric value (`86.0 g`, `00:24`): ตัวใหญ่ที่สุด น้ำหนักหนา (~40 px บน canvas)
  - Metric label (`Extracted`, `Time`): เล็กกว่า ตัวสีรอง (~22 px)
  - Parameter label/value (`Flow`, `3.5 g/s`, `Target`, `250 g`): ขนาดกลาง (~22 px)
  - Badge (`250 g`) และปุ่ม (`Pause`, `Reset`): ~20–22 px
  - ตัวเลขขีดบอกปริมาตร (`100`, `200`, `300`): เล็ก (~16–18 px) สีอ่อน
- เมื่อเริ่ม implement ให้กำหนด `TextTheme` จริงและตรวจ contrast/ขนาดบนจอจริง (ยังไม่ได้ทำ)

### 2.3 Spacing / Radius (วัดจาก canvas 752×1144)

| รายการ | ค่าโดยประมาณบน Reference | หมายเหตุ |
| --- | --- | --- |
| Outer horizontal margin | 32 px | การ์ดหลัก x ≈ 32..719 (กว้าง ~688 px) |
| Main device card | x 32..719, y 32..745 (~688×714 px) | พื้น `#252525`, มุมโค้งมนขนาดใหญ่ |
| Gap ระหว่างการ์ดหลักกับแถวตัวเลข | ~24 px | แถวตัวเลขเริ่ม y ≈ 770 |
| Metric cards | 2 คอลัมน์กว้างเท่ากัน (คอลัมน์ละ ~334 px), gap ~16 px, สูง ~138 px | `Extracted` / `Time` |
| Parameter rows (Flow/Target) | 2 แถวใต้การ์ดตัวเลข | label ซ้าย, slider กลาง, ค่าขวา |
| Action buttons | 2 ปุ่มกว้างเท่ากัน, margin 32 px, gap ~16 px, สูง ~64 px, มุมโค้ง ~16–18 px | `Pause` / `Reset`; ขอบ `#474747` |
| Card corner radius | ~24–28 px | ปรับตาม breakpoint จริง |
| Button corner radius | ~16–18 px | |

> ค่า px เหล่านี้เป็นสัดส่วนบนภาพ 752 px — ตอน implement ควรแปลงเป็น logical pixels ตาม layout responsive และตรวจบนมือถือจริง (ยังไม่ได้ทดสอบ)

---

## 3. องค์ประกอบหน้าจอ Brew (ตาม Reference เดิม — ถูกแทนที่ด้วย v3 แล้ว)

> ⛔ โครงสร้างหน้าจอ Brew ปัจจุบันเป็นไปตาม `docs/ui_v3/DROPA_UI_V3_SPEC.md`: โคมไฟ + ลำแสง, เกจอาร์กเส้นเดียว, ตัวเลขน้ำหนัก/เวลา, อัตราส่วน/flow, Dripper + Server + ตาชั่ง, และปุ่ม `Pause` / `Reset` / `พื้นดำ` — หัวข้อนี้เก็บไว้เป็นประวัติเท่านั้น

ลำดับจากบนลงล่าง (Reference เดิม):

1. **Device Visual Panel**
   - การ์ดพื้น `#252525` มุมโค้งมน ใส่ภาพ Dripper + Coffee Server (หรือภาพอุปกรณ์แยกตามที่ผู้ใช้ให้มา)
   - ภาพตัวอย่างใน Reference แสดง: Dripper วางบน Server แก้ว, มีขีดระดับ 100/200/300, เส้นเป้าหมายสีเขียวแบบ dashed ที่ระดับ 250 g, badge สีเขียว `250 g` ด้านขวา, และจุด pulse สีเขียวใต้ฐาน
   - ต้องซิงก์กับ Live Weight / Target / Flow / Timer / Status ใน Phase 5 โดยใช้ข้อมูลจริง (ห้าม animation หลอกใน Real Mode)
2. **Metric Cards (2 คอลัมน์)**
   - ซ้าย: label `Extracted` + ค่า `86.0 g` (น้ำหนักที่สกัดได้จริง)
   - ขวา: label `Time` + ค่า `00:24` (รูปแบบ mm:ss)
   - ตัวเลขสี `#EFEFEF`, label สี `#9C9C9C`
3. **Parameter Rows**
   - `Flow` + slider + ค่าขวา `3.5 g/s`
   - `Target` + slider + ค่าขวา `250 g`
   - (ใน Reference เป็นแถว readout/slider; การลากปรับค่าได้จริงหรือเป็น display-only ต้องตัดสินตอนออกแบบพฤติกรรมใน Phase 4/5 — ยังไม่ระบุ)
4. **Action Row**
   - ปุ่มซ้าย: icon pause + `Pause`
   - ปุ่มขวา: icon reset/refresh + `Reset`
   - ปุ่มพื้น `#191919`, ขอบ `#474747`, ข้อความ `#EFEFEF`

> ใน Reference ไม่มี AppBar / Bottom Navigation (เป็นเฉพาะเนื้อหา Brew) — โครง Navigation หลัก (HOME, BREW, RECIPES, ANALYTICS, HISTORY, SETTINGS) จะออกแบบใน Phase 8 ตามแผน

---

## 4. สถานะที่ต้องรองรับ (ยังไม่มีภาพสำหรับสถานะเหล่านี้)

Reference เดิมแสดงเพียงสถานะเดียว — ภาพเป้าหมาย v3 (`docs/ui_v3/dropa_brew_ui_v3.png`) แสดงสถานะ paused ที่ 131.4 g / target 250 g / เวลา 00:00 / อัตราส่วน 1:8.2 / flow 0.0; สถานะอื่นยังไม่มีภาพเป้าหมายเฉพาะ (ดู v3):

- `IDLE` / `READY` — พร้อมชง / รอตาชั่งเชื่อมต่อ
- `BREWING` — กำลังชง (ใกล้เคียงภาพเป้าหมาย v3)
- `PAUSED` — หยุดชั่วคราว
- `COMPLETED` — ชงเสร็จ (ถึง Target)
- `Scale Disconnected` — ตาชั่งหลุด
- `Demo Mode` — ต้องมีป้าย/สไตล์แยกจาก Real Scale Mode อย่างชัดเจน

---

## 5. อุปกรณ์ภาพและ Blocker B4 (อัปเดต 2026-12-23: ถูกยกเลิกแล้ว)

- ⛔ **B4 ถูกยกเลิกโดยเจ้าของโปรเจกต์ (2026-12-23):** ไม่ต้องรอ PNG อุปกรณ์แยก Dripper / Coffee Server อีกต่อไป; กฎ "ห้ามสร้างภาพอุปกรณ์ทดแทน/ดัดแปลงรูปทรง" และ "Reference ใช้เพื่อ layout เท่านั้น" ถูกยกเลิก — ดู `docs/ui_v3/DROPA_UI_V3_SPEC.md`
- รายการด้านล่างเป็นข้อความเดิมก่อนการเปลี่ยนกฎ เก็บไว้เป็นประวัติ:
  - ~~ยังไม่มี PNG อุปกรณ์แยกสำหรับ Dripper และ Coffee Server — ผู้ใช้ยืนยันว่าจะวางใน workspace เอง~~
  - ~~เมื่อได้ไฟล์แล้วจะตรวจขนาด/ความละเอียด พื้นหลัง และบันทึก SHA-256, วางใน `assets/`, อัปเดต Design Spec, เริ่ม implement Phase 1~~
- **font asset:** ยังไม่มีไฟล์ฟอนต์เฉพาะ — v3 ระบุ `"Noto Sans Thai", system-ui, sans-serif` ใน HTML; ในแอปใช้ฟอนต์ระบบไปก่อนจนกว่าผู้ใช้จะให้ไฟล์ฟอนต์ (พร้อมสิทธิ์การใช้งาน)

---

## 6. ไฟล์ที่เกี่ยวข้อง

| ไฟล์ | เนื้อหา |
| --- | --- |
| `docs/ui_v3/DROPA_UI_V3_SPEC.md` | **สเปค UI ปัจจุบัน (v3) — มีผลเหนือเอกสารนี้** |
| `docs/ui_v3/dropa_brew_ui_v3.html` | ผืนวาดอ้างอิง v3 (รูปทรง/พิกัด/สี, viewBox 360×450) |
| `docs/ui_v3/dropa_brew_ui_v3.png` | ภาพเป้าหมาย v3 — สร้างใหม่จาก HTML (`?w=131.4`, กว้าง 430, สูง 592) เพราะไฟล์ PNG ต้นฉบับไม่ได้แนบมาเป็นไฟล์บนดิสก์ (ดู `PROJECT_AUDIT.md` §16) |
| `assets/reference/dropa-drip-reference.png` | Reference เดิม (สำเนาจาก `png/coffee_dripper_server_v4.png`) — เก็บเป็นประวัติ |
| `png/coffee_dripper_server_v4.png` | ไฟล์ต้นฉบับที่ผู้ใช้วาง (ไม่ถูกแก้ไข) |
| `PROJECT_AUDIT.md` | Audit Phase 0 + บันทึกสถานะ B3/B4 และการเปลี่ยนกฎ UI v3 (§16) |
| `docs/BLUETOOTH_PROTOCOL.md` | ผล Phase 2 (BLE protocol analysis — static เท่านั้น; ไม่ถูกแก้ไขโดยงาน UI) |
