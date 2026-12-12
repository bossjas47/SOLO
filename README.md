# SOLO

โปรเจกต์ Roblox ในรูปแบบ Rojo (`default.project.json`) ใช้กับ RuStudio

## โครงสร้าง

| โฟลเดอร์ | ไปอยู่ที่ใน Studio |
|---|---|
| `src/ServerScriptService` | ServerScriptService |
| `src/ReplicatedStorage` | ReplicatedStorage |
| `src/StarterPlayerScripts` | StarterPlayer.StarterPlayerScripts |
| `src/Workspace` | Workspace (โมเดลและชิ้นส่วนของแมพ) |

ชื่อไฟล์บอกชนิดสคริปต์: `*.server.luau` = Script, `*.client.luau` = LocalScript, `*.luau` = ModuleScript และ `*.model.json` = โมเดลหรือ Part

## นำเข้า RuStudio

1. ดึงไฟล์ล่าสุดจาก GitHub ลงเครื่อง
2. ใน RuStudio เปิด File Sync แล้วชี้ไปที่ `default.project.json`
3. ถ้า File Sync ใช้ไม่ได้ ให้เปิด MCP แล้วบอก Claude ให้นำเข้าแทน

## เอฟเฟกต์ที่มีอยู่

### กล้องสั่น
- `src/StarterPlayerScripts/ExplosionShake.client.luau`: กล้องสั่นเมื่อมีแรงกระแทกหนักอยู่ใกล้ (Titan Fist, Quake Stomp)

### ตัวละคร
- ใช้ตัวละคร **R6** ตั้งที่ StarterPlayer → `GameSettingsAvatar = R6` (ค่านี้อยู่ในไฟล์เกม ไม่ได้อยู่ใน repo ต้อง Save ใน RuStudio)
- `src/StarterPlayerScripts/NoJump.client.luau`: ปิดการกระโดด และซ่อนปุ่มกระโดดบนจอสัมผัส

### สไตล์ต่อสู้: หมัด (Fist)
สายกายภาพ: เอฟเฟกต์ทุกท่าเป็นสีขาว ไม่มีธาตุไฟหรือการเรียกอุกกาบาต แรงกระแทกส่วนใหญ่ผลักไปข้างหน้าแนวราบ ศัตรูจะไม่ลอยตกลงบนหัว และยังอยู่ในระยะให้ต่อคอมโบได้
- `src/ReplicatedStorage/FistConfig.luau`: ข้อมูลสกิล (ชื่อ คูลดาวน์ Mastery ที่ต้องมี และดาเมจ) แก้ตัวเลขที่ไฟล์นี้ได้
- `src/ServerScriptService/FistCombat.server.luau`: ตรวจคูลดาวน์และ Mastery, ฮิตบ็อกซ์, ดาเมจ, กระเด็น, เอฟเฟกต์, XP และหุ่นฝึก 3 ตัว
- `src/StarterPlayerScripts/FistClient.client.luau`: แผงสกิลมุมขวาล่าง กดปุ่ม Z X C V F หรือแตะแถวบนจอสัมผัส
- ผู้เล่นทุกคนได้ Tool ชื่อ **Fist** ในแถบเครื่องมือตรงกลางล่างจอ ต้องถือ Fist ก่อน แผงสกิลถึงจะแสดงและใช้สกิลได้ (เซิร์ฟเวอร์ตรวจซ้ำด้วย) เปลี่ยนชื่อได้ที่ `ToolName` ใน FistConfig
- **ตีปกติ:** ระหว่างถือ Fist แตะจอ (หรือคลิกซ้าย) เพื่อต่อยคอมโบ 4 จังหวะ: หมัดซ้าย → หมัดขวา → ฮุก → หมัดหนักกระเด็น (ดาเมจ 6/6/6/12 ปรับได้ที่ `FistConfig.Punch`) ท่าอยู่ใน `A.Punch1`–`A.Punch4`
- **เสียง:** `src/ReplicatedStorage/FistSounds.luau` รวมเสียงทั้งหมด (วืดตอนเหวี่ยงหมัด, ตุ้บตอนโดน, แรงระเบิดตอนปล่อย Titan Fist, กระแทกพื้นตอนกระทืบ) แต่ละเสียงซ้อนได้หลายชั้น ปรับ id/ความดัง/ระดับเสียงได้ใน `Sounds.List` เสียงสร้างบนเซิร์ฟเวอร์จึงได้ยินทุกคนแบบ 3D
- **ดินกระจาย:** `src/ReplicatedStorage/GroundFX.luau` สกิลที่กระแทกพื้นจะทำให้หินดินโผล่ขึ้นมา มีก้อนดินกระเด็นและฝุ่นฟุ้ง สีตามพื้นที่ยืนอยู่ (ถ้าเป็นพื้นพลาสติกจะใช้สีดินน้ำตาล) F = หลุมวงกลมรอบตัว, V = แนวหินแตกเป็นทางยาวไปข้างหน้า ปรับจำนวนและเวลาได้ใน `GroundFX.Config`
- **เอฟเฟกต์หลายชั้น:** `src/ReplicatedStorage/FistVFX.luau` วาดบนเครื่องผู้เล่นทุกคน (เซิร์ฟเวอร์ส่งผ่าน RemoteEvent `FistVFXEvent`) จุดกระแทกซ้อน 5 ชั้น: แสงวาบ → ดาวแฉก → วงคลื่นกระแทก → ประกายเส้นคมพุ่งแล้วเบรก → ฝุ่นค่อยๆ ฟุ้ง ขนาดใช้กราฟ ease-out 11 คีย์ ทุกท่ามี **แหวกลม** (`WindCone`): เส้นลมพุ่งไปข้างหน้า วงลมเรียงเป็นอุโมงค์ และฝุ่นถูกดันออกด้านข้าง จำกัดเอฟเฟกต์พร้อมกันไม่เกิน `VFX.MaxAlive = 40` เพื่อไม่ให้มือถือกระตุก
- ภาพดีไซน์: `docs/design/fist-skill-ui.png`

| ปุ่ม | ท่า | Mastery | คูลดาวน์ | ดาเมจ |
|---|---|---|---|---|
| Z | Iron Jab: พุ่งชก | 1 | 2 วิ | 15 |
| X | Rising Uppercut: อัปเปอร์คัตลอยศัตรู | 50 | 6 วิ | 25 |
| C | Hundred Fists: รัวหมัด 12 ครั้ง | 100 | 10 วิ | 4 × 12 |
| V | Titan Fist: ชาร์จพลังแล้วต่อยหมัดใหญ่ ปล่อยคลื่นกระแทกพุ่งไปข้างหน้า | 200 | 18 วิ | 60 |
| F | Quake Stomp: คลื่นกระแทกรอบตัว | 300 | 14 วิ | 35 |

แอนิเมชันทั้งหมดอยู่ใน `src/ReplicatedStorage/FistAnimator.luau` สร้างเป็น KeyframeSequence ตอนเกมรัน แล้วเล่นผ่าน Animator ของตัวละคร ไม่ต้องอัปโหลดไฟล์แอนิเมชัน ปรับท่าได้โดยแก้มุมใน `A.Z` ถึง `A.F` ถ้าลำตัวเอนหรือบิด ขาจะถูกหมุนกลับให้ยืนตรงกับพื้นอัตโนมัติ และใช้ `Animator.Preview(ตัวละคร, "Z", 0.25)` เพื่อหยุดดูท่าแต่ละจังหวะได้

เวลาทดสอบใน Studio ผู้เล่นจะได้ Mastery 300 ทันที ใช้ได้ทุกท่า ส่วนในเกมจริงเริ่มที่ 1 และได้ XP ทุกครั้งที่ตีโดน
