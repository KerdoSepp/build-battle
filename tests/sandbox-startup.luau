local base = getfenv()
local function env(values) return setmetatable(values, { __index = base }) end
local function signal()
	local listeners = {}
	return {
		Connect = function(_, callback)
			table.insert(listeners, callback)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...) for _, callback in table.clone(listeners) do callback(...) end end,
	}
end
local function resume(thread, ...)
	local ok, message = coroutine.resume(thread, ...)
	assert(ok, message)
end
local function spawn(callback, ...) local thread = coroutine.create(callback); resume(thread, ...); return thread end
local function node(name, parent)
	local object = { Name = name, Parent = parent, Children = {}, Waiters = {}, Attributes = {}, Signals = {}, ChildAdded = signal(), ChildRemoved = signal() }
	function object:FindFirstChild(key) return self[key] end
	function object:WaitForChild(key, timeout)
		if self[key] then return self[key] end
		assert(timeout == nil, "Late initial replication must not permanently time out the HUD")
		self.Waiters[key] = self.Waiters[key] or {}
		table.insert(self.Waiters[key], coroutine.running())
		return coroutine.yield()
	end
	function object:GetChildren() return table.clone(self.Children) end
	function object:IsA(class) return class == "Folder" end
	function object:GetAttribute(key) return self.Attributes[key] end
	function object:GetAttributeChangedSignal(key) self.Signals[key] = self.Signals[key] or signal(); return self.Signals[key] end
	function object:SetAttribute(key, value) self.Attributes[key] = value; self:GetAttributeChangedSignal(key):Fire() end
	function object:Add(child)
		child.Parent, self[child.Name] = self, child
		table.insert(self.Children, child)
		for _, thread in self.Waiters[child.Name] or {} do resume(thread, child) end
		self.Waiters[child.Name] = nil
		self.ChildAdded:Fire(child)
	end
	if parent then parent:Add(object) end
	return object
end

local player, storage, world = node("Player"), node("ReplicatedStorage"), node("Workspace")
player.UserId = 42
player.Attributes = { BuildMode = "Sandbox", BuildSessionId = 7 }
local playerGui = node("PlayerGui", player)
local state = node("BuildBattleState", storage)
state.Attributes = { Phase = "Lobby", EndsAt = 0 }
local heartbeat = signal()
function world:GetServerTimeNow() return 20 end
local style = { Tool = "Place", Material = "SmoothPlastic", Transparency = 0, Color = { ToHex = function() return "FFFFFF" end }, Message = "Ready" }
local settings = { Get = function() return style end, Changed = signal() }
local bindings = 0
local builder = { IsEnabled = function() return player:GetAttribute("BuildMode") == "Sandbox" and state:GetAttribute("Phase") == "Lobby" end,
	GetPlot = function() return nil end, BindUseButton = function() bindings += 1 end }
local received = signal()
local sent = {}
local network = { LeaveSandbox = { Fire = function(request) table.insert(sent, request) end }, StepReplication = function() end }
storage.Shared = {
	BuildBattle = { Config = { MaxBlocks = 600 } }, Data = { client = { Statistics = { Wins = function() return 0 end } } },
	Modules = { Client = { BuildController = builder, Helpers = { ActionResults = { Received = received }, SoundFeedback = { Play = function() end } } } },
	Network = { Client = network },
}
builder.Aim = { UsesReticle = function() return false end }
builder.Settings = settings
local hudSkin = { SetSelected = function() end, SetText = function(button, text) button.Text = text end, BindButtons = function() end }
local services = { Players = { LocalPlayer = player }, ReplicatedStorage = storage, Workspace = world, RunService = { Heartbeat = heartbeat } }
local common = { game = { GetService = function(_, name) return assert(services[name], name) end }, require = function(value) return value end,
	task = { spawn = spawn }, Color3 = { fromRGB = function() return {} end, new = function() return {} end }, UDim2 = { fromScale = function() return {} end } }
setfenv(loadHud, env({
	script = { Parent = { Parent = { Helpers = { HudSkin = hudSkin, HudLayout = { Bind = function() end } } } } },
	game = common.game, require = common.require, task = common.task, Color3 = common.Color3, UDim2 = common.UDim2,
}))
local hud = loadHud()

local icon
local iconApi = { new = function()
	icon = { Events = {} }
	for _, method in { "setName", "setLabel", "setCaption", "setLeft", "setOrder", "setDestroyOnRespawn", "modifyTheme", "oneClick" } do
		icon[method] = function(self) return self end
	end
	function icon:setEnabled(value) self.Enabled = value; return self end
	function icon:bindEvent(name, callback) self.Events[name] = callback; return self end
	return icon
end }
local packages = node("Packages", storage); packages.topbarplus = iconApi
setfenv(loadSandbox, env({ game = common.game, require = common.require, UDim = { new = function() return {} end },
	Color3 = common.Color3, ColorSequence = { new = function() return {} end }, Font = { fromEnum = function() return {} end }, Enum = { Font = { GothamBlack = "Font" } } }))
local sandbox = loadSandbox()
local assets = node("Assets", storage); assets.Block = {}
setfenv(loadEffects, env({ game = common.game, require = common.require,
	script = { Parent = { BuildController = { BlockVisuals = {}, BlockEffects = { new = function() return {} end } } } }, task = { spawn = spawn } }))
local effects = loadEffects()
local finished = false
spawn(function()
	hud.Init(); effects.Start(); sandbox.Start(); finished = true
end)
assert(finished, "Late GUI and streamed plot folders must not block client startup")
assert(icon.Enabled, "Back to Lobby initializes from an already-replicated first sandbox entry")
icon.Events.selected()
assert(sent[1].SessionId == 7, "The first Back click uses the active sandbox session")

local function button(name, parent) local value = node(name, parent); value.Activated, value.InputBegan = signal(), signal(); return value end
local gui = node("BuildBattleGui")
local top, dock, voting = node("Top", gui), node("Builder", gui), node("Voting", gui)
top.Phase, top.Header, top.Timer, top.Detail, top.Progress = {}, {}, {}, {}, { Fill = {} }
dock.Count, dock.Preview, dock.Message = {}, {}, {}
local tools = node("Tools", dock)
for _, tool in { "Place", "Delete", "Pick", "Apply" } do button(tool, tools) end
local properties = node("Properties", dock)
button("Material", properties)
local alpha = node("Alpha", properties); alpha.Value = {}; button("Less", alpha); button("More", alpha)
local hex = node("Hex", properties); hex.FocusLost = signal(); function hex:IsFocused() return false end
node("Palette", dock)
local ratings = node("Ratings", voting)
for rating = 1, 5 do button(tostring(rating), ratings) end
voting.Message, gui.Aim, gui.Stats = {}, {}, { Value = {} }
-- Simulate GUI delivery well after startup, with no second prompt interaction.
playerGui:Add(gui)
assert(dock.Visible and top.Phase.Text == "SANDBOX" and bindings == 1, "Late HUD delivery immediately reflects the first sandbox entry")
hud.Init(); effects.Start(); sandbox.Start()
assert(bindings == 1, "Repeated initialization does not duplicate UI bindings")
player:SetAttribute("BuildMode", ""); heartbeat:Fire(0.1)
assert(not dock.Visible and not icon.Enabled, "Both interfaces disappear after leaving")
player:SetAttribute("BuildMode", "Sandbox"); heartbeat:Fire(0.1)
assert(dock.Visible and icon.Enabled, "Both interfaces recover on the next entry")
state:SetAttribute("Phase", "Build"); heartbeat:Fire(0.1)
assert(not dock.Visible and not icon.Enabled, "A second player starting the round closes sandbox controls")
local gameFolder = node("Game", world)
local plots = node("Plots", gameFolder)
assert(plots, "Streamed folders can arrive after all other features started")
print("Sandbox startup: delayed GUI, streamed folders, first-entry back/build UI, re-entry and round handoff passed")
