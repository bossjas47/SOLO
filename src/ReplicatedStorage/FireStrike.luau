-- FireStrike: meteors that fall from the sky and burst into a large fire explosion.
-- Server-side: require it from a Script and call FireStrike.Barrage(center, count).

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FireStrike = {}

FireStrike.Config = {
	SpawnHeight = 260,        -- studs above the target where a meteor appears
	FallTime = 1.6,           -- seconds from sky to ground
	MeteorSize = 7,
	BlastRadius = 34,
	Damage = false,           -- true = the Explosion kills players and breaks joints
	ScatterRadius = 70,       -- how far targets spread from the barrage centre
	Interval = 0.45,          -- seconds between meteors in a barrage
}

local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds"
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local SPARK_TEX = "rbxasset://textures/particles/sparkles_main.dds"

local YELLOW = Color3.fromRGB(255, 236, 140)
local ORANGE = Color3.fromRGB(255, 128, 32)
local RED = Color3.fromRGB(200, 36, 18)
local SOOT = Color3.fromRGB(40, 34, 30)

-- client camera shake signal
local shakeEvent = ReplicatedStorage:FindFirstChild("ExplosionShake") :: RemoteEvent?
if not shakeEvent then
	local e = Instance.new("RemoteEvent")
	e.Name = "ExplosionShake"
	e.Parent = ReplicatedStorage
	shakeEvent = e
end

local effects = workspace:FindFirstChild("FireStrikeFX") or Instance.new("Folder")
effects.Name = "FireStrikeFX"
effects.Parent = workspace

local function fxPart(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	if shape then
		p.Shape = shape
	end
	p.Parent = effects
	return p
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.LightEmission = 1
	e.SpreadAngle = Vector2.new(180, 180)
	for k, v in pairs(props) do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function colorSeq(...: Color3): ColorSequence
	local colors = { ... }
	local keys = {}
	for i, c in ipairs(colors) do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	return ColorSequence.new(keys)
end

local function numSeq(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in ipairs(points) do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(keys)
end

-- Ground height under a point (terrain or parts), ignoring our own effects
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.FilterDescendantsInstances = { effects }

local function groundAt(x: number, z: number): Vector3
	local hit = workspace:Raycast(Vector3.new(x, 1000, z), Vector3.new(0, -2000, 0), rayParams)
	return hit and hit.Position or Vector3.new(x, 0, z)
end

---------------------------------------------------------------- explosion
function FireStrike.Explode(pos: Vector3)
	local cfg = FireStrike.Config
	local r = cfg.BlastRadius

	-- physics / damage: only when Damage is on (RuStudio's Explosion kills humanoids even with
	-- DestroyJointRadiusPercent = 0, so it must not exist at all for a visual-only blast)
	if cfg.Damage then
		local boom = Instance.new("Explosion")
		boom.Position = pos
		boom.BlastRadius = r
		boom.BlastPressure = 600000
		boom.DestroyJointRadiusPercent = 1
		boom.ExplosionType = Enum.ExplosionType.NoCraters
		boom.Visible = false
		boom.Parent = workspace
	end

	-- core fireball: expands fast, shifts yellow -> red, fades
	local core = fxPart(Vector3.one * 4, CFrame.new(pos), YELLOW, Enum.PartType.Ball)
	TweenService:Create(core, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Size = Vector3.one * r * 1.4,
		Color = ORANGE,
	}):Play()
	TweenService:Create(core, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
		Color = RED,
	}):Play()

	-- outer heat shell
	local shell = fxPart(Vector3.one * 6, CFrame.new(pos), ORANGE, Enum.PartType.Ball)
	shell.Transparency = 0.5
	TweenService:Create(shell, TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.one * r * 2.2,
		Transparency = 1,
	}):Play()

	-- ground shockwave ring
	local ring = fxPart(Vector3.new(0.6, 8, 8), CFrame.new(pos + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), YELLOW, Enum.PartType.Cylinder)
	ring.Transparency = 0.2
	TweenService:Create(ring, TweenInfo.new(0.8, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.6, r * 4, r * 4),
		Transparency = 1,
		Color = RED,
	}):Play()

	-- flash of light
	local holder = fxPart(Vector3.one, CFrame.new(pos + Vector3.new(0, 3, 0)), ORANGE)
	holder.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = ORANGE
	light.Range = 60
	light.Brightness = 10
	light.Parent = holder
	TweenService:Create(light, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()

	-- particle bursts
	local fire = emitter(holder, {
		Texture = FIRE_TEX,
		Color = colorSeq(YELLOW, ORANGE, RED),
		Size = numSeq({ { 0, 8 }, { 0.4, 16 }, { 1, 4 } }),
		Transparency = numSeq({ { 0, 0.1 }, { 0.7, 0.4 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.7, 1.4),
		Speed = NumberRange.new(20, 55),
		Drag = 4,
		Acceleration = Vector3.new(0, 18, 0),
		RotSpeed = NumberRange.new(-90, 90),
		Rotation = NumberRange.new(0, 360),
	})
	local smoke = emitter(holder, {
		Texture = SMOKE_TEX,
		Color = colorSeq(Color3.fromRGB(90, 70, 60), SOOT),
		LightEmission = 0,
		Size = numSeq({ { 0, 10 }, { 1, 30 } }),
		Transparency = numSeq({ { 0, 0.3 }, { 1, 1 } }),
		Lifetime = NumberRange.new(2.5, 4.5),
		Speed = NumberRange.new(10, 28),
		Drag = 2,
		Acceleration = Vector3.new(0, 10, 0),
		RotSpeed = NumberRange.new(-30, 30),
		Rotation = NumberRange.new(0, 360),
	})
	local sparks = emitter(holder, {
		Texture = SPARK_TEX,
		Color = colorSeq(YELLOW, ORANGE),
		Size = numSeq({ { 0, 1.4 }, { 1, 0 } }),
		Lifetime = NumberRange.new(1, 2),
		Speed = NumberRange.new(60, 120),
		Acceleration = Vector3.new(0, -90, 0),
		SpreadAngle = Vector2.new(70, 70),
		EmissionDirection = Enum.NormalId.Top,
	})
	fire:Emit(70)
	smoke:Emit(35)
	sparks:Emit(90)

	-- flaming debris chunks thrown outward
	for _ = 1, 10 do
		local chunk = Instance.new("Part")
		chunk.Size = Vector3.new(1.4, 1.4, 1.4) * (0.6 + math.random() * 0.9)
		chunk.Material = Enum.Material.Basalt
		chunk.Color = SOOT
		chunk.CanQuery = false
		chunk.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
		chunk.Parent = effects
		local dir = Vector3.new(math.random() - 0.5, 0.7 + math.random(), math.random() - 0.5).Unit
		chunk.AssemblyLinearVelocity = dir * (50 + math.random() * 50)
		chunk.AssemblyAngularVelocity = Vector3.new(math.random(), math.random(), math.random()) * 20
		local f = Instance.new("Fire")
		f.Size = 3
		f.Heat = 6
		f.Parent = chunk
		Debris:AddItem(chunk, 4 + math.random() * 2)
	end

	-- scorch mark that slowly fades
	local scorch = Instance.new("Part")
	scorch.Anchored = true
	scorch.CanCollide = false
	scorch.CanQuery = false
	scorch.Material = Enum.Material.SmoothPlastic
	scorch.Color = Color3.fromRGB(12, 10, 8)
	scorch.Shape = Enum.PartType.Cylinder
	scorch.Size = Vector3.new(0.2, r * 1.2, r * 1.2)
	scorch.CFrame = CFrame.new(pos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
	scorch.Parent = effects
	local embers = Instance.new("Fire")
	embers.Size = 8
	embers.Heat = 10
	embers.Parent = scorch
	task.delay(5, function()
		embers.Enabled = false
		TweenService:Create(scorch, TweenInfo.new(6), { Transparency = 1 }):Play()
	end)

	Debris:AddItem(core, 1.2)
	Debris:AddItem(shell, 1)
	Debris:AddItem(ring, 1)
	Debris:AddItem(holder, 5)
	Debris:AddItem(scorch, 12)

	if shakeEvent then
		shakeEvent:FireAllClients(pos, r)
	end
end

---------------------------------------------------------------- meteor
-- onImpact (optional) runs right after the explosion, e.g. to apply skill damage
function FireStrike.Meteor(target: Vector3, onImpact: ((Vector3) -> ())?)
	local cfg = FireStrike.Config
	local start = target + Vector3.new((math.random() - 0.5) * 120, cfg.SpawnHeight, (math.random() - 0.5) * 120)

	local rock = fxPart(Vector3.one * cfg.MeteorSize, CFrame.new(start), ORANGE, Enum.PartType.Ball)
	local glow = Instance.new("PointLight")
	glow.Color = ORANGE
	glow.Range = 30
	glow.Brightness = 4
	glow.Parent = rock
	local flame = Instance.new("Fire")
	flame.Size = cfg.MeteorSize * 2
	flame.Heat = 25
	flame.Color = ORANGE
	flame.SecondaryColor = RED
	flame.Parent = rock

	-- fiery trail
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(cfg.MeteorSize / 2, 0, 0)
	a0.Parent = rock
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(-cfg.MeteorSize / 2, 0, 0)
	a1.Parent = rock
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.7
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Color = colorSeq(YELLOW, ORANGE, RED)
	trail.Transparency = numSeq({ { 0, 0 }, { 1, 1 } })
	trail.WidthScale = numSeq({ { 0, 1 }, { 1, 0.1 } })
	trail.Parent = rock

	local tail = emitter(rock, {
		Texture = FIRE_TEX,
		Enabled = true,
		Rate = 80,
		Color = colorSeq(YELLOW, ORANGE, RED),
		Size = numSeq({ { 0, cfg.MeteorSize * 1.2 }, { 1, 1 } }),
		Transparency = numSeq({ { 0, 0.2 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(2, 6),
		SpreadAngle = Vector2.new(25, 25),
	})
	tail.Enabled = true

	-- accelerate toward the target
	local elapsed = 0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		local t = math.min(elapsed / cfg.FallTime, 1)
		local pos = start:Lerp(target, t * t)
		rock.CFrame = CFrame.lookAt(pos, target)
		if t >= 1 then
			conn:Disconnect()
			rock:Destroy()
			FireStrike.Explode(target)
			if onImpact then
				task.spawn(onImpact, target)
			end
		end
	end)
end

-- Rain `count` meteors around `center`, one after another
function FireStrike.Barrage(center: Vector3, count: number?)
	local cfg = FireStrike.Config
	for i = 1, count or 5 do
		local angle = math.random() * math.pi * 2
		local dist = math.sqrt(math.random()) * cfg.ScatterRadius
		local x, z = center.X + math.cos(angle) * dist, center.Z + math.sin(angle) * dist
		FireStrike.Meteor(groundAt(x, z))
		if i < (count or 5) then
			task.wait(cfg.Interval)
		end
	end
end

return FireStrike
