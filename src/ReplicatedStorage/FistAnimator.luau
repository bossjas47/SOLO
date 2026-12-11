-- FistAnimator: procedural keyframe animations for punches and Fist skills.
-- Works on R6 and R15 without uploaded animation assets: it overrides Motor6D.Transform
-- every frame after Roblox's own Animator has run, so only the limbs an animation uses move.
-- Motor6D.Transform does not replicate, so every client plays the animation for every character.
local RunService = game:GetService("RunService")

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

-- basic punch combo (4 hits)
A.Punch1 = { K(0.07, { Root = V(0, -25), RA = V(-25, 0, 10), RE = V(90), LA = V(60, 0, -15), LE = V(100) }),
	K(0.14, { Root = V(-5, 30), RA = V(92), RE = V(5), LA = V(55, 0, -15), LE = V(100) }),
	K(0.24, { Root = V(-5, 30), RA = V(92), RE = V(5), LA = V(55, 0, -15), LE = V(100) }),
	K(0.36, {}) }
A.Punch2 = { K(0.07, { Root = V(0, 25), LA = V(-25, 0, -10), LE = V(90), RA = V(60, 0, 15), RE = V(100) }),
	K(0.14, { Root = V(-5, -30), LA = V(92), LE = V(5), RA = V(55, 0, 15), RE = V(100) }),
	K(0.24, { Root = V(-5, -30), LA = V(92), LE = V(5), RA = V(55, 0, 15), RE = V(100) }),
	K(0.36, {}) }
A.Punch3 = { K(0.08, { Root = V(0, -35), RA = V(20, 0, 70), RE = V(80), LA = V(60, 0, -15), LE = V(100) }),
	K(0.16, { Root = V(-5, 40), RA = V(85, 40, 20), RE = V(30), LA = V(40, 0, -20), LE = V(90) }),
	K(0.26, { Root = V(-5, 40), RA = V(85, 40, 20), RE = V(30), LA = V(40, 0, -20), LE = V(90) }),
	K(0.4, {}) }
A.Punch4 = { K(0.1, { Root = V(-15, -20), RA = V(-30, 0, 10), RE = V(100), RL = V(25), LL = V(-15), LA = V(60, 0, -15), LE = V(100) }),
	K(0.2, { Root = V(10, 25), RA = V(160), RE = V(20), RL = V(-10), LL = V(10), LA = V(-20), LE = V(40) }),
	K(0.34, { Root = V(10, 25), RA = V(160), RE = V(20), LA = V(-20), LE = V(40) }),
	K(0.5, {}) }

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
local rigs = setmetatable({}, { __mode = "k" }) -- character -> { limb -> motor }
local playing = {} -- character -> { anim, start, limbs }

local function rigOf(character)
	local rig = rigs[character]
	if rig then return rig end
	rig = {}
	local byName = {}
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("Motor6D") then byName[d.Name] = d end
	end
	for limb, names in pairs(MOTORS) do
		for _, n in ipairs(names) do
			if byName[n] then rig[limb] = byName[n] break end
		end
	end
	rigs[character] = rig
	return rig
end

local function ease(a)
	return 1 - (1 - a) * (1 - a) -- quad out
end

local function sample(anim, limb, t)
	local prevT, prevV = 0, Vector3.zero
	for _, k in ipairs(anim) do
		local v = k.pose[limb] or Vector3.zero
		if t <= k.t then
			local a = k.t > prevT and (t - prevT) / (k.t - prevT) or 1
			return prevV:Lerp(v, ease(a))
		end
		prevT, prevV = k.t, v
	end
	return nil -- finished
end

function Animator.Play(character, name, speed)
	local anim = A[name]
	if not character or not anim then return end
	local limbs = {}
	for _, k in ipairs(anim) do
		for limb in pairs(k.pose) do limbs[limb] = true end
	end
	rigs[character] = nil -- re-scan in case the character changed
	playing[character] = { anim = anim, start = os.clock(), speed = speed or 1, limbs = limbs }
end

local step = RunService.PreSimulation or RunService.Stepped
step:Connect(function()
	local now = os.clock()
	for character, track in pairs(playing) do
		if not character.Parent then
			playing[character] = nil
			continue
		end
		local rig = rigOf(character)
		local t = (now - track.start) * track.speed
		local done = false
		for limb in pairs(track.limbs) do
			local motor = rig[limb]
			if motor then
				local deg = sample(track.anim, limb, t)
				if not deg then
					done = true
					break
				end
				local r = CFrame.fromEulerAnglesXYZ(math.rad(deg.X), math.rad(deg.Y), math.rad(deg.Z))
				local c0 = motor.C0.Rotation
				-- rotate about the joint in the parent's space, whatever the rig's joint orientation
				motor.Transform = c0:Inverse() * r * c0
			end
		end
		if done or t > track.anim[#track.anim].t then
			playing[character] = nil
		end
	end
end)

return Animator
