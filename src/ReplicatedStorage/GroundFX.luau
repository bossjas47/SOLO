-- GroundFX: environment damage effects for heavy skills (server-side, everyone sees them).
--   Crater(pos, radius)            -- ring of rocks bursting out of the ground + dirt + dust
--   Trench(origin, dir, length)    -- line of rocks torn up along a path + dirt + dust
-- Rocks and dirt take the colour/material of whatever ground is under them.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local GroundFX = {}

GroundFX.Config = {
	DirtPerBurst = 10, -- flying dirt clods per burst
	RockLife = 1.6, -- seconds the rocks stay up before sinking
	DirtLife = 1.8,
}

local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local DEFAULT_COLOR = Color3.fromRGB(112, 86, 62) -- brown dirt

-- part materials that already look like ground; others fall back to brown dirt
local NATURAL = {}
for _, name in ipairs({ "Grass", "Sand", "Slate", "Rock", "Ground", "Mud", "Concrete", "Cobblestone",
	"Brick", "Granite", "Basalt", "Pebble", "LeafyGrass", "Sandstone", "Limestone" }) do
	local ok, m = pcall(function() return (Enum.Material :: any)[name] end)
	if ok and m then NATURAL[m] = true end
end

local function smooth(p)
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.LeftSurface, p.RightSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.FrontSurface, p.BackSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
end

local folder
local function fxFolder()
	if not folder or not folder.Parent then
		folder = workspace:FindFirstChild("GroundFX") or Instance.new("Folder")
		folder.Name = "GroundFX"
		folder.Parent = workspace
	end
	return folder
end
GroundFX.Folder = fxFolder

-- what is the ground below `pos`? returns position, colour, material (nil if nothing solid)
local function groundAt(pos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { fxFolder() }
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then table.insert(ignore, m) end
	end
	local dummies = workspace:FindFirstChild("TrainingDummies")
	if dummies then table.insert(ignore, dummies) end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), params)
	if not hit then return nil end
	local color, material = DEFAULT_COLOR, Enum.Material.Slate
	if hit.Instance:IsA("Terrain") then
		local ok, c = pcall(function() return workspace.Terrain:GetMaterialColor(hit.Material) end)
		if ok and c then color = c end
		if tostring(hit.Material):find("Grass") then color = DEFAULT_COLOR end
	elseif hit.Instance:IsA("BasePart") and NATURAL[hit.Instance.Material] then
		color, material = hit.Instance.Color, hit.Instance.Material
	end
	-- anything else (plastic baseplate, floors...) gets plain brown dirt and rock
	-- digging into grass shows the dirt underneath, not green rocks
	if material == Enum.Material.Grass or tostring(material):find("Grass") then
		color, material = DEFAULT_COLOR, Enum.Material.Slate
	end
	return hit.Position, color, material
end

local function vary(c, amount)
	local f = 1 + (math.random() * 2 - 1) * amount
	return Color3.new(math.clamp(c.R * f, 0, 1), math.clamp(c.G * f, 0, 1), math.clamp(c.B * f, 0, 1))
end

-- a rock that juts out of the ground, then sinks back in
local function rock(pos, color, material, size, tiltAway)
	local p = Instance.new("Part")
	p.Name = "Rock"
	smooth(p)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = material
	p.Color = vary(color, 0.12)
	p.Size = size
	local spin = CFrame.Angles(math.rad(math.random(-25, 25)), math.rad(math.random(0, 359)), math.rad(math.random(-25, 25)))
	local up = CFrame.new(pos + Vector3.new(0, size.Y * 0.25, 0)) * (tiltAway or CFrame.identity) * spin
	p.CFrame = up - Vector3.new(0, size.Y, 0)
	p.Parent = fxFolder()
	TweenService:Create(p, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = up }):Play()
	task.delay(GroundFX.Config.RockLife, function()
		if p.Parent then
			TweenService:Create(p, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = up - Vector3.new(0, size.Y * 1.2, 0),
			}):Play()
		end
	end)
	Debris:AddItem(p, GroundFX.Config.RockLife + 0.7)
end

-- clods of dirt thrown into the air
local function dirt(pos, color, material, count, power)
	for _ = 1, count do
		local p = Instance.new("Part")
		p.Name = "Dirt"
	smooth(p)
		p.CanCollide = false -- never pushes players around
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Material = material
		p.Color = vary(color, 0.18)
		local s = 0.4 + math.random() * 0.8
		p.Size = Vector3.new(s, s * (0.6 + math.random() * 0.5), s)
		p.CFrame = CFrame.new(pos + Vector3.new(math.random() - 0.5, 0.6, math.random() - 0.5))
			* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		p.Parent = fxFolder()
		local a = math.random() * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		p.AssemblyLinearVelocity = out * power * (0.4 + math.random() * 0.6) + Vector3.new(0, power * (0.8 + math.random() * 0.7), 0)
		p.AssemblyAngularVelocity = Vector3.new(math.random() * 20 - 10, math.random() * 20 - 10, math.random() * 20 - 10)
		TweenService:Create(p, TweenInfo.new(GroundFX.Config.DirtLife, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 1,
		}):Play()
		Debris:AddItem(p, GroundFX.Config.DirtLife)
	end
end

-- a puff of dust hugging the ground
local function dust(pos, color, size)
	local a = Instance.new("Part")
	a.Name = "Dust"
	a.Anchored, a.CanCollide, a.CanQuery, a.CanTouch = true, false, false, false
	a.Transparency = 1
	a.Size = Vector3.new(1, 1, 1)
	a.CFrame = CFrame.new(pos + Vector3.new(0, 0.5, 0))
	a.Parent = fxFolder()
	local e = Instance.new("ParticleEmitter")
	e.Texture = SMOKE_TEX
	e.Color = ColorSequence.new(vary(color, 0.05):Lerp(Color3.new(0.8, 0.78, 0.74), 0.35))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(1, size * 1.6) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(size * 1.5, size * 3)
	e.SpreadAngle = Vector2.new(80, 80)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -2, 0)
	e.Drag = 3
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Rate = 0
	e.Parent = a
	e:Emit(14)
	Debris:AddItem(a, 1.6)
end

function GroundFX.Crater(center, radius)
	local g, color, material = groundAt(center)
	if not g then return end
	local n = math.clamp(math.floor(radius * 1.2), 6, 14)
	for i = 1, n do
		local ang = (i / n) * math.pi * 2 + math.random() * 0.3
		local out = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local at = g + out * radius * (0.75 + math.random() * 0.25)
		local gy = select(1, groundAt(at)) or at
		local s = radius * 0.26 + math.random() * 1.0
		-- tilt each rock away from the centre
		local tilt = CFrame.fromAxisAngle(Vector3.new(0, 1, 0):Cross(out).Unit, math.rad(30))
		rock(gy, color, material, Vector3.new(s, s * 1.3, s * 0.8), tilt)
	end
	dirt(g, color, material, GroundFX.Config.DirtPerBurst + 4, 32)
	dust(g, color, radius)
end

function GroundFX.Trench(origin, dir, length)
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 1e-3 then return end
	dir = dir.Unit
	local side = dir:Cross(Vector3.new(0, 1, 0))
	local _, color, material = groundAt(origin)
	color = color or DEFAULT_COLOR
	material = material or Enum.Material.Slate
	local steps = math.max(3, math.floor(length / 3))
	for i = 1, steps do
		local d = (i / steps) * length
		task.delay(i * 0.025, function()
			for _, sgn in ipairs({ -1, 1 }) do
				local at = origin + dir * d + side * sgn * (1.4 + math.random() * 0.8)
				local g = groundAt(at)
				if g then
					local s = 1.2 + math.random() * 1.1 + d * 0.03
					local tilt = CFrame.fromAxisAngle(dir, math.rad(-25 * sgn))
					rock(g, color, material, Vector3.new(s, s * 1.2, s * 0.9), tilt)
				end
			end
			if i % 2 == 0 then
				local g = groundAt(origin + dir * d)
				if g then dirt(g, color, material, 3, 22) end
			end
		end)
	end
	local g = groundAt(origin + dir * 3)
	if g then dust(g, color, 3) end
	local tip = groundAt(origin + dir * length)
	if tip then dust(tip, color, 4) end
end

return GroundFX
