-- NoJump: turns jumping off and hides the on-screen jump button on touch devices.
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local function disableJump(character)
	local hum = character:WaitForChild("Humanoid")
	hum.UseJumpPower = true
	hum.JumpPower = 0
	hum.JumpHeight = 0
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
end

if player.Character then disableJump(player.Character) end
player.CharacterAdded:Connect(disableJump)

-- the touch jump button lives in PlayerGui.TouchGui.TouchControlFrame.JumpButton
local function hideButton(gui)
	local button = gui:FindFirstChild("JumpButton", true)
	if button then
		button.Visible = false
		button:GetPropertyChangedSignal("Visible"):Connect(function()
			if button.Visible then button.Visible = false end
		end)
	end
end

local playerGui = player:WaitForChild("PlayerGui")
playerGui.DescendantAdded:Connect(function(d)
	if d.Name == "JumpButton" and d:IsA("GuiObject") then
		task.defer(hideButton, d.Parent)
	end
end)
local touchGui = playerGui:FindFirstChild("TouchGui")
if touchGui then hideButton(touchGui) end
