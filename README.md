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

### อุกกาบาตไฟ (FireStrike)
- `src/ReplicatedStorage/FireStrike.luau`: เอฟเฟกต์อุกกาบาตระเบิดไฟ ใช้กับสกิล V (Meteor Fist) ปรับค่าได้ใน `FireStrike.Config`
- `src/StarterPlayerScripts/ExplosionShake.client.luau`: กล้องสั่นเมื่อระเบิดอยู่ใกล้

### ตัวละคร R6
- `src/ServerScriptService/ForceR6.server.luau`: ทุกคนเกิดเป็นตัวละคร R6 โดยยังใช้หน้าตาอวตารของตัวเอง ทำให้ท่าและเอฟเฟกต์ออกมาเหมือนกันทุกคน

### สไตล์ต่อสู้: หมัด (Fist)
- `src/ReplicatedStorage/FistConfig.luau`: ข้อมูลสกิล (ชื่อ คูลดาวน์ Mastery ที่ต้องมี และดาเมจ) แก้ตัวเลขที่ไฟล์นี้ได้
- `src/ServerScriptService/FistCombat.server.luau`: ตรวจคูลดาวน์และ Mastery, ฮิตบ็อกซ์, ดาเมจ, กระเด็น, เอฟเฟกต์, XP และหุ่นฝึก 3 ตัว
- `src/StarterPlayerScripts/FistClient.client.luau`: แผงสกิลมุมขวาล่าง กดปุ่ม Z X C V F หรือแตะแถวบนจอสัมผัส
- ภาพดีไซน์: `docs/design/fist-skill-ui.png`

| ปุ่ม | ท่า | Mastery | คูลดาวน์ | ดาเมจ |
|---|---|---|---|---|
| Z | Iron Jab: พุ่งชก | 1 | 2 วิ | 15 |
| X | Rising Uppercut: อัปเปอร์คัตลอยศัตรู | 50 | 6 วิ | 25 |
| C | Hundred Fists: รัวหมัด 12 ครั้ง | 100 | 10 วิ | 4 × 12 |
| V | Meteor Fist: อุกกาบาตไฟลงที่เมาส์ชี้ | 200 | 18 วิ | 60 |
| F | Quake Stomp: คลื่นกระแทกรอบตัว | 300 | 14 วิ | 35 |

แอนิเมชันทั้งหมดอยู่ใน `src/ReplicatedStorage/FistAnimator.luau` สร้างเป็น KeyframeSequence ตอนเกมรัน แล้วเล่นผ่าน Animator ของตัวละคร ไม่ต้องอัปโหลดไฟล์แอนิเมชัน ปรับท่าได้โดยแก้มุมใน `A.Z` ถึง `A.F`

เวลาทดสอบใน Studio ผู้เล่นจะได้ Mastery 300 ทันที ใช้ได้ทุกท่า ส่วนในเกมจริงเริ่มที่ 1 และได้ XP ทุกครั้งที่ตีโดน
