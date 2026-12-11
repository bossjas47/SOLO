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
- `src/ReplicatedStorage/FireStrike.luau`: ตัวเอฟเฟกต์ ปรับค่าได้ใน `FireStrike.Config` (ความสูง ความเร็ว รัศมี และการเปิดดาเมจ)
- `src/ServerScriptService/MeteorShower.server.luau`: ยิงอุกกาบาต 5 ลูกรอบจุดเกิด 4 วินาทีหลังเริ่มเกม แล้วยิงซ้ำทุก 25 วินาที (ตั้ง `REPEAT_EVERY = 0` เพื่อยิงครั้งเดียว)
- `src/StarterPlayerScripts/ExplosionShake.client.luau`: กล้องสั่นเมื่อระเบิดอยู่ใกล้

เรียกใช้จากสคริปต์อื่นฝั่ง server ได้ด้วย: `require(ReplicatedStorage.FireStrike).Barrage(ตำแหน่ง, 5)`
