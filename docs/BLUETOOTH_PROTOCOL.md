# DROPA — BLE Protocol Analysis (Phase 2)

- **วันที่วิเคราะห์:** 2026-12-22
- **แหล่งข้อมูล:** `Nutridays_1.3.0_APKPure.apk` (vendor APK, SHA-256 `44C83D53047A1917DF1BB659CBBF74EA4D57D71C6C96A8DB129C886376913D09` — ไม่ได้แก้ไข/ย้ายไฟล์)
- **Package:** `com.icomon.nutridays` v1.3.0 (55), BLE SDK: `cn.icomon.icdevicemanager.*` + `cn.icomon.icbleprotocol.*` + native `libICBleProtocol.so` (arm64-v8a / armeabi-v7a)
- **สถานะ:** วิเคราะห์จาก static analysis เท่านั้น — **ยังไม่มีการทดสอบกับตาชั่งจริงหรือมือถือจริง** (ไม่มีอุปกรณ์เชื่อมต่อขณะวิเคราะห์)

## ระดับความเชื่อมั่นของข้อมูล

| ป้าย | ความหมาย |
| --- | --- |
| **Confirmed** | อ่านได้ตรง ๆ จาก Java (JADX) หรือ disassembly ของ `libICBleProtocol.so` แล้ว |
| **Inferred** | สรุปต่อจากข้อมูล Confirmed หลายชิ้น logically แต่ยังไม่ได้ยืนยันกับอุปกรณ์จริง |
| **Unknown** | ยังไม่ทราบ/วิเคราะห์ไม่ครบ — ห้ามนำไปเดาใช้งานจริงจนกว่าจะทดสอบกับตาชั่ง |

> **คำเตือน:** UUID ทั้งหมดเป็น **Confirmed** จากโค้ดแอปผู้ผลิต แต่ **เฟรมตัวอย่างทุกเฟรมในเอกสารนี้เป็นเพียงตัวอย่างที่คำนวณจาก disassembly (derived) ยังไม่เคยส่งหรือรับจากตาชั่งจริง** ต้องยืนยันใน Phase 3 ด้วย HCI snoop log / การทดสอบจริงก่อนใช้งานจริง

---

## 1. สรุปสั้นสำหรับนักพัฒนา (TL;DR)

- อุปกรณ์เป้าหมายคือ Kitchen Scale ของ Icomon (`ICDeviceTypeKitchenScale`) — APK มี worker สำรองสำหรับ Kitchen Scale **2 เส้นทาง**
- **ต้องตรวจก่อนว่าเป็นเส้นทางไหน (ดู §2 และ §8):**
  - `ICKitchenScaleGeneralWorker` → protocol **111/113** (ถูกเลือกเมื่อ `scanInfo.subType == 2`; ตาม parser ที่ trace ได้ เกิดกับ manufacturer data category 4 + low nibble 0 → protocol 111)
  - `ICKitchenScaleWorker` → protocol **110** (subType อื่น ๆ เช่น legacy category 0 + nibble 4 หรือ category 4 + nibble ≠ 0)
  - ยังไม่ทราบว่าตาชั่งของผู้ใช้เป็นเส้นทางใด — ต้อง scan/GATT dump ใน Phase 3
- รายละเอียดหลักของเอกสารนี้คือ **protocol 110 (`ICKitchenScaleWorker`)**:
  - Service `0000FFB0-0000-1000-8000-00805F9B34FB`
  - Write (Without Response) `0000FFB1-0000-1000-8000-00805F9B34FB`
  - Notify `0000FFB2-0000-1000-8000-00805F9B34FB`
  - หลัง discover characteristics: แอปส่ง `updateUnit` ก่อน แล้วเปิด notify FFB2 แล้วจึงถือว่า Connected
- Frame 8 ไบต์: `AC <device_type=04> <payload 5 ไบต์> <checksum>`, `checksum = (b2+b3+b4+b5+b6) & 0xFF`
- ค่าที่ตาชั่งส่งกลับมา (หลัง decode): `package_type` **202** = น้ำหนักนิ่ง (stable), **206** = น้ำหนักยังไม่นิ่ง (unstable), **204** = ตอบกลับค่า unit
- **ยังไม่ยืนยันกับตาชั่งจริง** — ทุกอย่างในเอกสารนี้ต้องตรวจสอบซ้ำใน Phase 3

---

## 2. การค้นหาและจำแนกอุปกรณ์จาก Scan Advertisement

**Confirmed** (`ICDeviceManager` lines ~928–1075, `ICWorkerManager` lines ~358–366, `ICKitchenScaleGeneralWorker.initWorker`):

- แอปอ่าน Manufacturer Specific Data (`manfactureData`) จาก advertisement
- ไบต์แรก (`b0`) ต้องเป็น `0xAC` (172) หรือ `0xCA` (202) จึงจะเข้าสู่การจำแนกอุปกรณ์ Icomon
- ไบต์ที่สอง (`b1`):
  - **category** = `(b1 & 0x70) >> 4` (bits 4–6); ค่า `4` = `ICDeviceTypeKitchenScale`
  - **deviceSubType** = `b1 & 0x0F` (low nibble) → เก็บใน `scanInfo.deviceSubType`
- **รูปแบบใหม่ (category ≠ 0):**
  - category `4` → `type = ICDeviceTypeKitchenScale`
  - ถ้า `deviceSubType == 0` → ตั้ง `scanInfo.subType = 2`; ถ้า `deviceSubType != 0` → ไม่มีการกำหนด `scanInfo.subType` ใน branch นี้ (คงค่า default `0`)
- **รูปแบบเก่า (category == 0):**
  - ตั้ง `scanInfo.subType = 0` ก่อน; ถ้า low nibble == `4` → `type = ICDeviceTypeKitchenScale` (deviceSubType ในเส้นทางนี้ไม่ถูกกำหนดจาก low nibble → default `0`)
- **การเลือก Worker (`ICWorkerManager.getNormalWorkerNameByScanModel`):** ดู `scanInfo.subType` (ไม่ใช่ `deviceSubType` โดยตรง)
  - `type == ICDeviceTypeKitchenScale` และ `scanInfo.subType == 2` → `ICKitchenScaleGeneralWorker`
    - ภายใน `initWorker()`: `_deviceType = 64 | deviceSubType` (เฉพาะเมื่อ `deviceSubType > 0`); ใช้ protocol **113** (`KitchenScaleGeneralV2`) ถ้า `deviceSubType >= 2` ไม่งั้นใช้ **111** (`KitchenScaleGeneral`)
  - `type == ICDeviceTypeKitchenScale` และ `scanInfo.subType != 2` → `ICKitchenScaleWorker` (protocol **110**, `_deviceType = 4`)
- **แผนผังที่ได้จาก parser ที่ trace (Confirmed จากโค้ด; ยังไม่ทดสอบกับ advertisement จริง):**

| manufacturer data `b1` | `deviceSubType` | `scanInfo.subType` | Worker | Protocol |
| --- | --- | --- | --- | --- |
| category 4, low nibble 0 | 0 | 2 | `ICKitchenScaleGeneralWorker` | **111** (`_deviceType = 64`) |
| category 4, low nibble ≠ 0 | nibble | 0 (default) | `ICKitchenScaleWorker` | **110** (`_deviceType = 4`) |
| category 0, low nibble 4 (legacy) | 0 (default) | 0 | `ICKitchenScaleWorker` | **110** (`_deviceType = 4`) |

- **Unknown:** branch ของ `ICKitchenScaleGeneralWorker` ที่จะใช้ protocol 113 ต้องมี `scanInfo.subType == 2` **และ** `deviceSubType >= 2`; จาก parser ข้างต้น `subType = 2` ถูกตั้งเฉพาะเมื่อ `deviceSubType == 0` จึงยังไม่พบเส้นทางที่ทำให้ได้ condition นี้ — อาจมีเส้นทางอื่นนอกเหนือจากที่ trace หรือเป็นโค้ดที่ไม่ได้ใช้ในเส้นทาง scan นี้
- **ผลต่อ DROPA:** ต้องเก็บ manufacturer data, category, `deviceSubType` และ `subType` ไว้ใน scan result เพื่อ log ว่าได้อุปกรณ์ประเภทไหน แล้วจึงเลือก implementation ให้ตรง (110 vs 111/113) — **ห้าม assume ว่าเป็น 110** จนกว่าจะตรวจ advertisement/GATT ของตาชั่งจริงใน Phase 3

---

## 3. GATT Profile — protocol 110 (`ICKitchenScaleWorker`)

**Confirmed** (`ICKitchenScaleWorker.java`):

| บทบาท | UUID | หมายเหตุ |
| --- | --- | --- |
| Service | `0000FFB0-0000-1000-8000-00805F9B34FB` | worker เรียก `discoverCharacteristics(SERVICE_UUID)` |
| Write | `0000FFB1-0000-1000-8000-00805F9B34FB` | `WriteWithoutResponse` ทุกคำสั่ง |
| Notify | `0000FFB2-0000-1000-8000-00805F9B34FB` | เปิดด้วย `setNotify(true, ...)` |

- Worker นี้ไม่มีการเรียก `readData` หรืออ่าน characteristic ใด ๆ (รวมถึงไม่มีการอ่าน battery/device info) — **Confirmed**; แต่ไม่ได้ยืนยันว่าตัวตาชั่งไม่มี service เหล่านั้น (ถ้ามี ต้องค้นจาก GATT จริงใน Phase 3)
- `onUploadData` ตรวจว่าข้อมูลมาจาก `SERVICE_UUID` (FFB0) แล้วส่ง raw bytes เข้า `_protocolHandler.addData(bArr)`

### 3.1 ลำดับการเชื่อมต่อ (Confirmed จากโค้ด; ลำดับเวลาใน air เป็น Inferred)

1. `initWorker()`: `_deviceType = 4`, สร้าง `ICBleProtocol.create(ICBleProtocolVerKitchenScale)` (enum value **110**), เรียก `connect()`
2. Connected → `discoverServices()`
3. Services discovered → `discoverCharacteristics("0000FFB0-...")`
4. Characteristics discovered → `updateUnit(userInfo.kitchenUnit)` → `setNotify(true, SERVICE_UUID, FFB2)` → `postWorkerEvent(Connected)`
5. คำสั่ง `updateUnit` เขียนเป็น frame ประเภท encode type 3 ไปที่ FFB1 (write without response)

ค่า `kitchenUnit`: **Confirmed** (`ICUserInfo.java` line ~50) ว่า default คือ `ICKitchenScaleUnitG` (0); enum `ICKitchenScaleUnit` มีค่าดังนี้:

| enum | value |
| --- | --- |
| `ICKitchenScaleUnitG` | 0 |
| `ICKitchenScaleUnitMl` | 1 |
| `ICKitchenScaleUnitLb` | 2 |
| `ICKitchenScaleUnitOz` | 3 |
| `ICKitchenScaleUnitMg` | 4 |
| `ICKitchenScaleUnitMlMilk` | 5 |
| `ICKitchenScaleUnitFlOzWater` | 6 |
| `ICKitchenScaleUnitFlOzMilk` | 7 |

---

## 4. Frame Format และ Checksum — protocol 110

### 4.1 ขาออก (แอป → ตาชั่ง) — **Confirmed** จาก `splitData` + encode functions

ฟังก์ชัน `ICBleKitchenScaleProtocol::splitData(payload, len)`:

1. สร้าง `MStreamBuffer` ขนาด 300 แล้ว `Write(payload, len)` (payload ที่ encode สร้างไว้ 7 ไบต์)
2. คำนวณ `checksum = (payload[2] + payload[3] + payload[4] + payload[5] + payload[6]) & 0xFF`
3. `WriteByte(checksum)` → ได้ 8 ไบต์
4. `Rewind()` แล้ว `GetBuffer(true)` → คืน `vector<byte[]>` ที่มี 1 เฟรม

ดังนั้นเฟรมขาออกมีรูปแบบคงที่ (byte index 0–7):

```text
offset :  0     1      2      3      4      5      6      7
byte   : AC  device  <---- payload 5 ไบต์ (b2..b6) ---->  chk
chk    = (b2 + b3 + b4 + b5 + b6) & 0xFF
```

- `device_type` = 4 สำหรับ `ICKitchenScaleWorker` (Confirmed)
- `MStreamBuffer::WriteInt` / `WriteShort` ทำงานแบบ **big-endian บน wire** (Confirmed จาก disassembly: flag endian = 0 → เรียก `ConvertIntEndian`/`ConvertShortEndian` ก่อนเก็บ; `ReadShort`/`ReadInt`/`ReadThreeByte` ก็เรียก converter กลับด้าน → อ่านค่าเป็น big-endian)

### 4.2 ขาเข้า (ตาชั่ง → แอป) — **Confirmed** จาก `ICBleKitchenScaleProtocol::getProtocolData` (0x104bbc)

สำหรับ single frame 8 ไบต์ `b0..b7`:

- `b0` ถูก skip (ไม่ได้ตรวจค่าในเส้นทางนี้ — **Unknown** ว่าตาชั่งส่ง `0xAC` หรือค่าอื่น)
- อ่าน `b1`, `b2..b5` (4 ไบต์), `b6`, `b7`
- ตรวจ `(b2 + b3 + b4 + b5 + b6) & 0xFF == b7`
  - ตรง → `code = 1` (`ICBlePacketStatusPerfect`)
  - ไม่ตรง → `code = 3` (`ICBlePacketStatusVerifyError`, แอป clear buffer ทิ้ง)
- ถ้า `b2 == 0xFF` → เข้าเส้นทาง **multi-frame/continuation** (มีอยู่จริงใน asm แต่ยัง reverse ไม่ครบ → **Unknown**: รูปแบบเฟรมต่อเนื่อง, จำนวนเฟรมสูงสุด, การประกอบร่าง)
- เมื่อ checksum ผ่าน ฟังก์ชันจะเขียน **normalized record 8 ไบต์** ลง output buffer (`bArr2` ใน Java) ให้ native `decode()` ใช้ต่อ:
  `[ b6, b1, 0x00, 0x04, b2, b3, b4, b5 ]`
- Java ได้ `ICBleProtocolPacketData.data` ขนาด 8 ไบต์นี้ (จาก `get("size")`) แล้วส่งเข้า `decodeData(data, 0)` → ได้ list ของ map ที่มี key `package_type`

### 4.3 การประกอบ normalized record → decoder — **Inferred (หลักฐานหนักแน่นจาก asm)**

จาก `ICBleProtocolFactory::decode` (0x93c10… ช่วง 0x97a58–0x97af8):

- อ่านจาก normalized record: `A = ReadByte()` (= `b6`), `B = ReadByte()` (= `b1`), `len = ReadShort()` (= 4), แล้วอ่าน `len` ไบต์ถัดไป (`b2..b5`)
- สร้าง buffer `[B, b2, b3, b4, b5]` (5 ไบต์) และเรียก decoder ด้วย `(buffer, 5, map, A)` โดย `A = b6` ถูกส่งเป็น argument ที่ 4
- `init()` ของ `ICBleKitchenScaleProtocol` ผูก decoder กับ package_type ดังนี้ (**Confirmed** จาก asm + GOT pointers):

| package_type | decoder ที่ผูกไว้ |
| --- | --- |
| 202 (`0xCA`) | `decodeMeasureData` (0x103520) |
| 206 (`0xCE`) | `decodeMeasureData` (0x103520) — ตัวเดียวกัน |
| 204 (`0xCC`) | `decodeCommandData` (0x103f5c) |

- **Inferred:** `b6` คือ byte ที่ระบุ package type (เช่น เฟรมตอบกลับ unit จะลงท้ายด้วย `CC` = 204) และ argument `A` ถูกใช้เป็น package_type/selector ภายใน decoder — แต่ branch ที่เลือก 204/206 ใน `decode()` ยังไม่ถูก trace ครบทุก пути (พบ immediate `0xCA` ชัดเจน, ส่วน `0xCC/0xCE` ไม่พบเป็น immediate ตรง ๆ) → **Unknown** ส่วนการเลือก branch
- **หลักฐานสนับสนุน:** `decodeCommandData` อ่าน byte แรกทิ้ง (= `b1`), อ่าน `ReadShort` ต่อ (= `b2,b3`) แล้วเทียบกับ `0xFE06`; ถ้าตรง อ่าน byte ถัดไป (= `b4`) เป็น `unit` — สอดคล้องกับเฟรมตอบกลับรูป `AC 04 FE 06 <unit> 00 CC <chk>` ซึ่งมีบิตตรงกับคำสั่ง `updateUnit` ขาออก

---

## 5. คำสั่งจากแอป → ตาชั่ง (encode types, protocol 110)

**Confirmed** จาก `ICKitchenScaleWorker.java` + asm ของ `encodeCommandData` (0x1041f4), `encodeShellingData` (0x10441c), `encodeUnitData` (0x104578), `encodePowerOffData` (0x10475c), `encodeSetWeightData` (0x1048b4):

| encode type | Java method / setting event | คีย์ที่ส่งเข้า native | payload (b2..b6) | เฟรมเต็ม (ตัวอย่าง device_type=04) |
| --- | --- | --- | --- | --- |
| 1 | `setCommand(value, type)` / `ICSettingPublishCodeSetKitchenScaleCMD` | `device_type`, `value` (u32, toUInt), `type` (u32, toUInt) | `<value 4 ไบต์ BE> <type 1 ไบต์>` | ดูตัวอย่าง §5.1 |
| 2 | `setShelling()` (tare) / `ICSettingPublishCodeSetKitchenScaleTareWeight` | `device_type` | `FE 14 01 00 CC` | `AC 04 FE 14 01 00 CC DF` |
| 3 | `updateUnit(unit)` / `ICSettingPublishCodeSetKitchenScaleUnit` (เรียกอัตโนมัติตอนเชื่อมต่อ) | `device_type`, `unit` (u8) | `FE 06 <unit> 00 CC` | `AC 04 FE 06 <unit> 00 CC <chk>` |
| 4 | `powerOff()` / `ICSettingPublishCodeSetKitchenScalePowerOff` | `device_type` | `FE 00 00 00 B0` | `AC 04 FE 00 00 00 B0 AE` |
| 5 | `setWeight(Integer)` / `ICSettingPublishCodeSetKitchenScaleWeight` | `device_type`, `weight` (signed int, toInt) | `<w_lo> <w_hi> 00 <sign> CA` (b2..b6; ดูรายละเอียดใน §5.1) | ดูตัวอย่าง §5.1 |

หมายเหตุ: ทุกคำสั่งเขียนไปที่ `FFB1` แบบ `WriteWithoutResponse`; `encodeData(...)` คืน `List<byte[]>` และ worker ใช้ `.get(0)` เท่านั้น (protocol 110 ส่งครั้งละ 1 เฟรม) — กรณี `setCommand` worker วนส่งทีละ `ICKitchenScaleNutritionFact` ในลิสต์

### 5.1 ตัวอย่างเฟรมขาออก (คำนวณจาก asm — **ยังไม่ทดสอบกับตาชั่งจริง**)

| การทำงาน | เฟรม (hex) |
| --- | --- |
| updateUnit, unit = G (0) | `AC 04 FE 06 00 00 CC D0` |
| updateUnit, unit = Ml (1) | `AC 04 FE 06 01 00 CC D1` |
| updateUnit, unit = Lb (2) | `AC 04 FE 06 02 00 CC D2` |
| updateUnit, unit = Oz (3) | `AC 04 FE 06 03 00 CC D3` |
| updateUnit, unit = Mg (4) | `AC 04 FE 06 04 00 CC D4` |
| updateUnit, unit = MlMilk (5) | `AC 04 FE 06 05 00 CC D5` |
| updateUnit, unit = FlOzWater (6) | `AC 04 FE 06 06 00 CC D6` |
| updateUnit, unit = FlOzMilk (7) | `AC 04 FE 06 07 00 CC D7` |
| tare (`setShelling`) | `AC 04 FE 14 01 00 CC DF` |
| power off | `AC 04 FE 00 00 00 B0 AE` |
| setCommand: แคลอรี่ 250 (type 177 = `0xB1`) | `AC 04 00 00 00 FA B1 AB` |
| setCommand: น้ำตาล 30 (type 224 = `0xE0`) | `AC 04 00 00 00 1E E0 FE` |
| setWeight +500 | `AC 04 F4 01 00 00 CA BF` |
| setWeight −500 | `AC 04 0C FE 00 01 CA D5` |

**`setCommand` type mapping (Confirmed จาก `ICKitchenScaleWorker.setCommand`):**

- ถ้า enum เป็น `ICKitchenScaleNutritionFactTypeSugar` (ตัวสุดท้าย) → `type = 224` (`0xE0`) **เท่านั้น**
- กรณีอื่นทั้งหมด (รวม `TotalSugar`) → `type = 177 + enum.ordinal()`
  - Calorie 0→177, TotalCalorie 1→178, TotalFat 2→179, TotalProtein 3→180, TotalCarbohydrates 4→181, TotalFiber 5→182, TotalCholesterd 6→183, TotalSodium 7→184, **TotalSugar 8→185**, Fat 9→186, Protein 10→187, Carbohydrates 11→188, Fiber 12→189, Cholesterd 13→190, Sodium 14→191, **Sugar 15→224** (`0xE0`, special case)
- **Unknown:** ความหมายเชิงกายภาพของ `value` (เช่น แคลอรี่ต่อ 100 g?) และตาชั่งต้องอยู่ในโหมดใดจึงจะรับคำสั่งนี้ — ต้องทดสอบจริง

**`setWeight` (encode 5) — โครงสร้าง Confirmed จาก asm; ความหมายเชิงข้อมูล Unknown:** ฟังก์ชัน `encodeSetWeightData` (0x1048b4) ประกอบ 7 ไบต์เป็น `AC <dt>` + `(weight & 0xFF)` + `((weight >> 8) & 0xFF)` + `00` + `(weight < 0 ? 01 : 00)` + `CA` แล้วจึงผ่าน `splitData` เพิ่ม checksum:
- `w_lo`/`w_hi` เป็น **low 16 bits ของ signed int แบบ two's complement** (ไม่ใช่ sign-magnitude): `-500` = `0xFFFFFE0C` → `0C FE`; `sign` byte แยกเป็น `01` เมื่อ `weight < 0` (Confirmed จาก asm ที่ `tbz w21,#0x1f` แล้ว `sturb #1`)
- ลำดับ `w_lo, w_hi` เป็น **little-endian** ต่างจาก `WriteInt`/`WriteShort` ของ `MStreamBuffer` ที่เป็น big-endian (Confirmed จาก asm ที่ `sturb` แยกไบต์)
- **Unknown:** ความหมายของ `00`, `CA`, `sign` flag และหน่วยของ `weight` (สมมติเป็นกรัม) — ต้องทดสอบกับตาชั่งจริง; แอปผู้ผลิตเรียก `setWeight` ผ่าน setting code `ICSettingPublishCodeSetKitchenScaleWeight` เท่านั้น

---

## 6. การรับข้อมูลจากตาชั่ง (notification FFB2) — protocol 110

### 6.1 เส้นทางข้อมูล (Confirmed)

```text
FFB2 notification (byte[])
  → ICKitchenScaleWorker.onUploadData(...)
  → _protocolHandler.addData(bytes)         [native getProtocolData: ตรวจ checksum/ประกอบ normalized record]
      code 1 Perfect   → data = 8-byte normalized record
      code 2 Imperfect → data = null (รอเฟรมต่อ)
      code 3 VerifyError / code 0 Error → ทิ้ง buffer
  → handlePacketData: เฉพาะ Perfect → _protocolHandler.decodeData(data, 0)
  → map ที่มี "package_type"
```

### 6.2 `package_type` และคีย์ที่ได้จาก decoder (Confirmed จาก Java + asm)

| package_type | ความหมาย | decoder | คีย์ใน map |
| --- | --- | --- | --- |
| 202 | น้ำหนัก **stable** (นิ่ง) | `decodeMeasureData` | `type`, `unit` (เมื่อ type==1), `precision`, `weight`, `weight_lb`, `weight_lb_oz`, `weight_fl_oz`, `weight_ml`, `package_type` |
| 206 | น้ำหนัก **unstable** (ยังไม่นิ่ง) | `decodeMeasureData` (ตัวเดียวกัน) | เหมือน 202 |
| 204 | ตอบกลับ/ยืนยัน unit | `decodeCommandData` | `unit` (และ `package_type`) |

### 6.3 `decodeMeasureData` (0x103520) — **Confirmed** จาก asm (รายละเอียดทางคณิตศาสตร์)

อินพุต: buffer 5 ไบต์ `[b1, b2, b3, b4, b5]` ตาม §4.3 (ตำแหน่งในเฟรมจริงยังเป็น Inferred)

> **Inferred (สำคัญ):** ไบต์แรกของ buffer คือ `B = b1` ซึ่งเป็น device_type ตาม §4.3 — worker protocol 110 ตั้ง `_deviceType = 4` ดังนั้นถ้าเฟรมขาเข้ามี `b1 = 0x04` จะเข้า branch 16-bit เสมอ; branch 24-bit จะเกิดเมื่อ `b1 != 0x04` (ยังไม่รู้ว่าตาชั่งจริงส่ง `b1` อะไร/มีเฟรมแบบนั้นหรือไม่) — ต้องยืนยันด้วย raw notification

1. อ่าน `first = ReadByte()` (= `b1`)
2. **ถ้า `first == 0x04`** (branch แบบ 16-bit):
   - `v = ReadShort()` (u16, big-endian)
   - `q = (v * 0xCCCD) >> 19` (= floor(v / 10))
   - `rem = (v - q*10) & 0xFFFF`; `weight_int = (rem > 4) ? q+1 : q` (ปัดเศษทศนิยม .5 ลง)
   - `Skip(1)` อ่าน `flag = ReadByte()`; ถ้า `flag == 0x07` → `weight = -weight_int` else `+weight_int`
   - ใส่ `"type" = 0` (integer)
   - `precision` ที่ใช้แปลงต่อ = 1 (เพราะ `precision` ใน branch นี้เป็น 0 แล้วถูก `max(precision,1)`)
   - **Unknown:** ความหมายของ `flag` (ทำไมค่า 7 = ลบ) และ branch นี้ใช้กับหน่วยใด
3. **ถ้า `first != 0x04`** (branch แบบ 24-bit):
   - อ่าน 3 ไบต์ `x0,x1,x2` → magnitude = `(x0 << 16) | (x1 << 8) | x2` (big-endian 24-bit; **หมายเหตุ:** asm ใช้ `ldrsb` sign-extend แต่ละไบต์ก่อน OR ซึ่งเป็นรายละเอียด compiler/implementation ที่ต้องยืนยันกับค่าจริงที่มีบิตสูงตั้ง)
   - อ่าน `ctrl = ReadByte()`:
     - `sign = ctrl & 1` (1 = ค่าลบ)
     - `p = (ctrl >> 1) & 7` (จำนวนตำแหน่งทศนิยม)
     - `unit = (ctrl >> 4) & 7` (รหัสหน่วยตามตาราง §3.1)
   - `weight = magnitude / 10^p` (float, ถ้า sign=1 → ติดลบ)
   - ใส่ `"type" = 1`, `"unit" = unit`
   - `precision = max(p, 1)` (ถ้า p=0 → 1)
   - คำนวณหน่วยเสริมจากน้ำหนัก (กรัม) — **Confirmed** จาก asm ของ `ICCommon::g2lboz` (0x9b7b0) และ `ICCommon::ml2floz` (0x9bb80):
     - `weight_lb`, `weight_lb_oz` ← `ICCommon::g2lboz(weight, &lb, &oz, precision)` — `totalOz = weight * 0.03527396`; `lb = trunc(totalOz / 16)` (จำนวนปอนด์เต็ม); `remOz = totalOz - lb * 16`; `lb_oz = round(remOz, p)` โดยปัดขึ้นเมื่อเศษหลังคูณ `10^p` ≥ `0.49990001320838928`
     - `weight_fl_oz` ← `ICCommon::ml2floz(weight, precision)` = `round(weight * 0.03519890084862709, p)` ด้วยเกณฑ์ปัดเศษเดียวกัน (โค้ดส่งค่า `weight` เข้าไปเป็นพารามิเตอร์ ml — การตีความว่า 1 g = 1 ml เป็น **Inferred**)
     - `weight_ml` = `weight` (asm โหลดค่า float ตัวเดียวกับ `"weight"` แล้วใส่คีย์ `"weight_ml"` — **Confirmed**; ไม่มีการคูณแปลงหน่วย)
   - ใส่ `"weight"` (float), `"precision"`, `"weight_lb"`, `"weight_lb_oz"`, `"weight_fl_oz"`, `"weight_ml"`
   - **Unknown:** ความสัมพันธ์ระหว่างรหัส `unit` ใน branch นี้กับ `type` และพฤติกรรมเมื่อน้ำหนักเป็นค่าลบ/ค่าเกินช่วง
   - **ตัวอย่างที่คำนวณจากสูตร (Inferred — ยังไม่ทดสอบกับตาชั่งจริง; p = 1):** 5 g → `weight_lb=0`, `weight_lb_oz=0.2`, `weight_fl_oz≈0.2`; 100 g → `0`, `3.5`, `≈3.5`; 250 g → `0`, `8.8`, `≈8.8`; 251 g → `0`, `8.9`, `≈8.8`; 1000 g → `2`, `3.3`, `≈35.2` (ค่าที่เก็บจริงเป็น float32 ตาม asm)

### 6.4 `decodeCommandData` (0x103f5c) — **Confirmed** จาก asm

- อ่าน byte แรกทิ้ง (`Skip(1)` = `b1`), อ่าน `ReadShort()` (`b2,b3` big-endian)
- ถ้า `== 0xFE06` → อ่าน byte ถัดไป (`b4`) เป็น `unit` แล้วใส่ `"unit"` ใน map (ไม่พบ opcode อื่นในเส้นทางนี้ → **Unknown** ว่า firmware อื่นมีคำตอบกลับแบบอื่นหรือไม่)
- Java worker ตรวจ `unit != null` และ `unit <= ICKitchenScaleUnitOz.getValue()` (**= 3**, คือ G/Ml/Lb/Oz เท่านั้น) แล้วส่ง event `ICWUploadEventTypeUploadData` ด้วยค่า `unit`; ค่า `4–7` (Mg/MlMilk/FlOzWater/FlOzMilk) แม้อยู่ใน enum และส่งออกได้ผ่าน encode 3 แต่ **worker จะไม่ส่ง event ต่อให้แอป** (Confirmed จาก `ICKitchenScaleWorker.handlePacketData`)

### 6.5 โมเดลข้อมูล `ICKitchenScaleData` (Confirmed จาก `ICKitchenScaleData.java` + worker)

| field | ชนิด | แหล่งที่มา |
| --- | --- | --- |
| `isStabilized` | bool | `package_type == 202` |
| `value_g` | double | `weight` (grams) |
| `value_lb` | int | `weight_lb` |
| `value_lb_oz` | double | `weight_lb_oz` |
| `value_ml` | double | `weight_ml` |
| `value_fl_oz` | double | `weight_fl_oz` |
| `precision` | int | `precision` |
| `unit` | `ICKitchenScaleUnit` | ถ้า `type == 1` ใช้ `unit` จาก packet; ไม่งั้นใช้ `userInfo.kitchenUnit` |
| `unitType` | int | คงที่ `2` |
| `time` | int | `System.currentTimeMillis() / 1000` (วินาที) |

เงื่อนไขการส่ง event ขึ้นไปยังชั้นแอป (Confirmed):

- `z2` (changed) = (`isStabilized` เปลี่ยน) **หรือ** `|new weight − old weight| > 0.001`
- `z3` = (unit ในข้อมูลก่อนหน้า != `userInfo.kitchenUnit`) ? true : `z2`
- อัปเดต `_weightData` ทุกครั้ง แต่จะ `postWorkerEvent(UploadData, clone)` เฉพาะเมื่อ `z3 == true`
- **ผลต่อ DROPA:** ฝั่งแอปควรคำนวณ flow rate จาก `value_g` และเวลาระหว่างแพ็กเก็ตเอง; ควรกรองค่า jump/ซ้ำ ที่ชั้น engine (Phase 4) เพราะ worker ต้นทางไม่ได้กรอง-noise ให้

---

## 7. ข้อควรระวัง / Unknown ที่ต้องยืนยันกับตาชั่งจริง

1. **ยังไม่เคยทดสอบกับอุปกรณ์จริง** — เฟรมขาออกทั้งหมดเป็น derived จาก asm; เฟรมขาเข้า (น้ำหนัก/unit) ยังไม่มี capture จริงแม้แต่ตัวอย่างเดียว
2. **Normalized record และลำดับไบต์ของ notification:** ยืนยันแล้วเฉพาะกลไกใน asm ว่า getProtocolData แปลงเป็น `[b6, b1, 00, 04, b2..b5]` แต่ **byte ใดของ notification ดิบคือ package_type / device_type / ข้อมูล** ยังไม่ได้พิสูจน์กับ raw bytes จริง
3. **Multi-frame (b2 == 0xFF):** ยังไม่ reverse — ถ้าตาชั่งจริงส่งข้อมูลยาว (เช่น device info, ประวัติ) ต้องเก็บ log และ reverse เพิ่ม
4. **`device_type` ในเฟรมขาเข้า (`b1`)**: ในตัวอย่าง unit response คาดว่าเป็น `0x04` (Inferred จากรูปแบบเดียวกับขาออก) — ต้องยืนยัน
5. **`b0` ของ notification:** asm skip โดยไม่ตรวจ; ต้องดูว่าตาชั่งจริงส่ง `0xAC` หรือค่าอื่น
6. **`encode 5 setWeight`:** ความหมายของ `CA`, ไบต์ `00`, sign flag, หน่วยของ weight — Unknown; ยังไม่รู้ว่าแอปผู้ผลิตเรียกใช้เมื่อไหร่ใน UI จริง
7. **`setCommand` (encode 1):** ค่า `value` และ type 177–224 ต้องยืนยันกับตาชั่งว่ามีผลจริงหรือไม่ (อาจเป็นฟีเจอร์ตาชั่งอัจฉริยะรุ่นสูงกว่า)
8. **Battery / firmware / device info สำหรับ protocol 110:** ไม่มีใน worker นี้ → Unknown ว่าตาชั่งมี characteristic เหล่านี้หรือไม่ (ต้อง browse GATT บนอุปกรณ์จริง)
9. **`imperfect` (code 2)** ใน Java worker: ถ้า status เป็น Imperfect จะไม่ทำอะไร (รอเฟรมถัดไป) — พฤติกรรมของ native ในการสะสมเฟรมต่อเนื่องยังไม่ครบถ้วน
10. **แอปผู้ผลิตอาจมี UI/ logic เพิ่มเติม** (เช่น การแปลงหน่วย, การตั้งเป้า, การแจ้งเตือน) ที่อยู่นอก BLE worker — เอกสารนี้ครอบคลุมเฉพาะชั้น BLE/protocol เท่านั้น
11. **เส้นทาง 110 vs 111 (สำคัญที่สุดสำหรับ Phase 3):** ตาม parser ของ APK นี้ manufacturer data `category=4, low nibble=0` จะถูกส่งเข้า `ICKitchenScaleGeneralWorker` ซึ่งใช้ protocol **111** (ยังไม่ได้ reverse ระดับ byte) ไม่ใช่ 110 — ต้อง scan ตาชั่งจริงก่อนตัดสินใจพัฒนา BLE engine
12. **unit response filter:** worker protocol 110 ตัดค่า `unit > 3` ทิ้ง (แม้ outbound `updateUnit` รองรับ 0–7) — ต้องยืนยันกับตาชั่งจริงว่าตอบกลับรหัสใด

---

## 8. เส้นทางเลือก: `ICKitchenScaleGeneralWorker` (protocol 111 / 113)

**สำคัญ:** worker นี้คือเส้นทางที่ APK เลือกใช้เมื่อ `scanInfo.subType == 2` (Confirmed จาก `ICWorkerManager`) — ตาม parser ใน §2 ค่า `subType = 2` ถูกตั้งให้ manufacturer data **category 4, low nibble 0** (deviceSubType = 0) ซึ่งทำให้ใช้ **protocol 111** และ `_deviceType = 64` จึงอาจเป็นเส้นทางของตาชั่งจริงได้เช่นกัน ยังไม่ได้ reverse packet ของ protocol นี้

| หัวข้อ | ข้อมูลที่พบ (Confirmed จาก Java; ตัว packet ยังไม่ reverse → Unknown) |
| --- | --- |
| Selection | `type == ICDeviceTypeKitchenScale && scanInfo.subType == 2` (ในเส้นทาง scan ที่ trace ได้: category 4 + deviceSubType 0) |
| Protocol enum | `ICBleProtocolVerKitchenScaleGeneral` = **111** (`scanInfo.deviceSubType < 2`), `ICBleProtocolVerKitchenScaleGeneralV2` = **113** (`deviceSubType >= 2`) |
| `_deviceType` | เริ่ม `64`; ถ้า `scanInfo.deviceSubType > 0` → `64 | deviceSubType` (เช่น 65, 66) — ในเส้นทาง scan ที่ trace (deviceSubType 0) ได้ `64` |
| GATT | Service `FFB0`, Write `FFB1` (worker มีทั้ง write-with-response เป็นหลัก และบางเส้นทาง write-without-response), Notify `FFB2`, Write file `FFB4` (write without response), Device Info service `0x180A` (char `2A23` MAC, `2A24` model, `2A25` SN, `2A26` firmware, `2A27` hardware, `2A28` software, `2A29` manufacturer) |
| MTU | ตั้ง `mtu = 20` |
| encode types ที่พบ | 208, 209, 210, 212, 213, 214, 215, 216, 217, 218, 219, 220, 185, 65440 (send frame data) |
| decode `package_type` ที่พบ | 160, 161, 166 และอื่น ๆ (มีคีย์เช่น `weight_mg`, `weight_g`, `weight_ml`, `weight_oz`, `weight_lboz_lb`, `weight_lboz_oz`, `funInfo`, `supportDataTypes`, `historyCount`, …) |
| สถานะ | **ยังไม่วิเคราะห์ byte-level** — ถ้าตาชั่งจริงของผู้ใช้เป็นเส้นทางนี้ (category 4, low nibble 0) ต้อง reverse protocol 111 เพิ่มก่อนพัฒนา Phase 3 |

> **คำแนะนำ:** ใน Phase 3 ควรเริ่มด้วยการ scan จากมือถือจริง เก็บ advertisement (manufacturer data) และ GATT services/characteristics ทั้งหมดของตาชั่งผู้ใช้ก่อนตัดสินใจว่าใช้ protocol 110 หรือ 111 — โดยเฉพาะถ้า advertisement เป็น `AC`/`CA` ตามด้วยไบต์ที่มี category = 4 และ low nibble = 0 ให้คาดว่าเป็น protocol 111

นอกจากนี้ใน `libICBleProtocol.so` ยังมี `ICBleKitchenScale40Protocol` และ `ICBleKitchenScale42Protocol` (ใช้ GATT คล้ายกันแต่คนละ packet family) — **Unknown** ว่าถูกเลือกเมื่อใดจาก scan; ยังไม่วิเคราะห์

---

## 9. แผนตรวจสอบกับตาชั่งจริง (Phase 3 — ยังไม่ได้ทำ)

1. **Scan & GATT dump:** ใช้มือถือ Android เปิด HCI snoop log (`adb bugreport` หรือ Developer options → Bluetooth HCI snoop log) หรือใช้แอป generic BLE scanner ดู services/characteristics ของตาชั่งจริง → ยืนยันว่าเป็น FFB0/FFB1/FFB2 หรือมี FFB4/0x180A (ตัดสิน 110 vs 111/113)
2. **Advertisement:** บันทึก manufacturer data ดิบ → ยืนยัน `0xAC/0xCA`, category bits, subType
3. **เขียนทดสอบทีละคำสั่ง** (เริ่มจาก `updateUnit G` = `AC 04 FE 06 00 00 CC D0` ที่ FFB1) แล้วดู notification บน FFB2:
   - ตรวจ checksum ขาเข้าและ normalized record
   - ตรวจ `b6` ว่าเป็น `0xCC` (204) สำหรับ unit response หรือไม่
4. **ชั่งน้ำหนักจริง** (ของว่าง/ถ้วย/น้ำ 100 g) แล้วเก็บ raw notification → verify:
   - `package_type` 202/206 และการสลับ stable/unstable
   - การ decode ทั้ง branch 16-bit (`b1 = 0x04`) และ 24-bit (magnitude, precision, unit, sign) รวมถึงค่าที่ได้เทียบค่าที่ตาชั่งแสดง
   - พฤติกรรม tare, power off, setWeight
5. ถ้าพบว่าเป็น protocol 111/113 → หยุดใช้สมมุติฐาน 110 แล้ว reverse protocol เพิ่มจาก native library ต่อ
6. บันทึกผลลงในเอกสารนี้เป็น section "Hardware verification log" (วันที่, รุ่นตาชั่ง, firmware, raw frames, ผลที่ได้)

---

## 10. แหล่งอ้างอิงและไฟล์วิเคราะห์

| ไฟล์/โฟลเดอร์ | เนื้อหา |
| --- | --- |
| `analysis/jadx-out/sources/...` | Java source ที่ decompile ด้วย JADX 1.5.7 (มี decompile error ~95 จุดใน third-party แต่โค้ด BLE อ่านได้) |
| `analysis/jadx-out/sources/cn/icomon/icdevicemanager/manager/worker/kitchen/ICKitchenScaleWorker.java` | Protocol 110 worker (UUID, encode/decode flow, event) |
| `analysis/jadx-out/sources/cn/icomon/icdevicemanager/manager/worker/kitchen/ICKitchenScaleGeneralWorker.java` | Protocol 111/113 worker (ยังไม่ reverse ระดับ byte) |
| `analysis/jadx-out/sources/cn/icomon/icdevicemanager/manager/worker/ICWorkerManager.java` | การเลือก worker ตาม device type/subType |
| `analysis/jadx-out/sources/cn/icomon/icdevicemanager/ICDeviceManager.java` | การจำแนกอุปกรณ์จาก scan advertisement |
| `analysis/jadx-out/sources/cn/icomon/icbleprotocol/ICBleProtocol.java` | JNI wrapper, packet status, protocol version enum |
| `analysis/jadx-out/sources/cn/icomon/icdevicemanager/model/data/ICKitchenScaleData.java` | โมเดลข้อมูลน้ำหนัก |
| `analysis/apktool-out/lib/arm64-v8a/libICBleProtocol.so` | Native library ที่ใช้วิเคราะห์ (arm64) |
| `analysis/full_disasm.txt` | objdump disassembly เต็ม (292,626 บรรทัด) |
| `analysis/kitchen_init.txt`, `kitchen_encode.txt`, `kitchen_decode.txt`, `measure_clean_raw.txt`, `getproto_clean.txt`, `cmd_clean.txt` | disassembly เฉพาะฟังก์ชันของ protocol 110 |
| `analysis/plt.txt`, `nm-demangled.txt`, `factory_decode2.txt` | symbol/PLT mapping และ factory decode |
| `analysis/tools/jadx/bin/jadx.bat`, `analysis/tools/apktool_2.11.1.jar` | เครื่องมือที่ใช้ |

**ฟังก์ชันสำคัญ (native, arm64 offsets):**

| ฟังก์ชัน | ที่อยู่ |
| --- | --- |
| `ICBleKitchenScaleProtocol::init` | 0x102d80 |
| `ICBleKitchenScaleProtocol::decodeMeasureData` | 0x103520 |
| `ICBleKitchenScaleProtocol::decodeCommandData` | 0x103f5c |
| `ICBleKitchenScaleProtocol::encodeCommandData` | 0x1041f4 |
| `ICBleKitchenScaleProtocol::encodeShellingData` | 0x10441c |
| `ICBleKitchenScaleProtocol::encodeUnitData` | 0x104578 |
| `ICBleKitchenScaleProtocol::encodePowerOffData` | 0x10475c |
| `ICBleKitchenScaleProtocol::encodeSetWeightData` | 0x1048b4 |
| `ICBleKitchenScaleProtocol::splitData` | 0x104a88 |
| `ICBleKitchenScaleProtocol::getProtocolData` | 0x104bbc |
| `MStreamBuffer::ReadShort/ReadInt/ReadThreeByte` | 0x9e358 / 0x9e3c8 / 0x9e438 |
| `ICCommon::g2lboz`, `ICCommon::ml2floz` | 0x9b7b0 / 0x9bb80 |
