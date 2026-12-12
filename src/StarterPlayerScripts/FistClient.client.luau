-- FistClient: Fist skill panel (bottom-right) and input. Keys Z X C V F, or tap a skill row on touch screens.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local Config = require(ReplicatedStorage:WaitForChild("FistConfig"))
local remote = ReplicatedStorage:WaitForChild("FistSkill")
local animRemote = ReplicatedStorage:WaitForChild("FistAnim")
local Animator = require(ReplicatedStorage:WaitForChild("FistAnimator"))
require(ReplicatedStorage:WaitForChild("FistSounds")).Preload()
local FistVFX = require(ReplicatedStorage:WaitForChild("FistVFX"))
task.spawn(function() -- don't block the UI while waiting for the server's remote
	local vfxRemote = ReplicatedStorage:WaitForChild("FistVFXEvent", 30)
	if vfxRemote then vfxRemote.OnClientEvent:Connect(FistVFX.Handle) end
end)

-- play punch / skill animations for every character (Motor6D poses do not replicate)
animRemote.OnClientEvent:Connect(function(character, name)
	Animator.Play(character, name)
end)
if player.Character then Animator.Preload(player.Character) end
player.CharacterAdded:Connect(function(character)
	character:WaitForChild("Humanoid")
	task.wait(0.5)
	Animator.Preload(character)
end)

---------------------------------------------------------------- style
local PANEL = Color3.fromRGB(14, 12, 14)
local ROW = Color3.fromRGB(32, 28, 30)
local TEXT = Color3.fromRGB(244, 239, 233)
local MUTED = Color3.fromRGB(166, 156, 148)
local FIRE = Color3.fromRGB(255, 122, 26)
local GOLD = Color3.fromRGB(255, 194, 61)
local EMBER = Color3.fromRGB(200, 50, 30)
local LOCK = Color3.fromRGB(93, 86, 82)
local KEY_OFF = Color3.fromRGB(58, 51, 48)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(parent, r) return new("UICorner", { CornerRadius = UDim.new(0, r) }, parent) end
local function stroke(parent, color, transparency)
	return new("UIStroke", { Color = color, Transparency = transparency, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
end
local function text(parent, props)
	local l = new("TextLabel", { BackgroundTransparency = 1, TextColor3 = TEXT, Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left }, parent)
	for k, v in pairs(props) do l[k] = v end
	return l
end
local function fireGradient(parent, rotation)
	return new("UIGradient", {
		Rotation = rotation or 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, GOLD),
			ColorSequenceKeypoint.new(0.6, FIRE),
			ColorSequenceKeypoint.new(1, EMBER),
		}),
	}, parent)
end

---------------------------------------------------------------- panel
-- DisplayOrder above Roblox's TouchGui, whose full-screen control frame would otherwise eat taps
local gui = new("ScreenGui", { Name = "FistSkillUI", ResetOnSpawn = false, DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))

local panel = new("Frame", {
	Name = "Panel", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -10),
	Size = UDim2.fromOffset(200, 0), AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = PANEL, BackgroundTransparency = 0.22,
}, gui)
corner(panel, 10)
stroke(panel, Color3.new(1, 1, 1), 0.9)
new("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, panel)
new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, panel)
local uiScale = new("UIScale", {}, panel)

-- header
local head = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 0 }, panel)
text(head, { Visible = false, Text = "FIGHTING STYLE", TextSize = 10, TextColor3 = MUTED, Font = Enum.Font.GothamMedium, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, 0, 0, 12) })
local title = text(head, { Text = "FIST", Font = Enum.Font.GothamBlack, TextSize = 20, Position = UDim2.fromOffset(2, 0), Size = UDim2.new(0.5, 0, 1, 0), TextColor3 = Color3.new(1, 1, 1) })
fireGradient(title, 90)
text(head, { Text = "MAS.", TextSize = 9, TextColor3 = MUTED, Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.4, 0, 0, 0), Size = UDim2.new(0.6, -34, 1, 0) })
local masteryLabel = text(head, { Text = "1", TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -32, 0, 0), Size = UDim2.new(0, 30, 1, 0) })

local xpBack = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.92, Size = UDim2.new(1, 0, 0, 4), LayoutOrder = 1 }, panel)
corner(xpBack, 3)
local xpFill = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(0, 1) }, xpBack)
corner(xpFill, 3)
fireGradient(xpFill, 180)
new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 1), LayoutOrder = 2 }, panel)

-- skill rows
local rows = {}
for i, key in ipairs(Config.Order) do
	local cfg = Config.Skills[key]
	local row = new("TextButton", {
		Name = key, Text = "", AutoButtonColor = false, BackgroundColor3 = ROW, BackgroundTransparency = 0.14,
		Size = UDim2.new(1, 0, 0, 32), LayoutOrder = 10 + i, ClipsDescendants = true,
	}, panel)
	corner(row, 6)
	local rowStroke = stroke(row, Color3.new(1, 1, 1), 0.9)

	local fill = new("Frame", { Name = "Cooldown", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 2, Visible = false }, row)
	new("Frame", { BackgroundColor3 = FIRE, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 2, 1, 0), ZIndex = 2 }, fill)

	local keyBox = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.new(0, 4, 0.5, -12), Size = UDim2.fromOffset(24, 24), ZIndex = 3 }, row)
	corner(keyBox, 5)
	local keyGrad = fireGradient(keyBox, 90)
	local keyLabel = text(keyBox, { Text = key, Font = Enum.Font.Code, TextSize = 15, TextColor3 = Color3.fromRGB(26, 18, 12), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 4 })

	local name = text(row, { Text = cfg.name, TextSize = 13, Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -82, 1, 0), ZIndex = 3, TextTruncate = Enum.TextTruncate.AtEnd })
	local meta = text(row, { Visible = false, Text = cfg.desc .. " · " .. cfg.cooldown .. "s", Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = MUTED, Position = UDim2.fromOffset(54, 29), Size = UDim2.new(1, -130, 0, 14), ZIndex = 3, TextTruncate = Enum.TextTruncate.AtEnd })
	local tag = text(row, { Text = "Mas. " .. cfg.mastery, TextSize = 10, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(46, 14), ZIndex = 3 })
	local secs = text(row, { Text = "", Font = Enum.Font.Code, TextSize = 14, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(46, 16), ZIndex = 3, Visible = false })

	rows[key] = {
		row = row, stroke = rowStroke, fill = fill, keyBox = keyBox, keyGrad = keyGrad, keyLabel = keyLabel,
		name = name, meta = meta, tag = tag, secs = secs, readyAt = 0, duration = 1,
	}
end

---------------------------------------------------------------- state
local function mastery()
	return player:GetAttribute("FistMastery") or 1
end

local function paint()
	local m = mastery()
	masteryLabel.Text = tostring(m)
	local need = Config.XPNeeded(m)
	local xp = player:GetAttribute("FistXP") or 0
	xpFill.Size = UDim2.fromScale(m >= Config.MaxMastery and 1 or math.clamp(xp / need, 0, 1), 1)
	for key, r in pairs(rows) do
		local cfg = Config.Skills[key]
		local locked = m < cfg.mastery
		local cooling = r.readyAt > os.clock()
		local active = not locked and not cooling
		r.keyGrad.Enabled = active
		r.keyBox.BackgroundColor3 = active and Color3.new(1, 1, 1) or KEY_OFF
		r.keyLabel.TextColor3 = active and Color3.fromRGB(26, 18, 12) or (locked and LOCK or Color3.fromRGB(143, 133, 126))
		r.name.TextColor3 = locked and LOCK or TEXT
		r.tag.TextColor3 = locked and EMBER or MUTED
		r.row.BackgroundTransparency = locked and 0.3 or 0.14
		r.tag.Visible = not cooling
		r.secs.Visible = cooling
		r.fill.Visible = cooling
	end
end
for _, a in ipairs({ "FistMastery", "FistXP" }) do
	player:GetAttributeChangedSignal(a):Connect(paint)
end

local function flash(r)
	r.stroke.Color = FIRE
	r.stroke.Transparency = 0
	r.stroke.Thickness = 2
	TweenService:Create(r.stroke, TweenInfo.new(0.35), { Transparency = 0.9, Thickness = 1 }):Play()
	task.delay(0.35, function() r.stroke.Color = Color3.new(1, 1, 1) end)
end

---------------------------------------------------------------- input
local function aimPoint()
	if UserInputService.MouseEnabled then
		return mouse.Hit and mouse.Hit.Position
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root.Position + root.CFrame.LookVector * 40
end

---------------------------------------------------------------- equip state
local equipped = false
local function setEquipped(on)
	equipped = on
	panel.Visible = on
end
-- basic attack: tapping the screen (or left click) while holding Fist fires Tool.Activated
local lastPunch = 0
local hooked = setmetatable({}, { __mode = "k" })
local function hookTool(tool)
	if hooked[tool] then return end
	hooked[tool] = true
	tool.Activated:Connect(function()
		local now = os.clock()
		if now - lastPunch < 0.1 then return end
		lastPunch = now
		remote:FireServer("M1")
	end)
end
local function watchCharacter(character)
	local held = character:FindFirstChild(Config.ToolName)
	if held and held:IsA("Tool") then hookTool(held) end
	setEquipped(held ~= nil)
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and child.Name == Config.ToolName then hookTool(child) setEquipped(true) end
	end)
	character.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") and child.Name == Config.ToolName then setEquipped(false) end
	end)
end
setEquipped(false)
if player.Character then watchCharacter(player.Character) end
player.CharacterAdded:Connect(watchCharacter)

local function use(key)
	if not equipped then return end
	local r = rows[key]
	local cfg = Config.Skills[key]
	if not r then return end
	if mastery() < cfg.mastery or r.readyAt > os.clock() then return end
	remote:FireServer(key, key == "V" and aimPoint() or nil)
end

local KEYS = { [Enum.KeyCode.Z] = "Z", [Enum.KeyCode.X] = "X", [Enum.KeyCode.C] = "C", [Enum.KeyCode.V] = "V", [Enum.KeyCode.F] = "F" }
UserInputService.InputBegan:Connect(function(input, gp)
	if gp or UserInputService:GetFocusedTextBox() then return end
	local key = KEYS[input.KeyCode]
	if key then use(key) end
end)

local lastUse = {}
local function tap(key)
	-- Activated and InputBegan can both fire for one tap
	if os.clock() - (lastUse[key] or 0) < 0.15 then return end
	lastUse[key] = os.clock()
	use(key)
end
for key, r in pairs(rows) do
	r.row.Activated:Connect(function() tap(key) end)
	r.row.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then tap(key) end
	end)
end

-- server confirms the skill went off: start its cooldown
remote.OnClientEvent:Connect(function(key, cooldown)
	local r = rows[key]
	if not r then return end
	r.duration = cooldown
	r.readyAt = os.clock() + cooldown
	flash(r)
	paint()
end)

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local changed = false
	for _, r in pairs(rows) do
		if r.fill.Visible then
			local left = r.readyAt - now
			if left <= 0 then
				changed = true
			else
				r.fill.Size = UDim2.fromScale(left / r.duration, 1)
				r.secs.Text = string.format("%.1f", left)
			end
		end
	end
	if changed then paint() end
end)

-- shrink on small screens (phones)
local function fit()
	local vp = workspace.CurrentCamera.ViewportSize
	uiScale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720) * 1.1, 0.75, 1)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
fit()
paint()
