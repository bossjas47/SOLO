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
