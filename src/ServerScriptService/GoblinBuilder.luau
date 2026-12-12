-- GoblinBuilder: a sly goblin holding a short sword, built from parts and rigged for animation.
--
-- Rig ("bones") = Motor6D joints with standard R15 names, so it works with Roblox's Animation
-- Editor, Humanoid/Animator and FistAnimator:
--   HumanoidRootPart -Root-> LowerTorso -Waist-> UpperTorso -Neck-> Head
--   UpperTorso -Left/RightShoulder-> UpperArm -Elbow-> LowerArm -Wrist-> Hand
--   LowerTorso -Left/RightHip-> UpperLeg -Knee-> LowerLeg -Ankle-> Foot
-- Extra animatable bones: Head -LeftEar/RightEar-> ears (wiggle), RightHand -SwordGrip-> sword.
-- Face, clothes and blade details are welded to their bone and move with it.
--
--   GoblinBuilder.Build(cframe, parent) -> Model "Goblin" (feet on the ground at cframe)

local GoblinBuilder = {}

local SKIN = Color3.fromRGB(106, 142, 66)
local SKIN_DARK = Color3.fromRGB(78, 110, 48)
local LEATHER = Color3.fromRGB(96, 66, 42)
local LEATHER_DARK = Color3.fromRGB(62, 42, 28)
local CLOTH = Color3.fromRGB(120, 104, 74)
local EYE = Color3.fromRGB(255, 214, 64)
local IRON = Color3.fromRGB(128, 124, 118)
local RUST = Color3.fromRGB(122, 74, 46)
local TOOTH = Color3.fromRGB(236, 228, 196)
local MOUTH = Color3.fromRGB(40, 22, 18)

local function newPart(model, name, size, cf, color, material, opts)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	if opts then
		for k, v in pairs(opts) do
			if k == "mesh" then
				local m = Instance.new("SpecialMesh")
				m.MeshType = v
				m.Parent = p
			else
				p[k] = v
			end
		end
	end
	p.Parent = model
	return p
end

-- wedge = triangular prism (ears, nose, brows, blade tip)
local function newWedge(model, name, size, cf, color, material)
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.SmoothPlastic
	w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	w.Anchored = false
	w.CanCollide = false
	w.Massless = true
	w.Parent = model
	return w
end

-- bone: Motor6D whose pivot sits at `jointWorld`
local function bone(name, part0, part1, jointWorld)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = part0.CFrame:Inverse() * jointWorld
	m.C1 = part1.CFrame:Inverse() * jointWorld
	m.Parent = part1
	return m
end

-- decoration glued to a bone
local function glue(base, part)
	part.Massless = true
	local w = Instance.new("Weld")
	w.Name = "Glue"
	w.Part0 = base
	w.Part1 = part
	w.C0 = base.CFrame:Inverse() * part.CFrame
	w.Parent = part
	return part
end

function GoblinBuilder.Build(at, parent)
	at = at or CFrame.new()
	local model = Instance.new("Model")
	model.Name = "Goblin"

	-- everything is laid out in local space (feet on y = 0, facing -Z), then placed with `at`
	local function L(x, y, z) return at * CFrame.new(x, y, z) end
	local function P(name, size, cf, color, mat, opts) return newPart(model, name, size, cf, color, mat, opts) end

	---------------------------------------------------------------- body (bones)
	local root = P("HumanoidRootPart", Vector3.new(2, 2, 1), L(0, 2.6, 0), SKIN, nil, { Transparency = 1, CanCollide = true })
	local lower = P("LowerTorso", Vector3.new(1.6, 0.7, 1.0), L(0, 2.6, 0), SKIN)
	-- hunched: upper body and head lean forward
	local hunch = CFrame.Angles(math.rad(-16), 0, 0)
	local waistJ = L(0, 2.95, 0)
	local upper = P("UpperTorso", Vector3.new(1.9, 1.4, 1.2), waistJ * hunch * CFrame.new(0, 0.7, 0), SKIN, nil, { CanCollide = true })
	local neckJ = upper.CFrame * CFrame.new(0, 0.7, -0.1)
	local head = P("Head", Vector3.new(1.9, 1.7, 1.7), neckJ * CFrame.Angles(math.rad(16), 0, 0) * CFrame.new(0, 0.85, -0.25), SKIN,
		nil, { mesh = Enum.MeshType.Sphere, CanCollide = true })

	local limbs = {}
	for _, side in ipairs({ "Left", "Right" }) do
		local sx = side == "Left" and -1 or 1
		-- long dangling arms that reach the knees
		local shoulderJ = upper.CFrame * CFrame.new(sx * 1.2, 0.45, 0)
		local ua = P(side .. "UpperArm", Vector3.new(0.55, 1.15, 0.55), shoulderJ * CFrame.Angles(math.rad(16), 0, math.rad(sx * 6)) * CFrame.new(0, -0.55, 0), SKIN)
		local elbowJ = ua.CFrame * CFrame.new(0, -0.55, 0)
		local la = P(side .. "LowerArm", Vector3.new(0.5, 1.1, 0.5), elbowJ * CFrame.Angles(math.rad(side == "Right" and 55 or 10), 0, 0) * CFrame.new(0, -0.55, 0), SKIN)
		local wristJ = la.CFrame * CFrame.new(0, -0.55, 0)
		local hand = P(side .. "Hand", Vector3.new(0.62, 0.55, 0.62), wristJ * CFrame.new(0, -0.27, 0), SKIN_DARK)
		-- short bowed legs
		local hipJ = L(sx * 0.45, 2.3, 0)
		local ul = P(side .. "UpperLeg", Vector3.new(0.65, 0.95, 0.7), hipJ * CFrame.Angles(0, 0, math.rad(sx * 6)) * CFrame.new(0, -0.45, 0), SKIN)
		local kneeJ = ul.CFrame * CFrame.new(0, -0.45, 0)
		local ll = P(side .. "LowerLeg", Vector3.new(0.55, 1.0, 0.6), kneeJ * CFrame.Angles(0, 0, math.rad(-sx * 6)) * CFrame.new(0, -0.5, 0), SKIN)
		local ankleJ = CFrame.new((ll.CFrame * CFrame.new(0, -0.5, 0)).Position) * at.Rotation
		local foot = P(side .. "Foot", Vector3.new(0.75, 0.35, 1.25), ankleJ * CFrame.new(0, -0.17, -0.2), SKIN_DARK)
		limbs[side] = { ua = ua, la = la, hand = hand, ul = ul, ll = ll, foot = foot,
			shoulderJ = shoulderJ, elbowJ = elbowJ, wristJ = wristJ, hipJ = hipJ, kneeJ = kneeJ, ankleJ = ankleJ }
	end

	bone("Root", root, lower, L(0, 2.6, 0))
	bone("Waist", lower, upper, waistJ)
	bone("Neck", upper, head, neckJ)
	for side, l in pairs(limbs) do
		bone(side .. "Shoulder", upper, l.ua, l.shoulderJ)
		bone(side .. "Elbow", l.ua, l.la, l.elbowJ)
		bone(side .. "Wrist", l.la, l.hand, l.wristJ)
		bone(side .. "Hip", lower, l.ul, l.hipJ)
		bone(side .. "Knee", l.ul, l.ll, l.kneeJ)
		bone(side .. "Ankle", l.ll, l.foot, l.ankleJ)
	end

	---------------------------------------------------------------- face (sly look)
	local hc = head.CFrame
	local function H(x, y, z) return hc * CFrame.new(x, y, z) end
	-- long pointed ears, swept back and up, on their own bones so they can twitch
	for _, side in ipairs({ "Left", "Right" }) do
		local sx = side == "Left" and -1 or 1
		local baseJ = H(sx * 0.85, 0.15, 0.05)
		local ear = newWedge(model, side .. "Ear", Vector3.new(0.18, 0.75, 1.9),
			baseJ * CFrame.Angles(math.rad(-20), math.rad(sx * 70), 0) * CFrame.new(0, 0, 0.85), SKIN)
		bone(side .. "Ear", head, ear, baseJ)
		local inner = newWedge(model, side .. "EarInner", Vector3.new(0.05, 0.45, 1.3),
			ear.CFrame * CFrame.new(sx * 0.07, -0.08, 0.15), Color3.fromRGB(176, 120, 104))
		glue(ear, inner)
	end
	-- hooked nose: bridge + drooping tip
	glue(head, newWedge(model, "Nose", Vector3.new(0.32, 0.55, 0.75), H(0, -0.05, -0.95) * CFrame.Angles(math.rad(180), 0, 0), SKIN_DARK))
	glue(head, P("NoseTip", Vector3.new(0.34, 0.3, 0.3), H(0, -0.33, -1.22), SKIN_DARK, nil, { mesh = Enum.MeshType.Sphere }))
	-- narrow slanted eyes with slit pupils
	for _, sx in ipairs({ -1, 1 }) do
		local eye = P("Eye", Vector3.new(0.42, 0.13, 0.06), H(sx * 0.42, 0.22, -0.8) * CFrame.Angles(0, math.rad(sx * 18), math.rad(sx * 14)), EYE, Enum.Material.Neon)
		glue(head, eye)
		glue(head, P("Pupil", Vector3.new(0.06, 0.13, 0.04), eye.CFrame * CFrame.new(-sx * 0.05, 0, -0.03), Color3.new(0, 0, 0)))
	end
	-- uneven brows: one low and angry, one cocked up (scheming)
	glue(head, P("BrowLeft", Vector3.new(0.55, 0.11, 0.1), H(-0.42, 0.38, -0.8) * CFrame.Angles(0, math.rad(-18), math.rad(-22)), Color3.fromRGB(46, 58, 30)))
	glue(head, P("BrowRight", Vector3.new(0.55, 0.11, 0.1), H(0.42, 0.5, -0.78) * CFrame.Angles(0, math.rad(18), math.rad(10)), Color3.fromRGB(46, 58, 30)))
	-- lopsided smirk curling up on the right, with one fang poking out
	glue(head, P("Mouth", Vector3.new(0.6, 0.08, 0.06), H(-0.05, -0.45, -0.82) * CFrame.Angles(0, 0, math.rad(4)), MOUTH))
	glue(head, P("MouthCurl", Vector3.new(0.28, 0.08, 0.06), H(0.33, -0.39, -0.76) * CFrame.Angles(0, math.rad(20), math.rad(28)), MOUTH))
	glue(head, newWedge(model, "Fang", Vector3.new(0.07, 0.2, 0.08), H(0.2, -0.36, -0.84), TOOTH))
	glue(head, P("Chin", Vector3.new(0.7, 0.35, 0.5), H(0, -0.66, -0.55), SKIN, nil, { mesh = Enum.MeshType.Sphere }))
	-- a few warts
	glue(head, P("Wart", Vector3.new(0.12, 0.12, 0.12), H(-0.55, -0.15, -0.7), SKIN_DARK, nil, { mesh = Enum.MeshType.Sphere }))
	glue(head, P("Wart", Vector3.new(0.09, 0.09, 0.09), H(0.6, 0.6, -0.55), SKIN_DARK, nil, { mesh = Enum.MeshType.Sphere }))

	---------------------------------------------------------------- clothes
	local uc = upper.CFrame
	-- ragged leather vest open at the front (back + two side panels)
	glue(upper, P("VestBack", Vector3.new(2.0, 1.35, 0.12), uc * CFrame.new(0, -0.02, 0.6), LEATHER, Enum.Material.Fabric))
	for _, sx in ipairs({ -1, 1 }) do
		glue(upper, P("VestSide", Vector3.new(0.12, 1.35, 1.25), uc * CFrame.new(sx * 0.98, -0.02, 0), LEATHER, Enum.Material.Fabric))
		glue(upper, P("VestFront", Vector3.new(0.55, 1.3, 0.12), uc * CFrame.new(sx * 0.72, -0.04, -0.61) * CFrame.Angles(0, 0, math.rad(sx * 4)), LEATHER, Enum.Material.Fabric))
	end
	glue(upper, P("Stitch", Vector3.new(0.08, 0.5, 0.04), uc * CFrame.new(-0.75, 0.15, -0.68) * CFrame.Angles(0, 0, math.rad(30)), LEATHER_DARK))
	-- crude shoulder pad on the sword arm
	glue(limbs.Right.ua, P("ShoulderPad", Vector3.new(0.85, 0.35, 0.8), limbs.Right.ua.CFrame * CFrame.new(0.05, 0.5, 0) * CFrame.Angles(0, 0, math.rad(-12)), LEATHER_DARK, Enum.Material.Fabric))
	-- belt, buckle, pouch, loincloth
	local lc = lower.CFrame
	glue(lower, P("Belt", Vector3.new(1.7, 0.25, 1.1), lc * CFrame.new(0, 0.22, 0), LEATHER_DARK, Enum.Material.Fabric))
	glue(lower, P("Buckle", Vector3.new(0.3, 0.22, 0.06), lc * CFrame.new(0.15, 0.22, -0.57), IRON, Enum.Material.Metal))
	glue(lower, P("Pouch", Vector3.new(0.4, 0.42, 0.3), lc * CFrame.new(-0.7, 0.0, -0.42), LEATHER, Enum.Material.Fabric))
	glue(lower, P("ClothFront", Vector3.new(0.8, 0.9, 0.08), lc * CFrame.new(0, -0.5, -0.53) * CFrame.Angles(math.rad(6), 0, 0), CLOTH, Enum.Material.Fabric))
	glue(lower, P("ClothBack", Vector3.new(1.0, 0.8, 0.08), lc * CFrame.new(0, -0.45, 0.53) * CFrame.Angles(math.rad(-6), 0, 0), CLOTH, Enum.Material.Fabric))
	-- wrist wraps
	for side, l in pairs(limbs) do
		glue(l.la, P(side .. "Wrap", Vector3.new(0.56, 0.3, 0.56), l.la.CFrame * CFrame.new(0, -0.35, 0), CLOTH, Enum.Material.Fabric))
	end

	---------------------------------------------------------------- short sword (own bone)
	local hand = limbs.Right.hand
	-- grip held in the fist, blade pointing forward
	local gripCF = hand.CFrame * CFrame.new(0, -0.1, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	local handle = P("SwordHandle", Vector3.new(0.2, 0.75, 0.2), gripCF, LEATHER_DARK, Enum.Material.Fabric, { Massless = true })
	bone("SwordGrip", hand, handle, hand.CFrame * CFrame.new(0, -0.1, 0))
	local sc = handle.CFrame -- +Y of the handle points along the blade
	glue(handle, P("Pommel", Vector3.new(0.28, 0.2, 0.28), sc * CFrame.new(0, -0.45, 0), IRON, Enum.Material.Metal, { mesh = Enum.MeshType.Sphere }))
	glue(handle, P("Guard", Vector3.new(0.85, 0.14, 0.24), sc * CFrame.new(0, 0.44, 0), IRON, Enum.Material.Metal))
	glue(handle, P("Blade", Vector3.new(0.34, 2.0, 0.07), sc * CFrame.new(0, 1.5, 0), IRON, Enum.Material.Metal))
	glue(handle, P("Fuller", Vector3.new(0.08, 1.6, 0.08), sc * CFrame.new(0, 1.4, 0), Color3.fromRGB(96, 92, 88), Enum.Material.Metal))
	glue(handle, P("RustSpot", Vector3.new(0.2, 0.35, 0.08), sc * CFrame.new(0.05, 1.05, 0), RUST, Enum.Material.CorrodedMetal))
	glue(handle, P("Notch", Vector3.new(0.1, 0.14, 0.09), sc * CFrame.new(0.14, 1.9, 0), MOUTH))
	glue(handle, newWedge(model, "BladeTip", Vector3.new(0.07, 0.45, 0.34), sc * CFrame.new(0, 2.72, 0) * CFrame.Angles(0, math.rad(90), 0), IRON, Enum.Material.Metal))

	---------------------------------------------------------------- humanoid
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.HipHeight = 1.6
	hum.DisplayName = "Goblin"
	hum.MaxHealth = 120
	hum.Health = 120
	hum.Parent = model
	Instance.new("Animator").Parent = hum

	model.PrimaryPart = root
	model.Parent = parent or workspace
	return model
end

return GoblinBuilder
