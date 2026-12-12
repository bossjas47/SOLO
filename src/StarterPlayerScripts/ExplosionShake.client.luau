-- ExplosionShake: shakes the camera when a heavy impact (Titan Fist, Quake Stomp) lands nearby
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local event = ReplicatedStorage:WaitForChild("ExplosionShake")
local camera = workspace.CurrentCamera

local trauma = 0

event.OnClientEvent:Connect(function(pos: Vector3, radius: number)
	local dist = (camera.CFrame.Position - pos).Magnitude
	local strength = math.clamp(1 - dist / (radius * 8), 0, 1)
	trauma = math.min(1, trauma + strength)
end)

RunService:BindToRenderStep("ExplosionShake", Enum.RenderPriority.Camera.Value + 2, function(dt)
	if trauma <= 0 then
		return
	end
	local amount = trauma * trauma
	local t = os.clock() * 25
	local rx = math.noise(t, 0.1) * 0.035 * amount
	local ry = math.noise(t, 4.7) * 0.035 * amount
	local rz = math.noise(t, 9.3) * 0.02 * amount
	camera.CFrame *= CFrame.Angles(rx, ry, rz)
	trauma = math.max(0, trauma - dt * 1.4)
end)
