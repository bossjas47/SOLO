-- FistVFX: layered white "physical" effects for the Fist style, drawn on every client.
-- The server only sends FistVFX(kind, ...) events; particles are emitted locally so they always show.
--
-- Each effect stacks several particle layers (front to back, by ZOffset):
--   core flash  -> star flare -> razor sparks (stretched along their velocity) -> shock ring -> dust (fades IN)
-- Sizes use an 11-key ease-out curve and every layer has drag, so things burst out fast and brake naturally.
--
--   Impact(pos, dir, scale)              hit spark at a point
--   WindCone(origin, dir, length, scale) "air split": a tunnel of wind rings + streaks, air pushed to the sides
--   GroundDust(pos, radius, scale)       dust wave rolling out along the ground
--   Charge(part, duration, scale)        sparks pulled into a part while charging
--   Barrage(root, hits, interval)        Hundred Fists: afterimages, pops, wind stream, dust
--   Skill(key, root, extra)              the full timeline of one move (Punch, Z, X, C, V, F)
--   Trails / Afterimage / GroundRing / Aura / FovKick  building blocks used by Skill

local Debris = game:GetService("Debris")

local VFX = {}

local TEX = {
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	core = "rbxasset://textures/particles/forcefield_glow_main.dds", -- white glow (explosion core is orange)
	shock = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	implode = "rbxasset://textures/particles/explosion01_implosion_main.dds",
	vortex = "rbxasset://textures/particles/forcefield_vortex_main.dds",
}

local WHITE = Color3.fromRGB(255, 255, 255)
local PALE = Color3.fromRGB(222, 232, 248) -- cool white for air
local DUST = Color3.fromRGB(214, 206, 194) -- warm grey dust

-- 11-key ease-out curve from a to b (no stiff 2-point lines)
local function easeNS(a, b, pw)
	local k = {}
	for i = 0, 10 do
		local t = i / 10
		local e = 1 - (1 - t) ^ (pw or 3)
		table.insert(k, NumberSequenceKeypoint.new(t, a + (b - a) * e))
	end
	return NumberSequence.new(k)
end

-- transparency that fades IN then out (soft, never pops)
local function fadeInOut(peak, at)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(at or 0.15, peak),
		NumberSequenceKeypoint.new(0.55, peak + (1 - peak) * 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function fadeOut(from)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, 1) })
end

local folder
local function holder(cf, life)
	if not folder or not folder.Parent then
		folder = workspace:FindFirstChild("FistVFXLocal") or Instance.new("Folder")
		folder.Name = "FistVFXLocal"
		folder.Parent = workspace
	end
	local p = Instance.new("Part")
	p.Name = "VFX"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = cf
	p.Parent = folder
	Debris:AddItem(p, life or 3)
	return p
end

-- one particle layer: create, emit `count`, let Debris clean up with the holder
local function layer(parent, count, props)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LockedToPart = false
	for k, v in pairs(props) do
		e[k] = v
	end
	e.Parent = parent
	e:Emit(count)
	return e
end

local function rnd(a, b) return NumberRange.new(a, b) end

---------------------------------------------------------------- effects
function VFX.Impact(pos, dir, scale)
	scale = scale or 1
	dir = (typeof(dir) == "Vector3" and dir.Magnitude > 0) and dir.Unit or Vector3.new(0, 0, -1)
	local h = holder(CFrame.lookAt(pos, pos + dir), 2.5)
	local s = scale
	-- L1 core flash: short, sharp, not a white-out
	layer(h, 2, {
		Texture = TEX.core, Color = ColorSequence.new(WHITE), LightEmission = 1, Brightness = 1.8,
		Size = easeNS(2.2 * s, 0.4 * s, 2), Transparency = fadeOut(0.05), Lifetime = rnd(0.1, 0.14),
		Speed = rnd(0, 0), ZOffset = 4, Rotation = rnd(0, 360),
	})
	-- L2 star flare
	layer(h, 2, {
		Texture = TEX.spark, Color = ColorSequence.new(WHITE), LightEmission = 1, Brightness = 5,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.15, 3.2 * s), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = fadeOut(0), Lifetime = rnd(0.16, 0.22), Speed = rnd(0, 0), ZOffset = 3.5,
		Rotation = rnd(0, 360), RotSpeed = rnd(-200, 200),
	})
	-- L3 shock ring
	layer(h, 1, {
		Texture = TEX.shock, Color = ColorSequence.new(PALE), LightEmission = 0.6, Brightness = 2,
		Size = easeNS(0.8 * s, 6.5 * s, 3), Transparency = fadeOut(0.15), Lifetime = rnd(0.22, 0.26),
		Speed = rnd(0, 0), ZOffset = 3, Rotation = rnd(0, 360),
	})
	-- L4 razor sparks: thin lines thrown forward in a cone, braking hard
	layer(h, math.floor(9 * math.min(s, 1.6)), {
		Texture = TEX.spark, Color = ColorSequence.new(WHITE), LightEmission = 1, Brightness = 6,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, -2.4), NumberSequenceKeypoint.new(1, -0.5) }),
		Size = easeNS(0.55 * s, 0.05, 2), Transparency = fadeOut(0), Lifetime = rnd(0.18, 0.32),
		Speed = rnd(38 * s, 70 * s), Drag = 9, SpreadAngle = Vector2.new(55, 55),
		EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, -30, 0), ZOffset = 2.5,
	})
	-- L5 dust puff: fades in, rolls out, lingers a little
	layer(h, 4, {
		Texture = TEX.smoke, Color = ColorSequence.new(DUST), LightEmission = 0, Brightness = 1.2,
		Size = easeNS(1 * s, 3.2 * s, 3), Transparency = fadeInOut(0.68), Lifetime = rnd(0.5, 0.8),
		Speed = rnd(6 * s, 12 * s), Drag = 4, SpreadAngle = Vector2.new(70, 70),
		EmissionDirection = Enum.NormalId.Front, Rotation = rnd(0, 360), RotSpeed = rnd(-40, 40), ZOffset = -1,
	})
end

function VFX.WindCone(origin, dir, length, scale)
	scale = scale or 1
	length = length or 10
	dir = (typeof(dir) == "Vector3" and dir.Magnitude > 0) and dir.Unit or Vector3.new(0, 0, -1)
	local s = scale
	local base = holder(CFrame.lookAt(origin, origin + dir), 2.5)
	-- wind streaks racing forward (the air being torn)
	layer(base, math.floor(12 * math.min(s, 1.8)), {
		Texture = TEX.smoke, Color = ColorSequence.new(PALE), LightEmission = 0.5, Brightness = 2,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, -3.2), NumberSequenceKeypoint.new(1, -2) }),
		Size = easeNS(0.6 * s, 0.25 * s, 2), Transparency = fadeOut(0.35), Lifetime = rnd(0.2, 0.34),
		Speed = rnd(length * 5, length * 8), Drag = 5, SpreadAngle = Vector2.new(9, 9),
		EmissionDirection = Enum.NormalId.Front, ZOffset = 2,
	})
	-- rings of wind along the path, each a little later and wider (a tunnel)
	local rings = math.clamp(math.floor(length / 5), 2, 5)
	for i = 1, rings do
		local d = length * (i / rings) * 0.9
		task.delay(i * 0.035, function()
			local h = holder(CFrame.lookAt(origin + dir * d, origin + dir * (d + 1)), 1.5)
			layer(h, 1, {
				Texture = TEX.shock, Color = ColorSequence.new(PALE), LightEmission = 0.4, Brightness = 2,
				Size = easeNS((1.2 + i * 0.4) * s, (4.5 + i * 1.3) * s, 3), Transparency = fadeOut(0.3 + i * 0.08),
				Lifetime = rnd(0.25, 0.3), Speed = rnd(0, 0), ZOffset = 1.5, Rotation = rnd(0, 360),
			})
			layer(h, 1, {
				Texture = TEX.vortex, Color = ColorSequence.new(WHITE), LightEmission = 0.5, Brightness = 1.5,
				Size = easeNS((1 + i * 0.3) * s, (3.5 + i) * s, 3), Transparency = fadeOut(0.55),
				Lifetime = rnd(0.25, 0.3), Speed = rnd(0, 0), ZOffset = 1, Rotation = rnd(0, 360), RotSpeed = rnd(300, 420),
			})
		end)
	end
	-- air pushed out to both sides, halfway down the path
	local mid = origin + dir * length * 0.45
	local side = holder(CFrame.lookAt(mid, mid + dir), 2.5)
	for _, face in ipairs({ Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Top }) do
		layer(side, 3, {
			Texture = TEX.smoke, Color = ColorSequence.new(DUST), LightEmission = 0, Brightness = 1.2,
			Size = easeNS(0.8 * s, 2.8 * s, 3), Transparency = fadeInOut(0.72), Lifetime = rnd(0.45, 0.75),
			Speed = rnd(12 * s, 20 * s), Drag = 5, SpreadAngle = Vector2.new(30, 30), EmissionDirection = face,
			Rotation = rnd(0, 360), RotSpeed = rnd(-60, 60), ZOffset = -1,
		})
	end
end

function VFX.GroundDust(pos, radius, scale)
	scale = scale or 1
	radius = radius or 8
	-- a flat disc emitting from its rim outward = dust wave hugging the ground
	local disc = holder(CFrame.new(pos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), 3)
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.2, radius * 0.5, radius * 0.5)
	local ok = pcall(function()
		layer(disc, math.floor(22 * scale), {
			Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			Texture = TEX.smoke, Color = ColorSequence.new(DUST), LightEmission = 0, Brightness = 1.2,
			Size = easeNS(1.3 * scale, 4.2 * scale, 3), Transparency = fadeInOut(0.55), Lifetime = rnd(0.7, 1.2),
			Speed = rnd(radius * 2.5, radius * 4), Drag = 3.5, Acceleration = Vector3.new(0, 3, 0),
			Rotation = rnd(0, 360), RotSpeed = rnd(-50, 50), ZOffset = -1,
		})
		layer(disc, math.floor(14 * scale), {
			Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			Texture = TEX.spark, Color = ColorSequence.new(WHITE), LightEmission = 1, Brightness = 5,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, -2.6), NumberSequenceKeypoint.new(1, -0.6) }),
			Size = easeNS(0.6, 0.05, 2), Transparency = fadeOut(0), Lifetime = rnd(0.2, 0.35),
			Speed = rnd(radius * 6, radius * 9), Drag = 7, ZOffset = 2.5,
		})
	end)
	if not ok then -- emitter shapes unsupported: plain upward puff
		layer(disc, 10, {
			Texture = TEX.smoke, Color = ColorSequence.new(DUST), Size = easeNS(2, 6, 3),
			Transparency = fadeInOut(0.4), Lifetime = rnd(0.8, 1.2), Speed = rnd(10, 20), Drag = 3,
			SpreadAngle = Vector2.new(80, 80), EmissionDirection = Enum.NormalId.Top,
		})
	end
	VFX.Impact(pos + Vector3.new(0, 1, 0), Vector3.new(0, 1, 0), scale * 1.3)
end

function VFX.Charge(part, duration, scale)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then return end
	scale = scale or 1
	duration = duration or 0.45
	local att = Instance.new("Attachment")
	att.Parent = part
	Debris:AddItem(att, duration + 0.6)
	pcall(function()
		-- sparks pulled in from a sphere around the fist
		local e = Instance.new("ParticleEmitter")
		e.Shape = Enum.ParticleEmitterShape.Sphere
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
		e.Texture = TEX.spark
		e.Color = ColorSequence.new(WHITE)
		e.LightEmission = 1
		e.Brightness = 5
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = NumberSequence.new(-2.2)
		e.Size = easeNS(0.35 * scale, 0.1, 2)
		e.Transparency = fadeOut(0)
		e.Lifetime = rnd(0.18, 0.24)
		e.Speed = rnd(18 * scale, 26 * scale)
		e.Rate = 70 * scale
		e.ZOffset = 2.5
		e.Parent = att
		task.delay(duration, function() e.Enabled = false end)
	end)
	layer(att, 2, {
		Texture = TEX.implode, Color = ColorSequence.new(PALE), LightEmission = 0.8, Brightness = 2,
		Size = easeNS(5 * scale, 0.5 * scale, 2), Transparency = fadeOut(0.3),
		Lifetime = rnd(duration * 0.8, duration), Speed = rnd(0, 0), ZOffset = 3, Rotation = rnd(0, 360), RotSpeed = rnd(-90, 90),
	})
end

-- Hundred Fists: afterimage fists from both sides, a pop at every punch, a constant wind stream
-- in front and dust at the feet, then a closing burst. One event drives the whole barrage.
local TweenService = game:GetService("TweenService")

local function ghostFist(cf, size)
	local p = Instance.new("Part")
	p.Name = "Ghost"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = PALE
	p.Shape = Enum.PartType.Ball
	p.Size = size
	p.Transparency = 0.35
	p.CFrame = cf
	p.Parent = folder
	return p
end

function VFX.Barrage(root, hits, interval)
	if typeof(root) ~= "Instance" or not root:IsA("BasePart") then return end
	hits = hits or 12
	interval = interval or 0.08
	local total = hits * interval
	holder(root.CFrame, 0.1) -- makes sure the folder exists

	-- continuous layers that follow the player
	local front = Instance.new("Attachment")
	front.CFrame = CFrame.new(0, 0.3, -2)
	front.Parent = root
	local feet = Instance.new("Attachment")
	feet.CFrame = CFrame.new(0, -2.6, -0.5)
	feet.Parent = root
	Debris:AddItem(front, total + 1)
	Debris:AddItem(feet, total + 1.5)
	local streaks = layer(front, 0, {
		Texture = TEX.smoke, Color = ColorSequence.new(PALE), LightEmission = 0.5, Brightness = 2,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, -3), NumberSequenceKeypoint.new(1, -1.8) }),
		Size = easeNS(0.5, 0.2, 2), Transparency = fadeOut(0.45), Lifetime = rnd(0.15, 0.25),
		Speed = rnd(45, 70), Drag = 6, SpreadAngle = Vector2.new(22, 16), EmissionDirection = Enum.NormalId.Front, ZOffset = 1.5,
	})
	streaks.Rate = 55
	local dustE = layer(feet, 0, {
		Texture = TEX.smoke, Color = ColorSequence.new(DUST), LightEmission = 0, Brightness = 1.2,
		Size = easeNS(0.8, 2.6, 3), Transparency = fadeInOut(0.72), Lifetime = rnd(0.5, 0.8),
		Speed = rnd(6, 10), Drag = 4, SpreadAngle = Vector2.new(70, 20), EmissionDirection = Enum.NormalId.Back,
		Rotation = rnd(0, 360), RotSpeed = rnd(-50, 50), ZOffset = -1,
	})
	dustE.Rate = 14

	task.spawn(function()
		for i = 1, hits do
			if not root.Parent then break end
			local cf = root.CFrame
			local right = i % 2 == 1
			-- 2 afterimage fists per beat, shooting forward from the punching side
			for g = 1, 2 do
				local x = (right and 1 or -1) * (0.6 + math.random() * 0.9)
				local y = 0.2 + (math.random() - 0.5) * 1.6
				local from = cf * CFrame.new(x, y, -1.2 - g * 0.3)
				local to = cf * CFrame.new(x * 0.6, y, -4.2 - math.random() * 0.8)
				local fist = ghostFist(from, Vector3.new(1.1, 1.1, 1.1))
				TweenService:Create(fist, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					CFrame = to, Size = Vector3.new(0.8, 0.8, 2.4), Transparency = 1,
				}):Play()
				Debris:AddItem(fist, 0.14)
			end
			-- pop where this punch lands
			local at = (cf * CFrame.new((right and 0.5 or -0.5) + (math.random() - 0.5), 0.3 + (math.random() - 0.5) * 1.4, -4)).Position
			local h = holder(CFrame.lookAt(at, at + cf.LookVector), 0.8)
			layer(h, 1, {
				Texture = TEX.core, Color = ColorSequence.new(WHITE), LightEmission = 1, Brightness = 1.8,
				Size = easeNS(1.4, 0.3, 2), Transparency = fadeOut(0.1), Lifetime = rnd(0.08, 0.1),
				Speed = rnd(0, 0), ZOffset = 4, Rotation = rnd(0, 360),
			})
			layer(h, 1, {
				Texture = TEX.shock, Color = ColorSequence.new(PALE), LightEmission = 0.5, Brightness = 2,
				Size = easeNS(0.6, 3.4, 3), Transparency = fadeOut(0.25), Lifetime = rnd(0.16, 0.2),
				Speed = rnd(0, 0), ZOffset = 3, Rotation = rnd(0, 360),
			})
			layer(h, 3, {
				Texture = TEX.spark, Color = ColorSequence.new(WHITE), LightEmission = 1, Brightness = 6,
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, -2.4), NumberSequenceKeypoint.new(1, -0.5) }),
				Size = easeNS(0.35, 0.05, 2), Transparency = fadeOut(0), Lifetime = rnd(0.14, 0.22),
				Speed = rnd(30, 50), Drag = 9, SpreadAngle = Vector2.new(60, 60), EmissionDirection = Enum.NormalId.Front, ZOffset = 2.5,
			})
			task.wait(interval)
		end
		streaks.Enabled = false
		dustE.Enabled = false
		if root.Parent then
			local cf = root.CFrame
			VFX.Impact((cf * CFrame.new(0, 0.3, -4.5)).Position, cf.LookVector, 1.6)
			VFX.WindCone(cf.Position, cf.LookVector, 10, 1.1)
		end
	end)
end

---------------------------------------------------------------- motion helpers
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")

local ghostFolder
local function ghosts()
	if not ghostFolder or not ghostFolder.Parent then
		ghostFolder = workspace:FindFirstChild("FistVFXGhosts") or Instance.new("Folder")
		ghostFolder.Name = "FistVFXGhosts"
		ghostFolder.Parent = workspace
	end
	return ghostFolder
end

-- white motion trails on both fists (smears every swing so motion reads smooth)
local trailCache = setmetatable({}, { __mode = "k" })
local function handTrails(character)
	if trailCache[character] then return trailCache[character] end
	local list = {}
	for _, n in ipairs({ "RightHand", "LeftHand", "Right Arm", "Left Arm" }) do
		local hand = character:FindFirstChild(n)
		if hand and hand:IsA("BasePart") then
			local len = n:find("Arm") and 0.9 or 0.35
			local a0 = Instance.new("Attachment")
			a0.Name = "FistTrail0"
			a0.Position = Vector3.new(0, len, 0)
			a0.Parent = hand
			local a1 = Instance.new("Attachment")
			a1.Name = "FistTrail1"
			a1.Position = Vector3.new(0, -len, 0)
			a1.Parent = hand
			local t = Instance.new("Trail")
			t.Attachment0, t.Attachment1 = a0, a1
			t.Color = ColorSequence.new(WHITE, PALE)
			t.LightEmission = 0.7
			t.Brightness = 2
			t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
			t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })
			t.Lifetime = 0.16
			t.MinLength = 0.05
			t.FaceCamera = true
			t.Enabled = false
			t.Parent = hand
			table.insert(list, t)
		end
	end
	trailCache[character] = list
	return list
end

function VFX.Trails(character, duration)
	if typeof(character) ~= "Instance" then return end
	local list = handTrails(character)
	local token = {}
	trailCache[list] = token
	for _, t in ipairs(list) do t.Enabled = true end
	task.delay(duration or 0.4, function()
		if trailCache[list] ~= token then return end -- a newer move kept them on
		for _, t in ipairs(list) do if t.Parent then t.Enabled = false end end
	end)
end

-- translucent white copy of the body that fades out where it was (dash afterimage)
function VFX.Afterimage(character, fade)
	if typeof(character) ~= "Instance" then return end
	fade = fade or 0.3
	for _, part in ipairs(character:GetChildren()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 1 then
			local ok, g = pcall(function() return part:Clone() end)
			if ok and g then
				for _, ch in ipairs(g:GetChildren()) do
					if not ch:IsA("SpecialMesh") then ch:Destroy() end
				end
				g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch, g.CastShadow = true, false, false, false, false
				g.Material = Enum.Material.Neon
				g.Color = PALE
				pcall(function() (g :: any).TextureID = "" end)
				g.Transparency = 0.55
				g.CFrame = part.CFrame
				g.Parent = ghosts()
				TweenService:Create(g, TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
				Debris:AddItem(g, fade + 0.05)
			end
		end
	end
end

-- flat shock ring lying on the ground (particle facing up)
function VFX.GroundRing(pos, size, life, scale)
	scale = scale or 1
	local h = holder(CFrame.new(pos + Vector3.new(0, 0.25, 0)), (life or 0.4) + 0.3)
	layer(h, 1, {
		Texture = TEX.shock, Color = ColorSequence.new(PALE), LightEmission = 0.5, Brightness = 2,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular, EmissionDirection = Enum.NormalId.Top,
		Speed = rnd(0.01, 0.01), Size = easeNS(1 * scale, (size or 10) * scale, 3), Transparency = fadeOut(0.2),
		Lifetime = rnd(life or 0.4, life or 0.4), ZOffset = 0.5, Rotation = rnd(0, 360),
	})
end

-- rising streaks around the body while charging (aura)
function VFX.Aura(root, duration, scale)
	if typeof(root) ~= "Instance" then return end
	scale = scale or 1
	local att = Instance.new("Attachment")
	att.CFrame = CFrame.new(0, -2.4, 0)
	att.Parent = root
	Debris:AddItem(att, duration + 0.8)
	local up = layer(att, 0, {
		Texture = TEX.smoke, Color = ColorSequence.new(PALE), LightEmission = 0.6, Brightness = 2,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, -2.6), NumberSequenceKeypoint.new(1, -1.6) }),
		Size = easeNS(0.7 * scale, 0.3 * scale, 2), Transparency = fadeInOut(0.4, 0.2), Lifetime = rnd(0.35, 0.55),
		Speed = rnd(14, 22), SpreadAngle = Vector2.new(6, 6), EmissionDirection = Enum.NormalId.Top, ZOffset = 1,
	})
	pcall(function()
		up.Shape = Enum.ParticleEmitterShape.Disc
		up.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	end)
	up.Rate = 45 * scale
	local dust = layer(att, 0, {
		Texture = TEX.smoke, Color = ColorSequence.new(DUST), LightEmission = 0, Brightness = 1.2,
		Size = easeNS(1 * scale, 2.8 * scale, 3), Transparency = fadeInOut(0.7), Lifetime = rnd(0.6, 1),
		Speed = rnd(5, 9), Drag = 3, SpreadAngle = Vector2.new(85, 10), EmissionDirection = Enum.NormalId.Top,
		Rotation = rnd(0, 360), RotSpeed = rnd(-60, 60), ZOffset = -1,
	})
	dust.Rate = 16 * scale
	task.delay(duration, function()
		up.Enabled = false
		dust.Enabled = false
	end)
end

-- camera kick for the local player only (FOV punch), never a white-out
local fovBusy = false
function VFX.FovKick(owner, amount, time)
	if owner ~= Players.LocalPlayer or fovBusy then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	fovBusy = true
	local base = cam.FieldOfView
	TweenService:Create(cam, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = base + amount }):Play()
	task.delay(0.07, function()
		local tw = TweenService:Create(cam, TweenInfo.new(time or 0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { FieldOfView = base })
		tw:Play()
		tw.Completed:Wait()
		fovBusy = false
	end)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Brightness = math.min(0.08, amount * 0.008)
	cc.Contrast = 0.1
	cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.25), { Brightness = 0, Contrast = 0 }):Play()
	Debris:AddItem(cc, 0.3)
end

---------------------------------------------------------------- full skill timelines
-- Called once when a move starts; timings match FistAnimator and the server's hit timing.
local function at(t, f) task.delay(t, function() pcall(f) end) end

function VFX.Skill(key, root, extra)
	if typeof(root) ~= "Instance" or not root:IsA("BasePart") then return end
	local character = root.Parent
	local owner = character and Players:GetPlayerFromCharacter(character)
	local function look() local l = root.CFrame.LookVector return Vector3.new(l.X, 0, l.Z).Unit end
	local function feet() return root.Position - Vector3.new(0, 2.6, 0) end

	if key == "Punch" then
		local finisher = extra == true
		local hitT = finisher and 0.18 or 0.08
		VFX.Trails(character, finisher and 0.45 or 0.28)
		at(hitT - 0.02, function()
			VFX.WindCone(root.Position + look(), look(), finisher and 10 or 6, finisher and 1.1 or 0.6)
			if finisher then
				VFX.Afterimage(character, 0.25)
				VFX.GroundRing(feet(), 9, 0.35, 1)
				VFX.FovKick(owner, 4, 0.3)
			end
		end)

	elseif key == "Z" then -- dash jab: afterimages along the dash, skid dust, big pop
		VFX.Trails(character, 0.5)
		for i = 0, 1 do at(i * 0.07, function() VFX.Afterimage(character, 0.28) end) end
		at(0.02, function() VFX.Impact(feet() + Vector3.new(0, 0.6, 0), -look(), 0.7) end)
		at(0.13, function()
			VFX.WindCone(root.Position, look(), 14, 1.2)
			VFX.Impact(root.Position + look() * 4, look(), 1.5)
			VFX.GroundRing(feet() + look() * 2, 10, 0.35, 1)
			VFX.FovKick(owner, 5, 0.3)
		end)

	elseif key == "X" then -- uppercut: crouch dust, rising vortex column, ring, follow-through glow
		VFX.Trails(character, 0.6)
		VFX.GroundRing(feet(), 7, 0.3, 1)
		at(0.0, function() VFX.Impact(feet() + Vector3.new(0, 0.5, 0), Vector3.new(0, 1, 0), 0.8) end)
		at(0.12, function()
			local front = root.Position + look() * 3
			VFX.WindCone(front - Vector3.new(0, 2, 0), (look() * 0.25 + Vector3.new(0, 1, 0)).Unit, 14, 1.2)
			VFX.Impact(front + Vector3.new(0, 1.5, 0), Vector3.new(0, 1, 0), 1.5)
			VFX.Afterimage(character, 0.3)
			VFX.FovKick(owner, 5, 0.35)
		end)
		at(0.2, function() VFX.GroundRing(feet() + look() * 3, 12, 0.4, 1) end)

	elseif key == "C" then -- hundred fists: barrage + trails + pulsing ground rings
		local hits, interval = tonumber(extra) or 12, 0.08
		VFX.Trails(character, 0.06 + hits * interval + 0.4)
		at(0.06, function() VFX.Barrage(root, hits, interval) end)
		for i = 1, hits, 4 do
			at(0.06 + i * interval, function() VFX.GroundRing(feet() + look() * 2.5, 8, 0.3, 0.9) end)
		end
		at(0.06 + hits * interval + 0.05, function()
			VFX.GroundRing(feet() + look() * 3, 13, 0.45, 1)
			VFX.FovKick(owner, 6, 0.35)
		end)

	elseif key == "V" then -- titan fist: aura + gathering energy, then the full release
		VFX.Trails(character, 1.0)
		VFX.Aura(root, 0.48, 1.2)
		VFX.GroundRing(feet(), 9, 0.5, 1)
		local arm = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm") or root
		VFX.Charge(arm, 0.45, 1.3)
		at(0.25, function() VFX.GroundRing(feet(), 7, 0.35, 1) end)
		at(0.5, function()
			local o, d = root.Position, look()
			VFX.Afterimage(character, 0.35)
			VFX.WindCone(o, d, 26, 2.1)
			VFX.Impact(o + d * 4.5, d, 2.6)
			VFX.GroundRing(feet() + d * 3, 18, 0.5, 1)
			VFX.GroundDust(feet() + d * 10, 8, 1)
			VFX.FovKick(owner, 10, 0.5)
		end)
		at(0.6, function() VFX.Afterimage(character, 0.3) end)

	elseif key == "F" then -- quake stomp: lift-off dust, then a layered ground explosion
		VFX.Trails(character, 0.7)
		VFX.Impact(feet() + Vector3.new(0, 0.4, 0), Vector3.new(0, 1, 0), 0.7)
		at(0.25, function()
			local g = feet()
			VFX.GroundDust(g, 12, 1.6)
			VFX.GroundRing(g, 26, 0.55, 1)
			VFX.FovKick(owner, 7, 0.45)
		end)
		at(0.31, function() VFX.GroundRing(feet(), 18, 0.45, 1) end)
		at(0.38, function() VFX.GroundRing(feet(), 34, 0.6, 1) end)
	end
end

-- safety cap so phones never stutter: skip new effects while too many are still alive
VFX.MaxAlive = 40

-- dispatch from the FistVFX RemoteEvent
function VFX.Handle(kind, ...)
	-- whole-skill timelines always run (one per move); loose extras are dropped when busy
	if kind ~= "Skill" and folder and folder.Parent and #folder:GetChildren() >= VFX.MaxAlive then return end
	local f = VFX[kind]
	if typeof(f) == "function" and kind ~= "Handle" then
		local ok, err = pcall(f, ...)
		if not ok then warn("FistVFX", kind, err) end
	end
end

return VFX
