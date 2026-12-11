-- MeteorShower: drops 5 fire meteors around the spawn a few seconds after the server starts,
-- then again every REPEAT_EVERY seconds (set it to 0 to fire only once).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FireStrike = require(ReplicatedStorage:WaitForChild("FireStrike"))

local COUNT = 5
local FIRST_DELAY = 4
local REPEAT_EVERY = 25

local function center(): Vector3
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	return spawn and spawn.Position or Vector3.zero
end

task.wait(FIRST_DELAY)
repeat
	FireStrike.Barrage(center(), COUNT)
	if REPEAT_EVERY > 0 then
		task.wait(REPEAT_EVERY)
	end
until REPEAT_EVERY <= 0
