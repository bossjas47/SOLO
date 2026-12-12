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

-- Z: Iron Jab — wind up, step in with the left foot, straight right punch
A.Z = {
	K(0.1, { Root = V(-5, -25), RA = V(-15, 0, 8), LA = V(80, 0, -8), RL = V(-10), LL = V(10), Head = V(0, 20) }),
	K(0.18, { Root = V(-10, 25), RA = V(92, 0, -4), LA = V(25, 0, -12), RL = V(-25), LL = V(30), Head = V(0, -20) }),
	K(0.34, { Root = V(-10, 25), RA = V(92, 0, -4), LA = V(25, 0, -12), RL = V(-25), LL = V(30), Head = V(0, -20) }),
	K(0.5, {}),
}

-- X: Rising Uppercut — dip low, then drive the right fist up
A.X = {
	K(0.12, { Root = V(-18, -20), RA = V(-10, 0, 10), LA = V(75, 0, -10), RL = V(-10), LL = V(15), Head = V(10, 15) }),
	K(0.24, { Root = V(6, 20), RA = V(160, 0, -6), LA = V(30, 0, -15), RL = V(-15), LL = V(15), Head = V(-15, -15) }),
	K(0.45, { Root = V(6, 20), RA = V(160, 0, -6), LA = V(30, 0, -15), RL = V(-15), LL = V(15), Head = V(-15, -15) }),
	K(0.65, {}),
}

-- C: Hundred Fists — guard, then alternating straight punches with a slight twist
do
	local guard = { Root = V(-8, 0), RA = V(70, 0, -6), LA = V(70, 0, 6), RL = V(-12), LL = V(18) }
	local keys = { K(0.06, guard) }
	local t = 0.06
	for i = 1, 12 do
		t += 0.08
		local right = i % 2 == 1
		keys[#keys + 1] = K(t, {
			Root = V(-8, right and 12 or -12),
			RA = right and V(92, 0, -4) or V(55, 0, -8),
			LA = right and V(55, 0, 8) or V(92, 0, 4),
			RL = V(-12), LL = V(18),
		})
	end
	keys[#keys + 1] = K(t + 0.2, {})
	A.C = keys
end

-- V: Titan Fist — pull the right fist back to charge, then one huge straight punch
A.V = {
	K(0.15, { Root = V(-4, -38), RA = V(-35, 0, 18), LA = V(85, 0, -6), RL = V(-6), LL = V(10), Head = V(0, 30) }),
	K(0.45, { Root = V(-2, -42), RA = V(-45, 0, 20), LA = V(88, 0, -6), RL = V(-8), LL = V(12), Head = V(0, 34) }),
	K(0.55, { Root = V(-18, 32), RA = V(100, 0, -4), LA = V(5, 0, -20), RL = V(-32), LL = V(36), Head = V(6, -26) }),
	K(0.9, { Root = V(-18, 32), RA = V(100, 0, -4), LA = V(5, 0, -20), RL = V(-32), LL = V(36), Head = V(6, -26) }),
	K(1.1, {}),
}

-- F: Quake Stomp — hop with arms up, then slam down with arms thrown out
A.F = {
	K(0.12, { Root = V(-6), RA = V(140, 0, 20), LA = V(140, 0, -20), RL = V(30), LL = V(30), Head = V(-10) }),
	K(0.25, { Root = V(-18), RA = V(15, 0, 55), LA = V(15, 0, -55), RL = V(-8), LL = V(8), Head = V(15) }),
	K(0.5, { Root = V(-18), RA = V(15, 0, 55), LA = V(15, 0, -55), RL = V(-8), LL = V(8), Head = V(15) }),
	K(0.7, {}),
}

-- Basic attack combo (tap the screen while holding Fist): jab, cross, hook, heavy straight
A.Punch1 = { -- left jab
	K(0.06, { Root = V(-6, -22), RA = V(70, 0, 10), LA = V(92, 0, -4), RL = V(-10), LL = V(14), Head = V(0, 18) }),
	K(0.16, { Root = V(-6, -22), RA = V(70, 0, 10), LA = V(92, 0, -4), RL = V(-10), LL = V(14), Head = V(0, 18) }),
	K(0.3, {}),
}
A.Punch2 = { -- right cross
	K(0.07, { Root = V(-8, 26), RA = V(94, 0, -4), LA = V(70, 0, -12), RL = V(-18), LL = V(22), Head = V(0, -20) }),
	K(0.17, { Root = V(-8, 26), RA = V(94, 0, -4), LA = V(70, 0, -12), RL = V(-18), LL = V(22), Head = V(0, -20) }),
	K(0.32, {}),
}
A.Punch3 = { -- left hook, elbow out and swinging across
	K(0.05, { Root = V(-4, 20), RA = V(70, 0, 10), LA = V(85, 0, -70), RL = V(-8), LL = V(12), Head = V(0, -15) }),
	K(0.13, { Root = V(-8, -30), RA = V(70, 0, 10), LA = V(90, 0, -25), RL = V(-12), LL = V(16), Head = V(0, 22) }),
	K(0.22, { Root = V(-8, -30), RA = V(70, 0, 10), LA = V(90, 0, -25), RL = V(-12), LL = V(16), Head = V(0, 22) }),
	K(0.36, {}),
}
A.Punch4 = { -- heavy right straight: pull back, then lunge through
	K(0.1, { Root = V(-2, -30), RA = V(-30, 0, 15), LA = V(85, 0, -10), RL = V(-6), LL = V(10), Head = V(0, 22) }),
	K(0.2, { Root = V(-16, 32), RA = V(98, 0, -4), LA = V(10, 0, -18), RL = V(-30), LL = V(34), Head = V(5, -24) }),
	K(0.38, { Root = V(-16, 32), RA = V(98, 0, -4), LA = V(10, 0, -18), RL = V(-30), LL = V(34), Head = V(5, -24) }),
	K(0.55, {}),
}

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
		if other ~= track and other.IsPlaying then other:Stop(0.05) end
	end
	track:Play(0.05, 1, speed or 1)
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
