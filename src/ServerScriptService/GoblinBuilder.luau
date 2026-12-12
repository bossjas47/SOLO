-- GoblinBuilder: a sly goblin holding a short sword, built from parts and rigged for animation.
--
-- The shape is organic: ellipsoids (Block + Sphere mesh), cylinders and balls. Ears, nose and
-- fingers are tapered chains. Bone parts are invisible and carry the visible pieces (welded).
--
-- Rig ("bones") = Motor6D joints with standard R15 names, so it works with Roblox's Animation
-- Editor, Humanoid/Animator and FistAnimator:
--   HumanoidRootPart -Root-> LowerTorso -Waist-> UpperTorso -Neck-> Head
--   UpperTorso -Left/RightShoulder-> UpperArm -Elbow-> LowerArm -Wrist-> Hand
--   LowerTorso -Left/RightHip-> UpperLeg -Knee-> LowerLeg -Ankle-> Foot
-- Extra bones: Head -LeftEar/RightEar-> ears (wiggle), RightHand -SwordGrip-> sword.
-- Joint pivots are aligned with the body (X right, Y up, -Z forward).
--
--   GoblinBuilder.Build(cframe, parent) -> Model "Goblin" (feet on the ground at cframe)

local GoblinBuilder = {}

local V = Vector3.new
local rad = math.rad

local SKIN = Color3.fromRGB(104, 136, 60)
local SKIN_DARK = Color3.fromRGB(78, 104, 44)
local SKIN_SHADE = Color3.fromRGB(62, 84, 36)
local BELLY = Color3.fromRGB(132, 154, 82)
local NOSE = Color3.fromRGB(114, 142, 64)
local EAR_IN = Color3.fromRGB(148, 108, 80)
local LEATHER = Color3.fromRGB(92, 62, 40)
local LEATHER_DARK = Color3.fromRGB(56, 38, 26)
local CLOTH = Color3.fromRGB(116, 100, 72)
local FUR = Color3.fromRGB(88, 74, 58)
local EYE = Color3.fromRGB(240, 200, 50)
local IRON = Color3.fromRGB(132, 128, 122)
local IRON_DARK = Color3.fromRGB(92, 88, 84)
local RUST = Color3.fromRGB(122, 72, 44)
local TOOTH = Color3.fromRGB(234, 224, 190)
local CLAW = Color3.fromRGB(70, 58, 40)
local MOUTH = Color3.fromRGB(38, 20, 16)
local HAIR = Color3.fromRGB(36, 32, 26)
local GOLD = Color3.fromRGB(212, 170, 60)

local function newPart(model, name, size, cf, color, material, opts)
	local p = Instance.new("Part")
	p.Name = name
	if opts and opts.Shape then p.Shape = opts.Shape end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = true
	if opts then
		for k, v in pairs(opts) do
			if k == "mesh" then
				local m = Instance.new("SpecialMesh")
				m.MeshType = v
				m.Parent = p
			elseif k ~= "Shape" then
				p[k] = v
			end
		end
	end
	p.Parent = model
	return p
end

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

local function upHint(dir)
	if math.abs(dir.Unit.Y) > 0.95 then return V(0, 0, -1) end
	return Vector3.yAxis
end

-- frame centred between a and b whose +Y points from a to b
local function segCF(a, b)
	return CFrame.lookAt((a + b) / 2, b, upHint(b - a)) * CFrame.Angles(rad(-90), 0, 0)
end

function GoblinBuilder.Build(at, parent)
	at = at or CFrame.new()
	local model = Instance.new("Model")
	model.Name = "Goblin"

	-- built around the origin (feet on y = 0, facing -Z), moved to `at` at the end
	local function bonePart(name, size, cf, opts)
		opts = opts or {}
		if opts.Transparency == nil then opts.Transparency = 1 end
		return newPart(model, name, size, cf, SKIN, nil, opts)
	end
	-- ellipsoid
	local function E(base, name, size, cf, color, mat)
		return glue(base, newPart(model, name, size, cf, color or SKIN, mat, { mesh = Enum.MeshType.Sphere }))
	end
	-- ball
	local function B(base, name, d, pos, color, mat)
		return glue(base, newPart(model, name, V(d, d, d), CFrame.new(pos), color or SKIN, mat, { Shape = Enum.PartType.Ball }))
	end
	-- cylinder from a to b
	local function R(base, name, a, b, d, color, mat)
		local cf = CFrame.lookAt((a + b) / 2, b, upHint(b - a)) * CFrame.Angles(0, rad(90), 0)
		return glue(base, newPart(model, name, V((b - a).Magnitude, d, d), cf, color or SKIN, mat, { Shape = Enum.PartType.Cylinder }))
	end
	-- box
	local function X(base, name, size, cf, color, mat)
		return glue(base, newPart(model, name, size, cf, color, mat))
	end

	---------------------------------------------------------------- skeleton
	local root = bonePart("HumanoidRootPart", V(2, 2, 1), CFrame.new(0, 2.3, 0), { CanCollide = true })
	local lower = bonePart("LowerTorso", V(1.4, 0.6, 1), CFrame.new(0, 2.1, 0))
	local waistJ = CFrame.new(0, 2.35, 0)
	local upperCF = waistJ * CFrame.Angles(rad(-22), 0, 0) * CFrame.new(0, 0.7, 0) -- hunched forward
	local upper = bonePart("UpperTorso", V(1.8, 1.3, 1.1), upperCF, { CanCollide = true })
	local function U(x, y, z) return upperCF * CFrame.new(x, y, z) end
	local neckP = U(0, 0.65, -0.1).Position
	local headCF = CFrame.new(neckP + V(0, 0.72, -0.3)) * CFrame.Angles(rad(-5), 0, 0) -- chin tucked: scheming look
	local head = newPart(model, "Head", V(2.1, 1.75, 1.85), headCF, SKIN, nil, { mesh = Enum.MeshType.Sphere, CanCollide = true })
	local function H(x, y, z) return headCF * CFrame.new(x, y, z) end

	bone("Root", root, lower, CFrame.new(0, 2.1, 0))
	bone("Waist", lower, upper, waistJ)
	bone("Neck", upper, head, CFrame.new(neckP))

	---------------------------------------------------------------- torso
	E(upper, "Traps", V(1.75, 0.65, 1.05), U(0, 0.5, 0.15), SKIN)
	E(upper, "Vest", V(2.0, 1.4, 1.32), U(0, 0.02, 0.02), LEATHER, Enum.Material.Fabric)
	E(upper, "ChestSkin", V(0.75, 1.25, 0.42), U(0, -0.02, -0.5), SKIN)
	for _, sx in ipairs({ -1, 1 }) do
		E(upper, "VestEdge", V(0.14, 1.25, 0.42), U(sx * 0.38, -0.02, -0.49), LEATHER_DARK, Enum.Material.Fabric)
	end
	E(upper, "Stitch", V(0.06, 0.45, 0.1), U(-0.7, 0.1, -0.56) * CFrame.Angles(0, rad(25), rad(30)), LEATHER_DARK)
	-- fur mantle over the shoulders and back
	for i = 0, 8 do
		local a = rad(-120 + i * 30)
		B(upper, "Fur", 0.5 + (i % 2) * 0.08, U(math.sin(a) * 0.88, 0.62, math.cos(a) * 0.5).Position, FUR, Enum.Material.Fabric)
	end
	-- necklace of teeth
	for i = -2, 2 do
		E(upper, "NecklaceTooth", V(0.1, 0.24, 0.1), U(i * 0.15, 0.3 - math.abs(i) * 0.05, -0.68 + math.abs(i) * 0.04) * CFrame.Angles(0, 0, rad(i * 12)), TOOTH)
	end
	R(upper, "Neck", U(0, 0.4, -0.05).Position, headCF.Position + V(0, -0.4, 0.15), 0.75, SKIN)

	-- pot belly, belt, loincloth
	E(lower, "Belly", V(1.65, 1.3, 1.45), CFrame.new(0, 2.32, -0.12), BELLY)
	B(lower, "BellyButton", 0.1, V(0, 2.2, -0.82), SKIN_SHADE)
	E(lower, "Hips", V(1.5, 0.8, 1.1), CFrame.new(0, 1.95, 0.05), CLOTH, Enum.Material.Fabric)
	local belt = newPart(model, "Belt", V(0.28, 1.66, 1.5), CFrame.new(0, 2.0, -0.08) * CFrame.Angles(0, 0, rad(90)), LEATHER_DARK, Enum.Material.Fabric, { mesh = Enum.MeshType.Cylinder })
	glue(lower, belt)
	X(lower, "Buckle", V(0.32, 0.26, 0.08), CFrame.new(0.12, 2.0, -0.85), IRON, Enum.Material.Metal)
	X(lower, "ClothFront", V(0.5, 0.85, 0.06), CFrame.new(-0.18, 1.5, -0.74) * CFrame.Angles(0, 0, rad(4)), CLOTH, Enum.Material.Fabric)
	X(lower, "ClothFront2", V(0.42, 1.0, 0.06), CFrame.new(0.25, 1.43, -0.72) * CFrame.Angles(0, 0, rad(-6)), CLOTH, Enum.Material.Fabric)
	X(lower, "ClothBack", V(0.9, 0.9, 0.06), CFrame.new(0, 1.5, 0.66), CLOTH, Enum.Material.Fabric)
	E(lower, "Pouch", V(0.42, 0.5, 0.36), CFrame.new(-0.8, 1.82, -0.32), LEATHER, Enum.Material.Fabric)
	E(lower, "PouchFlap", V(0.44, 0.2, 0.38), CFrame.new(-0.8, 2.0, -0.32), LEATHER_DARK, Enum.Material.Fabric)
	-- tiny skull trophy hanging from the belt
	R(lower, "Cord", V(0.68, 2.0, -0.78), V(0.72, 1.86, -0.62), 0.04, LEATHER_DARK)
	B(lower, "Skull", 0.34, V(0.72, 1.72, -0.6), TOOTH)
	B(lower, "SkullEye", 0.09, V(0.66, 1.75, -0.76), MOUTH)
	B(lower, "SkullEye", 0.09, V(0.79, 1.75, -0.76), MOUTH)

	---------------------------------------------------------------- face (sly)
	-- brows: one low and angry, one cocked up
	E(head, "BrowLeft", V(0.75, 0.26, 0.45), H(-0.42, 0.24, -0.72) * CFrame.Angles(0, rad(15), rad(-16)), SKIN_DARK)
	E(head, "BrowRight", V(0.75, 0.24, 0.42), H(0.42, 0.38, -0.7) * CFrame.Angles(0, rad(-15), rad(10)), SKIN_DARK)
	E(head, "Wrinkle", V(0.5, 0.05, 0.12), H(0, 0.52, -0.74), SKIN_SHADE)
	E(head, "Wrinkle", V(0.4, 0.05, 0.12), H(0.05, 0.6, -0.69), SKIN_SHADE)
	-- narrow slanted eyes, heavy lids, pupils glancing sideways
	for _, sx in ipairs({ -1, 1 }) do
		local e = H(sx * 0.4, 0.04, -0.84) * CFrame.Angles(0, rad(-sx * 20), rad(sx * 12))
		E(head, "Socket", V(0.62, 0.36, 0.2), e * CFrame.new(0, 0, 0.03), SKIN_SHADE)
		E(head, "Eye", V(0.5, 0.26, 0.16), e * CFrame.new(0, 0, -0.03), EYE, Enum.Material.Neon)
		X(head, "Pupil", V(0.07, 0.22, 0.04), e * CFrame.new(0.1, -0.01, -0.1), Color3.new(0, 0, 0))
		E(head, "Lid", V(0.62, 0.22, 0.24), e * CFrame.new(0, 0.1, -0.04) * CFrame.Angles(0, 0, rad(-sx * 6)), SKIN_DARK)
		E(head, "EyeBag", V(0.5, 0.12, 0.18), e * CFrame.new(0, -0.13, -0.03), SKIN_DARK)
		E(head, "Cheek", V(0.62, 0.5, 0.5), H(sx * 0.56, -0.24, -0.62), SKIN)
	end
	-- long hooked nose (tapered chain drooping at the tip)
	local nose = {
		{ V(0, 0.02, -0.98), V(0.36, 0.44, 0.5) },
		{ V(0, -0.06, -1.22), V(0.3, 0.34, 0.45) },
		{ V(0, -0.16, -1.42), V(0.26, 0.28, 0.36) },
		{ V(0, -0.3, -1.54), V(0.27, 0.3, 0.28) },
	}
	for _, n in ipairs(nose) do
		E(head, "Nose", n[2], H(n[1].X, n[1].Y, n[1].Z), NOSE)
	end
	B(head, "Nostril", 0.09, H(-0.09, -0.4, -1.46).Position, MOUTH)
	B(head, "Nostril", 0.09, H(0.09, -0.4, -1.46).Position, MOUTH)
	B(head, "NoseWart", 0.1, H(0.13, -0.08, -1.3).Position, SKIN_DARK)
	-- lopsided smirk, crooked teeth, two lower fangs
	local m = H(0.05, -0.5, -0.72) * CFrame.Angles(0, 0, rad(7))
	E(head, "Mouth", V(1.05, 0.16, 0.3), m, MOUTH)
	E(head, "MouthCurl", V(0.34, 0.13, 0.22), H(0.58, -0.38, -0.66) * CFrame.Angles(0, rad(-30), rad(35)), MOUTH)
	for i, x in ipairs({ -0.28, -0.13, 0.02, 0.17, 0.3 }) do
		E(head, "Tooth", V(0.09, 0.08 + (i % 2) * 0.03, 0.06), m * CFrame.new(x, 0.04, -0.13), TOOTH)
	end
	E(head, "Fang", V(0.1, 0.28, 0.1), m * CFrame.new(-0.33, 0.06, -0.12) * CFrame.Angles(0, 0, rad(8)), TOOTH)
	E(head, "Fang", V(0.11, 0.32, 0.11), m * CFrame.new(0.34, 0.07, -0.1) * CFrame.Angles(0, 0, rad(-6)), TOOTH)
	E(head, "Chin", V(0.75, 0.55, 0.6), H(0, -0.78, -0.48), SKIN)
	E(head, "ChinTip", V(0.3, 0.26, 0.3), H(0, -0.98, -0.62), SKIN)
	B(head, "Wart", 0.13, H(-0.62, -0.05, -0.7).Position, SKIN_DARK)
	B(head, "Wart", 0.09, H(0.68, 0.55, -0.42).Position, SKIN_DARK)
	B(head, "Wart", 0.1, H(0.2, 0.84, -0.2).Position, SKIN_DARK)
	-- a few scraggly hairs
	for _, h in ipairs({ { -0.1, 0.1, -0.12, 0.28 }, { 0.08, 0.2, 0.1, 0.32 }, { 0.22, 0.05, 0.2, 0.22 } }) do
		local a = H(h[1], 0.82, h[2]).Position
		R(head, "Hair", a, a + V(h[3], h[4], 0.12), 0.035, HAIR)
	end

	-- long pointed ears on their own bones (tapered chain, curving up at the tip)
	for _, side in ipairs({ "Left", "Right" }) do
		local sx = side == "Left" and -1 or 1
		local baseP = H(sx * 0.98, 0.12, 0.05).Position
		local d = V(sx, 0.3, 0.45).Unit
		local len, n = 2.5, 10
		local ear
		for i = 1, n do
			local t = (i - 0.5) / n
			local w = 1.02 * (1 - t) ^ 0.8 + 0.08
			local p = baseP + d * len * t + V(0, t * t * 0.45, 0)
			local cf = CFrame.lookAt(p, p + d + V(0, t * 0.5, 0), Vector3.yAxis)
			local size = V(0.15, w, len / n * 2.6)
			if i == 1 then
				ear = newPart(model, side .. "Ear", size, cf, SKIN, nil, { mesh = Enum.MeshType.Sphere, Massless = true })
				bone(side .. "Ear", head, ear, CFrame.new(baseP))
			else
				E(ear, "EarPart", size, cf, SKIN)
			end
			if i < n - 1 then
				local nrm = cf.RightVector
				if nrm.Z > 0 then nrm = -nrm end
				E(ear, "EarInner", V(0.05, w * 0.55, len / n * 2.4), cf + nrm * 0.06 + V(0, -0.04, 0), EAR_IN)
			end
			if i == 3 and side == "Right" then
				B(ear, "Earring", 0.16, (cf * CFrame.new(0, -w * 0.42, 0)).Position, GOLD, Enum.Material.Metal)
			end
		end
	end

	---------------------------------------------------------------- arms
	local hands = {}
	for _, side in ipairs({ "Left", "Right" }) do
		local sx = side == "Left" and -1 or 1
		local shoulderP = U(sx * 1.0, 0.42, 0.05).Position
		local elbowP, wristP
		if side == "Right" then
			elbowP = shoulderP + V(0.3, -1.0, -0.05)
			wristP = elbowP + V(0.0, -0.35, -0.9) -- forearm forward, sword ready
		else
			elbowP = shoulderP + V(-0.3, -1.0, 0.0)
			wristP = elbowP + V(-0.05, -0.95, -0.3) -- dangling claw
		end
		local fd = (wristP - elbowP).Unit
		local ua = bonePart(side .. "UpperArm", V(0.4, (elbowP - shoulderP).Magnitude, 0.4), segCF(shoulderP, elbowP))
		local la = bonePart(side .. "LowerArm", V(0.36, (wristP - elbowP).Magnitude, 0.36), segCF(elbowP, wristP))
		local hand = bonePart(side .. "Hand", V(0.5, 0.6, 0.3), segCF(wristP, wristP + fd * 0.6))
		bone(side .. "Shoulder", upper, ua, CFrame.new(shoulderP))
		bone(side .. "Elbow", ua, la, CFrame.new(elbowP))
		bone(side .. "Wrist", la, hand, CFrame.new(wristP))
		hands[side] = hand

		B(ua, "ShoulderBall", 0.62, shoulderP, SKIN)
		R(ua, "Arm", shoulderP, elbowP, 0.42, SKIN)
		E(ua, "Bicep", V(0.5, 0.75, 0.5), segCF(shoulderP, elbowP), SKIN)
		B(ua, "Elbow", 0.44, elbowP, SKIN_DARK)
		R(la, "Forearm", elbowP, wristP, 0.34, SKIN)
		E(la, "ForearmMuscle", V(0.46, 0.6, 0.46), segCF(elbowP, wristP) * CFrame.new(0, -0.2, 0), SKIN)
		R(la, "Wrap", wristP - fd * 0.4, wristP - fd * 0.05, 0.42, CLOTH, Enum.Material.Fabric)
		R(la, "WrapBand", wristP - fd * 0.3, wristP - fd * 0.24, 0.45, LEATHER_DARK, Enum.Material.Fabric)

		local hc = hand.CFrame
		if side == "Right" then
			-- clenched fist around the sword grip
			E(hand, "Fist", V(0.55, 0.52, 0.5), hc, SKIN_DARK)
			for _, x in ipairs({ -0.18, -0.06, 0.06, 0.18 }) do
				B(hand, "Knuckle", 0.17, (hc * CFrame.new(x, 0.16, -0.18)).Position, SKIN_DARK)
			end
			E(hand, "Thumb", V(0.16, 0.34, 0.16), hc * CFrame.new(-0.26, 0.05, -0.1) * CFrame.Angles(0, 0, rad(-30)), SKIN_DARK)
			-- crude iron pauldron with a spike
			E(ua, "Pauldron", V(0.85, 0.5, 0.85), CFrame.new(shoulderP + V(0.08, 0.2, 0)) * CFrame.Angles(0, 0, rad(-20)), IRON, Enum.Material.Metal)
			E(ua, "PauldronRust", V(0.4, 0.2, 0.42), CFrame.new(shoulderP + V(0.22, 0.32, -0.15)) * CFrame.Angles(0, 0, rad(-22)), RUST, Enum.Material.CorrodedMetal)
			E(ua, "Spike", V(0.14, 0.5, 0.14), CFrame.new(shoulderP + V(0.26, 0.55, 0.05)) * CFrame.Angles(0, 0, rad(-28)), IRON_DARK, Enum.Material.Metal)
			R(ua, "PauldronStrap", shoulderP + V(-0.05, -0.32, 0), shoulderP + V(0.05, -0.38, 0), 0.5, LEATHER_DARK, Enum.Material.Fabric)
		else
			-- open hand with long clawed fingers
			E(hand, "Palm", V(0.5, 0.55, 0.26), hc, SKIN_DARK)
			for i, xo in ipairs({ -0.17, -0.06, 0.06, 0.17 }) do
				local f1 = (hc * CFrame.new(xo, 0.24, 0)).Position
				local f2 = f1 + hc:VectorToWorldSpace(V(xo * 0.6, 0.3 + (i == 2 and 0.06 or 0), -0.08))
				local f3 = f2 + hc:VectorToWorldSpace(V(xo * 0.3, 0.22, -0.18))
				R(hand, "Finger", f1, f2, 0.11, SKIN_DARK)
				R(hand, "Finger", f2, f3, 0.09, SKIN_DARK)
				B(hand, "FingerJoint", 0.12, f2, SKIN_DARK)
				local cd = (f3 - f2).Unit
				E(hand, "Claw", V(0.07, 0.2, 0.07), segCF(f3, f3 + cd * 0.2), CLAW)
			end
			local t1 = (hc * CFrame.new(0.26, -0.05, -0.05)).Position
			local t2 = t1 + hc:VectorToWorldSpace(V(0.15, 0.25, -0.12))
			R(hand, "Thumb", t1, t2, 0.11, SKIN_DARK)
			E(hand, "Claw", V(0.07, 0.18, 0.07), segCF(t2, t2 + (t2 - t1).Unit * 0.18), CLAW)
		end
	end

	---------------------------------------------------------------- legs (short, bowed, big feet)
	for _, side in ipairs({ "Left", "Right" }) do
		local sx = side == "Left" and -1 or 1
		local hipP = V(sx * 0.45, 1.95, 0)
		local kneeP = V(sx * 0.68, 1.1, -0.35)
		local ankleP = V(sx * 0.6, 0.32, 0.05)
		local ul = bonePart(side .. "UpperLeg", V(0.5, (kneeP - hipP).Magnitude, 0.5), segCF(hipP, kneeP))
		local ll = bonePart(side .. "LowerLeg", V(0.4, (ankleP - kneeP).Magnitude, 0.4), segCF(kneeP, ankleP))
		local footCF = CFrame.new(ankleP.X, 0.2, -0.3) * CFrame.Angles(0, rad(-sx * 12), 0)
		local foot = bonePart(side .. "Foot", V(0.6, 0.35, 1.2), footCF)
		bone(side .. "Hip", lower, ul, CFrame.new(hipP))
		bone(side .. "Knee", ul, ll, CFrame.new(kneeP))
		bone(side .. "Ankle", ll, foot, CFrame.new(ankleP))

		R(ul, "Thigh", hipP, kneeP, 0.5, SKIN)
		E(ul, "ThighMuscle", V(0.62, 0.8, 0.64), segCF(hipP, kneeP), SKIN)
		R(ul, "Trousers", hipP, hipP + (kneeP - hipP) * 0.5, 0.72, CLOTH, Enum.Material.Fabric)
		E(ul, "TrouserRag", V(0.74, 0.22, 0.74), segCF(hipP, kneeP) * CFrame.new(0, 0.02, 0) * CFrame.Angles(rad(8), 0, rad(sx * 6)), CLOTH, Enum.Material.Fabric)
		B(ul, "Knee", 0.48, kneeP, SKIN_DARK)
		R(ll, "Shin", kneeP, ankleP, 0.36, SKIN)
		E(ll, "Calf", V(0.44, 0.5, 0.5), segCF(kneeP, ankleP) * CFrame.new(0, -0.15, 0.06), SKIN)
		B(ll, "AnkleBall", 0.36, ankleP, SKIN_DARK)
		if side == "Left" then
			R(ll, "KneeWrap", kneeP + (ankleP - kneeP) * 0.2, kneeP + (ankleP - kneeP) * 0.38, 0.44, CLOTH, Enum.Material.Fabric)
		end
		E(foot, "FootBody", V(0.62, 0.4, 1.25), footCF * CFrame.new(0, 0, 0), SKIN_DARK)
		E(foot, "Heel", V(0.45, 0.35, 0.4), footCF * CFrame.new(0, 0, 0.5), SKIN_DARK)
		for _, x in ipairs({ -0.18, 0, 0.18 }) do
			local tp = (footCF * CFrame.new(x, -0.03, -0.6)).Position
			B(foot, "Toe", 0.24, tp, SKIN_DARK)
			E(foot, "ToeClaw", V(0.09, 0.08, 0.16), footCF * CFrame.new(x, -0.03, -0.76), CLAW)
		end
	end

	---------------------------------------------------------------- short sword (falchion) on its own bone
	local fistP = hands.Right.Position
	local dir = V(0.1, 0.45, -1).Unit
	local bf = CFrame.lookAt(fistP, fistP + dir, Vector3.yAxis) -- -Z along the blade, +Y = spine side
	local handle = bonePart("SwordHandle", V(0.18, 0.18, 0.9), bf, { Massless = true })
	bone("SwordGrip", hands.Right, handle, CFrame.new(fistP))
	local function S(x, y, z) return bf * CFrame.new(x, y, z) end
	R(handle, "Grip", S(0, 0, 0.42).Position, S(0, 0, -0.42).Position, 0.17, LEATHER_DARK, Enum.Material.Fabric)
	for _, z in ipairs({ 0.3, 0.05, -0.25 }) do
		R(handle, "GripWrap", S(0, 0, z + 0.04).Position, S(0, 0, z - 0.04).Position, 0.2, CLOTH, Enum.Material.Fabric)
	end
	B(handle, "Pommel", 0.28, S(0, 0, 0.5).Position, IRON_DARK, Enum.Material.Metal)
	X(handle, "Guard", V(0.16, 0.85, 0.16), S(0, -0.05, -0.47), IRON_DARK, Enum.Material.Metal)
	B(handle, "GuardEnd", 0.2, S(0, 0.38, -0.47).Position, IRON_DARK, Enum.Material.Metal)
	B(handle, "GuardEnd", 0.2, S(0, -0.48, -0.47).Position, IRON_DARK, Enum.Material.Metal)
	local z0, top = -0.55, 0.15
	local widths = { 0.3, 0.34, 0.4, 0.46 }
	for i, w in ipairs(widths) do
		X(handle, "Blade", V(0.06, w, 0.52), S(0, top - w / 2, z0 - 0.25 - (i - 1) * 0.5), IRON, Enum.Material.Metal)
	end
	local tip = Instance.new("WedgePart")
	tip.Name = "BladeTip"
	tip.Size = V(0.06, 0.46, 0.55)
	tip.CFrame = S(0, top - 0.23, z0 - 2.0 - 0.27)
	tip.Color = IRON
	tip.Material = Enum.Material.Metal
	tip.CanCollide, tip.CanQuery, tip.Anchored = false, false, false
	tip.Parent = model
	glue(handle, tip)
	X(handle, "Fuller", V(0.07, 0.06, 1.6), S(0, top - 0.08, z0 - 0.9), IRON_DARK, Enum.Material.Metal)
	X(handle, "Rust", V(0.065, 0.16, 0.32), S(0, top - 0.2, z0 - 0.45), RUST, Enum.Material.CorrodedMetal)
	X(handle, "Rust", V(0.065, 0.12, 0.2), S(0, top - 0.3, z0 - 1.6), RUST, Enum.Material.CorrodedMetal)
	X(handle, "Nick", V(0.07, 0.08, 0.1), S(0, top - 0.37, z0 - 1.1), MOUTH)
	X(handle, "Nick", V(0.07, 0.07, 0.08), S(0, top - 0.42, z0 - 1.55), MOUTH)

	---------------------------------------------------------------- humanoid
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.HipHeight = 1.3
	hum.DisplayName = "Goblin"
	hum.MaxHealth = 120
	hum.Health = 120
	hum.Parent = model
	Instance.new("Animator").Parent = hum

	model.PrimaryPart = root
	model:PivotTo(at * CFrame.new(0, 2.3, 0))
	model.Parent = parent or workspace
	return model
end

return GoblinBuilder
