local base = getfenv()
local function env(values) return setmetatable(values, { __index = base }) end
local vectorMeta = {}
local function vector(x, y, z) return setmetatable({ X = x, Y = y, Z = z or 0 }, vectorMeta) end
vectorMeta.__add = function(a, b) return vector(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
vectorMeta.__sub = function(a, b) return vector(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
vectorMeta.__mul = function(a, b) return vector(a.X * b, a.Y * b, a.Z * b) end
vectorMeta.__div = function(a, b) return vector(a.X / b, a.Y / b, a.Z / b) end
vectorMeta.__index = function(a, key)
	if key == "Magnitude" then return math.sqrt(a.X ^ 2 + a.Y ^ 2 + a.Z ^ 2) end
	if key == "Dot" then return function(self, other) return self.X * other.X + self.Y * other.Y + self.Z * other.Z end end
end
local function signal()
	local listeners = {}
	return {
		Connect = function(_, callback)
			local pair = { Active = true, Callback = callback }
			table.insert(listeners, pair)
			return { Disconnect = function() pair.Active = false end }
		end,
		Fire = function(_, ...)
			for _, pair in table.clone(listeners) do if pair.Active then pair.Callback(...) end end
		end,
	}
end
local function node(name, parent)
	local result = { Name = name, Parent = parent, Attributes = {}, Children = {} }
	if parent then parent[name] = result; table.insert(parent.Children, result) end
	function result:FindFirstChild(key) return self[key] end
	function result:WaitForChild(key) return assert(self[key], key) end
	function result:GetAttribute(key) return self.Attributes[key] end
	function result:GetChildren() return table.clone(self.Children) end
	function result:GetAttributeChangedSignal() return signal() end
	return result
end

-- Nonzero GUI insets must not move mouse/tap rays away from their screen pixels.
local inset, mouse = vector(12, 58), vector(617, 401)
local input = { PreferredInput = "Mouse", TouchEnabled = true, GetMouseLocation = function() return mouse end }
local camera = { ViewportSize = vector(1280, 720) }
function camera:ScreenPointToRay(x, y)
	return { Origin = vector(x + inset.X, y + inset.Y), Direction = vector(0, 0, -1), Method = "Screen" }
end
function camera:ViewportPointToRay(x, y)
	return { Origin = vector(x, y), Direction = vector(0, 0, -1), Method = "Viewport" }
end
function camera:WorldToScreenPoint(point) return point - inset end
setfenv(loadAim, env({
	game = { GetService = function(_, name) return if name == "UserInputService" then input else { GetGuiInset = function() return inset end } end },
	Enum = { PreferredInput = { Touch = "Touch", Gamepad = "Gamepad" } },
	UDim2 = { fromOffset = function(x, y) return vector(x, y) end },
}))
local Aim = loadAim()
assert(not Aim.UsesReticle(), "Touch capability must not override an active mouse")
local ray = Aim.GetRay(camera)
assert(ray.Method == "Screen" and ray.Origin.X == mouse.X and ray.Origin.Y == mouse.Y)
for _, preferred in { "Touch", "Gamepad" } do
	input.PreferredInput = preferred
	assert(Aim.UsesReticle())
	local center = Aim.GetRay(camera)
	assert(center.Method == "Viewport" and center.Origin.X == 640 and center.Origin.Y == 360)
	local tap = Aim.GetRay(camera, vector(321, 509))
	assert(tap.Origin.X == 321 and tap.Origin.Y == 509, "An explicit world tap uses its own screen pixel")
	local reticle = Aim.ReticlePosition(camera)
	assert(reticle.X == 640 - inset.X and reticle.Y == 360 - inset.Y)
end
input.PreferredInput = "Mouse"

local Visuals = loadBlockVisuals()
local low, high = 1, 0
for index = 0, 100 do
	local transparency = Visuals.PreviewTransparency(0, index * 1.3 / 100)
	low, high = math.min(low, transparency), math.max(high, transparency)
	assert(transparency > 0 and transparency < 1)
	assert(Visuals.PreviewTransparency(1, index * 1.3 / 100) < 1, "Invisible selected blocks still have a visible preview")
end
assert(high - low > 0.23, "Transparency must visibly pulse")
assert(math.abs(Visuals.PreviewTransparency(0, 0) - Visuals.PreviewTransparency(0, 1.3)) < 1e-6)

local function block()
	local result = node("Block")
	result.CFrame, result.Size = vector(3, 5, 6), vector(3, 3, 3)
	result.Color, result.Material, result.MaterialVariant = "Blue", "Wood", ""
	result.Transparency, result.Reflectance, result.Shape = 0.3, 0, "Block"
	result.LocalTransparencyModifier = 0.2
	result.AncestryChanged = signal()
	function result:IsA(class) return class == "Part" or class == "BasePart" end
	function result:GetDescendants() return {} end
	function result:IsDescendantOf(ancestor)
		local current = self.Parent
		while current do if current == ancestor then return true end; current = current.Parent end
		return false
	end
	function result:Destroy() self.Destroyed = true; self.Parent = nil; self.AncestryChanged:Fire(self, nil) end
	function result:Clone() return block() end
	return result
end

-- The actual hologram keeps the chosen appearance; validity only colors its outline.
do
	local world, replicated = node("Workspace"), node("ReplicatedStorage")
	local ghost, outline
	local template = block()
	function template:Clone() ghost = block(); return ghost end
	node("Assets", replicated).Block = template
	local ground = block(); ground.Size = vector(100, 1, 100)
	local transform = setmetatable({ PointToObjectSpace = function(_, value) return value end,
		VectorToObjectSpace = function(_, value) return value end }, { __mul = function(_, value) return value end })
	ground.CFrame = transform
	local plot = node("1")
	ground.Parent = plot
	local blocks = node("Blocks", plot)
	blocks.ChildAdded, blocks.ChildRemoved = signal(), signal()
	plot.Ground = ground
	local cell = vector(16, 0, 16)
	local sampledPosition
	local rules = { Key = function(value) return if value.X == 16 then "cell" else "other" end,
		CellFromHit = function(position) sampledPosition = position; return cell end,
		ValidCell = function() return true end, LocalPosition = function() return vector(0, 2, 0) end }
	replicated.Shared = { BuildBattle = { Config = { BlockSize = 3, MaxLayers = 24, MaxBlocks = 600 }, Rules = rules } }
	world.CurrentCamera = camera
	function world:Raycast() return { Instance = ground, Position = vector(0, 0.5, 0), Normal = vector(0, 1, 0) } end
	local time = 0
	setfenv(loadPreview, env({
		game = { GetService = function(_, name) return if name == "Workspace" then world else replicated end },
		require = function(value) return value end,
		script = { Parent = { Aim = Aim, BlockVisuals = Visuals } },
		Vector3 = { one = vector(1, 1, 1), new = vector }, CFrame = { new = function(value) return value end },
		Enum = { Material = { Wood = "Wood", Glass = "Glass" }, PartType = { Block = "Block" }, RaycastFilterType = { Include = "Include" } },
		Instance = { new = function() outline = block(); return outline end }, RaycastParams = { new = function() return {} end },
		Color3 = { fromRGB = function(r, g, b) return `{r},{g},{b}` end }, os = { clock = function() return time end },
	}))
	local preview = loadPreview().new()
	plot.Ground, plot.Blocks = nil, nil
	preview.SetPlot(plot)
	local style = { Tool = "Place", Material = "Wood", Transparency = 0, Color = "ChosenBlue" }
	preview.Update(style, true)
	assert(not preview.Valid, "The first streamed plot may not contain its children yet")
	plot.Ground, plot.Blocks = ground, blocks
	preview.SetPlot(plot)
	preview.Update(style, true)
	assert(preview.Valid, "The same plot must rebind when its ground and blocks arrive")
	plot.Blocks = nil; preview.SetPlot(plot); preview.Update(style, true)
	assert(not preview.Valid, "Streaming children out hides the preview")
	plot.Blocks = blocks; preview.SetPlot(plot); preview.Update(style, true)
	assert(preview.Valid, "Streaming children back in restores the preview")
	local firstOpacity = ghost.Transparency
	assert(preview.Valid and preview.Cell == cell and ghost.Color == "ChosenBlue" and ghost.Material == "Wood")
	assert(ghost.Size.X == 3 and not ghost.CanQuery and not ghost.CanCollide)
	time = 0.325; preview.Update(style, true)
	assert(ghost.Transparency > firstOpacity, "The actual preview uses the animated opacity")
	local occupied = block(); occupied.Attributes = { CellX = 16, CellY = 0, CellZ = 16 }
	blocks.ChildAdded:Fire(occupied); preview.Update(style, true)
	assert(not preview.Valid and ghost.Color == "ChosenBlue" and outline.Color3 == "255,91,108")
	style.Material, style.Color, style.Transparency = "Glass", "ChosenPink", 1
	preview.Update(style, true)
	assert(ghost.Material == "Glass" and ghost.Color == "ChosenPink" and ghost.Transparency < 1)
	preview.Update(style, false)
	assert(not preview.Valid and ghost.Transparency == 1 and outline.Adornee == nil)
	blocks.ChildRemoved:Fire(occupied)
	local originalRay = camera.ScreenPointToRay
	function camera:ScreenPointToRay() return { Origin = vector(0, 20, 0), Direction = vector(0, -1, 0) } end
	local strokeBlock = block(); strokeBlock.Parent = blocks; strokeBlock.Attributes = { CellX = 16, CellY = 0, CellZ = 16 }
	function world:Raycast() return { Instance = strokeBlock, Position = vector(0, 3.5, 0), Normal = vector(0, 1, 0) } end
	local plane = { Source = ground, Position = vector(0, 0.5, 0), Normal = vector(0, 1, 0), Keys = { cell = true } }
	preview.Update(style, true, nil, plane)
	assert(preview.Valid and sampledPosition.Y == 0.5, "Newly placed blocks cannot pull a held stroke onto their top faces")
	strokeBlock.Attributes.CellX = 17
	preview.Update(style, true, nil, plane)
	assert(not preview.Valid, "The locked surface cannot paint through an existing foreground block")
	function camera:ScreenPointToRay() return { Origin = vector(0, 20, 0), Direction = vector(1, 0, 0) } end
	preview.Update(style, true, nil, plane)
	assert(not preview.Valid, "Rays parallel to the placement plane are rejected")
	function camera:ScreenPointToRay() return { Origin = vector(0, 0, 0), Direction = vector(0, -1, 0) } end
	preview.Update(style, true, nil, plane)
	assert(not preview.Valid, "The placement plane cannot be behind the camera")
	camera.ScreenPointToRay = originalRay
	preview.Destroy()
	assert(ghost.Destroyed and outline.Destroyed)
end

-- Animate presentation copies while the real full-size server block stays queryable.
do
	local tweens, debris = {}, {}
	local world = node("Workspace")
	local tweenService = { Create = function(_, copy, info, goal)
		local tween = { Copy = copy, Info = info, Goal = goal, Completed = signal() }
		function tween:Play() self.Played = true end
		function tween:Cancel() self.Cancelled = true end
		function tween:Finish()
			for key, value in self.Goal do self.Copy[key] = value end
			self.Completed:Fire("Completed")
		end
		table.insert(tweens, tween)
		return tween
	end }
	setfenv(loadBlockEffects, env({
		game = { GetService = function(_, name) return ({ Workspace = world, TweenService = tweenService,
			Debris = { AddItem = function(_, item, lifetime) table.insert(debris, { item, lifetime }) end } })[name] end },
		script = { Parent = { BlockVisuals = Visuals } }, require = function(value) return value end,
		Instance = { new = function() local folder = node("Folder"); function folder:Destroy() self.Destroyed = true end; return folder end },
		TweenInfo = { new = function(duration, style, direction) return { duration, style, direction } end },
		Enum = { EasingStyle = { Quad = "Quad", Back = "Back" }, EasingDirection = { In = "In", Out = "Out" } },
		Vector3 = { new = vector },
	}))
	local effects = loadBlockEffects().new(block())
	local source = block(); source.Parent = {}
	source.CanCollide, source.CanQuery = true, true
	local cancel = effects.Place(source)
	local placed = tweens[1]
	assert(placed.Copy.Size.X == 0.36 and placed.Goal.Size.X == 3 and placed.Played)
	assert(placed.Copy.Color == source.Color and placed.Copy.Material == source.Material and placed.Copy.Transparency == source.Transparency)
	assert(placed.Copy.CanQuery == false and placed.Copy.CanCollide == false)
	assert(source.Size.X == 3 and source.CanQuery and source.CanCollide and source.LocalTransparencyModifier == 1)
	placed:Finish(); cancel()
	assert(placed.Copy.Destroyed and source.LocalTransparencyModifier == 0.2)
	local snapshot = Visuals.Snapshot(source)
	source.Parent = nil
	effects.Delete(snapshot, source)
	local deleted = tweens[2]
	assert(deleted.Goal.Size.X == 0.24 and deleted.Goal.Transparency == 1 and deleted.Goal.CFrame.Y == 5.6)
	deleted:Finish()
	assert(deleted.Copy.Destroyed)
	source.Parent = {}
	local cancelled = effects.Place(source)
	cancelled()
	assert(source.LocalTransparencyModifier == 0.2 and tweens[3].Cancelled)
	local sources = {}
	for index = 1, 70 do sources[index] = block(); sources[index].Parent = {}; effects.Place(sources[index]) end
	assert(#tweens == 67, "Effect bursts are bounded to 64 active copies")
	effects.Destroy()
	for _, item in sources do assert(item.LocalTransparencyModifier == 0.2) end
	assert(#debris == 67, "Every visual copy has bounded fallback cleanup")
end

-- Only new authoritative blocks animate. Plot teardown must not play delete effects.
do
	local world, replicated = node("Workspace"), node("ReplicatedStorage")
	local plots = node("Plots", node("Game", world))
	plots.ChildAdded, plots.ChildRemoved = signal(), signal()
	local plot = node("1", plots)
	local blocks = node("Blocks", plot)
	blocks.ChildAdded, blocks.ChildRemoved = signal(), signal()
	local existing = block(); existing.Parent = blocks; blocks.Children = { existing }
	local placeCount, deleteCount, cancels = 0, 0, 0
	local effectApi = { Place = function() placeCount += 1; return function() cancels += 1 end end,
		Delete = function(snapshot) assert(snapshot.Color == "Blue"); deleteCount += 1 end }
	local deferred = {}
	local template = block(); node("Assets", replicated).Block = template
	setfenv(loadEffectsController, env({
		game = { GetService = function(_, name) return if name == "Workspace" then world else replicated end },
		require = function(value) return value end,
		script = { Parent = { BuildController = { BlockVisuals = Visuals, BlockEffects = { new = function() return effectApi end } } } },
		task = { spawn = function(callback) callback() end, defer = function(callback) table.insert(deferred, callback) end },
	}))
	local controller = loadEffectsController()
	controller.Start(); controller.Start()
	assert(placeCount == 0, "Existing builds do not pop again on joining")
	local added = block(); added.Parent = blocks
	blocks.ChildAdded:Fire(added)
	table.remove(deferred, 1)()
	assert(placeCount == 1)
	added.Parent = nil; blocks.ChildRemoved:Fire(added)
	assert(deleteCount == 1 and cancels == 1)
	plot.Parent = nil
	plots.ChildRemoved:Fire(plot)
	blocks.ChildRemoved:Fire(existing)
	assert(deleteCount == 1, "Round cleanup is not an individual block deletion")
end

-- A click/tap refreshes the preview before sending; it cannot send last frame's cell.
do
	local player = node("Player")
	player.UserId = 1; player.Attributes = { BuildMode = "Sandbox", BuildSessionId = 7 }
	player.CharacterRemoving = signal()
	local world, replicated = node("Workspace"), node("ReplicatedStorage")
	local plot = node("1", node("Plots", node("Game", world))); plot.Attributes.SessionId = 7
	local state = node("BuildBattleState", replicated); state.Attributes.Phase = "Lobby"
	local sent, previewUpdates = {}, {}
	local now = 1
	local preview = { Valid = false }
	function preview.SetPlot(value) assert(value == plot) end
	function preview.Update(_, enabled, point)
		assert(enabled)
		table.insert(previewUpdates, { Point = point })
		preview.Valid, preview.Cell = true, vector(#previewUpdates, 0, 0)
	end
	local style = { Tool = "Place", Material = "Wood", Transparency = 0.3, Color = { R = 0.2, G = 0.4, B = 0.7 } }
	local settings = { Get = function() return style end, SetMessage = function() end, Changed = signal() }
	local network = { BuildRequest = { Fire = function(request) table.insert(sent, request) end }, StepReplication = function() end }
	replicated.Shared = { Network = { Client = network }, BuildBattle = {
		Config = { AutoPlaceDelay = 0.5, AutoPlaceInterval = 0.16 }, Rules = { Key = function(cell) return tostring(cell.X) end },
	} }
	local inputService = { InputBegan = signal(), InputEnded = signal(), WindowFocusReleased = signal(), TextBoxFocused = signal(), TouchTapInWorld = signal(), GetFocusedTextBox = function() return nil end }
	function inputService:GetPropertyChangedSignal() return signal() end
	local priority
	setfenv(loadBuildController, env({
		task = { spawn = function(callback) callback() end },
		game = { GetService = function(_, name) return ({ Players = { LocalPlayer = player }, Workspace = world, ReplicatedStorage = replicated,
			UserInputService = inputService, GuiService = { MenuOpened = signal() }, RunService = { BindToRenderStep = function(_, _, value) priority = value end } })[name] end },
		script = { Settings = settings, Preview = { new = function() return preview end }, HoldPlacement = loadHoldPlacement(), PlacementInput = {}, Parent = { Helpers = { ActionResults = { Received = signal() }, SoundFeedback = { Play = function() end } } } },
		require = function(value) return value end,
		os = { clock = function() return now end }, Vector3 = { new = vector },
		Enum = { RenderPriority = { Camera = { Value = 200 } } },
	}))
	local controller = loadBuildController()
	controller.Start()
	assert(priority == 201, "Preview updates after the Roblox camera")
	controller.Act()
	assert(#sent == 1 and sent[1].Cell.X == 1 and sent[1].SessionId == 7)
	now = 2
	local tap = vector(400, 500)
	inputService.TouchTapInWorld:Fire(tap, false)
	assert(#sent == 2 and sent[2].Cell.X == 2 and previewUpdates[2].Point == tap, "Tap coordinates are converted only once by Aim")
	inputService.TouchTapInWorld:Fire(tap, true)
	assert(#sent == 2, "UI taps do not place blocks")
end

print("Build preview: cursor/inset alignment, hybrid input, pulsing opacity, fresh click targeting, place/delete copies and cleanup passed")
