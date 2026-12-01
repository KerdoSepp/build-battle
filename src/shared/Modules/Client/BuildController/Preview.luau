local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.BuildBattle.Config)
local Rules = require(ReplicatedStorage.Shared.BuildBattle.Rules)
local Aim = require(script.Parent.Aim)
local BlockVisuals = require(script.Parent.BlockVisuals)

local Preview = {}

function Preview.new()
	local ghost = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Block"):Clone()
	ghost.Name = "BuildHologram"
	BlockVisuals.Prepare(ghost)
	ghost.Size = Vector3.one * Config.BlockSize
	ghost.Shape = Enum.PartType.Block
	ghost.Anchored, ghost.CanCollide, ghost.CanTouch, ghost.CanQuery = true, false, false, false
	ghost.MaterialVariant = ""
	ghost.CastShadow = false
	ghost.Transparency = 1
	ghost.Parent = Workspace
	local outline = Instance.new("SelectionBox")
	outline.LineThickness = 0.035
	outline.SurfaceTransparency = 1
	outline.Parent = ghost
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local object = { Target = nil, Cell = nil, Valid = false, Surface = nil }
	local plot, ground, blocks
	local columns, depth = 0, 0
	local occupied = {}
	local connections = {}

	local function key(block)
		local x, y, z = block:GetAttribute("CellX"), block:GetAttribute("CellY"), block:GetAttribute("CellZ")
		return if x and y and z then Rules.Key(Vector3.new(x, y, z)) else nil
	end
	local function added(block)
		local cellKey = key(block)
		if cellKey then occupied[cellKey] = block end
	end
	local function removed(block)
		local cellKey = key(block)
		if cellKey and occupied[cellKey] == block then occupied[cellKey] = nil end
	end

	function object.Hide()
		ghost.Transparency = 1
		outline.Adornee = nil
		object.Target, object.Cell, object.Valid, object.Surface = nil, nil, false, nil
	end

	function object.SetPlot(nextPlot)
		local nextGround = nextPlot and nextPlot:FindFirstChild("Ground")
		local nextBlocks = nextPlot and nextPlot:FindFirstChild("Blocks")
		-- A streamed model can arrive before its children, or lose/reload them.
		if nextPlot == plot and nextGround == ground and nextBlocks == blocks then return end
		for _, connection in connections do connection:Disconnect() end
		table.clear(connections)
		table.clear(occupied)
		plot = nextPlot
		ground, blocks = nextGround, nextBlocks
		params.FilterDescendantsInstances = if ground and blocks then { ground, blocks } else {}
		if ground and blocks then
			columns, depth = math.floor(ground.Size.X / Config.BlockSize), math.floor(ground.Size.Z / Config.BlockSize)
			for _, block in blocks:GetChildren() do added(block) end
			table.insert(connections, blocks.ChildAdded:Connect(added))
			table.insert(connections, blocks.ChildRemoved:Connect(removed))
		end
		object.Hide()
	end

	function object.Update(style, enabled, point, plane)
		object.Hide()
		local camera = Workspace.CurrentCamera
		if not enabled or not ground or not blocks or not camera then return end
		local ray = Aim.GetRay(camera, point)
		local hit = Workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
		if not hit then return end
		local position, normal, source = hit.Position, hit.Normal, hit.Instance
		if plane then
			if not plane.Source or not plane.Source:IsDescendantOf(plot) then return end
			local denominator = ray.Direction:Dot(plane.Normal)
			if math.abs(denominator) < 0.0001 then return end
			local distance = (plane.Position - ray.Origin):Dot(plane.Normal) / denominator
			if distance <= 0 or distance > 1000 then return end
			-- A stroke may see through its own newly placed blocks, but not through
			-- existing structures in front of the starting face.
			if (hit.Position - ray.Origin).Magnitude < distance - 0.05 then
				local hitKey = if hit.Instance.Parent == blocks then key(hit.Instance) else nil
				if not hitKey or not plane.Keys[hitKey] then return end
			end
			position, normal, source = ray.Origin + ray.Direction * distance, plane.Normal, plane.Source
		end
		local target = if hit.Instance.Parent == blocks then hit.Instance else nil
		object.Target = target
		if style.Tool ~= "Place" then
			if target then
				outline.Color3 = if style.Tool == "Delete" then Color3.fromRGB(255, 91, 108) else Color3.fromRGB(255, 216, 99)
				outline.Adornee = target
				object.Valid = true
			end
			return
		end
		local cell = Rules.CellFromHit(ground.CFrame:PointToObjectSpace(position),
			ground.CFrame:VectorToObjectSpace(normal), columns, depth, Config.BlockSize, ground.Size.Y)
		object.Cell = cell
		object.Surface = { Position = position, Normal = normal, Source = source }
		object.Valid = Rules.ValidCell(cell, columns, depth, Config.MaxLayers) and not occupied[Rules.Key(cell)]
			and (plot:GetAttribute("BlockCount") or 0) < Config.MaxBlocks
		ghost.CFrame = ground.CFrame * CFrame.new(Rules.LocalPosition(cell, columns, depth, Config.BlockSize, ground.Size.Y))
		ghost.Material = Enum.Material[style.Material]
		ghost.Color = style.Color
		ghost.Transparency = BlockVisuals.PreviewTransparency(style.Transparency, os.clock())
		local color = if object.Valid then Color3.fromRGB(117, 244, 180) else Color3.fromRGB(255, 91, 108)
		outline.Color3 = color
		outline.Adornee = ghost
	end

	function object.Destroy()
		for _, connection in connections do connection:Disconnect() end
		outline:Destroy()
		ghost:Destroy()
	end

	return object
end

return Preview
