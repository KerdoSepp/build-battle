local input = { PreferredInput = "Mouse" }
local screenWidth = 1440
local topbarHeight = 58
local insets = { GetInsetArea = function(_, area)
	return if area == "Topbar" then { Min = { X = 164, Y = -topbarHeight }, Max = { X = screenWidth - 60, Y = 0 } }
		else { Min = { X = 0, Y = -topbarHeight }, Max = { X = screenWidth, Y = 900 } }
end }
local function dimension(scale, offset) return { Scale = scale, Offset = offset } end
local function size(x, offsetX, y, offsetY) return { X = dimension(x, offsetX), Y = dimension(y, offsetY) } end
setfenv(loadHudLayout, setmetatable({
	game = { GetService = function(_, name) return if name == "GuiService" then insets else input end },
	Enum = { PreferredInput = { Touch = "Touch" }, ScreenInsets = { TopbarSafeInsets = "Topbar", DeviceSafeInsets = "Device" } },
	Vector2 = { new = function(x, y) return { X = x, Y = y } end, zero = { X = 0, Y = 0 } },
	UDim2 = { new = size, fromScale = function(x, y) return size(x, 0, y, 0) end,
		fromOffset = function(x, y) return size(0, x, 0, y) end },
}, { __index = getfenv() }))
local Layout = loadHudLayout()
local function gui(width, height)
	return {
		AbsoluteSize = { X = width, Y = height }, Top = {}, Voting = {}, Stats = {},
		Builder = { Header = {}, Title = {}, Count = {}, Message = {}, Preview = {},
			Tools = { Apply = { Label = {} } }, Properties = { Material = {}, Alpha = {}, Hex = {} }, Palette = { Grid = {} } },
		SetAttribute = function(self, key, value) self[key] = value end,
	}
end
for _, resolution in { { 1920, 1080 }, { 1440, 900 }, { 1280, 720 }, { 1024, 768 }, { 750, 390 }, { 568, 320 }, { 388, 761 }, { 360, 640 }, { 320, 512 } } do
	for _, touch in { true, false } do
		local width, height = unpack(resolution)
		screenWidth = width
		local screen = gui(width, height)
		Layout.Apply(screen, touch)
		local m = Layout.Metrics(width, height, touch)
		assert(screen.Top.AnchorPoint.X == 0.5 and screen.Top.AnchorPoint.Y == 0)
		assert(screen.Builder.AnchorPoint.X == 0.5 and screen.Builder.AnchorPoint.Y == 1)
		assert(screen.Voting.AnchorPoint.Y == 1)
		assert(m.BuilderWidth < width and m.TopWidth < width and m.VoteWidth < width)
		assert(height - m.BottomInset - m.BuilderHeight > m.TopHeight + m.Margin, "Main panels must not overlap")
		if touch and m.Narrow then assert(m.BottomInset >= 100, "Reserve space below the dock for touch controls") end
		if m.Short then assert(m.BuilderWidth <= width * 0.70, "Keep the landscape thumbstick and jump areas clear") end
		local material, alpha, hex = screen.Builder.Properties.Material, screen.Builder.Properties.Alpha, screen.Builder.Properties.Hex
		if m.Narrow then
			assert(material.Size.X.Scale == 1 and alpha.Position.Y.Scale > material.Size.Y.Scale)
		else
			assert(alpha.Position.X.Scale > material.Size.X.Scale and hex.Position.X.Scale > alpha.Position.X.Scale + alpha.Size.X.Scale)
		end
		assert(screen.Builder.Palette.Grid.CellSize.X.Offset >= 23, "Swatches remain usable instead of scaling away")
	end
end
screenWidth = 1440
assert(Layout.TopOffset(1440, 490) == -52, "Cancel the in-game top-bar inset so the HUD is six pixels from the device-safe top")
screenWidth = 388
assert(Layout.TopOffset(388, 349) == 4, "Narrow HUDs stay clear of Roblox's top-bar buttons")
screenWidth, topbarHeight = 1440, 0
assert(Layout.TopOffset(1440, 490) == 6, "Edit mode without a core UI inset must not get a negative position")
local screen = gui(1440, 900)
Layout.Apply(screen, false)
screen.AbsoluteSize = { X = 388, Y = 761 }
Layout.Apply(screen, true)
assert(screen.LayoutProfile == "Narrow" and screen.Builder.Tools.Apply.Label.Text == "USE")
screen.AbsoluteSize = { X = 1440, Y = 900 }
Layout.Apply(screen, false)
assert(screen.LayoutProfile == "Desktop" and screen.Builder.Tools.Apply.Label.Text == "PLACE / USE")
print("HUD layout: centered/bottom anchors, safe bounds, narrow reflow, touch reservations and resize transitions passed")
