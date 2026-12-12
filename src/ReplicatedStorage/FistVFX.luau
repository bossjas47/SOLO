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
		Texture = TEX.core, Color = ColorSequence.new(WHITE), LightEmission = 1, Brightness = 3,
		Size = easeNS(3.2 * s, 0.6 * s, 2), Transparency = fadeOut(0.05), Lifetime = rnd(0.1, 0.14),
		Speed = rnd(0, 0), ZOffset = 4, Rotation = rnd(0, 360),
	})
	-- L2 star flare
	layer(h, 2, {
		Texture = TEX.spark, Color = ColorSequence.new(WHITE), LightEmission = 1, Brightness = 5,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.15, 4.2 * s), NumberSequenceKeypoint.new(1, 0) }),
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
		Size = easeNS(1.2 * s, 4.2 * s, 3), Transparency = fadeInOut(0.45), Lifetime = rnd(0.55, 0.9),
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
			Size = easeNS(1 * s, 3.6 * s, 3), Transparency = fadeInOut(0.55), Lifetime = rnd(0.5, 0.85),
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
			Size = easeNS(1.5 * scale, 5 * scale, 3), Transparency = fadeInOut(0.4), Lifetime = rnd(0.8, 1.3),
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
		Size = easeNS(1, 3.2, 3), Transparency = fadeInOut(0.55), Lifetime = rnd(0.6, 0.9),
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
				Texture = TEX.core, Color = ColorSequence.new(WHITE), LightEmission = 1, Brightness = 3,
				Size = easeNS(1.8, 0.4, 2), Transparency = fadeOut(0.1), Lifetime = rnd(0.08, 0.1),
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

-- safety cap so phones never stutter: skip new effects while too many are still alive
VFX.MaxAlive = 40

-- dispatch from the FistVFX RemoteEvent
function VFX.Handle(kind, ...)
	if folder and folder.Parent and #folder:GetChildren() >= VFX.MaxAlive then return end
	local f = VFX[kind]
	if typeof(f) == "function" and kind ~= "Handle" then
		local ok, err = pcall(f, ...)
		if not ok then warn("FistVFX", kind, err) end
	end
end

return VFX
