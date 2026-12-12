-- FistAnimator: keyframe animations for punches and Fist skills, built in code.
-- Each animation is turned into a KeyframeSequence at runtime and registered with
-- KeyframeSequenceProvider, then played through the character's own Animator.
-- No uploaded animation assets are needed, and it works on R6 and R15 rigs
-- (Motor6D or AnimationConstraint joints). Each client builds and plays them locally.
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")

local Animator = {}

-- limb id -> Motor6D names (R15 first, then R6)
local MOTORS = {
	Root = { "Root", "RootJoint" },
	RA = { "RightShoulder", "Right Shoulder" },
	LA = { "LeftShoulder", "Left Shoulder" },
	RE = { "RightElbow" }, -- R15 only
	LE = { "LeftElbow" },
	RL = { "RightHip", "Right Hip" },
	LL = { "LeftHip", "Left Hip" },
	RK = { "RightKnee" },
	LK = { "LeftKnee" },
	Head = { "Neck" },
	Waist = { "Waist" }, -- R15 only: twists the upper body without moving the legs
}

local function V(x, y, z) return Vector3.new(x or 0, y or 0, z or 0) end

-- The legs hang from the (lower) torso, so leaning or twisting the Root also tilts the legs.
-- K() counter-rotates the hips by the Root angle so the feet stay planted under the body.
local function K(t, pose)
	local root = pose.Root
	if root then
		pose.RL = (pose.RL or Vector3.zero) + V(-root.X, -root.Y, 0)
		pose.LL = (pose.LL or Vector3.zero) + V(-root.X, -root.Y, 0)
	end
	return { t = t, pose = pose }
end

-- Poses are Euler angles in degrees, in the parent part's space:
--   X = swing forward (+) / back (-); Root X: lean back (+) / forward (-)
--   Y = twist (+ turns left); Z = sideways (+ right arm out, - left arm out)
local A = {}

-- merge pose tables: P(base, {overrides})
local function P(base, over)
	local t = {}
	for k, v in pairs(base) do t[k] = v end
	for k, v in pairs(over or {}) do t[k] = v end
	return t
end

-- R15 axes: elbow/knee X = bend (elbow + forward, knee - backward), Waist Y = twist (+ left)
-- fighting guard: knees soft, fists up, elbows bent
local GUARD = {
	Root = V(-6), Waist = V(-4, -8), RA = V(55, 0, -6), RE = V(85), LA = V(68, 0, 6), LE = V(90),
	RL = V(-12), LL = V(22), RK = V(-24), LK = V(-20), Head = V(4, 8),
}
-- every move ends by easing back into the guard, then to neutral
local function recover(t, hold)
	return K(t, P(GUARD)), K(t + (hold or 0.16), {})
end
local function seq(...)
	local out = {}
	for _, k in ipairs({ ... }) do out[#out + 1] = k end
	return out
end

-- right straight punch with full body: hips + waist turn into it, back leg drives
local function rightStraight(extra)
	return P(GUARD, P({
		Root = V(-12, 0), Waist = V(-6, 30), RA = V(92, 0, -2), RE = V(0), LA = V(60, 0, 10), LE = V(100),
		RL = V(-24), LL = V(30), RK = V(-10), LK = V(-26), Head = V(2, -24),
	}, extra))
end
local function leftStraight(extra)
	return P(GUARD, P({
		Root = V(-10, 0), Waist = V(-5, -28), LA = V(92, 0, 2), LE = V(0), RA = V(58, 0, -10), RE = V(100),
		RL = V(-14), LL = V(26), RK = V(-22), LK = V(-14), Head = V(2, 22),
	}, extra))
end

-- Z: Iron Jab — load the right fist, explode forward (dash), overshoot, settle
A.Z = seq(
	K(0.07, P(GUARD, { Waist = V(-2, -30), RA = V(20, 0, 14), RE = V(110), RK = V(-34), LK = V(-30), Head = V(0, 26) })),
	K(0.15, rightStraight({ Waist = V(-8, 38), Root = V(-16) })),
	K(0.21, rightStraight({ Waist = V(-10, 44), Root = V(-18), RA = V(96, 0, -2) })),
	K(0.34, rightStraight({ Waist = V(-8, 36) })),
	recover(0.5)
)

-- X: Rising Uppercut — sink low, spring up through the fist, follow through over the head
A.X = seq(
	K(0.1, P(GUARD, { Root = V(-20), Waist = V(-6, -22), RA = V(-10, 0, 12), RE = V(120), RK = V(-60), LK = V(-55),
		RL = V(10), LL = V(30), Head = V(10, 18) })),
	K(0.2, P(GUARD, { Root = V(4), Waist = V(8, 26), RA = V(150, 0, -6), RE = V(30), LA = V(30, 0, -12), LE = V(70),
		RK = V(-8), LK = V(-10), RL = V(-10), LL = V(12), Head = V(-18, -14) })),
	K(0.28, P(GUARD, { Root = V(8), Waist = V(12, 30), RA = V(168, 0, -6), RE = V(12), LA = V(20, 0, -14), LE = V(60),
		RK = V(-4), LK = V(-6), RL = V(-8), LL = V(10), Head = V(-24, -14) })),
	K(0.44, P(GUARD, { Root = V(6), Waist = V(10, 24), RA = V(158, 0, -6), RE = V(24), LA = V(25, 0, -12), LE = V(70),
		RK = V(-10), LK = V(-12), Head = V(-18, -12) })),
	recover(0.64)
)

-- C: Hundred Fists — crouched guard, alternating straights, waist snapping side to side
do
	local base = P(GUARD, { Root = V(-10), RK = V(-32), LK = V(-28), RL = V(-16), LL = V(26) })
	local keys = { K(0.06, base) }
	local t = 0.06
	for i = 1, 12 do
		local right = i % 2 == 1
		local reach = 88 + (i % 3) * 4
		keys[#keys + 1] = K(t + 0.045, P(base, {
			Waist = V(-6, right and 24 or -24),
			RA = right and V(reach, 0, -2) or V(50, 0, -10), RE = right and V(4) or V(105),
			LA = right and V(50, 0, 10) or V(reach, 0, 2), LE = right and V(105) or V(4),
			Head = V(4, right and -14 or 14),
		}))
		t += 0.08
		keys[#keys + 1] = K(t, P(base, { Waist = V(-6, right and 8 or -8), RA = V(62, 0, -6), RE = V(70), LA = V(62, 0, 6), LE = V(70) }))
	end
	keys[#keys + 1] = K(t + 0.08, rightStraight({ Root = V(-14), Waist = V(-8, 36) }))
	keys[#keys + 1] = K(t + 0.24, rightStraight({ Root = V(-14), Waist = V(-8, 32) }))
	local r1, r2 = recover(t + 0.42)
	keys[#keys + 1] = r1
	keys[#keys + 1] = r2
	A.C = keys
end

-- V: Titan Fist — coil back and gather power (slight tremble), explode into a full-body straight
A.V = seq(
	K(0.16, P(GUARD, { Root = V(-4), Waist = V(0, -42), RA = V(-30, 0, 18), RE = V(110), LA = V(88, 0, -4), LE = V(20),
		RK = V(-40), LK = V(-36), RL = V(-8), LL = V(26), Head = V(0, 36) })),
	K(0.3, P(GUARD, { Root = V(-6), Waist = V(2, -48), RA = V(-42, 0, 20), RE = V(118), LA = V(90, 0, -4), LE = V(14),
		RK = V(-46), LK = V(-40), RL = V(-8), LL = V(28), Head = V(0, 38) })),
	K(0.45, P(GUARD, { Root = V(-5), Waist = V(1, -50), RA = V(-46, 0, 22), RE = V(120), LA = V(92, 0, -4), LE = V(10),
		RK = V(-48), LK = V(-42), RL = V(-8), LL = V(28), Head = V(0, 40) })),
	K(0.53, rightStraight({ Root = V(-20), Waist = V(-10, 46), RA = V(98, 0, -2), LA = V(10, 0, -24), LE = V(40),
		RL = V(-34), LL = V(40), RK = V(-6), LK = V(-30) })),
	K(0.6, rightStraight({ Root = V(-22), Waist = V(-12, 50), RA = V(100, 0, -2), LA = V(6, 0, -26), LE = V(40),
		RL = V(-36), LL = V(42), RK = V(-4), LK = V(-30) })),
	K(0.9, rightStraight({ Root = V(-18), Waist = V(-10, 44), LA = V(10, 0, -24), LE = V(40), RL = V(-32), LL = V(38) })),
	recover(1.08, 0.2)
)

-- F: Quake Stomp — tuck and rise, then drive down hard with arms flung out, absorb the landing
A.F = seq(
	K(0.12, P(GUARD, { Root = V(-4), Waist = V(-8), RA = V(150, 0, 18), RE = V(40), LA = V(150, 0, -18), LE = V(40),
		RL = V(40), LL = V(36), RK = V(-70), LK = V(-66), Head = V(-12) })),
	K(0.25, P(GUARD, { Root = V(-20), Waist = V(-14), RA = V(20, 0, 60), RE = V(10), LA = V(20, 0, -60), LE = V(10),
		RL = V(10), LL = V(16), RK = V(-56), LK = V(-52), Head = V(18) })),
	K(0.33, P(GUARD, { Root = V(-24), Waist = V(-16), RA = V(10, 0, 66), RE = V(6), LA = V(10, 0, -66), LE = V(6),
		RL = V(18), LL = V(22), RK = V(-68), LK = V(-62), Head = V(22) })),
	K(0.52, P(GUARD, { Root = V(-16), Waist = V(-10), RA = V(18, 0, 58), RE = V(14), LA = V(18, 0, -58), LE = V(14),
		RL = V(8), LL = V(14), RK = V(-44), LK = V(-40), Head = V(14) })),
	recover(0.7)
)

-- Basic attack combo (tap the screen while holding Fist): jab, cross, hook, heavy straight
A.Punch1 = seq( -- left jab
	K(0.05, P(GUARD, { Waist = V(-4, -6), LA = V(70, 0, 6), LE = V(60) })),
	K(0.1, leftStraight()),
	K(0.17, leftStraight({ LA = V(88, 0, 2) })),
	recover(0.3, 0.12)
)
A.Punch2 = seq( -- right cross
	K(0.05, P(GUARD, { Waist = V(-4, -14), RA = V(50, 0, -6), RE = V(100) })),
	K(0.11, rightStraight()),
	K(0.18, rightStraight({ RA = V(88, 0, -2) })),
	recover(0.32, 0.12)
)
A.Punch3 = seq( -- left hook: elbow up, swing across
	K(0.05, P(GUARD, { Waist = V(-4, 22), LA = V(80, 0, -60), LE = V(95), Head = V(2, -12) })),
	K(0.12, P(GUARD, { Root = V(-10), Waist = V(-6, -34), LA = V(88, 0, -18), LE = V(80), RA = V(58, 0, -10), RE = V(100),
		RL = V(-14), LL = V(26), Head = V(2, 24) })),
	K(0.2, P(GUARD, { Root = V(-10), Waist = V(-6, -40), LA = V(86, 0, -10), LE = V(78), RA = V(58, 0, -10), RE = V(100),
		RL = V(-14), LL = V(26), Head = V(2, 26) })),
	recover(0.36, 0.12)
)
A.Punch4 = seq( -- heavy straight: deep load, drive through with the whole body
	K(0.1, P(GUARD, { Root = V(-2), Waist = V(0, -38), RA = V(-26, 0, 16), RE = V(115), LA = V(85, 0, -6), LE = V(30),
		RK = V(-36), LK = V(-32), Head = V(0, 28) })),
	K(0.18, rightStraight({ Root = V(-18), Waist = V(-10, 44), LA = V(12, 0, -20), LE = V(50), RL = V(-32), LL = V(38) })),
	K(0.24, rightStraight({ Root = V(-20), Waist = V(-12, 48), RA = V(96, 0, -2), LA = V(8, 0, -22), LE = V(50), RL = V(-34), LL = V(40) })),
	K(0.38, rightStraight({ Root = V(-16), Waist = V(-10, 40), LA = V(12, 0, -20), LE = V(50) })),
	recover(0.55, 0.14)
)

Animator.Animations = A

---------------------------------------------------------------- playback
local rigCache = setmetatable({}, { __mode = "k" }) -- character -> { tracks = {name -> AnimationTrack} }

-- joint info for a character: limb id -> { part0, part1, rot }, plus part1 name -> part0 name
local function scanRig(character)
	local byName, parentOf = {}, {}
	for _, d in ipairs(character:GetDescendants()) do
		local p0, p1, rot
		if d:IsA("Motor6D") then
			p0, p1, rot = d.Part0, d.Part1, d.C0.Rotation
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			p0, p1, rot = d.Attachment0.Parent, d.Attachment1.Parent, d.Attachment0.CFrame.Rotation
		end
		if p0 and p1 then
			byName[d.Name] = { part0 = p0.Name, part1 = p1.Name, rot = rot }
			parentOf[p1.Name] = p0.Name
		end
	end
	local limbs = {}
	for limb, names in pairs(MOTORS) do
		for _, n in ipairs(names) do
			if byName[n] then limbs[limb] = byName[n] break end
		end
	end
	return limbs, parentOf
end

local function buildSequence(anim, limbs, parentOf)
	local used = {}
	for _, k in ipairs(anim) do
		for limb in pairs(k.pose) do
			if limbs[limb] then used[limb] = true end
		end
	end
	local ks = Instance.new("KeyframeSequence")
	ks.Loop = false
	ks.Priority = Enum.AnimationPriority.Action

	local function addKeyframe(t, pose)
		local kf = Instance.new("Keyframe")
		kf.Time = t
		local poses = {}
		local function poseFor(partName)
			if poses[partName] then return poses[partName] end
			local p = Instance.new("Pose")
			p.Name = partName
			p.EasingStyle = Enum.PoseEasingStyle.Cubic
			p.EasingDirection = Enum.PoseEasingDirection.Out
			local parentName = parentOf[partName]
			p.Parent = parentName and poseFor(parentName) or kf
			poses[partName] = p
			return p
		end
		for limb in pairs(used) do
			local j = limbs[limb]
			local deg = pose[limb] or Vector3.zero
			local r = CFrame.fromEulerAnglesXYZ(math.rad(deg.X), math.rad(deg.Y), math.rad(deg.Z))
			-- pose angles are in the parent part's space; convert to the joint's own space
			poseFor(j.part1).CFrame = j.rot:Inverse() * r * j.rot
		end
		kf.Parent = ks
	end

	addKeyframe(0, {})
	for _, k in ipairs(anim) do
		addKeyframe(k.t, k.pose)
	end
	return ks
end

local function tracksFor(character)
	local entry = rigCache[character]
	if entry then return entry end
	local hum = character:FindFirstChildOfClass("Humanoid")
	local animator = hum and (hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum))
	if not animator then return nil end
	local limbs, parentOf = scanRig(character)
	entry = { tracks = {} }
	for name, anim in pairs(A) do
		local ok, track = pcall(function()
			local id = KeyframeSequenceProvider:RegisterKeyframeSequence(buildSequence(anim, limbs, parentOf))
			local a = Instance.new("Animation")
			a.AnimationId = id
			return animator:LoadAnimation(a)
		end)
		if ok then
			entry.tracks[name] = track
		else
			warn("FistAnimator: could not build " .. name .. ": " .. tostring(track))
		end
	end
	rigCache[character] = entry
	return entry
end

function Animator.Play(character, name, speed)
	if not character or not A[name] then return end
	local entry = tracksFor(character)
	local track = entry and entry.tracks[name]
	if not track then return end
	for _, other in pairs(entry.tracks) do
		if other ~= track and other.IsPlaying then other:Stop(0.12) end
	end
	track:Play(0.08, 1, speed or 1)
end

-- freeze a character on one moment of an animation (for tuning poses in Studio)
function Animator.Preview(character, name, time)
	local entry = tracksFor(character)
	local track = entry and entry.tracks[name]
	if not track then return end
	for _, other in pairs(entry.tracks) do
		if other.IsPlaying then other:Stop(0) end
	end
	track:Play(0, 1, 0)
	track.TimePosition = time
end

-- build a character's tracks ahead of time so the first punch has no hitch
function Animator.Preload(character)
	if character then task.spawn(tracksFor, character) end
end

return Animator
