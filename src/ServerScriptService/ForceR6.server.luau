-- ForceR6: every player spawns as an R6 character (same 6 joints and proportions for everyone),
-- built from their own avatar look. Keeps skill animations, hitboxes and effects consistent.
local Players = game:GetService("Players")

local function toR6(player, character)
	local hum = character:WaitForChild("Humanoid", 5)
	if not hum or hum.RigType == Enum.HumanoidRigType.R6 then return end
	local ok, desc = pcall(function() return hum:GetAppliedDescription() end)
	if not ok or not desc then
		desc = Instance.new("HumanoidDescription")
	end
	local ok2, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
	end)
	if not ok2 or not rig then
		warn("ForceR6: could not build an R6 rig: " .. tostring(rig))
		return
	end
	rig.Name = player.Name
	rig:PivotTo(character:GetPivot())
	-- keep the default movement animations and health regen
	for _, name in ipairs({ "Animate", "Health" }) do
		local s = character:FindFirstChild(name)
		if s and not rig:FindFirstChild(name) then s:Clone().Parent = rig end
	end
	player.Character = rig
	rig.Parent = workspace
	character:Destroy()
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		task.defer(toR6, player, character)
	end)
end)
for _, player in ipairs(Players:GetPlayers()) do
	player.CharacterAdded:Connect(function(character)
		task.defer(toR6, player, character)
	end)
	if player.Character then task.defer(toR6, player, player.Character) end
end
