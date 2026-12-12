-- ForestBuilder: forest with clearings around the spawn/training area, built from anchored parts.
-- Dense groves and open clearings alternate (driven by a noise map), with 4 tall tree types mixed:
--   Pine (tiered), Oak (broad round crown), Birch (slim white trunk), Cypress (very tall column).
-- Deterministic: the same Seed always gives the same forest.
--
--   ForestBuilder.Plan()                -> list of spots (trees, bushes, rocks, logs)
--   ForestBuilder.Build(from, to)       -> builds spots [from, to] into workspace.Forest
--   ForestBuilder.BuildAll(yieldEvery)  -> builds everything, yielding so the game never freezes

local ForestBuilder = {}

ForestBuilder.Config = {
	Seed = 2026,
	Center = Vector3.new(-15, 0, -15), -- middle of the spawn / training clearing
	ClearRadius = 80, -- open field around the spawn and dummies
	OuterRadius = 240, -- how far the forest reaches
	Spacing = 15, -- grid step for tree candidates (smaller = denser)
	NoiseScale = 85, -- size of groves and clearings (bigger = larger patches)
	GroundY = 0, -- top of the Baseplate
}

local C = ForestBuilder.Config

local GREEN = {
	pine = { Color3.fromRGB(38, 78, 48), Color3.fromRGB(44, 88, 52), Color3.fromRGB(33, 70, 44) },
	oak = { Color3.fromRGB(72, 120, 52), Color3.fromRGB(82, 132, 58), Color3.fromRGB(64, 110, 46) },
	birch = { Color3.fromRGB(128, 170, 72), Color3.fromRGB(142, 178, 80), Color3.fromRGB(116, 160, 66) },
	cypress = { Color3.fromRGB(30, 66, 44), Color3.fromRGB(36, 74, 48) },
	bush = { Color3.fromRGB(60, 104, 50), Color3.fromRGB(74, 118, 56) },
}
local BARK = {
	pine = Color3.fromRGB(92, 64, 44),
	oak = Color3.fromRGB(86, 62, 42),
	birch = Color3.fromRGB(232, 228, 216),
	cypress = Color3.fromRGB(104, 58, 40),
}

local function forestFolder()
	local f = workspace:FindFirstChild("Forest")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Forest"
		f.Parent = workspace
	end
	return f
end

local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

-- leaves never block movement or skills; trunks do
-- (a Ball part is always a perfect sphere, so ellipsoids use a block + sphere mesh)
local function leaf(parent, size, cf, color)
	local p = part(parent, {
		Name = "Leaves", Size = size, CFrame = cf, Color = color,
		Material = Enum.Material.Grass, CanCollide = false, CanQuery = false, CanTouch = false,
	})
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

local function trunk(parent, base, height, width, color, material)
	-- a vertical cylinder: cylinders point along X, so roll it up
	return part(parent, {
		Name = "Trunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, width, width),
		CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color, Material = material or Enum.Material.Wood,
	})
end

---------------------------------------------------------------- tree types
local builders = {}

builders.Pine = function(model, base, rng, s)
	local h = (42 + rng:NextNumber() * 18) * s
	local w = 2.4 * s
	trunk(model, base, h * 0.55, w, BARK.pine)
	-- overlapping flattened tiers, wide at the bottom, narrowing to a point
	local tiers = 7
	for i = 1, tiers do
		local k = (i - 1) / (tiers - 1) -- 0 bottom .. 1 top
		local radius = (12 - 9 * k) * s
		local y = h * (0.26 + 0.66 * k)
		leaf(model, Vector3.new(radius * 2, 9 * s, radius * 2),
			CFrame.new(base + Vector3.new(0, y, 0)) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 359)), 0),
			GREEN.pine[rng:NextInteger(1, #GREEN.pine)])
	end
	leaf(model, Vector3.new(4.5, 8, 4.5) * s, CFrame.new(base + Vector3.new(0, h * 0.95, 0)), GREEN.pine[1])
	return h
end

builders.Oak = function(model, base, rng, s)
	local h = (34 + rng:NextNumber() * 10) * s
	local w = 3.6 * s
	trunk(model, base, h * 0.6, w, BARK.oak)
	-- two thick branches angled out
	for i = 1, 2 do
		local a = math.rad(rng:NextInteger(0, 359) + i * 180)
		local len = 12 * s
		local from = base + Vector3.new(0, h * 0.45, 0)
		local dir = Vector3.new(math.cos(a), 1.1, math.sin(a)).Unit
		part(model, {
			Name = "Branch", Size = Vector3.new(1.8 * s, 1.8 * s, len), Color = BARK.oak, Material = Enum.Material.Wood,
			CFrame = CFrame.lookAt(from + dir * len / 2, from + dir * len), CanQuery = false,
		})
	end
	-- broad round crown from overlapping balls
	local crown = base + Vector3.new(0, h * 0.8, 0)
	leaf(model, Vector3.new(24, 17, 24) * s, CFrame.new(crown), GREEN.oak[1])
	for _ = 1, 6 do
		local a = rng:NextNumber(0, math.pi * 2)
		local off = Vector3.new(math.cos(a) * 7, rng:NextNumber(-2, 4), math.sin(a) * 7) * s
		local r = (13 + rng:NextNumber() * 5) * s
		leaf(model, Vector3.new(r, r * 0.75, r), CFrame.new(crown + off), GREEN.oak[rng:NextInteger(1, #GREEN.oak)])
	end
	return h
end

builders.Birch = function(model, base, rng, s)
	local h = (46 + rng:NextNumber() * 14) * s
	local w = 1.6 * s
	trunk(model, base, h * 0.82, w, BARK.birch, Enum.Material.SmoothPlastic)
	-- dark bark marks
	for i = 1, 4 do
		local y = h * (0.12 + i * 0.15)
		part(model, {
			Name = "Mark", Size = Vector3.new(w * 1.04, 0.35 * s, w * 0.6), Color = Color3.fromRGB(40, 38, 36),
			Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CanTouch = false,
			CFrame = CFrame.new(base + Vector3.new(0, y, 0)) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 359)), 0),
		})
	end
	-- light airy crown high up
	local top = base + Vector3.new(0, h * 0.72, 0)
	leaf(model, Vector3.new(11, 18, 11) * s, CFrame.new(top), GREEN.birch[1])
	for i = 1, 4 do
		local a = rng:NextNumber(0, math.pi * 2)
		local off = Vector3.new(math.cos(a) * 3.5, (i - 2.5) * 3.5, math.sin(a) * 3.5) * s
		leaf(model, Vector3.new(8.5, 11, 8.5) * s, CFrame.new(top + off), GREEN.birch[rng:NextInteger(1, #GREEN.birch)])
	end
	return h
end

builders.Cypress = function(model, base, rng, s)
	local h = (62 + rng:NextNumber() * 18) * s
	local w = 3 * s
	trunk(model, base, h * 0.3, w, BARK.cypress)
	-- tall narrow column of foliage
	local col = GREEN.cypress[rng:NextInteger(1, #GREEN.cypress)]
	leaf(model, Vector3.new(11, h * 0.72, 11) * Vector3.new(s, 1, s), CFrame.new(base + Vector3.new(0, h * 0.58, 0)), col)
	leaf(model, Vector3.new(8, h * 0.32, 8) * Vector3.new(s, 1, s), CFrame.new(base + Vector3.new(0, h * 0.86, 0)), col)
	return h
end

local function bush(model, base, rng)
	for _ = 1, rng:NextInteger(2, 3) do
		local r = rng:NextNumber(4, 7)
		leaf(model, Vector3.new(r, r * 0.7, r), CFrame.new(base + Vector3.new(rng:NextNumber(-2, 2), r * 0.25, rng:NextNumber(-2, 2))),
			GREEN.bush[rng:NextInteger(1, #GREEN.bush)])
	end
end

local function rock(model, base, rng)
	local s = rng:NextNumber(3, 7)
	part(model, {
		Name = "Rock", Size = Vector3.new(s, s * 0.7, s * 1.2), Material = Enum.Material.Slate,
		Color = Color3.fromRGB(110 + rng:NextInteger(-12, 12), 110 + rng:NextInteger(-12, 12), 108),
		CFrame = CFrame.new(base + Vector3.new(0, s * 0.2, 0))
			* CFrame.Angles(math.rad(rng:NextInteger(-15, 15)), math.rad(rng:NextInteger(0, 359)), math.rad(rng:NextInteger(-15, 15))),
	})
end

local function log(model, base, rng)
	local len = rng:NextNumber(14, 22)
	part(model, {
		Name = "Log", Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, 2.6, 2.6), Material = Enum.Material.Wood,
		Color = BARK.oak, CFrame = CFrame.new(base + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 359)), 0),
	})
end

---------------------------------------------------------------- layout
local TYPES = { "Pine", "Oak", "Birch", "Cypress" }

-- density 0..1 at a point: 0 = clearing, 1 = thick grove
local function density(x, z)
	local d = Vector2.new(x - C.Center.X, z - C.Center.Z).Magnitude
	if d < C.ClearRadius or d > C.OuterRadius then return 0 end
	local n = math.noise(x / C.NoiseScale, z / C.NoiseScale, C.Seed % 997 + 0.5)
	local edge = math.clamp((d - C.ClearRadius) / 25, 0, 1) -- trees thicken away from the field
	return math.clamp((n + 0.08) * 2.4, 0, 1) * edge
end

function ForestBuilder.Plan()
	local rng = Random.new(C.Seed)
	local spots = {}
	local r = C.OuterRadius
	for gx = -r, r, C.Spacing do
		for gz = -r, r, C.Spacing do
			local x = C.Center.X + gx + rng:NextNumber(-0.45, 0.45) * C.Spacing
			local z = C.Center.Z + gz + rng:NextNumber(-0.45, 0.45) * C.Spacing
			local dens = density(x, z)
			local roll = rng:NextNumber()
			local pos = Vector3.new(x, C.GroundY, z)
			if roll < dens * 0.85 then
				-- tree type changes by area (a second noise), with some mixing
				local t = math.noise(x / 60, z / 60, 7.3)
				local idx = math.clamp(math.floor((t + 0.6) / 1.2 * #TYPES) + 1, 1, #TYPES)
				if rng:NextNumber() < 0.3 then idx = rng:NextInteger(1, #TYPES) end
				table.insert(spots, { kind = TYPES[idx], pos = pos, seed = rng:NextInteger(1, 1e6) })
			elseif dens > 0.05 and roll < dens * 0.85 + 0.12 then
				table.insert(spots, { kind = "Bush", pos = pos, seed = rng:NextInteger(1, 1e6) })
			elseif dens == 0 and roll < 0.07 and Vector2.new(x - C.Center.X, z - C.Center.Z).Magnitude > C.ClearRadius then
				table.insert(spots, { kind = rng:NextNumber() < 0.6 and "Rock" or "Log", pos = pos, seed = rng:NextInteger(1, 1e6) })
			end
		end
	end
	return spots
end

local cachedPlan
local function plan()
	cachedPlan = cachedPlan or ForestBuilder.Plan()
	return cachedPlan
end

-- grass ground: recolour the Baseplate and drop its grid texture
function ForestBuilder.Ground()
	local bp = workspace:FindFirstChild("Baseplate")
	if bp and bp:IsA("BasePart") then
		bp.Material = Enum.Material.Grass
		bp.Color = Color3.fromRGB(88, 128, 66)
		for _, t in ipairs(bp:GetChildren()) do
			if t:IsA("Texture") or t:IsA("Decal") then t:Destroy() end
		end
	end
end

function ForestBuilder.Build(from, to)
	local spots = plan()
	local folder = forestFolder()
	to = math.min(to or #spots, #spots)
	for i = from or 1, to do
		local sp = spots[i]
		local name = string.format("%s_%04d", sp.kind, i)
		if not folder:FindFirstChild(name) then
			local rng = Random.new(sp.seed)
			local model = Instance.new("Model")
			model.Name = name
			if builders[sp.kind] then
				builders[sp.kind](model, sp.pos, rng, rng:NextNumber(0.85, 1.15))
			elseif sp.kind == "Bush" then
				bush(model, sp.pos, rng)
			elseif sp.kind == "Rock" then
				rock(model, sp.pos, rng)
			else
				log(model, sp.pos, rng)
			end
			model.Parent = folder
		end
	end
	return to, #spots
end

function ForestBuilder.BuildAll(yieldEvery)
	ForestBuilder.Ground()
	local total = #plan()
	local step = yieldEvery or 12
	for i = 1, total, step do
		ForestBuilder.Build(i, i + step - 1)
		task.wait()
	end
	return total
end

return ForestBuilder
