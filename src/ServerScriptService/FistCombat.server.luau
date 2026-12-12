-- FistCombat: server side of the Fist fighting style.
-- Validates skill use (cooldown, mastery), runs hitboxes, damage, knockback, VFX and mastery XP.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("FistConfig"))
local Sounds = require(ReplicatedStorage:WaitForChild("FistSounds"))
local GroundFX = require(ReplicatedStorage:WaitForChild("GroundFX"))

local shakeRemote = ReplicatedStorage:FindFirstChild("ExplosionShake") or Instance.new("RemoteEvent")
shakeRemote.Name = "ExplosionShake"
shakeRemote.Parent = ReplicatedStorage

-- layered particle effects are drawn on every client by FistVFX (see ReplicatedStorage.FistVFX)
local vfxRemote = ReplicatedStorage:FindFirstChild("FistVFXEvent") or Instance.new("RemoteEvent")
vfxRemote.Name = "FistVFXEvent"
vfxRemote.Parent = ReplicatedStorage
local function vfx(kind, ...)
	vfxRemote:FireAllClients(kind, ...)
end

local remote = ReplicatedStorage:FindFirstChild("FistSkill") or Instance.new("RemoteEvent")
remote.Name = "FistSkill"
remote.Parent = ReplicatedStorage

local animRemote = ReplicatedStorage:FindFirstChild("FistAnim") or Instance.new("RemoteEvent")
animRemote.Name = "FistAnim"
animRemote.Parent = ReplicatedStorage

local fx = workspace:FindFirstChild("FistFX") or Instance.new("Folder")
fx.Name = "FistFX"
fx.Parent = workspace

-- physical (body) style: plain white impact effects, no elements
local WHITE = Color3.fromRGB(255, 255, 255)
local PALE = Color3.fromRGB(214, 224, 240)
local EMBER = Color3.fromRGB(200, 50, 30)

local cooldowns = {} -- [player][key] = time when ready

---------------------------------------------------------------- players, mastery & the Fist tool
-- A handle-less Tool in the hotbar: equip it to show the skill panel and use skills
local function giveTool(player)
	local backpack = player:WaitForChild("Backpack")
	local character = player.Character
	if backpack:FindFirstChild(Config.ToolName) or (character and character:FindFirstChild(Config.ToolName)) then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name = Config.ToolName
	tool.ToolTip = "Fist fighting style"
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool.Parent = backpack
end

local function onPlayer(player)
	player:SetAttribute("FistMastery", RunService:IsStudio() and Config.StudioMastery or Config.StartMastery)
	player:SetAttribute("FistXP", 0)
	cooldowns[player] = {}
	player.CharacterAdded:Connect(function()
		task.defer(giveTool, player)
	end)
	if player.Character then giveTool(player) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	if not cooldowns[player] then onPlayer(player) end
end
local combos = {} -- [player] = { index, last }
Players.PlayerRemoving:Connect(function(player)
	cooldowns[player] = nil
	combos[player] = nil
end)

local function addXP(player, amount)
	local mastery = player:GetAttribute("FistMastery") or 1
	if mastery >= Config.MaxMastery then return end
	local xp = (player:GetAttribute("FistXP") or 0) + amount
	while xp >= Config.XPNeeded(mastery) and mastery < Config.MaxMastery do
		xp -= Config.XPNeeded(mastery)
		mastery += 1
	end
	player:SetAttribute("FistMastery", mastery)
	player:SetAttribute("FistXP", xp)
end

---------------------------------------------------------------- helpers
local function rootOf(character)
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function neon(size, cf, color, shape)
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
	if shape then p.Shape = shape end
	p.Parent = fx
	return p
end

local function burst(cf, size)
	vfx("Impact", cf.Position, cf.LookVector, size / 2.5)
end

local function ring(pos, from, to, color, life)
	local r = neon(Vector3.new(0.5, from, from), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.PartType.Cylinder)
	r.Transparency = 0.6
	TweenService:Create(r, TweenInfo.new(life, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.5, to, to),
		Transparency = 1,
	}):Play()
	Debris:AddItem(r, life + 0.05)
end

local function damageNumber(model, amount)
	local head = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
	if not head then return end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(80, 30)
	gui.StudsOffsetWorldSpace = Vector3.new(math.random(-15, 15) / 10, 2.5, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = head
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = tostring(amount)
	label.TextColor3 = PALE
	label.TextStrokeTransparency = 0.2
	label.TextStrokeColor3 = EMBER
	label.Parent = gui
	gui.Parent = head
	TweenService:Create(gui, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = gui.StudsOffsetWorldSpace + Vector3.new(0, 3, 0),
	}):Play()
	TweenService:Create(label, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	Debris:AddItem(gui, 0.85)
end

-- Push a root (attacker or target) along `velocity` for `time` seconds.
-- Uses a bounded force: an unlimited MaxForce can stall the physics solver.
local function lunge(root, velocity, time)
	local att = Instance.new("Attachment")
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = root.AssemblyMass * 4000
	lv.VectorVelocity = velocity
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = root
	Debris:AddItem(lv, time)
	Debris:AddItem(att, time)
end

-- Damages every humanoid (except the attacker) within `radius` of `pos`.
-- knock(targetRoot) returns the velocity to give each target, or nil.
local function hitArea(player, pos, radius, damage, knock, sound)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, fx }
	local seen, hits = {}, 0
	for _, part in ipairs(workspace:GetPartBoundsInRadius(pos, radius, params)) do
		local model = part:FindFirstAncestorOfClass("Model")
		local hum = model and model:FindFirstChildOfClass("Humanoid")
		if hum and not seen[hum] and hum.Health > 0 then
			seen[hum] = true
			hits += 1
			hum:TakeDamage(damage)
			damageNumber(model, damage)
			local root = rootOf(model)
			if root and knock then
				local v = knock(root)
				if v then
					-- hold the push briefly so ground friction can't cancel it, then let it fly
					root.AssemblyLinearVelocity = v
					lunge(root, v, 0.1)
				end
			end
			local at = root and root.Position or pos
			vfx("Impact", at, at - pos, 0.8)
			Sounds.Play(sound or "Hit", root or pos)
		end
	end
	if hits > 0 then
		addXP(player, Config.XPPerHit * hits)
	end
	return hits
end

local function flatLook(root)
	local look = root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	return look.Magnitude > 0 and look.Unit or Vector3.new(0, 0, -1)
end

---------------------------------------------------------------- skills
local skills = {}

-- Z: dash forward and punch
skills.Z = function(player, root, cfg)
	local dir = flatLook(root)
	lunge(root, dir * 40, 0.12)
	Sounds.Play("HeavySwing", root)
	vfx("WindCone", root.Position, dir, 12, 1)
	burst(root.CFrame * CFrame.new(0, 0, -2), 2.5, WHITE, 2, 0.2)
	task.wait(0.16)
	local front = root.Position + dir * 4
	burst(CFrame.new(front), 3, PALE, 2.8, 0.25)
	hitArea(player, front, 6, cfg.damage, function(t)
		return dir * 16
	end, "HeavyHit")
end

-- X: uppercut that launches enemies upward
skills.X = function(player, root, cfg)
	task.wait(0.14) -- crouch wind-up
	local dir = flatLook(root)
	local front = root.Position + dir * 4
	Sounds.Play("Uppercut", root)
	local arc = neon(Vector3.new(1, 8, 2), CFrame.new(front) * CFrame.Angles(math.rad(-20), 0, 0), WHITE)
	arc.Transparency = 0.45
	vfx("WindCone", front - Vector3.new(0, 1.5, 0), (dir * 0.35 + Vector3.new(0, 1, 0)).Unit, 10, 0.9)
	TweenService:Create(arc, TweenInfo.new(0.3), {
		CFrame = CFrame.new(front + Vector3.new(0, 8, 0)) * CFrame.Angles(math.rad(-20), 0, 0),
		Transparency = 1,
	}):Play()
	Debris:AddItem(arc, 0.35)
	burst(CFrame.new(front), 4, PALE, 2.5, 0.3)
	hitArea(player, front, 7, cfg.damage, function()
		return dir * 8 + Vector3.new(0, 30, 0)
	end, "HeavyHit")
end

-- C: barrage of fists
skills.C = function(player, root, cfg)
	task.wait(0.06)
	for n = 1, cfg.hits do
		if not root.Parent then return end
		local dir = flatLook(root)
		local side = root.CFrame.RightVector * (math.random() - 0.5) * 3
		local up = Vector3.new(0, (math.random() - 0.5) * 2.5, 0)
		local from = root.Position + dir * 1.5 + side + up
		local fist = neon(Vector3.new(1.4, 1.4, 1.8), CFrame.lookAt(from, from + dir), WHITE)
		TweenService:Create(fist, TweenInfo.new(0.12), {
			CFrame = CFrame.lookAt(from + dir * 5, from + dir * 6),
			Transparency = 1,
		}):Play()
		Debris:AddItem(fist, 0.15)
		fist.Transparency = 0.35
		if n % 3 == 1 then vfx("WindCone", from, dir, 6, 0.5) end
		Sounds.Play("Rapid", root)
		hitArea(player, root.Position + dir * 4.5, 5.5, cfg.damage, function()
			return dir * 4
		end)
		task.wait(0.08)
	end
	local dir = flatLook(root)
	burst(CFrame.new(root.Position + dir * 5), 4, PALE, 3, 0.3)
	Sounds.Play("HeavyHit", root.Position + dir * 5)
end

-- V: Titan Fist: gather power, then one huge straight punch that sends a shockwave forward
skills.V = function(player, root, cfg)
	Sounds.Play("Charge", root)
	local arm = player.Character:FindFirstChild("Right Arm") or player.Character:FindFirstChild("RightHand") or root
	vfx("Charge", arm, 0.45, 1.2) -- energy pulled into the fist
	task.wait(0.45)
	if not root.Parent then return end
	local dir = flatLook(root)
	lunge(root, dir * 35, 0.1)
	task.wait(0.06)
	local origin = root.Position
	Sounds.Play("Boom", origin + dir * 4)
	vfx("WindCone", origin, dir, 24, 2)
	shakeRemote:FireAllClients(origin, 16)
	GroundFX.Trench(origin - Vector3.new(0, 2.5, 0), dir, 20)
	-- shockwave rings travelling forward, facing the punch direction
	for k = 0, 2 do
		local at = origin + dir * (4 + k * 6)
		local wave = neon(Vector3.new(0.4, 3, 3), CFrame.lookAt(at, at + dir) * CFrame.Angles(0, math.rad(90), 0), k == 0 and WHITE or PALE, Enum.PartType.Cylinder)
		wave.Transparency = 0.45 + k * 0.15
		TweenService:Create(wave, TweenInfo.new(0.35 + k * 0.08, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.4, 14 + k * 4, 14 + k * 4),
			CFrame = CFrame.lookAt(at + dir * 6, at + dir * 7) * CFrame.Angles(0, math.rad(90), 0),
			Transparency = 1,
		}):Play()
		Debris:AddItem(wave, 0.5 + k * 0.08)
	end
	local beam = neon(Vector3.new(2.5, 2.5, 4), CFrame.lookAt(origin + dir * 4, origin + dir * 5), WHITE)
	TweenService:Create(beam, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.3, 0.3, 26),
		CFrame = CFrame.lookAt(origin + dir * 16, origin + dir * 17),
		Transparency = 1,
	}):Play()
	Debris:AddItem(beam, 0.35)
	burst(CFrame.new(origin + dir * 4), 4, WHITE, 2.8, 0.3)
	-- one hit per target along the line in front
	local hitSet = {}
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, fx }
	for _, d in ipairs({ 4, 10, 16 }) do
		for _, part in ipairs(workspace:GetPartBoundsInRadius(origin + dir * d, 6, params)) do
			local m = part:FindFirstAncestorOfClass("Model")
			if m then hitSet[m] = true end
		end
	end
	for m in pairs(hitSet) do
		local hum = m:FindFirstChildOfClass("Humanoid")
		local mr = rootOf(m)
		if hum and mr and hum.Health > 0 then
			hitArea(player, mr.Position, 0.5, cfg.damage, function()
				return dir * 70 + Vector3.new(0, 10, 0)
			end, "HeavyHit")
		end
	end
end

-- F: stomp that sends a shockwave around the player
skills.F = function(player, root, cfg)
	local hum = player.Character:FindFirstChildOfClass("Humanoid")
	local ground = root.Position - Vector3.new(0, hum and (hum.HipHeight + root.Size.Y / 2) or 3, 0)
	task.wait(0.25)
	Sounds.Play("Stomp", ground)
	GroundFX.Crater(ground, 9)
	vfx("GroundDust", ground, 11, 1.4)
	ring(ground + Vector3.new(0, 0.3, 0), 4, 48, WHITE, 0.5)
	ring(ground + Vector3.new(0, 0.6, 0), 2, 30, PALE, 0.35)
	burst(CFrame.new(ground), 6, WHITE, 3, 0.35)
	shakeRemote:FireAllClients(ground, 14)
	hitArea(player, ground, 22, cfg.damage, function(t)
		local away = t.Position - ground
		away = Vector3.new(away.X, 0, away.Z)
		return (away.Magnitude > 0 and away.Unit or Vector3.zero) * 45 + Vector3.new(0, 12, 0)
	end, "HeavyHit")
end

---------------------------------------------------------------- requests
-- basic attack: 4-hit combo (jab, cross, hook, heavy straight); the 4th knocks back
local function punch(player, root)
	local P = Config.Punch
	local now = os.clock()
	local c = combos[player] or { index = 0, last = 0 }
	if now - c.last > P.comboReset then c.index = 0 end
	c.index = c.index % 4 + 1
	c.last = now
	combos[player] = c
	local finisher = c.index == 4
	animRemote:FireAllClients(player.Character, "Punch" .. c.index)
	task.wait(finisher and 0.18 or 0.08)
	if not root.Parent then return finisher end
	local dir = flatLook(root)
	local front = root.Position + dir * 3.5
	lunge(root, dir * (finisher and 26 or 14), 0.08)
	Sounds.Play(finisher and "HeavySwing" or "Swing", root)
	vfx("WindCone", root.Position + dir, dir, finisher and 9 or 5, finisher and 1 or 0.55)
	burst(CFrame.new(front), finisher and 2.6 or 1.5, finisher and PALE or WHITE, 2.2, 0.15)
	hitArea(player, front, 5, finisher and P.finisherDamage or P.damage, function()
		return finisher and (dir * 38 + Vector3.new(0, 6, 0)) or dir * 4
	end, finisher and "HeavyHit" or "Hit")
	return finisher
end

remote.OnServerEvent:Connect(function(player, key, target)
	local cds = cooldowns[player]
	if not cds or type(key) ~= "string" then return end
	local character = player.Character
	local root = rootOf(character)
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then return end
	-- skills only work while the Fist tool is equipped (held tools are parented to the character)
	if not character:FindFirstChild(Config.ToolName) then return end
	local now = os.clock()
	-- a skill or punch already in progress blocks new ones briefly
	if (cds.busy or 0) > now then return end

	if key == "M1" then
		if (cds.M1 or 0) > now then return end
		cds.M1 = now + Config.Punch.cooldown
		cds.busy = now + 0.15
		task.spawn(function()
			if punch(player, root) then
				cds.M1 = os.clock() + Config.Punch.finisherCooldown
			end
		end)
		return
	end

	local cfg = Config.Skills[key]
	if not cfg then return end
	if (player:GetAttribute("FistMastery") or 0) < cfg.mastery then return end
	if (cds[key] or 0) > now then return end
	cds[key] = now + cfg.cooldown
	cds.busy = now + 0.4
	remote:FireClient(player, key, cfg.cooldown)
	animRemote:FireAllClients(character, key)
	task.spawn(skills[key], player, root, cfg, target)
end)

---------------------------------------------------------------- training dummies
local dummies = workspace:FindFirstChild("TrainingDummies") or Instance.new("Folder")
dummies.Name = "TrainingDummies"
dummies.Parent = workspace

local function blockDummy()
	-- fallback when avatar rigs can't be created: a simple block body
	local m = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Parent = m
	local function piece(name, size, offset, color)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.CFrame = root.CFrame * offset
		p.Parent = m
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
		return p
	end
	piece("Torso", Vector3.new(2, 2, 1), CFrame.new(), Color3.fromRGB(160, 120, 80))
	piece("Head", Vector3.new(1.4, 1.2, 1.2), CFrame.new(0, 1.6, 0), Color3.fromRGB(200, 170, 120))
	piece("Legs", Vector3.new(2, 2, 1), CFrame.new(0, -2, 0), Color3.fromRGB(90, 70, 50))
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.HipHeight = 2
	hum.Parent = m
	m.PrimaryPart = root
	return m
end

local function spawnDummy(cf)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6)
	end)
	if not ok or not model then
		model = blockDummy()
	end
	model.Name = "Dummy"
	local hum = model:FindFirstChildOfClass("Humanoid")
	hum.MaxHealth = 300
	hum.Health = 300
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
	model:PivotTo(cf)
	model.Parent = dummies
	hum.Died:Connect(function()
		task.wait(3)
		model:Destroy()
		spawnDummy(cf)
	end)
end

task.defer(function()
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local base = spawn and spawn.Position or Vector3.zero
	for i = -1, 1 do
		spawnDummy(CFrame.new(base + Vector3.new(i * 10, 4, -22)) * CFrame.Angles(0, math.pi, 0))
	end
end)
