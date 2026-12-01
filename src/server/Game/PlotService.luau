local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.BuildBattle.Config)
local Rules = require(ReplicatedStorage.Shared.BuildBattle.Rules)

local PlotService = {}
local records = {}
local nextSession = 0
local plotsFolder
local plotTemplate
local blockTemplate
local lobbySpawn

local function stripScripts(root)
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then descendant:Destroy() end
	end
end

function PlotService.Init()
	if plotsFolder then return end
	local assets = ReplicatedStorage:WaitForChild("Assets")
	plotTemplate = assets:WaitForChild("Plot")
	blockTemplate = assets:WaitForChild("Block")
	assert(plotTemplate:IsA("Model") and plotTemplate:FindFirstChild("Ground"), "Assets.Plot needs a Ground part")
	assert(blockTemplate:IsA("Part"), "Assets.Block must be a Part")
	local lobby = Workspace:WaitForChild("Lobby")
	lobbySpawn = lobby:FindFirstChildWhichIsA("SpawnLocation", true)
	assert(lobbySpawn, "Workspace.Lobby needs a SpawnLocation")
	local gameFolder = Workspace:FindFirstChild("Game") or Instance.new("Folder")
	gameFolder.Name = "Game"
	gameFolder.Parent = Workspace
	plotsFolder = gameFolder:FindFirstChild("Plots") or Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = gameFolder
end

function PlotService.Get(userId)
	return records[userId]
end

function PlotService.Destroy(userId)
	local record = records[userId]
	if not record then return end
	records[userId] = nil
	record.Model:Destroy()
	if record.Player.Parent then
		record.Player:SetAttribute("BuildMode", "")
		record.Player:SetAttribute("BuildSessionId", 0)
	end
end

function PlotService.Clear()
	local ids = {}
	for userId in records do table.insert(ids, userId) end
	for _, userId in ids do PlotService.Destroy(userId) end
end

function PlotService.Create(player, slot, mode)
	PlotService.Init()
	PlotService.Destroy(player.UserId)
	nextSession += 1
	local model = plotTemplate:Clone()
	stripScripts(model)
	model.Name = tostring(player.UserId)
	local ground = model.Ground
	local _, templateSize = plotTemplate:GetBoundingBox()
	local spacing = math.max(Config.PlotSpacing, ground.Size.X + 40, ground.Size.Z + 40, templateSize.X + 12, templateSize.Z + 12)
	local destination = CFrame.new(Config.PlotOrigin + Vector3.new(((slot - 1) % 4) * spacing, 0, math.floor((slot - 1) / 4) * spacing))
	model:PivotTo(destination * ground.CFrame:Inverse() * model:GetPivot())
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then part.Anchored = true end
	end
	for _, name in { "Spawn", "ViewSpawn" } do
		local marker = model:FindFirstChild(name)
		if marker and marker:IsA("BasePart") then
			marker.Transparency = 1
			marker.CanCollide, marker.CanQuery, marker.CanTouch = false, false, false
		end
	end
	local blocks = model:FindFirstChild("Blocks") or Instance.new("Folder")
	blocks.Name = "Blocks"
	blocks.Parent = model
	blocks:ClearAllChildren()
	local record = {
		Player = player, Model = model, Ground = ground, Blocks = blocks,
		Columns = math.floor(ground.Size.X / Config.BlockSize), Depth = math.floor(ground.Size.Z / Config.BlockSize),
		Cells = {}, BlockCount = 0, SessionId = nextSession, Mode = mode,
	}
	assert(record.Columns > 0 and record.Depth > 0, "Plot ground is smaller than one block")
	records[player.UserId] = record
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("OwnerName", player.DisplayName)
	model:SetAttribute("SessionId", nextSession)
	model:SetAttribute("BlockCount", 0)
	model.Parent = plotsFolder
	player:SetAttribute("BuildMode", mode)
	player:SetAttribute("BuildSessionId", nextSession)
	return record
end

function PlotService.Position(record, cell)
	return record.Ground.CFrame * CFrame.new(Rules.LocalPosition(cell, record.Columns, record.Depth, Config.BlockSize, record.Ground.Size.Y))
end

function PlotService.Place(record, cell, material, transparency, tint)
	local key = Rules.Key(cell)
	if record.Cells[key] then return false, "There is already a block there." end
	if record.BlockCount >= Config.MaxBlocks then return false, "Your plot has reached the block limit." end
	local block = blockTemplate:Clone()
	stripScripts(block)
	block.Name = "Block"
	block.Size = Vector3.one * Config.BlockSize
	block.Shape = Enum.PartType.Block
	block.Anchored, block.CanCollide, block.CanQuery, block.CanTouch = true, true, true, false
	block.CFrame = PlotService.Position(record, cell)
	block.Material = Enum.Material[material]
	block.MaterialVariant = ""
	block.Transparency = transparency
	block.Color = Color3.new(tint.X, tint.Y, tint.Z)
	block:SetAttribute("BuildBlock", true)
	block:SetAttribute("OwnerUserId", record.Player.UserId)
	block:SetAttribute("CellX", cell.X)
	block:SetAttribute("CellY", cell.Y)
	block:SetAttribute("CellZ", cell.Z)
	record.Cells[key] = block
	record.BlockCount += 1
	block.Parent = record.Blocks
	record.Model:SetAttribute("BlockCount", record.BlockCount)
	return true, "Block placed."
end

function PlotService.Delete(record, block)
	if typeof(block) ~= "Instance" or not block:IsA("BasePart") or block.Parent ~= record.Blocks then
		return false, "Choose one of your blocks."
	end
	local x, y, z = block:GetAttribute("CellX"), block:GetAttribute("CellY"), block:GetAttribute("CellZ")
	if not Rules.IsInteger(x) or not Rules.IsInteger(y) or not Rules.IsInteger(z) then return false, "This is not a placed block." end
	local cell = Vector3.new(x, y, z)
	local key = Rules.Key(cell)
	if record.Cells[key] ~= block then return false, "This block is no longer available." end
	record.Cells[key] = nil
	record.BlockCount -= 1
	block:Destroy()
	record.Model:SetAttribute("BlockCount", record.BlockCount)
	return true, "Block deleted."
end

function PlotService.Teleport(player, record, viewing, spread)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local destination
	if record then
		local marker = record.Model:FindFirstChild(if viewing then "ViewSpawn" else "Spawn")
		destination = if marker then marker.CFrame else record.Ground.CFrame * CFrame.new(0, 7, record.Ground.Size.Z / 2 - 5)
	else
		destination = lobbySpawn.CFrame
	end
	local offset = Vector3.new(0, 4, 0)
	if viewing or not record then
		local columns = if record then math.clamp(math.floor(record.Ground.Size.X / 4), 1, 12) else 5
		local index = (spread or 0) % (columns * 5)
		offset += Vector3.new((index % columns - (columns - 1) / 2) * 4, 0, (math.floor(index / columns) - 2) * 4)
	end
	destination += offset
	character:PivotTo(destination)
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
end

return PlotService
