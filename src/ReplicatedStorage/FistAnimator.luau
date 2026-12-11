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

-- Poses are Euler angles in degrees, in the parent part's space:
--   X = swing forward (+) / back (-), Y = twist (+ turns left), Z = raise sideways (+ right arm out, - left arm out)
local function V(x, y, z) return Vector3.new(x or 0, y or 0, z or 0) end
local function K(t, pose) return { t = t, pose = pose } end

local A = {}

-- Z: Iron Jab (dash punch)
A.Z = { K(0.1, { Root = V(-10, -35), RA = V(-35, 0, 10), RE = V(100), LA = V(60, 0, -20), LE = V(110), RL = V(20), LL = V(-20) }),
	K(0.18, { Root = V(-20, 35), RA = V(95), RE = V(0), LA = V(-45), LE = V(30), RL = V(-35), LL = V(45), LK = V(-40) }),
	K(0.34, { Root = V(-20, 35), RA = V(95), RE = V(0), LA = V(-45), LE = V(30), RL = V(-35), LL = V(45), LK = V(-40) }),
	K(0.5, {}) }

-- X: Rising Uppercut
A.X = { K(0.12, { Root = V(-25, -25), RA = V(-30, 0, 15), RE = V(110), LA = V(50, 0, -15), LE = V(100), RL = V(45), LL = V(30), RK = V(-60), LK = V(-50) }),
	K(0.24, { Root = V(15, 30), RA = V(175), RE = V(10), LA = V(-30, 0, -20), LE = V(40), RL = V(-10), LL = V(35), LK = V(-70) }),
	K(0.45, { Root = V(15, 30), RA = V(175), RE = V(10), LA = V(-30, 0, -20), LE = V(40), RL = V(-10), LL = V(35), LK = V(-70) }),
	K(0.65, {}) }

-- C: Hundred Fists (alternating rapid punches)
do
	local keys = { K(0.06, { Root = V(-10, 0), RA = V(60, 0, 10), RE = V(90), LA = V(60, 0, -10), LE = V(90), RL = V(20), LL = V(-20) }) }
	local t = 0.06
	for i = 1, 12 do
		t += 0.08
		local right = i % 2 == 1
		keys[#keys + 1] = K(t, {
			Root = V(-10, right and 15 or -15),
			RA = right and V(95, 0, 5) or V(45, 0, 15), RE = right and V(0) or V(100),
			LA = right and V(45, 0, -15) or V(95, 0, -5), LE = right and V(100) or V(0),
			RL = V(20), LL = V(-20),
		})
	end
	keys[#keys + 1] = K(t + 0.2, {})
	A.C = keys
end

-- V: Meteor Fist (raise fist to the sky, then point the strike)
A.V = { K(0.15, { Root = V(10, 0), RA = V(175, 0, 5), RE = V(0), LA = V(-20, 0, -25), LE = V(20), Head = V(25) }),
	K(0.5, { Root = V(10, 0), RA = V(178, 0, 5), RE = V(0), LA = V(-20, 0, -25), LE = V(20), Head = V(30) }),
	K(0.62, { Root = V(-20, 10), RA = V(70), RE = V(0), LA = V(-35, 0, -20), LE = V(30), RL = V(-25), LL = V(30), Head = V(-10) }),
	K(0.95, { Root = V(-20, 10), RA = V(70), RE = V(0), LA = V(-35, 0, -20), LE = V(30), RL = V(-25), LL = V(30), Head = V(-10) }),
	K(1.15, {}) }

-- F: Quake Stomp (jump, tuck, slam)
A.F = { K(0.12, { Root = V(-10), RA = V(150, 0, 20), RE = V(30), LA = V(150, 0, -20), LE = V(30), RL = V(70), LL = V(70), RK = V(-90), LK = V(-90) }),
	K(0.25, { Root = V(-25), RA = V(-10, 0, 50), RE = V(20), LA = V(-10, 0, -50), LE = V(20), RL = V(-10), LL = V(80), LK = V(-90) }),
	K(0.5, { Root = V(-25), RA = V(-10, 0, 50), RE = V(20), LA = V(-10, 0, -50), LE = V(20), RL = V(-10), LL = V(80), LK = V(-90) }),
	K(0.7, {}) }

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

-- build a character's tracks ahead of time so the first punch has no hitch
function Animator.Preload(character)
	if character then task.spawn(tracksFor, character) end
end

return Animator
