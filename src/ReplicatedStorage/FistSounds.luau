-- FistSounds: attack sound effects. Sounds are created on the server inside a part
-- (or an invisible anchored point), so every player hears them in 3D.
--
-- Each entry is a list of layers played together: { id, volume, pitch, pitchJitter }.
-- Change ids/volumes here to retune the sounds.

local Debris = game:GetService("Debris")

local SWING = "rbxassetid://12222216" -- classic sword slash: quick whoosh
local LUNGE = "rbxassetid://12222208" -- classic sword lunge: longer whoosh
local THUD = "rbxasset://sounds/action_jump_land.mp3" -- low body thump
local SNAP = "rbxasset://sounds/snap.wav" -- sharp crack
local SPLAT = "rbxasset://sounds/paintball.wav" -- meaty smack
local BOOM = "rbxasset://sounds/impact_explosion_03.mp3" -- explosion
local ROCKET = "rbxasset://sounds/Launching rocket.wav" -- rising roar

local Sounds = {}

Sounds.List = {
	Swing = { { SWING, 0.45, 1.45, 0.15 } },
	HeavySwing = { { LUNGE, 0.6, 1.15, 0.05 } },
	Hit = { { THUD, 0.9, 1.1, 0.15 }, { SNAP, 0.35, 0.85, 0.1 } },
	HeavyHit = { { THUD, 1.2, 0.75, 0.05 }, { SPLAT, 0.7, 0.6, 0.05 }, { SNAP, 0.4, 0.6, 0.05 } },
	Uppercut = { { LUNGE, 0.7, 0.9, 0.05 } },
	Rapid = { { SWING, 0.3, 1.9, 0.25 } },
	Charge = { { ROCKET, 0.6, 0.8, 0 } },
	Boom = { { BOOM, 1.4, 0.9, 0.1 }, { THUD, 1.2, 0.5, 0 } },
	Stomp = { { BOOM, 1.1, 0.6, 0.05 }, { THUD, 1.4, 0.45, 0 } },
}

local holder
local function pointAt(pos)
	if not holder or not holder.Parent then
		holder = Instance.new("Folder")
		holder.Name = "FistSoundPoints"
		holder.Parent = workspace
	end
	local p = Instance.new("Part")
	p.Name = "SoundPoint"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(pos)
	p.Parent = holder
	Debris:AddItem(p, 4)
	return p
end

-- Play sound `name` at a BasePart (follows it) or a Vector3 position.
function Sounds.Play(name, where)
	local layers = Sounds.List[name]
	if not layers or where == nil then return end
	local parent = typeof(where) == "Vector3" and pointAt(where) or where
	if typeof(parent) ~= "Instance" or not parent.Parent then return end
	for _, l in ipairs(layers) do
		local s = Instance.new("Sound")
		s.SoundId = l[1]
		s.Volume = l[2]
		s.PlaybackSpeed = l[3] + (math.random() * 2 - 1) * (l[4] or 0)
		s.RollOffMinDistance = 12
		s.RollOffMaxDistance = 220
		s.Parent = parent
		s:Play()
		Debris:AddItem(s, 3)
	end
end

-- Client: load every sound file up front so the first hit is not silent.
function Sounds.Preload()
	local seen, list = {}, {}
	for _, layers in pairs(Sounds.List) do
		for _, l in ipairs(layers) do
			if not seen[l[1]] then
				seen[l[1]] = true
				local s = Instance.new("Sound")
				s.SoundId = l[1]
				s.Volume = 0
				s.Parent = game:GetService("SoundService")
				table.insert(list, s)
			end
		end
	end
	task.spawn(function()
		pcall(function() game:GetService("ContentProvider"):PreloadAsync(list) end)
	end)
end

return Sounds
