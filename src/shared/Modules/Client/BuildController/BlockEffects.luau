local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local BlockVisuals = require(script.Parent.BlockVisuals)

local BlockEffects = {}
local MAX_EFFECTS = 64

function BlockEffects.new(template)
	local folder = Instance.new("Folder")
	folder.Name = "BuildBlockEffects"
	folder.Parent = Workspace
	local active = {}
	local placing = {}
	local count = 0
	local object = {}

	local function play(snapshot, deleting, source)
		if count >= MAX_EFFECTS then return function() end end
		local copy = template:Clone()
		for property, value in snapshot do copy[property] = value end
		BlockVisuals.Prepare(copy)
		copy.Name = if deleting then "BlockDeleteEffect" else "BlockPlaceEffect"
		local previousTransparency = if source then source.LocalTransparencyModifier else nil
		local done = false
		local tween, completed, ancestry
		local function cleanup()
			if done then return end
			done = true
			if completed then completed:Disconnect() end
			if ancestry then ancestry:Disconnect() end
			if tween then tween:Cancel() end
			if source and source.Parent then source.LocalTransparencyModifier = previousTransparency end
			if source then placing[source] = nil end
			active[copy] = nil
			count -= 1
			copy:Destroy()
		end
		active[copy] = cleanup
		count += 1
		local goal, info
		if deleting then
			goal = { Size = snapshot.Size * 0.08, Transparency = 1, CFrame = snapshot.CFrame + Vector3.new(0, 0.6, 0) }
			info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		else
			copy.Size = snapshot.Size * 0.12
			goal = { Size = snapshot.Size }
			info = TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			if source then source.LocalTransparencyModifier = 1; placing[source] = cleanup end
		end
		copy.Parent = folder
		tween = TweenService:Create(copy, info, goal)
		completed = tween.Completed:Connect(cleanup)
		ancestry = copy.AncestryChanged:Connect(function(_, parent) if not parent then cleanup() end end)
		Debris:AddItem(copy, 1)
		tween:Play()
		return cleanup
	end

	function object.Place(block)
		if placing[block] then placing[block]() end
		return play(BlockVisuals.Snapshot(block), false, block)
	end

	function object.Delete(snapshot, block)
		if placing[block] then placing[block]() end
		return play(snapshot, true, nil)
	end

	function object.Destroy()
		for _, cleanup in table.clone(active) do cleanup() end
		folder:Destroy()
	end

	return object
end

return BlockEffects
