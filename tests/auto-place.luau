local base = getfenv()
local function env(values) return setmetatable(values, { __index = base }) end
local vectorMeta = {}
local function vector(x, y, z) return setmetatable({ X = x, Y = y, Z = z or 0 }, vectorMeta) end
vectorMeta.__sub = function(a, b) return vector(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
vectorMeta.__add = function(a, b) return vector(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
vectorMeta.__mul = function(a, b) return vector(a.X * b, a.Y * b, a.Z * b) end
local function signal()
	local listeners = {}
	return {
		Connect = function(_, callback)
			local pair = { Active = true, Callback = callback }; table.insert(listeners, pair)
			return { Disconnect = function() pair.Active = false end }
		end,
		Fire = function(_, ...)
			for _, pair in table.clone(listeners) do if pair.Active then pair.Callback(...) end end
		end,
	}
end
local function node(name, parent, class)
	local value = { Name = name, Parent = parent, ClassName = class or "Folder", Attributes = {}, Signals = {}, Visible = true, BackgroundTransparency = 1 }
	if parent then parent[name] = value end
	function value:IsA(kind)
		return kind == self.ClassName or (kind == "GuiButton" and self.ClassName == "TextButton")
			or (kind == "GuiObject" and (self.ClassName == "TextButton" or self.ClassName == "Frame"))
	end
	function value:IsDescendantOf(ancestor)
		local current = self.Parent
		while current do if current == ancestor then return true end; current = current.Parent end
		return false
	end
	function value:FindFirstChild(key) return self[key] end
	function value:WaitForChild(key) return assert(self[key], key) end
	function value:GetAttribute(key) return self.Attributes[key] end
	function value:GetAttributeChangedSignal(key) self.Signals[key] = self.Signals[key] or signal(); return self.Signals[key] end
	function value:SetAttribute(key, nextValue) self.Attributes[key] = nextValue; self:GetAttributeChangedSignal(key):Fire() end
	return value
end
local enums = {
	UserInputType = { MouseButton1 = "Mouse1", MouseButton2 = "Mouse2", Touch = "Touch", Gamepad1 = "Pad1", Keyboard = "Keyboard" },
	KeyCode = { Unknown = "Unknown", One = "One", Two = "Two", Three = "Three", ButtonR2 = "R2" },
	UserInputState = { Begin = "Begin", Change = "Change", End = "End", Cancel = "Cancel" },
	RenderPriority = { Camera = { Value = 200 } },
}
local function setup(deferStart)
	local s = { Now = 0, Down = true, PadDown = true, Cell = 0, Valid = true, Sent = {}, Sounds = {}, Hover = {}, PhysicalFocused = nil }
	local player, world, replicated = node("Player"), node("Workspace"), node("ReplicatedStorage")
	player.UserId = 1
	player.Attributes = { BuildMode = "Sandbox", BuildSessionId = 7 }
	player.CharacterRemoving = signal()
	local humanoid = { Health = 100 }
	player.Character = { FindFirstChildOfClass = function() return humanoid end }
	s.Humanoid, s.Player = humanoid, player
	local playerGui = node("PlayerGui", player, "PlayerGui")
	function player:FindFirstChildOfClass(class) return if class == "PlayerGui" then playerGui else nil end
	function playerGui:GetGuiObjectsAtPosition(x, y) s.GuiPoint = vector(x, y); return s.Hover end
	s.PlayerGui = playerGui
	local plot = node("1", node("Plots", node("Game", world)))
	plot.Attributes.SessionId = 7
	local source = node("Ground", plot)
	local state = node("BuildBattleState", replicated); state.Attributes.Phase = "Lobby"
	s.State = state
	world.CurrentCamera = { ViewportSize = vector(1280, 720), CFrame = { Position = vector(0, 0, 0), LookVector = vector(0, 0, -1) },
		WorldToScreenPoint = function() return vector(640, 330, 1) end }
	function world:GetServerTimeNow() return s.Now end
	local style = { Tool = "Place", Material = "Wood", Transparency = 0, Color = { R = 0.1, G = 0.2, B = 0.3 } }
	s.Style = style
	local settings = { Changed = signal(), Get = function() return style end }
	function settings.SetMessage(text) s.Message = text; settings.Changed:Fire() end
	function settings.SetTool(tool) style.Tool = tool; settings.Changed:Fire() end
	function settings.SetStyle(material, transparency, color)
		style.Material, style.Transparency, style.Color = material, transparency, color; settings.Changed:Fire()
	end
	s.Settings = settings
	local preview = {}
	function preview.SetPlot(value) s.Plot = value end
	function preview.Update(_, enabled, point, plane)
		s.LastPlane, s.LastPoint = plane, point
		preview.Valid = enabled and s.Valid and s.Plot ~= nil
		preview.Cell = vector(s.Cell, 0, 0)
		preview.Surface = { Position = vector(0, 0.5, 0), Normal = vector(0, 1, 0), Source = source }
		preview.Target = { Material = { Name = "Wood" }, Color = style.Color, Transparency = 0 }
	end
	local results = { Received = signal() }
	local network = { BuildRequest = { Fire = function(request) table.insert(s.Sent, request) end }, StepReplication = function() end }
	replicated.Shared = { Network = { Client = network }, BuildBattle = {
		Config = { AutoPlaceDelay = 0.5, AutoPlaceInterval = 0.16 }, Rules = { Key = function(cell) return tostring(cell.X) end },
	} }
	local ui = { InputBegan = signal(), InputEnded = signal(), WindowFocusReleased = signal(), TextBoxFocused = signal(), TouchTapInWorld = signal(), DeviceChanged = signal() }
	function ui:GetFocusedTextBox() return s.Focused end
	function ui:GetMouseLocation() return s.Mouse or vector(100, 200) end
	function ui:IsMouseButtonPressed() return s.Down end
	function ui:IsGamepadButtonDown() return s.PadDown end
	function ui:GetPropertyChangedSignal() return self.DeviceChanged end
	local guiService = { MenuOpened = signal(), GetGuiInset = function() return vector(0, 58) end }
	s.Input, s.GuiService = ui, guiService
	local services = { Players = { LocalPlayer = player }, Workspace = world, ReplicatedStorage = replicated, UserInputService = ui, GuiService = guiService,
		RunService = { BindToRenderStep = function(_, _, priority, callback) assert(priority == 201); s.Render = callback end } }
	setfenv(loadPlacementInput, env({ game = { GetService = function(_, name) return assert(services[name]) end }, Enum = enums, Vector2 = { new = vector } }))
	s.PlacementInput = loadPlacementInput()
	setfenv(loadBuildController, env({
		task = { spawn = function(callback)
			if deferStart then s.StartController = callback else callback() end
		end },
		game = { GetService = function(_, name) return assert(services[name]) end },
		script = { Settings = settings, Preview = { new = function() return preview end }, HoldPlacement = loadHoldPlacement(), PlacementInput = s.PlacementInput,
			Parent = { Helpers = { ActionResults = results, SoundFeedback = { Play = function(name) table.insert(s.Sounds, name) end } } } },
		require = function(value) return value end, os = { clock = function() return s.Now end }, Enum = enums, Vector3 = { new = vector },
	}))
	s.Controller = loadBuildController(); s.Controller.Start()
	function s.Frame(time, cell) s.Now = time; if cell ~= nil then s.Cell = cell end; s.Render() end
	function s.Press(input, processed)
		input = input or { UserInputType = "Mouse1", KeyCode = "Unknown", UserInputState = "Begin" }
		s.Source = input; s.Input.InputBegan:Fire(input, processed or false)
		return input
	end
	function s.Release(processed) s.Down, s.PadDown = false, false; s.Source.UserInputState = "End"; s.Input.InputEnded:Fire(s.Source, processed) end
	function s.Ack(success, index)
		local request = s.Sent[index or #s.Sent]
		results.Received:Fire({ Kind = "Build", RequestId = request.RequestId, Success = success ~= false, Message = "Result" })
	end
	return s
end

do
	local s = setup(true)
	assert(not s.Controller.IsEnabled(), "Delayed preview setup must return control to the client loader")
	s.Controller.Start(); s.StartController()
	assert(s.Controller.IsEnabled(), "Setup reads an already-entered sandbox once assets arrive")
	s.Press(); assert(#s.Sent == 1, "The first sandbox can build without re-entering")
end
do
	local s = setup(); s.Press(); assert(#s.Sent == 1); s.Ack()
	s.Frame(0.499, 1); assert(#s.Sent == 1)
	s.Release(true); s.Frame(2, 1); assert(#s.Sent == 1, "A quick click never gets a delayed placement")
end
do
	local s = setup(); s.Press(); s.Ack()
	s.Frame(0.5, 1); assert(#s.Sent == 2 and s.LastPlane.Keys["0"], "Repeat begins at 0.5 seconds on the original plane")
	s.Frame(0.65, 2); assert(#s.Sent == 2, "Interval limits the repeat rate")
	s.Frame(0.67, 2); assert(#s.Sent == 2, "Only one unacknowledged placement may be in flight")
	s.Ack(); s.Frame(0.67, 2); assert(#s.Sent == 3)
	s.Ack(); s.Frame(5, 3); assert(#s.Sent == 4, "A long frame does not replay a burst of missed placements")
	s.Ack(); s.Frame(5.2, 1); assert(#s.Sent == 4, "Returning to a visited cell does not send another placement")
	s.Release(true); s.Frame(10, 4); assert(#s.Sent == 4, "Processed release events still stop repeat")
end
do
	local s = setup(); s.Press(); s.Ack()
	s.Frame(0.5, 0); s.Frame(2, 0); assert(#s.Sent == 1, "A stationary cursor cannot repeatedly fill its cell")
	s.Valid = false; s.Frame(3, 1); assert(#s.Sent == 1, "Invalid previews are skipped")
	s.Valid = true; s.Frame(3.1, 1); assert(#s.Sent == 2)
end
local cancellations = {
	function(s) s.Input.WindowFocusReleased:Fire() end,
	function(s) s.Focused = {}; s.Input.TextBoxFocused:Fire(s.Focused); s.Focused = nil end,
	function(s) s.GuiService.MenuOpened:Fire() end,
	function(s) s.Input.DeviceChanged:Fire() end,
	function(s) s.State:SetAttribute("Phase", "Voting"); s.State:SetAttribute("Phase", "Lobby") end,
	function(s) s.Player:SetAttribute("BuildSessionId", 8); s.Player:SetAttribute("BuildSessionId", 7) end,
	function(s) s.Player:SetAttribute("BuildMode", ""); s.Player:SetAttribute("BuildMode", "Sandbox") end,
	function(s) s.Player.CharacterRemoving:Fire() end,
	function(s) s.Settings.SetTool("Delete"); s.Settings.SetTool("Place") end,
	function(s) s.Style.Material = "Glass"; s.Settings.Changed:Fire() end,
	function(s) s.Humanoid.Health = 0 end,
	function(s) s.Player.Character = { FindFirstChildOfClass = function() return { Health = 100 } end } end,
	function(s) s.Hover = { node("Menu", nil, "TextButton") } end,
	function(s) s.Input.InputBegan:Fire({ UserInputType = "Mouse2", KeyCode = "Unknown" }, false) end,
	function(s) s.Down = false end,
}
for index, cancel in cancellations do
	local s = setup(); s.Press(); s.Ack(); s.Now = 0.2; cancel(s)
	s.Frame(0.8, 1); assert(#s.Sent == 1, `Cancellation {index} must stop repeat`)
	s.Hover, s.Down, s.Humanoid.Health = {}, true, 100
	s.Frame(1.5, 2); assert(#s.Sent == 1, `Cancellation {index} must require a fresh press`)
end
do
	local s = setup(); s.Press(); s.Frame(1, 1); assert(#s.Sent == 1)
	s.Frame(6, 1); s.Ack(); s.Frame(7, 2); assert(#s.Sent == 1, "Timed-out requests stop the stroke rather than resuming later")
	s = setup(); s.Press(); s.Ack(false); s.Frame(1, 1); assert(#s.Sent == 1, "Rejected requests stop repeat")
	s = setup(); s.Press(nil, true); s.Frame(1, 1); assert(#s.Sent == 0, "A UI-processed press never arms placement")
	s = setup(); s.Hover = { node("Panel", nil, "Frame") }; s.Hover[1].BackgroundTransparency = 0.2
	s.Press(); s.Frame(1, 1); assert(#s.Sent == 0, "HUD backgrounds block world placement")
end
for _, tool in { "Delete", "Pick" } do
	local s = setup(); s.Settings.SetTool(tool); s.Press()
	local count = #s.Sent; s.Frame(1, 1)
	assert(#s.Sent == count and (tool ~= "Delete" or count == 1), "Delete/pick do not become repeat actions")
end
do
	local s = setup(); s.Press({ UserInputType = "Pad1", KeyCode = "R2", UserInputState = "Begin" }); s.Ack()
	s.Frame(0.5, 1); assert(#s.Sent == 2, "Gamepad placement repeats")
	s.Ack(); s.GuiService.SelectedObject = {}; s.Frame(0.8, 2); s.GuiService.SelectedObject = nil; s.Frame(1, 2)
	assert(#s.Sent == 2, "Gamepad UI focus stops the stroke")
end
do
	local s = setup()
	local button = node("Use", s.PlayerGui, "TextButton")
	button.AbsolutePosition, button.AbsoluteSize = vector(80, 100), vector(60, 40)
	button.InputBegan, button.Activated = signal(), signal()
	s.Controller.BindUseButton(button)
	local touch = { UserInputType = "Touch", KeyCode = "Unknown", UserInputState = "Begin", Position = vector(100, 180) }
	s.Source = touch; s.Hover = { button }; button.InputBegan:Fire(touch); s.Input.InputBegan:Fire(touch, true)
	assert(#s.Sent == 1 and s.GuiPoint.Y == 122, "Touch Use handles its own UI hit and converts the inset once")
	s.Ack(); s.Frame(0.5, 1); assert(#s.Sent == 2)
	s.Ack(); touch.UserInputState, touch.Position = "Change", vector(500, 500); s.Frame(0.8, 2)
	assert(#s.Sent == 2, "Dragging off Use cancels the hold")
	touch.UserInputState = "End"; s.Input.InputEnded:Fire(touch, true); button.Activated:Fire(touch)
	assert(#s.Sent == 2, "Releasing Use cannot add an extra placement")
	s = setup(); s.Press({ UserInputType = "Touch", KeyCode = "Unknown", UserInputState = "Begin", Position = vector(100, 180) })
	s.Frame(1, 1); assert(#s.Sent == 0, "World-touch camera drags do not arm repeat")
	s.Input.TouchTapInWorld:Fire(vector(100, 180), false); assert(#s.Sent == 1, "World taps remain single placements")
end

do
	local s = setup(); s.Press()
	assert(#s.Sounds == 0, "Sending a request does not play a successful placement sound")
	s.Ack(); s.Ack()
	assert(#s.Sounds == 1 and s.Sounds[1] == "Place", "A confirmed edit sounds once, even with a duplicate reply")
	s = setup(); s.Press(); s.Ack(false)
	assert(#s.Sounds == 1 and s.Sounds[1] == "Error", "Rejected edits never play the success sound")
	s = setup(); s.Press(); s.Player:SetAttribute("BuildSessionId", 8); s.Ack()
	assert(#s.Sounds == 0, "Replies from a previous build session stay silent")
	s = setup(); s.Settings.SetTool("Pick"); s.Press()
	assert(s.Sounds[1] == "Pick", "Picking a valid block gives immediate local feedback")
end

print("Auto-place: hold safety, cadence, cancellation, input and authoritative sound feedback passed")
