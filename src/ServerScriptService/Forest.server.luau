-- Forest: makes sure the forest exists when the game runs.
-- If the place was saved with workspace.Forest already built, nothing is done.
local ForestBuilder = require(script.Parent:WaitForChild("ForestBuilder"))

local existing = workspace:FindFirstChild("Forest")
if existing and #existing:GetChildren() > 0 then
	ForestBuilder.Ground()
	return
end

task.spawn(function()
	ForestBuilder.BuildAll(12) -- yields every 12 spots, so the server never stalls
end)
