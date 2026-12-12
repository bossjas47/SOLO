-- FistConfig: the Fist fighting style's skills, shared by server and client
local FistConfig = {}

-- the hotbar Tool that must be equipped before any skill can be used
FistConfig.ToolName = "Fist"

FistConfig.Order = { "Z", "X", "C", "V", "F" }

FistConfig.Skills = {
	Z = { name = "Iron Jab", desc = "Quick dash punch", cooldown = 2, mastery = 1, damage = 15 },
	X = { name = "Rising Uppercut", desc = "Launches enemy", cooldown = 6, mastery = 50, damage = 25 },
	C = { name = "Hundred Fists", desc = "Rapid barrage", cooldown = 10, mastery = 100, damage = 4, hits = 12 },
	V = { name = "Meteor Fist", desc = "Fire meteor from the sky", cooldown = 18, mastery = 200, damage = 60, range = 140 },
	F = { name = "Quake Stomp", desc = "Shockwave around you", cooldown = 14, mastery = 300, damage = 35 },
}

FistConfig.StartMastery = 1
FistConfig.StudioMastery = 300 -- in Studio every skill is unlocked so you can test them
FistConfig.MaxMastery = 600
FistConfig.XPPerHit = 6

-- XP needed to go from `mastery` to `mastery + 1`
function FistConfig.XPNeeded(mastery: number): number
	return 20 + math.floor(mastery * 0.5)
end

-- basic attack: tap the screen / left click while holding Fist. 4-hit combo, the 4th knocks back
FistConfig.Punch = { cooldown = 0.3, finisherCooldown = 0.65, damage = 6, finisherDamage = 12, comboReset = 1.2 }

return FistConfig
