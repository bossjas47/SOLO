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

### ป่า (Forest)
- `src/ServerScriptService/ForestBuilder.luau`: สร้างป่าสลับที่โล่งรอบลานเกิด/ลานฝึก ใช้ noise กำหนดว่าตรงไหนเป็นป่าทึบหรือที่โล่ง ต้นไม้สูง 4 แบบสลับกัน: สน (Pine), โอ๊ก (Oak), เบิร์ช (Birch ลำต้นขาว), ไซเปรส (Cypress สูงเป็นแท่ง) มีพุ่มไม้ หิน และขอนไม้ในที่โล่ง พื้น Baseplate เปลี่ยนเป็นหญ้า
- ปรับได้ใน `ForestBuilder.Config`: `Seed` (เปลี่ยนเลขได้ป่าแบบใหม่), `ClearRadius` (ลานโล่งกลาง), `OuterRadius` (ป่ากว้างแค่ไหน), `Spacing` (ความถี่ต้นไม้), `NoiseScale` (ขนาดดงป่า/ที่โล่ง)
- `src/ServerScriptService/Forest.server.luau`: ถ้าในแมพยังไม่มี `workspace.Forest` จะสร้างให้ตอนเริ่มเกม (ทยอยสร้างทีละนิด ไม่ค้าง) ถ้า Save แมพไว้พร้อมป่าแล้วจะไม่สร้างซ้ำ
- ใบไม้ชนไม่ได้ (เดินทะลุ/สกิลไม่ติด) ลำต้นชนได้ ใบไม้ทรงรีใช้ Block + SpecialMesh Sphere เพราะ Part ทรง Ball จะกลมเสมอ

### ก็อบลิน (Goblin)
- `src/ServerScriptService/GoblinBuilder.luau`: ก็อบลินหน้าเจ้าเล่ห์ถือดาบสั้น (falchion) รูปทรงโค้งมนแบบออร์แกนิก (วงรี, ทรงกระบอก, หูและจมูกเรียวต่อกันเป็นช่วง) พุงพลุ้ย เสื้อหนัง ขนสัตว์คลุมไหล่ สร้อยเขี้ยว เกราะไหล่มีหนาม นิ้วมีเล็บ `GoblinBuilder.Build(CFrame)` ได้ Model `Goblin` พร้อม Humanoid
- **กระดูก (Motor6D) ชื่อมาตรฐาน R15:** Root, Waist, Neck, Left/RightShoulder, Elbow, Wrist, Hip, Knee, Ankle ใช้กับ Animation Editor ของ Roblox และ FistAnimator ได้เลย
- กระดูกพิเศษ: `LeftEar` / `RightEar` (หูกระดิก), `SwordGrip` (ขยับดาบแยกจากมือได้)
- หน้า เสื้อผ้า และรายละเอียดดาบ ติดกับกระดูกด้วย Weld จึงขยับตามกระดูก
- ภาพ: `docs/design/goblin-views.png` (หน้า, เฉียง, หน้าใกล้, หลัง) และ `docs/design/goblin-bones-pose.png` (ทดลองหมุนกระดูก ยกดาบ ก้าวขา หันหัว กระดิกหู)

### ก็อบลินจาก Blender (FBX)
- `assets/goblin/goblin.fbx`: ก็อบลินเป็น mesh ผิวเนื้อเดียว สูง ~5.6 stud ใส่กระดูก R15 แล้ว (19 กระดูก รวม `LeftEar`, `RightEar`, `Sword`) ฝัง texture ไว้ในไฟล์ มีท่า `Walk` และ `Slash`
- **ประติมากรรม:** ร่องย่นหน้าผาก, ร่องแก้ม (smile lines), ตีนกาข้างตา, รูจมูก, สะดือ แกะลงบนผิวจริง / สะบ้าเข่า, ตาตุ่ม, ลูกกระเดือก / เล็บแหลมที่นิ้วมือนิ้วเท้า / ผ้านุ่งขาดรุ่ยพลิ้ว, เสื้อหนังชายขาด, ขนสัตว์เป็นกระจุก, ดาบสันหนาคมบาง มีรอยบิ่น
- **Texture PBR** (`assets/goblin/textures/`, 1024px): ผิว = color / normal / roughness (สีเขียวมะกอกไม่เรียบ, เงาในร่อง, ท้องสีอ่อน, จมูก-หู-ข้อนิ้ว-เข่าอมแดง, จุดด่าง, ผิวขรุขระ) / ของ = color / normal / roughness / metalness (หนังมีรอยขีด, ผ้าทอมีคราบ, ขนเป็นเส้น, เหล็กมีสนิมเป็นหย่อม, ฟันเหลือง)
- 4 ชิ้น: `Goblin_Skin` (18k สามเหลี่ยม), `Goblin_Gear` (19k), `Goblin_Eye`, `Goblin_Pupil` (ทุกชิ้นต่ำกว่าลิมิต 20k ของ Roblox)
- **แอนิเมชัน** (30 fps): `Walk` เดินย่องหลังค่อม 24 เฟรม วนลูปได้ / `Slash` ง้างดาบข้ามไหล่ → ฟันเฉียงลง → ค้างท่า → กลับท่าเดิม 34 เฟรม
  - `goblin_walk.fbx`, `goblin_slash.fbx` แยกท่าละไฟล์ (สำหรับนำเข้าทีละท่าใน Animation Editor)
- `assets/goblin/goblin.blend`: ไฟล์ Blender (ใช้คู่กับโฟลเดอร์ textures)
- สร้างใหม่ทั้งหมด (โฟลเดอร์ `D`):
  1. `blender -b -P tools/blender/goblin_build.py -- D` (โมเดล + กระดูก)
  2. `blender -b D/goblin.blend -P tools/blender/goblin_texture.py -- D 2048` (ระบาย + bake texture)
  3. `blender -b D/goblin.blend -P tools/blender/goblin_anim.py -- D gif` (ท่า + export FBX)
  4. `blender -b D/goblin.blend -P tools/blender/goblin_render.py -- D` (ภาพเรนเดอร์)
- ภาพ: `docs/design/goblin-blender.png`, `goblin-blender-face.png`, `goblin-walk.gif`, `goblin-slash.gif`
- นำเข้า Roblox: 3D Importer → เลือก `goblin.fbx` → Rig type R15 (หน่วย 1 = 1 stud) ถ้า texture ไม่ติดมา ให้ใส่ SurfaceAppearance ในแต่ละ MeshPart แล้วอัปโหลดภาพจากโฟลเดอร์ textures (ColorMap / NormalMap / RoughnessMap / MetalnessMap)

### ตัวละคร
- ใช้ตัวละคร **R15** ตั้งที่ StarterPlayer → `GameSettingsAvatar = R15` (ค่านี้อยู่ในไฟล์เกม ไม่ได้อยู่ใน repo ต้อง Save ใน RuStudio) หุ่นฝึกก็เป็น R15 ท่าใน FistAnimator ใช้ได้ทั้ง R6 และ R15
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
- **เอฟเฟกต์เต็มทุกท่า:** `VFX.Skill(key, root)` เล่นไทม์ไลน์เอฟเฟกต์ของแต่ละท่าตรงจังหวะท่า มีเส้นแสงตามหมัด (Trail), เงาร่างตอนพุ่ง (Afterimage), วงคลื่นแบนบนพื้น (GroundRing), ออร่าตอนชาร์จ (Aura) และกล้องกระตุก FOV เฉพาะคนที่ใช้ท่า (FovKick)
- **ท่าลื่นขึ้น:** ทุกท่ามีง้าง → พุ่งเลยนิดหน่อย → ค้าง → กลับเข้าท่าการ์ด ใช้ข้อศอก เข่า และเอว (R15) การพุ่งของ Z หยุดหน้าเป้าหมาย ไม่วิ่งลอดใต้ศัตรู
- **รัวหมัด (C):** `VFX.Barrage` หมัดเงาโปร่งแสงพุ่งออกสลับซ้ายขวา จุดระเบิดเล็กทุกหมัด สายลมพุ่งไปข้างหน้าต่อเนื่อง ฝุ่นที่เท้า และปิดท้ายด้วยแรงกระแทกใหญ่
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
