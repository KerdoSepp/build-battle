-- Studio EDIT-mode authoring only. Models stay in the authored place, outside Rojo.
-- Uses the existing nature palette and keeps previous objects in ServerStorage.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Lighting = game:GetService("Lighting")

local function folder(name, parent)
	local value = parent:FindFirstChild(name) or Instance.new("Folder")
	value.Name, value.Parent = name, parent
	return value
end
local sources = folder("MapSources", ServerStorage)
local palette = Workspace:FindFirstChild("Assets") or sources:FindFirstChild("NatureAssets")
assert(palette, "Keep the supplied nature palette in Workspace.Assets or ServerStorage.MapSources.NatureAssets")
local lobby = Workspace:WaitForChild("Lobby")
local plot = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Plot")
local spawn = assert(lobby:FindFirstChildWhichIsA("SpawnLocation", true), "Lobby spawn is missing")
local solo = lobby:FindFirstChild("SoloPart") or lobby:FindFirstChild("Solopart")
assert(solo and solo:IsA("BasePart"), "Lobby.SoloPart is missing")
local ground = plot:WaitForChild("Ground")
local random = Random.new(4106)
local C = {
	Grass = Color3.fromRGB(109, 171, 75), GrassLight = Color3.fromRGB(129, 186, 86),
	Stone = Color3.fromRGB(224, 217, 193), Edge = Color3.fromRGB(161, 154, 137), Rock = Color3.fromRGB(104, 119, 124),
	Wood = Color3.fromRGB(119, 77, 47), Timber = Color3.fromRGB(162, 108, 65), Dark = Color3.fromRGB(38, 53, 61),
	Blue = Color3.fromRGB(65, 177, 229), Gold = Color3.fromRGB(255, 192, 65), Green = Color3.fromRGB(120, 209, 66),
	Red = Color3.fromRGB(232, 85, 79), Purple = Color3.fromRGB(173, 86, 220), Water = Color3.fromRGB(64, 183, 199),
}
local backup = folder("Map_" .. DateTime.now().UnixTimestampMillis, folder("MapBackups", ServerStorage))
spawn:Clone().Parent = backup
solo:Clone().Parent = backup
plot:Clone().Parent = backup
backup:SetAttribute("PreviousClockTime", Lighting.ClockTime)
backup:SetAttribute("PreviousBrightness", Lighting.Brightness)
backup:SetAttribute("PreviousAmbient", Lighting.Ambient)
backup:SetAttribute("PreviousOutdoorAmbient", Lighting.OutdoorAmbient)
local map = Instance.new("Model")
map.Name = "WoodlandLobby"
map:SetAttribute("AuthoredBy", "BuildBattleMap")
local exterior = Instance.new("Model")
exterior.Name = "Exterior"
exterior:SetAttribute("AuthoredBy", "BuildBattleMap")

local function part(parent, name, size, cf, color, material, collide)
	local object = Instance.new("Part")
	object.Name, object.Size, object.CFrame = name, size, cf
	object.Color, object.Material = color, material or Enum.Material.SmoothPlastic
	object.Anchored, object.CanCollide, object.CanTouch = true, collide ~= false, false
	object.TopSurface, object.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	object.Parent = parent
	return object
end
local function box(parent, name, x, y, z, sx, sy, sz, color, material, collide)
	return part(parent, name, Vector3.new(sx, sy, sz), CFrame.new(x, y, z), color, material, collide)
end
local function disk(parent, name, x, y, z, diameter, thickness, color, material, collide)
	local object = part(parent, name, Vector3.new(thickness, diameter, diameter), CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.pi / 2), color, material, collide)
	object.Shape = Enum.PartType.Cylinder
	return object
end
local function bounds(object)
	if object:IsA("Model") then return object:GetBoundingBox() end
	return object.CFrame, object.Size
end
local function prop(name, parent, position, scale, yaw, solid)
	local template = assert(palette:FindFirstChild(name), "Missing palette asset: " .. name)
	local object = template:Clone()
	if object:IsA("Model") then object:ScaleTo(object:GetScale() * (scale or 1))
	else object.Size *= scale or 1 end
	object:PivotTo(CFrame.Angles(0, math.rad(yaw or 0), 0) * object:GetPivot().Rotation)
	local cf, size = bounds(object)
	object:PivotTo(CFrame.new(position - (cf.Position - Vector3.new(0, size.Y / 2, 0))) * object:GetPivot())
	local parts = object:GetDescendants()
	if object:IsA("BasePart") then table.insert(parts, object) end
	for _, value in parts do
		if value:IsA("LuaSourceContainer") then value:Destroy()
		elseif value:IsA("BasePart") then
			value.Anchored, value.CanTouch = true, false
			value.CanCollide = solid == true and not value.Name:lower():find("leave")
			if name == "Hill 1" then
				value.Material, value.MaterialVariant = Enum.Material.Slate, ""
			end
		elseif value:IsA("Light") then value.Shadows = false end
	end
	object.Parent = parent
	return object
end
local function path(parent, a, b, width, color)
	local center = (a + b) / 2
	return part(parent, "StonePath", Vector3.new(width, 0.3, (b - a).Magnitude + 0.4), CFrame.lookAt(center, b), color or C.Stone, Enum.Material.Concrete)
end
local function sign(parent, name, cf, size, title, tint, subtitle)
	local board = part(parent, name, size, cf, C.Wood, Enum.Material.Wood)
	local inset = part(parent, name .. "Face", size - Vector3.new(0.35, 0.35, 0.1), cf * CFrame.new(0, 0, -0.11), tint, Enum.Material.SmoothPlastic, false)
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face = "Lettering", Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(math.floor(inset.Size.X * 50), math.floor(inset.Size.Y * 50))
	gui.LightInfluence, gui.MaxDistance = 0.15, 250
	gui.Parent = inset
	local label = Instance.new("TextLabel")
	label.Name, label.Size, label.BackgroundTransparency = "Title", UDim2.fromScale(0.94, if subtitle then 0.62 else 0.88), 1
	label.Position = UDim2.fromScale(0.03, 0.06)
	label.Font, label.Text, label.TextScaled = Enum.Font.GothamBlack, title, true
	label.TextColor3, label.TextStrokeColor3, label.TextStrokeTransparency = Color3.new(1, 1, 1), C.Dark, 0
	label.Parent = gui
	if subtitle then
		local caption = label:Clone()
		caption.Name, caption.Text, caption.Size, caption.Position = "Caption", subtitle, UDim2.fromScale(0.94, 0.24), UDim2.fromScale(0.03, 0.71)
		caption.Parent = gui
		if subtitle:find("\n") then
			label.Size = UDim2.fromScale(0.94, 0.30)
			caption.Position, caption.Size = UDim2.fromScale(0.03, 0.39), UDim2.fromScale(0.94, 0.55)
		end
	end
	return board
end
local function lantern(parent, x, y, z, scale)
	local lamp = prop("Tall Light", parent, Vector3.new(x, y, z), scale or 1, 0, true)
	local cf, size = bounds(lamp)
	local lightPart = box(parent, "WarmLantern", x, y + size.Y - 1, z, 0.4, 0.4, 0.4, C.Gold, Enum.Material.Neon, false)
	lightPart.Transparency = 0.25
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 220, 159), 16, 0.8, false
	light.Parent = lightPart
	return lamp
end
local function bench(parent, x, z, yaw)
	local model = Instance.new("Model"); model.Name = "GardenBench"
	for _, dz in { -0.9, 0.9 } do prop("Plank 1", model, Vector3.new(0, 2, dz), 1.65, 90, true) end
	for _, dx in { -3.4, 3.4 } do box(model, "Leg", dx, 1, 0, 0.8, 2, 3.8, C.Wood, Enum.Material.Wood) end
	box(model, "Backrest", 0, 3.5, 1.75, 9.5, 0.8, 0.55, C.Timber, Enum.Material.Wood)
	model:PivotTo(CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0) * model:GetPivot())
	model.Parent = parent
end

-- A small floating forest island keeps the lobby compact and gives it a silhouette.
local landscape = folder("Landscape", map)
disk(landscape, "StoneIsland", 0, -10, 0, 196, 16, C.Rock, Enum.Material.Slate)
disk(landscape, "EarthLayer", 0, -3.8, 0, 192, 5, Color3.fromRGB(127, 93, 62), Enum.Material.Ground)
disk(landscape, "GrassIsland", 0, -1.5, 0, 190, 3, C.Grass, Enum.Material.Grass)
for index = 1, 20 do
	local angle = index * math.pi * 2 / 20
	prop(if index % 2 == 0 then "Big Quad Broken Rock" else "Long Rock", landscape,
		Vector3.new(math.cos(angle) * 89, -19 - random:NextNumber(0, 3), math.sin(angle) * 89), random:NextNumber(3.0, 4.3), math.deg(-angle), true)
end

local plaza = folder("Plaza", map)
disk(plaza, "PlazaBorder", 0, 0.3, 0, 54, 1.2, C.Edge, Enum.Material.Concrete)
disk(plaza, "CentralPlaza", 0, 0.65, 0, 51, 0.7, C.Stone, Enum.Material.Concrete)
for index = 1, 32 do
	local a, b = index * math.pi * 2 / 32, (index + 1) * math.pi * 2 / 32
	path(plaza, Vector3.new(math.cos(a) * 32, 0.85, math.sin(a) * 32), Vector3.new(math.cos(b) * 32, 0.85, math.sin(b) * 32), 5, if index % 2 == 0 then C.Stone else Color3.fromRGB(214, 208, 186))
end
path(plaza, Vector3.new(0, 0.85, 18), Vector3.new(0, 0.85, 69), 19)
path(plaza, Vector3.new(0, 0.85, -18), Vector3.new(0, 0.85, -72), 13)
path(plaza, Vector3.new(-19, 0.85, -12), Vector3.new(-49, 0.85, -15), 10)
path(plaza, Vector3.new(19, 0.85, -14), Vector3.new(34, 0.85, -23), 9)
for _, x in { -22, 22 } do
	bench(plaza, x, 20, if x < 0 then 20 else -20)
	bench(plaza, x, -38, if x < 0 then 160 else 200)
end
for _, position in { { -14, 43 }, { 14, 43 }, { -15, -43 }, { 15, -43 }, { -32, -8 }, { 30, -30 } } do lantern(plaza, position[1], 1, position[2], 1.1) end

local sculpture = folder("BlockSculpture", map)
disk(sculpture, "MonumentBase", 0, 1.5, 0, 18, 1, C.Dark, Enum.Material.Slate)
disk(sculpture, "MonumentPlinth", 0, 2.4, 0, 14.5, 0.8, C.Gold)
for index, position in { { -2.8, -2.8 }, { 2.8, -2.8 }, { -2.8, 2.8 }, { 2.8, 2.8 } } do
	local color = ({ C.Green, C.Purple, C.Red, C.Blue })[index]
	box(sculpture, "CreativeBlock", position[1], 5.55, position[2], 5.5, 5.5, 5.5, color)
end
part(sculpture, "CenterCube", Vector3.one * 7, CFrame.new(0, 11.8, 0) * CFrame.Angles(0, math.rad(25), 0), C.Blue)
part(sculpture, "GoldenCube", Vector3.one * 4.5, CFrame.new(0, 17.55, 0) * CFrame.Angles(0, math.rad(-15), 0), C.Gold)

-- Timber landmark and an actual sandbox destination, both readable from the plaza.
local architecture = folder("Workshop", map)
for _, x in { -23, 23 } do
	box(architecture, "ArchFoot", x, 1.5, -63, 5, 3, 6, C.Edge, Enum.Material.Cobblestone)
	box(architecture, "TimberPillar", x, 13.5, -63, 2.4, 24, 2.4, C.Wood, Enum.Material.Wood)
	prop("Potted Plant", architecture, Vector3.new(x - 4, 0, -60), 1.3, 0, false)
end
sign(architecture, "BuildBattleSign", CFrame.new(0, 25, -63) * CFrame.Angles(0, math.pi, 0), Vector3.new(51, 6, 1.4), "BUILD BATTLE", C.Blue, "BUILD  •  VOTE  •  WIN")
local sx, sz = -48, -24
box(architecture, "SandboxDeck", sx, 0.5, sz, 33, 1, 29, C.Stone, Enum.Material.Concrete)
for _, dx in { -14, 14 } do for _, dz in { -11, 11 } do
	box(architecture, "PavilionFoot", sx + dx, 1.4, sz + dz, 3.3, 0.8, 3.3, C.Edge, Enum.Material.Concrete)
	box(architecture, "PavilionPost", sx + dx, 8, sz + dz, 1.4, 14, 1.4, C.Wood, Enum.Material.Wood)
end end
for _, direction in { -1, 1 } do
	part(architecture, "PavilionRoof", Vector3.new(17, 1.2, 33), CFrame.new(sx + direction * 7.5, 17, sz) * CFrame.Angles(0, 0, -direction * math.rad(22)), C.Gold, Enum.Material.WoodPlanks)
end
box(architecture, "RoofRidge", sx, 20.1, sz, 1, 1.2, 34, C.Wood, Enum.Material.Wood)
box(architecture, "FrontBeam", sx, 14, sz + 11, 30, 1.6, 1.4, C.Wood, Enum.Material.Wood)
sign(architecture, "SandboxHeader", CFrame.new(sx, 12, sz + 12) * CFrame.Angles(0, math.pi, 0), Vector3.new(25, 3.5, 0.8), "SOLO SANDBOX", C.Green, "Practice while you wait")
disk(architecture, "SandboxPad", sx, 1.13, sz + 6, 9, 0.2, C.Green, Enum.Material.SmoothPlastic)
disk(architecture, "SandboxPadCenter", sx, 1.25, sz + 6, 7.5, 0.1, Color3.fromRGB(189, 239, 135))
box(architecture, "DisplayPedestal", sx, 2, sz - 6, 7, 2, 7, C.Dark, Enum.Material.Slate)
part(architecture, "PracticeCube", Vector3.one * 4, CFrame.new(sx, 5, sz - 6) * CFrame.Angles(0, math.rad(20), 0), C.Blue)
for _, dx in { -11, 11 } do prop("Potted Plant", architecture, Vector3.new(sx + dx, 1, sz + 8), 1.1, 0, false) end
sign(architecture, "HowToPlay", CFrame.lookAt(Vector3.new(27, 6, 22), Vector3.new(0, 6, 26)), Vector3.new(16, 8, 0.7), "HOW TO PLAY", C.Blue, "1  Build the theme\n2  Rate every plot\n3  Earn wins")
box(architecture, "InstructionPost", 27, 2.5, 22, 1.4, 5, 1.4, C.Wood, Enum.Material.Wood)

-- Shallow decorative pond: the underlying island remains a walkable safety floor.
local pond = folder("PondGarden", map)
local px, pz = 49, -23
local pondBed = disk(pond, "PondBank", px, 0.15, pz, 39, 0.3, C.Edge, Enum.Material.Slate)
local water = disk(pond, "Water", px, 0.36, pz, 34, 0.12, C.Water, Enum.Material.SmoothPlastic, false)
water.Transparency, water.Reflectance = 0.15, 0.12
prop("Wooden Bridge", pond, Vector3.new(px, 0.4, pz), 1.9, 0, true)
prop("Wooden Boat", pond, Vector3.new(px + 7, 0.5, pz - 10), 0.7, 20, false)
for _, entry in { { -7, -11 }, { -11, 4 }, { 7, 10 }, { 12, 3 } } do
	prop("Flower Water Lily", pond, Vector3.new(px + entry[1], 0.43, pz + entry[2]), 1.5, random:NextInteger(0, 359), false)
end
for index = 1, 18 do
	local angle = index * math.pi * 2 / 18
	local x, z = px + math.cos(angle) * 19, pz + math.sin(angle) * 19
	if math.abs(z - pz) > 7 then
		prop(if index % 2 == 0 then "Round Rock" else "Rock 1", pond, Vector3.new(x, 0, z), random:NextNumber(0.7, 1.1), random:NextInteger(0, 359), true)
		if index % 3 == 0 then prop("Reed", pond, Vector3.new(x - 1, 0.3, z), 1.2, 0, false) end
	end
end

local forest = folder("Forest", map)
local treeNames = { "Tree 2", "Bigger Tree", "Birch Tree", "Pine Tree", "Tall Pine Tree", "Squared Tree" }
for index = 1, 32 do
	local angle = index * math.pi * 2 / 32
	local radius = random:NextNumber(76, 86)
	local x, z = math.cos(angle) * radius, math.sin(angle) * radius
	if not (z > 66 and math.abs(x) < 20) then
		prop(treeNames[(index - 1) % #treeNames + 1], forest, Vector3.new(x, 0, z), random:NextNumber(1.7, 2.25), random:NextInteger(0, 359), true)
		prop("Hill 1", forest, Vector3.new(x, -0.1, z), random:NextNumber(2.5, 3.8), random:NextInteger(0, 359), false)
	end
end
for _, item in { { -68, -34 }, { -64, 22 }, { -44, 58 }, { 42, 59 }, { 71, 16 }, { 42, -60 }, { -43, -53 }, { -8, -77 } } do
	prop("Small Tree 2", forest, Vector3.new(item[1], 0, item[2]), 1.7, random:NextInteger(0, 359), true)
	prop("Bush 2", forest, Vector3.new(item[1] + 5, 0, item[2] + 3), 1.3, 0, false)
end
for index = 1, 85 do
	local angle, radius = random:NextNumber(0, math.pi * 2), random:NextNumber(40, 85)
	local x, z = math.cos(angle) * radius, math.sin(angle) * radius
	local inWorkshop = math.abs(x - sx) < 20 and math.abs(z - sz) < 20
	local inPond = (Vector2.new(x - px, z - pz)).Magnitude < 24
	if not inWorkshop and not inPond and math.abs(x) > 11 then
		prop(if index % 4 == 0 then "Flower 4" else (if index % 3 == 0 then "Flower 7" else "Small Grass"), forest,
			Vector3.new(x, 0, z), random:NextNumber(1, 1.6), random:NextInteger(0, 359), false)
	end
end
for _, item in { { -36, 44 }, { 50, 39 }, { -64, -48 } } do
	prop("Basic Log 1", forest, Vector3.new(item[1], 0, item[2]), 1.8, 35, true)
	prop("Tree Stump", forest, Vector3.new(item[1] + 5, 0, item[2] - 3), 1.2, 10, true)
	prop("Triple Mushroom", forest, Vector3.new(item[1] + 3, 0, item[2] + 3), 1.2, 10, false)
end

-- Plot shell: every above-ground decoration stays outside the 100x100 build canvas.
local origin = ground.CFrame
local function plotBox(name, x, y, z, sx2, sy2, sz2, color, material)
	return part(exterior, name, Vector3.new(sx2, sy2, sz2), origin * CFrame.new(x, y, z), color, material)
end
local function plotProp(name, x, z, scale, yaw, solid)
	local object = prop(name, exterior, Vector3.new(x, 0.5, z), scale, yaw, solid)
	object:PivotTo(origin * object:GetPivot())
	return object
end
local halfX, halfZ = ground.Size.X / 2, ground.Size.Z / 2
local outerX, outerZ = halfX + 24, halfZ + 28
plotBox("IslandFoundation", 0, -2.5, 2, outerX * 2, 4, outerZ * 2, C.Rock, Enum.Material.Slate)
plotBox("LeftGarden", -halfX - 13, -0.1, 0, 22, 0.8, ground.Size.Z + 50, C.Grass, Enum.Material.Grass)
plotBox("RightGarden", halfX + 13, -0.1, 0, 22, 0.8, ground.Size.Z + 50, C.Grass, Enum.Material.Grass)
plotBox("RearGarden", 0, -0.1, -halfZ - 13, ground.Size.X + 2, 0.8, 24, C.Grass, Enum.Material.Grass)
for _, side in { -1, 1 } do
	plotBox("SideWalk", side * (halfX + 4), 0.3, 0, 6, 0.4, ground.Size.Z + 10, C.Stone, Enum.Material.Concrete)
	plotBox("BuildBoundary", side * (halfX + 0.7), 0.4, 0, 1, 0.2, ground.Size.Z + 2, C.Blue)
	for _, z in { -38, -16, 8, 33 } do
		plotProp(if z < 0 then "Small Tree 2" else "Small Small Tree", side * (halfX + 17), z, 1.1, if side < 0 then 25 else -25, true)
	end
	for _, z in { -29, -3, 23 } do plotProp("Bush 2", side * (halfX + 13), z, 0.9, 0, false) end
	for _, z in { -40, -20, 0, 20, 40 } do
		plotProp("Fence 1", side * (halfX + 9), z, 1.2, 90, true)
		plotProp("Flower 7", side * (halfX + 12), z + 4, 0.8, 0, false)
	end
end
plotBox("RearWalk", 0, 0.3, -halfZ - 4, ground.Size.X + 10, 0.4, 6, C.Stone, Enum.Material.Concrete)
plotBox("FrontWalk", 0, 0.3, halfZ + 1.5, ground.Size.X + 10, 0.4, 3, C.Stone, Enum.Material.Concrete)
plotBox("FrontBoundary", 0, 0.4, halfZ + 0.7, ground.Size.X + 2, 0.2, 1, C.Blue)
plotBox("RearBoundary", 0, 0.4, -halfZ - 0.7, ground.Size.X + 2, 0.2, 1, C.Blue)
for _, x in { -36, -12, 12, 36 } do plotProp("Bush", x, -halfZ - 15, 1, 0, false) end
local viewZ = halfZ + 14
plotBox("DeckFrontTrim", 0, 0.35, viewZ + 11.7, ground.Size.X + 8, 0.3, 0.6, C.Gold)
for _, x in { -halfX - 3, halfX + 3 } do
	plotBox("DeckPost", x, 3, viewZ + 10, 1.2, 5, 1.2, C.Wood, Enum.Material.Wood)
	plotBox("DeckSideRail", x, 3.8, viewZ, 0.5, 0.8, 21, C.Timber, Enum.Material.Wood)
end
for _, x in { -35, -12, 12, 35 } do
	plotBox("DeckBackPost", x, 2.3, viewZ + 11, 0.8, 3.5, 0.8, C.Wood, Enum.Material.Wood)
end
plotBox("DeckBackRail", 0, 3.4, viewZ + 11, ground.Size.X + 8, 0.7, 0.5, C.Timber, Enum.Material.Wood)
for _, x in { -halfX - 13, halfX + 13 } do
	plotProp("Potted Plant", x, viewZ - 4, 1.1, 0, false)
end
for _, side in { -1, 1 } do
	plotBox("BuildSignPost", side * 20, 7.5, -halfZ - 7, 1, 14, 1, C.Wood, Enum.Material.Wood)
end
sign(exterior, "BuildAreaSign", origin * CFrame.new(0, 13.2, -halfZ - 7) * CFrame.Angles(0, math.pi, 0), Vector3.new(43, 3.5, 0.8), "YOUR BUILDING PLOT", C.Blue)

-- BEGIN MAP GROUNDING
-- Authored assemblies move as a unit: roofs, signs, stacked sculpture blocks and
-- invisible spawn/prompt markers retain their deliberate attachment heights.
local function settleMap(lobbyMap, plotTemplate)
	local report = { Moved = 0, Resized = 0, Footings = 0, Checked = 0, MissingSurface = {} }
	local tolerance = 0.005
	local function pieces(object)
		local result = {}
		if object:IsA("BasePart") then table.insert(result, object) end
		for _, child in object:GetDescendants() do
			if child:IsA("BasePart") then table.insert(result, child) end
		end
		return result
	end
	local function bottom(piece)
		local cf, size = piece.CFrame, piece.Size
		local extent = math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z
		return cf.Y - extent / 2
	end
	local function extendToFloor(piece, floorY)
		local top = piece.Position.Y + piece.Size.Y / 2
		local height = top - floorY
		if math.abs(piece.Size.Y - height) > tolerance then
			piece.Size = Vector3.new(piece.Size.X, height, piece.Size.Z)
			piece.CFrame += Vector3.new(0, floorY + height / 2 - piece.Position.Y, 0)
			report.Resized += 1
		end
	end
	local function settle(object, surface, embed, contacts)
		local all = contacts or pieces(object)
		local low = math.huge
		for _, piece in all do low = math.min(low, bottom(piece)) end
		local delta = -math.huge
		-- Use the lowest actual mesh/leg rather than a canopy or the model pivot.
		for _, piece in all do
			if bottom(piece) <= low + 0.02 then
				local floor = surface(piece.Position.X, piece.Position.Z)
				if floor then delta = math.max(delta, floor - bottom(piece) - (embed or 0)) end
			end
		end
		report.Checked += 1
		if delta == -math.huge then
			table.insert(report.MissingSurface, object:GetFullName())
			return 0
		end
		if math.abs(delta) > tolerance then
			object:PivotTo(object:GetPivot() + Vector3.new(0, delta, 0))
			report.Moved += 1
		end
		return delta
	end
	local plaza, forest, workshop, pond = lobbyMap.Plaza, lobbyMap.Forest, lobbyMap.Workshop, lobbyMap.PondGarden
	local grass = lobbyMap.Landscape.GrassIsland
	local grassY = grass.Position.Y + grass.Size.X / 2 -- Cylinder's local X is vertical.
	for _, piece in plaza:GetChildren() do
		if piece.Name == "StonePath" then extendToFloor(piece, grassY) end
	end
	local surfaces = { grass, plaza.CentralPlaza, plaza.PlazaBorder, workshop.SandboxDeck, pond.PondBank }
	for _, piece in plaza:GetChildren() do
		if piece.Name == "StonePath" then table.insert(surfaces, piece) end
	end
	for _, hill in forest:GetChildren() do
		if hill.Name == "Hill 1" then table.insert(surfaces, hill) end
	end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, surfaces
	params.RespectCanCollide = false -- Decorative hill meshes are valid visible soil.
	local function lobbySurface(x, z)
		local hit = Workspace:Raycast(Vector3.new(x, 100, z), Vector3.new(0, -200, 0), params)
		return hit and hit.Position.Y
	end
	for _, object in forest:GetChildren() do
		if object.Name ~= "Hill 1" then settle(object, lobbySurface, 0.04) end
	end
	for _, object in plaza:GetChildren() do
		if object.Name == "Tall Light" then
			local delta = settle(object, lobbySurface)
			local cf = object:GetBoundingBox()
			for _, glow in plaza:GetChildren() do
				if glow.Name == "WarmLantern" and (Vector2.new(glow.Position.X, glow.Position.Z) - Vector2.new(cf.X, cf.Z)).Magnitude < 0.1 then
					if math.abs(delta) > tolerance then glow.CFrame += Vector3.new(0, delta, 0) end
				end
			end
		elseif object.Name == "GardenBench" then
			-- Keep the seat level and give each leg a stone footing where a path
			-- meets grass, so raising one leg never leaves another in mid-air.
			local legs = {}
			for _, child in object:GetChildren() do
				if child.Name == "Leg" and child:IsA("BasePart") then table.insert(legs, child) end
			end
			settle(object, lobbySurface, 0, legs)
			for _, leg in object:GetChildren() do
				if leg.Name == "Leg" and leg:IsA("BasePart") then
					local floor = lobbySurface(leg.Position.X, leg.Position.Z)
					for _, x in { -0.5, 0.5 } do for _, z in { -0.5, 0.5 } do
						local corner = leg.CFrame * Vector3.new(x * leg.Size.X, 0, z * leg.Size.Z)
						floor = math.min(floor, lobbySurface(corner.X, corner.Z) or floor)
					end end
					local gap = bottom(leg) - floor
					if gap > tolerance and not leg:FindFirstChild("StoneFooting") then
						part(leg, "StoneFooting", Vector3.new(leg.Size.X, gap, leg.Size.Z), leg.CFrame + Vector3.new(0, floor + gap / 2 - leg.Position.Y, 0), C.Edge, Enum.Material.Concrete)
						report.Footings += 1
					end
				end
			end
		end
	end
	settle(workshop.SandboxPad, lobbySurface)
	settle(workshop.SandboxPadCenter, function()
		return workshop.SandboxPad.Position.Y + workshop.SandboxPad.Size.X / 2
	end)
	for _, object in workshop:GetChildren() do
		if object.Name == "Potted Plant" then settle(object, lobbySurface) end
	end
	for _, object in pond:GetChildren() do
		if object.Name == "Wooden Bridge" or object.Name == "Reed" or object.Name == "Rock 1" or object.Name == "Round Rock" then
			settle(object, lobbySurface, if object.Name == "Wooden Bridge" then 0 else 0.04)
		elseif object.Name == "Wooden Boat" or object.Name == "Flower Water Lily" then
			local waterY = pond.Water.Position.Y + pond.Water.Size.X / 2
			settle(object, function() return waterY end, 0.02)
		end
	end
	-- The plot lives in ReplicatedStorage, where Workspace raycasts cannot hit it.
	-- Its support surfaces are level boxes, so query their top faces directly.
	local shell = plotTemplate.Exterior
	local foundation = shell.IslandFoundation
	local foundationY = foundation.Position.Y + foundation.Size.Y / 2
	local supports = { plotTemplate.Ground, plotTemplate.ViewingDeck, shell.LeftGarden, shell.RightGarden, shell.RearGarden }
	for _, object in shell:GetChildren() do
		if object.Name == "SideWalk" or object.Name == "RearWalk" or object.Name == "FrontWalk" or object.Name:find("Boundary") then
			extendToFloor(object, foundationY)
			table.insert(supports, object)
		end
	end
	local function plotSurface(x, z)
		local height = nil
		for _, surface in supports do
			local point = surface.CFrame:PointToObjectSpace(Vector3.new(x, surface.Position.Y, z))
			if math.abs(point.X) <= surface.Size.X / 2 + 0.001 and math.abs(point.Z) <= surface.Size.Z / 2 + 0.001 then
				height = math.max(height or -math.huge, surface.Position.Y + surface.Size.Y / 2)
			end
		end
		return height
	end
	local propNames = { ["Small Tree 2"] = true, ["Small Small Tree"] = true, ["Fence 1"] = true, ["Bush 2"] = true, Bush = true, ["Potted Plant"] = true, ["Flower 7"] = true }
	for _, object in shell:GetChildren() do
		if propNames[object.Name] or object.Name == "DeckBackPost" or object.Name == "DeckPost" or object.Name == "BuildSignPost" then
			settle(object, plotSurface)
		end
	end
	return report
end
-- END MAP GROUNDING

-- Commit only after construction succeeds; preserve the palette and previous map.
local oldMap = lobby:FindFirstChild("WoodlandLobby")
if oldMap then oldMap.Parent = backup end
local baseplate = lobby:FindFirstChild("Baseplate")
if baseplate then baseplate.Parent = backup end
local oldExterior = plot:FindFirstChild("Exterior")
if oldExterior then oldExterior.Parent = backup end
map.Parent, exterior.Parent = lobby, plot
local grounding = settleMap(map, plot)
assert(#grounding.MissingSurface == 0, "Some scenery has no ground beneath it")
spawn.CFrame, spawn.Size = CFrame.new(0, 1.25, 28), Vector3.new(18, 0.5, 18)
spawn.Transparency, spawn.CanCollide, spawn.Neutral = 1, false, true
for _, decal in spawn:GetDescendants() do if decal:IsA("Decal") then decal.Transparency = 1 end end
solo.CFrame, solo.Transparency, solo.CanCollide = CFrame.new(sx, 4.5, sz + 6), 1, false
local prompt = solo:FindFirstChildWhichIsA("ProximityPrompt", true)
if prompt then prompt.ObjectText, prompt.ActionText, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = "Solo sandbox", "Build freely", 12, false end
local oldSign = solo:FindFirstChild("SandboxSign")
if oldSign then oldSign.Enabled = false end
local deck = plot:FindFirstChild("ViewingDeck")
if deck then deck.Color, deck.Material = C.Stone, Enum.Material.WoodPlanks end
if palette.Parent == Workspace then palette.Name, palette.Parent = "NatureAssets", sources end
Lighting.ClockTime, Lighting.Brightness = 14.25, 2.3
Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(135, 141, 150), Color3.fromRGB(164, 170, 172)
Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.65, 0.4
local correction = Lighting:FindFirstChild("WoodlandColor") or Instance.new("ColorCorrectionEffect")
correction.Name, correction.Saturation, correction.Contrast = "WoodlandColor", 0.06, 0.05
correction.Parent = Lighting
local count = 0
for _, value in map:GetDescendants() do if value:IsA("BasePart") then count += 1 end end
return { LobbyParts = count, Lobby = map:GetFullName(), PlotExterior = exterior:GetFullName(), Palette = palette:GetFullName(), Backup = backup:GetFullName(), Grounding = grounding }
