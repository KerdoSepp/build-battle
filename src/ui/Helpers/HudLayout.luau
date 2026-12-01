--!strict
-- Layout uses the ScreenGui's safe content size, not the physical screen size.
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local HudLayout = {}

function HudLayout.TopOffset(width: number, panelWidth: number): number
	local topbar = GuiService:GetInsetArea(Enum.ScreenInsets.TopbarSafeInsets)
	local left = (width - panelWidth) / 2
	-- Use the free center of the top-bar row on wide screens. On phones the
	-- full-width HUD stays just below Roblox's buttons instead of covering them.
	if left >= topbar.Min.X + 8 and left + panelWidth <= topbar.Max.X - 8 then
		return GuiService:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets).Min.Y + 6
	end
	return 4
end

function HudLayout.Metrics(width: number, height: number, touch: boolean?)
	local narrow = width < 560
	local short = height < 450 and not narrow
	return {
		Narrow = narrow,
		Short = short,
		Margin = math.clamp(height * 0.02, 8, 18),
		BottomInset = if touch and narrow then (if height < 620 then 100 else 118) else math.clamp(height * 0.02, 8, 18),
		TopWidth = math.min(490, width * 0.90),
		TopHeight = if short then 66 else 86,
		BuilderWidth = math.min(760, width * (if short then 0.70 else 0.94)),
		BuilderHeight = if narrow then (if height < 620 then 240 else 270) else (if short then 174 else 230),
		VoteWidth = math.min(620, width * (if short then 0.70 else 0.94)),
		VoteHeight = if short then 120 else 154,
		StatsWidth = math.clamp(width * 0.14, 96, 142),
	}
end

local function region(object: GuiObject, x: number, y: number, width: number, height: number)
	object.AnchorPoint = Vector2.zero
	object.Position = UDim2.fromScale(x, y)
	object.Size = UDim2.fromScale(width, height)
end

function HudLayout.Apply(gui: ScreenGui, touchOverride: boolean?)
	local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
	if width <= 0 or height <= 0 then return end
	local touch = if touchOverride ~= nil then touchOverride else UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local m = HudLayout.Metrics(width, height, touch)
	local top, builder, voting = gui.Top, gui.Builder, gui.Voting
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, HudLayout.TopOffset(width, m.TopWidth))
	top.Size = UDim2.fromScale(m.TopWidth / width, m.TopHeight / height)
	for _, definition in { { builder, m.BuilderWidth, m.BuilderHeight }, { voting, m.VoteWidth, m.VoteHeight } } do
		local panel = definition[1]
		panel.AnchorPoint = Vector2.new(0.5, 1)
		panel.Position = UDim2.new(0.5, 0, 1, -m.BottomInset)
		panel.Size = UDim2.fromScale(definition[2] / width, definition[3] / height)
	end
	region(builder.Header, 0, 0, 1, if m.Short then 0.16 else 0.14)
	region(builder.Title, 0.025, 0.01, 0.60, if m.Short then 0.14 else 0.12)
	region(builder.Count, 0.65, 0.01, 0.32, if m.Short then 0.14 else 0.12)
	local toolsY, toolsH = if m.Narrow then 0.18 else 0.19, if m.Narrow then 0.23 else 0.29
	region(builder.Tools, 0.025, toolsY, 0.95, toolsH)
	region(builder.Properties, 0.025, if m.Narrow then 0.45 else 0.52, 0.95, if m.Narrow then 0.27 else 0.20)
	local properties = builder.Properties
	if m.Narrow then
		region(properties.Material, 0, 0, 1, 0.44)
		region(properties.Alpha, 0, 0.54, 0.49, 0.46)
		region(properties.Hex, 0.52, 0.54, 0.48, 0.46)
	else
		region(properties.Material, 0, 0, 0.40, 1)
		region(properties.Alpha, 0.42, 0, 0.28, 1)
		region(properties.Hex, 0.72, 0, 0.28, 1)
	end
	region(builder.Palette, 0.025, if m.Narrow then 0.76 else 0.77, 0.88, if m.Narrow then 0.115 else 0.13)
	region(builder.Preview, 0.93, if m.Narrow then 0.76 else 0.77, 0.045, if m.Narrow then 0.115 else 0.13)
	region(builder.Message, 0.025, 0.91, 0.95, 0.065)
	builder.Message.Visible = not m.Short
	builder.Tools.Apply.Label.Text = if m.Narrow or m.Short then "USE" else "PLACE / USE"
	-- Swatches remain usable on phones rather than shrinking an entire desktop UI.
	local swatchSize = if m.Short then 23 else 27
	builder.Palette.Grid.CellSize = UDim2.fromOffset(swatchSize, swatchSize)
	builder.Palette.Grid.CellPadding = UDim2.fromOffset(7, 0)
	local stats = gui.Stats
	stats.AnchorPoint = Vector2.zero
	stats.Position = UDim2.new(0.02, 0, 0, if width < 850 then m.TopHeight + m.Margin + 12 else m.Margin)
	stats.Size = UDim2.fromScale(m.StatsWidth / width, 42 / height)
	gui:SetAttribute("LayoutProfile", if m.Narrow then "Narrow" else (if m.Short then "Short" else "Desktop"))
end

function HudLayout.Bind(gui: ScreenGui)
	HudLayout.Apply(gui)
	local resize = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() HudLayout.Apply(gui) end)
	local input = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function() HudLayout.Apply(gui) end)
	local topbar = GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(function() HudLayout.Apply(gui) end)
	local function disconnect() resize:Disconnect(); input:Disconnect(); topbar:Disconnect() end
	gui.Destroying:Once(disconnect)
	return disconnect
end

return HudLayout
