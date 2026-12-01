-- Run once in Studio's EDIT-mode Command Bar, or through execute_luau.
-- Authors models/UI outside Rojo. Existing Plot, Block and lobby objects are kept.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local function ensure(class, name, parent, properties)
	local existing = parent:FindFirstChild(name)
	if existing then assert(existing:IsA(class), name .. " has an unexpected class"); return existing end
	local object = Instance.new(class)
	object.Name = name
	for property, value in properties or {} do object[property] = value end
	object.Parent = parent
	return object
end

local assets = ensure("Folder", "Assets", ReplicatedStorage)
ensure("Part", "Block", assets, { Size = Vector3.one * 3, Anchored = true, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
local plot = ensure("Model", "Plot", assets)
local ground = ensure("Part", "Ground", plot, { Size = Vector3.new(100, 1, 100), Anchored = true, Position = Vector3.new(65, 0.5, -2) })
ensure("Part", "Spawn", plot, { Size = Vector3.one, Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1, CFrame = ground.CFrame * CFrame.new(0, 5, 0) })
ensure("Part", "ViewingDeck", plot, { Size = Vector3.new(ground.Size.X + 8, 1, 24), Anchored = true,
	Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(40, 48, 65), CFrame = ground.CFrame * CFrame.new(0, 0, ground.Size.Z / 2 + 14) })
ensure("Part", "ViewSpawn", plot, { Size = Vector3.one, Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1,
	CFrame = ground.CFrame * CFrame.new(0, 4, ground.Size.Z / 2 + 14) })
local lobby = ensure("Folder", "Lobby", Workspace)
local spawn = lobby:FindFirstChildWhichIsA("SpawnLocation", true) or ensure("SpawnLocation", "SpawnLocation", lobby, { Size = Vector3.new(12, 1, 12), Anchored = true, Position = Vector3.new(0, 0.5, 0), Neutral = true })
ensure("Part", "LobbyFloor", lobby, { Size = Vector3.new(70, 1, 70), Anchored = true, CFrame = spawn.CFrame * CFrame.new(0, -0.5, 0),
	Color = Color3.fromRGB(57, 68, 87), Material = Enum.Material.SmoothPlastic })
local solo = lobby:FindFirstChild("SoloPart") or lobby:FindFirstChild("Solopart") or ensure("Part", "SoloPart", lobby, { Size = Vector3.new(6, 4, 6), Anchored = true, CFrame = spawn.CFrame * CFrame.new(15, 2, 0),
	Color = Color3.fromRGB(177, 241, 134), Material = Enum.Material.SmoothPlastic })
local prompt = solo:FindFirstChildWhichIsA("ProximityPrompt", true) or ensure("ProximityPrompt", "SandboxPrompt", solo, {
	ActionText = "Start building", ObjectText = "Solo sandbox", HoldDuration = 0.3, MaxActivationDistance = 12, RequiresLineOfSight = false,
})
local sign = ensure("BillboardGui", "SandboxSign", solo, { Size = UDim2.fromOffset(250, 70), StudsOffsetWorldSpace = Vector3.new(0, 5, 0), AlwaysOnTop = true })
ensure("TextLabel", "Title", sign, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "SOLO SANDBOX\nBuild while you wait", TextColor3 = Color3.fromRGB(239, 242, 248), TextSize = 20, Font = Enum.Font.GothamBold, TextStrokeTransparency = 0.6 })

local existing = StarterGui:FindFirstChild("BuildBattleGui")
if existing then
    return "Place assets are ready. To replace the UI, run scripts/remake-ui.luau in edit mode."
end
return "Place assets are ready. Run scripts/remake-ui.luau in edit mode to author the game UI."
