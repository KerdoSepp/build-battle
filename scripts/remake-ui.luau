-- Author the complete UI in Studio EDIT mode, after connecting Rojo.
-- Replaces only BuildBattleGui; the previous GUI is kept in ServerStorage.UiBackups.
local StarterGui = game:GetService("StarterGui")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Layout = require(ReplicatedStorage.Ui.Helpers.HudLayout)

local C = {
	Black = Color3.fromRGB(18, 24, 30), Dark = Color3.fromRGB(30, 43, 55), White = Color3.fromRGB(255, 255, 255),
	Blue = Color3.fromRGB(65, 177, 229), Green = Color3.fromRGB(114, 208, 63), Red = Color3.fromRGB(232, 73, 78),
	Purple = Color3.fromRGB(173, 86, 220), Gold = Color3.fromRGB(255, 192, 65), Slate = Color3.fromRGB(78, 111, 137),
}
local function new(class, name, parent, properties)
	local object = Instance.new(class)
	object.Name = name
	for property, value in properties or {} do object[property] = value end
	object.Parent = parent
	return object
end
local function stroke(parent, color, thickness, name)
	return new("UIStroke", name or "Border", parent, { Color = color or C.Black, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
local function frame(name, parent, position, size, color, transparency)
	return new("Frame", name, parent, { Position = position, Size = size, BackgroundColor3 = color or C.Dark,
		BackgroundTransparency = transparency or 0, BorderSizePixel = 0 })
end
local function gradient(parent)
	new("UIGradient", "BevelGradient", parent, { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.48, Color3.fromRGB(231, 236, 240)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(152, 165, 178)),
	}) })
end
local function label(name, parent, content, position, size, maxSize, alignment)
	local object = new("TextLabel", name, parent, { Position = position, Size = size, BackgroundTransparency = 1,
		Text = content, Font = Enum.Font.GothamBlack, TextColor3 = C.White, TextScaled = true, TextWrapped = false,
		TextStrokeColor3 = C.Black, TextStrokeTransparency = 0, TextXAlignment = alignment or Enum.TextXAlignment.Center, ZIndex = 4 })
	new("UITextSizeConstraint", "TextLimits", object, { MinTextSize = math.min(11, maxSize or 22), MaxTextSize = maxSize or 22 })
	return object
end
local function square(object)
	new("UIAspectRatioConstraint", "Square", object, { AspectRatio = 1, AspectType = Enum.AspectType.FitWithinMaxSize })
end
local function button(name, parent, content, color, position, size)
	local object = new("TextButton", name, parent, { Position = position, Size = size, BorderSizePixel = 0,
		BackgroundColor3 = color:Lerp(C.Black, 0.55), Text = "", Selectable = true, AutoButtonColor = false })
	object:SetAttribute("Tint", color)
	stroke(object)
	new("UICorner", "SmallCorner", object, { CornerRadius = UDim.new(0, 3) })
	new("UIScale", "FeedbackScale", object, { Scale = 1 })
	local face = frame("Face", object, UDim2.fromOffset(2, 1), UDim2.new(1, -4, 1, -6), color)
	new("UICorner", "SmallCorner", face, { CornerRadius = UDim.new(0, 2) })
	gradient(face)
	frame("Shine", face, UDim2.new(0, 1, 0, 1), UDim2.new(1, -2, 0, 1), C.White, 0.45)
	label("Label", object, content, UDim2.fromScale(0.05, 0.10), UDim2.fromScale(0.90, 0.72), 20)
	return object
end
local function panel(name, parent, position, size, anchor, maxWidth)
	local object = frame(name, parent, position, size, C.Dark, 0.22)
	object.AnchorPoint = anchor
	stroke(object)
	new("UISizeConstraint", "Bounds", object, { MaxSize = Vector2.new(maxWidth, 400) })
	return object
end

local gui = new("ScreenGui", "BuildBattleGui", nil, { ResetOnSpawn = false, DisplayOrder = 20,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ClipToDeviceSafeArea = true })
gui:SetAttribute("BuildBattleSetupVersion", 2)

local top = panel("Top", gui, UDim2.new(0.5, 0, 0, 6), UDim2.fromScale(0.38, 0.12), Vector2.new(0.5, 0), 490)
local header = frame("Header", top, UDim2.fromScale(0, 0), UDim2.fromScale(0.77, 0.49), C.Blue)
gradient(header); stroke(header)
local timerBox = frame("TimerBox", top, UDim2.fromScale(0.77, 0), UDim2.fromScale(0.23, 0.49), C.Gold)
gradient(timerBox); stroke(timerBox)
label("Phase", top, "LOBBY", UDim2.fromScale(0.025, 0.025), UDim2.fromScale(0.72, 0.40), 27)
label("Timer", top, "WAIT", UDim2.fromScale(0.79, 0.025), UDim2.fromScale(0.19, 0.40), 27)
local detail = label("Detail", top, "Waiting for another builder", UDim2.fromScale(0.025, 0.53), UDim2.fromScale(0.95, 0.34), 17)
detail.TextWrapped = true
local progress = frame("Progress", top, UDim2.fromScale(0, 0.94), UDim2.fromScale(1, 0.06), C.Black)
local fill = frame("Fill", progress, UDim2.fromScale(0, 0), UDim2.fromScale(0, 1), C.Gold)
gradient(fill)

local builder = panel("Builder", gui, UDim2.fromScale(0.5, 0.98), UDim2.fromScale(0.59, 0.32), Vector2.new(0.5, 1), 760)
builder.Visible = false
local builderHeader = frame("Header", builder, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.14), C.Blue)
gradient(builderHeader); stroke(builderHeader)
label("Title", builder, "BUILD TOOLS", UDim2.fromScale(0.025, 0.01), UDim2.fromScale(0.60, 0.12), 21, Enum.TextXAlignment.Left)
label("Count", builder, "0 / 600 blocks", UDim2.fromScale(0.65, 0.01), UDim2.fromScale(0.32, 0.12), 16, Enum.TextXAlignment.Right)
local tools = frame("Tools", builder, UDim2.fromScale(0.025, 0.19), UDim2.fromScale(0.95, 0.29), nil, 1)
for index, definition in { { "Place", "BUILD", C.Green }, { "Delete", "DELETE", C.Red }, { "Pick", "PICK", C.Purple }, { "Apply", "PLACE / USE", C.Blue } } do
	local tool = button(definition[1], tools, definition[2], definition[3], UDim2.fromScale((index - 0.5) / 4, 0.5), UDim2.fromScale(0.23, 1))
	tool.AnchorPoint = Vector2.new(0.5, 0.5)
	tool.Label.Position, tool.Label.Size = UDim2.fromScale(0.03, 0.60), UDim2.fromScale(0.94, 0.28)
	tool.Label.TextLimits.MaxTextSize = 17
	local icon = frame("Icon", tool, UDim2.fromScale(0.5, 0.30), UDim2.fromScale(0.40, 0.44), nil, 1)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.ZIndex = 3
	square(icon)
	if definition[1] == "Place" then
		local viewport = new("ViewportFrame", "CubeView", icon, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(190, 210, 230), LightColor = C.White, LightDirection = Vector3.new(-1, -2, -3) })
		local cube = new("Part", "Cube", viewport, { Size = Vector3.one * 2, CFrame = CFrame.new(), Anchored = true,
			Color = Color3.fromRGB(229, 248, 255), Material = Enum.Material.SmoothPlastic, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
		local camera = new("Camera", "Camera", viewport, { CFrame = CFrame.lookAt(Vector3.new(3, 2.5, 4), Vector3.zero), FieldOfView = 40 })
		viewport.CurrentCamera = camera
	elseif definition[1] == "Delete" then
		local bin = frame("Bin", icon, UDim2.fromScale(0.25, 0.27), UDim2.fromScale(0.50, 0.62), C.White)
		stroke(bin, C.Black, 1.5)
		local lid = frame("Lid", icon, UDim2.fromScale(0.15, 0.16), UDim2.fromScale(0.70, 0.12), C.White)
		stroke(lid, C.Black, 1.5)
		frame("Handle", icon, UDim2.fromScale(0.39, 0.03), UDim2.fromScale(0.22, 0.13), C.White)
		for i = 1, 2 do frame("Slot" .. i, bin, UDim2.fromScale(i * 0.28, 0.15), UDim2.fromScale(0.10, 0.67), C.Dark) end
	elseif definition[1] == "Pick" then
		local tube = frame("Tube", icon, UDim2.fromScale(0.38, 0.17), UDim2.fromScale(0.25, 0.65), C.White)
		tube.Rotation = 38; stroke(tube, C.Black, 1.5)
		local cap = frame("Cap", icon, UDim2.fromScale(0.56, 0.04), UDim2.fromScale(0.30, 0.29), C.Dark)
		cap.Rotation = 38; stroke(cap, C.White, 1)
	else
		label("Tick", icon, "✓", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 36)
	end
	local check = label("Check", tool, "✓", UDim2.fromScale(0.82, 0.04), UDim2.fromScale(0.14, 0.26), 15)
	check.Visible = false
end

builder.Tools.Place.Border.Color = C.White
builder.Tools.Place.Border.Thickness = 3
builder.Tools.Place.Check.Visible = true

local properties = frame("Properties", builder, UDim2.fromScale(0.025, 0.52), UDim2.fromScale(0.95, 0.20), nil, 1)
local material = button("Material", properties, "MATERIAL: SMOOTH PLASTIC  ›", C.Slate, UDim2.fromScale(0, 0), UDim2.fromScale(0.40, 1))
material.Label.TextLimits.MaxTextSize = 15
local alpha = frame("Alpha", properties, UDim2.fromScale(0.42, 0), UDim2.fromScale(0.28, 1), C.Slate)
stroke(alpha); gradient(alpha)
button("Less", alpha, "−", C.Blue, UDim2.fromScale(0, 0), UDim2.fromScale(0.27, 1))
button("More", alpha, "+", C.Blue, UDim2.fromScale(0.73, 0), UDim2.fromScale(0.27, 1))
label("Caption", alpha, "TRANSP.", UDim2.fromScale(0.28, 0.04), UDim2.fromScale(0.44, 0.32), 10)
label("Value", alpha, "0%", UDim2.fromScale(0.28, 0.39), UDim2.fromScale(0.44, 0.46), 17)
local hex = new("TextBox", "Hex", properties, { Position = UDim2.fromScale(0.72, 0), Size = UDim2.fromScale(0.28, 1),
	BorderSizePixel = 0, BackgroundColor3 = C.Slate, Font = Enum.Font.GothamBlack, Text = "#6097F2", PlaceholderText = "#RRGGBB",
	TextColor3 = C.White, TextStrokeColor3 = C.Black, TextStrokeTransparency = 0, TextScaled = true, ClearTextOnFocus = false })
stroke(hex); gradient(hex)
new("UITextSizeConstraint", "TextLimits", hex, { MinTextSize = 12, MaxTextSize = 19 })
new("UIPadding", "TextPadding", hex, { PaddingLeft = UDim.new(0.05, 0), PaddingRight = UDim.new(0.05, 0) })
local palette = new("ScrollingFrame", "Palette", builder, { Position = UDim2.fromScale(0.025, 0.77), Size = UDim2.fromScale(0.88, 0.13),
	BackgroundTransparency = 1, BorderSizePixel = 0, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(),
	ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 2, ScrollBarImageColor3 = C.White })
new("UIGridLayout", "Grid", palette, { CellSize = UDim2.fromOffset(27, 27), CellPadding = UDim2.fromOffset(7, 0),
	FillDirection = Enum.FillDirection.Horizontal, FillDirectionMaxCells = 18, SortOrder = Enum.SortOrder.LayoutOrder })
local colors = { "F5F5F0", "A7ADB9", "535966", "22252E", "EF5555", "F59B42", "F5D95F", "ABCF5B", "4BB87B", "54CBCD", "6097F2", "6260CE", "A56DDF", "E67EBC", "F2BEA5", "AF784F", "765545", "425C42" }
for index, color in colors do
	local swatch = new("TextButton", color, palette, { BackgroundColor3 = Color3.fromHex(color), BorderSizePixel = 0, Text = "", LayoutOrder = index, AutoButtonColor = false })
	stroke(swatch, C.Black, 1)
	square(swatch)
	local check = label("Check", swatch, "✓", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 17)
	check.Visible = false
end
palette["6097F2"].Border.Color = C.White
palette["6097F2"].Border.Thickness = 3
palette["6097F2"].Check.Visible = true
local preview = frame("Preview", builder, UDim2.fromScale(0.93, 0.77), UDim2.fromScale(0.045, 0.13), Color3.fromHex("6097F2"))
stroke(preview, C.White, 2); square(preview)
label("Message", builder, "Click to place  •  Hold 0.5s and drag to paint", UDim2.fromScale(0.025, 0.91), UDim2.fromScale(0.95, 0.065), 13)

local voting = panel("Voting", gui, UDim2.fromScale(0.5, 0.98), UDim2.fromScale(0.48, 0.21), Vector2.new(0.5, 1), 620)
voting.Visible = false
local voteHeader = frame("Header", voting, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.22), C.Gold)
gradient(voteHeader); stroke(voteHeader)
label("Title", voting, "RATE THIS BUILD!", UDim2.fromScale(0.03, 0.02), UDim2.fromScale(0.94, 0.17), 22)
local ratings = frame("Ratings", voting, UDim2.fromScale(0.02, 0.29), UDim2.fromScale(0.96, 0.47), nil, 1)
for index, definition in { { C.Red, "Poor" }, { Color3.fromRGB(240, 145, 50), "Okay" }, { C.Gold, "Good" }, { C.Green, "Great" }, { C.Blue, "Amazing!" } } do
	local rating = button(tostring(index), ratings, tostring(index) .. " ★", definition[1], UDim2.fromScale((index - 0.5) / 5, 0.5), UDim2.fromScale(0.18, 1))
	rating.AnchorPoint = Vector2.new(0.5, 0.5)
	rating.Label.Position, rating.Label.Size = UDim2.fromScale(0.06, 0.08), UDim2.fromScale(0.88, 0.42)
	label("Hint", rating, definition[2], UDim2.fromScale(0.03, 0.56), UDim2.fromScale(0.94, 0.28), 12)
	local check = label("Check", rating, "✓", UDim2.fromScale(0.78, 0.03), UDim2.fromScale(0.16, 0.22), 14)
	check.Visible = false
end
label("Message", voting, "Choose 1–5 stars. You can change your rating.", UDim2.fromScale(0.03, 0.81), UDim2.fromScale(0.94, 0.14), 14)

local stats = panel("Stats", gui, UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.11, 0.06), Vector2.zero, 142)
stats.BackgroundColor3, stats.BackgroundTransparency = C.Gold, 0
gradient(stats)
label("Trophy", stats, "★", UDim2.fromScale(0.04, 0.13), UDim2.fromScale(0.24, 0.70), 28)
label("Caption", stats, "WINS", UDim2.fromScale(0.32, 0.07), UDim2.fromScale(0.62, 0.30), 11)
label("Value", stats, "0", UDim2.fromScale(0.32, 0.40), UDim2.fromScale(0.62, 0.50), 22)
local aim = label("Aim", gui, "+", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(24, 24), 24)
aim.AnchorPoint = Vector2.new(0.5, 0.5)
aim.Visible = false

-- Keep the authored version available for reference without leaving duplicate live UI.
local previous = StarterGui:FindFirstChild("BuildBattleGui")
if previous then
	local backups = ServerStorage:FindFirstChild("UiBackups") or new("Folder", "UiBackups", ServerStorage)
	previous.Name = "BuildBattleGui_" .. tostring(DateTime.now().UnixTimestampMillis)
	previous.Enabled = false
	previous.Parent = backups
end
gui.Parent = StarterGui
task.defer(function() Layout.Apply(gui) end)
local lobby = game:GetService("Workspace"):FindFirstChild("Lobby")
local solo = lobby and (lobby:FindFirstChild("SoloPart") or lobby:FindFirstChild("Solopart"))
local sign = solo and solo:FindFirstChild("SandboxSign")
if sign and sign:FindFirstChild("Title") then
	sign.Size = UDim2.fromOffset(230, 64)
	local title = sign.Title
	title.Font = Enum.Font.GothamBlack
	title.TextColor3, title.TextStrokeColor3, title.TextStrokeTransparency = C.White, C.Black, 0
	title.BackgroundColor3, title.BackgroundTransparency = C.Blue, 0.12
	title.TextScaled = true
	if not title:FindFirstChild("TextLimits") then new("UITextSizeConstraint", "TextLimits", title, { MinTextSize = 12, MaxTextSize = 20 }) end
	if not title:FindFirstChild("Border") then stroke(title) end
end
return "Rebuilt BuildBattleGui with scale-based anchors, safe-area layout, constrained text, and texture-free beveled controls. Save the place."
