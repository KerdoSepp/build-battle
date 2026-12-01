-- Run through tests/window-manager.ps1, which supplies loadWindowManager.
local function signal()
	local listeners = {}
	return {
		Connect = function(_, callback)
			local connection = { Connected = true }
			function connection:Disconnect() self.Connected = false end
			table.insert(listeners, { Connection = connection, Callback = callback })
			return connection
		end,
		Fire = function(_, ...)
			for _, listener in table.clone(listeners) do
				if listener.Connection.Connected then listener.Callback(...) end
			end
		end,
	}
end

local function instance(name, className, parent)
	local object = {
		Name = name, ClassName = className, Parent = parent, Children = {},
		Visible = false, LayoutOrder = 0,
		ChildAdded = signal(), ChildRemoved = signal(), DescendantAdded = signal(),
	}
	function object:IsA(class)
		return self.ClassName == class or (class == "GuiObject" and self.ClassName == "Frame")
	end
	function object:GetChildren() return table.clone(self.Children) end
	function object:GetDescendants()
		local descendants = {}
		for _, child in self.Children do
			table.insert(descendants, child)
			for _, descendant in child:GetDescendants() do table.insert(descendants, descendant) end
		end
		return descendants
	end
	function object:FindFirstChild(target, recursive)
		for _, child in self.Children do
			if child.Name == target then return child end
		end
		if recursive then
			for _, child in self.Children do
				local found = child:FindFirstChild(target, true)
				if found then return found end
			end
		end
		return nil
	end
	function object:WaitForChild(target)
		return assert(self:FindFirstChild(target), "Startup waited for missing " .. target)
	end
	function object:GetFullName()
		return if self.Parent then self.Parent:GetFullName() .. "." .. self.Name else self.Name
	end
	if parent then
		table.insert(parent.Children, object)
		parent.ChildAdded:Fire(object)
		local ancestor = parent
		while ancestor do
			ancestor.DescendantAdded:Fire(object)
			ancestor = ancestor.Parent
		end
	end
	return object
end

local function fixture()
	local playerGui = instance("PlayerGui", "PlayerGui")
	local player = instance("LocalPlayer", "Player")
	playerGui.Parent = player
	table.insert(player.Children, playerGui)
	local replicated = instance("ReplicatedStorage", "ReplicatedStorage")
	local common = instance("Ui", "ModuleScript", replicated)
	local helpers = instance("Helpers", "Folder", common)
	local deviceModule = instance("qDevice", "ModuleScript", helpers)
	deviceModule.Value = {
		IsConsole = function() return false end,
		IsControllerOnPC = function() return false end,
	}
	local effectModule = instance("UIEffects", "ModuleScript", common)
	effectModule.Value = {
		WindowAnimationPresets = {},
		CreateWindowAnimator = function(guiObject)
			local visible = guiObject.Visible
			return {
				SetVisible = function(value) visible = value; guiObject.Visible = value end,
				GetDesiredVisible = function() return visible end,
				Cleanup = function() end,
			}
		end,
	}
	local managerScript = instance("WindowManager", "ModuleScript", common)
	local cameraModule = instance("CameraEffects", "ModuleScript", managerScript)
	local cameraEnabled = false
	cameraModule.Value = { new = function()
		return { SetEnabled = function(value) cameraEnabled = value end }
	end }
	local backHandler
	local input = {
		LastInputTypeChanged = signal(), GamepadConnected = signal(), GamepadDisconnected = signal(),
	}
	local services = {
		Players = { LocalPlayer = player }, ReplicatedStorage = replicated,
		GuiService = {}, UserInputService = input,
		ContextActionService = { BindActionAtPriority = function(_, _, callback) backHandler = callback end },
	}
	local deferred = {}
	local environment = setmetatable({
		game = { GetService = function(_, name) return assert(services[name], name) end },
		script = managerScript,
		require = function(module) return assert(module.Value, module.Name) end,
		Enum = {
			ContextActionPriority = { High = { Value = 3000 } },
			ContextActionResult = { Pass = "Pass", Sink = "Sink" },
			UserInputState = { Begin = "Begin" }, KeyCode = { ButtonB = "ButtonB" },
		},
		typeof = function(value)
			return if type(value) == "table" and value.ClassName then "Instance" else typeof(value)
		end,
		task = { defer = function(callback) table.insert(deferred, callback) end },
		warn = function() end,
	}, { __index = getfenv() })
	setfenv(loadWindowManager, environment)
	local manager = loadWindowManager()
	return {
		Manager = manager, PlayerGui = playerGui,
		Flush = function()
			while #deferred > 0 do table.remove(deferred, 1)() end
		end,
		Back = function() return backHandler("CloseUiWindow", "Begin") end,
		CameraEnabled = function() return cameraEnabled end,
	}
end

local empty = fixture()
local observedWindow = "not observed"
local observationCount = 0
local stopObserving = empty.Manager.Observe(function(window)
	observedWindow = window
	observationCount += 1
end)
assert(observedWindow == nil and observationCount == 1, "Observers must receive the initial empty state")
empty.Manager.Init()
empty.Manager.Init()
assert(empty.Manager.GetCurrent() == nil, "Missing UI must not block or create a current window")
assert(not empty.Manager.Open("Missing"), "Opening a window before its GUI exists must return false")
empty.Manager.CloseAll()

-- Match the authored Game hierarchy, inserted after the loader has started.
local gui = instance("MainGui", "ScreenGui", empty.PlayerGui)
local main = instance("Main", "Frame", gui)
local root = instance("Windows", "Folder", main)
local settings = instance("Settings", "Frame", root)
local confirm = instance("Confirm", "Frame", root)
local details = instance("Details", "Frame", root)
empty.Flush()
assert(empty.Manager.Get("Settings") == settings, "Late nested roots must be discovered")

local hud = instance("HUD", "Frame", main)
hud.Visible = true
local restoreHud = empty.Manager.HideForWindows(hud, { "Settings" })
empty.Manager.Configure("Settings", { CloseOnBack = true })
assert(empty.Manager.Open("Settings") and settings.Visible)
assert(observedWindow == settings, "Observers must receive opened windows")
assert(not hud.Visible and empty.CameraEnabled(), "Opening a window must hide its HUD and enable camera effects")
assert(empty.Back() == "Sink", "Controller back must close a configured window")
assert(not settings.Visible and hud.Visible and not empty.CameraEnabled())
assert(observedWindow == nil, "Observers must receive closed windows")
assert(empty.Back() == "Pass", "Controller back must pass through when no window is open")

assert(empty.Manager.Open("Settings"))
assert(empty.Manager.OpenModal("Confirm"))
assert(observedWindow == confirm, "Observers must follow the top modal")
assert(not settings.Visible and confirm.Visible)
assert(not empty.Manager.Open("Settings"), "Normal windows must not interrupt a modal")
assert(empty.Manager.OpenModal("Details"))
assert(not confirm.Visible and details.Visible)
assert(empty.Manager.CloseModal())
assert(confirm.Visible and not details.Visible, "Closing a nested modal must reveal its parent")
empty.Manager.CloseAll()
assert(not confirm.Visible and empty.Manager.GetCurrent() == nil and hud.Visible)
assert(observedWindow == nil, "Observers must clear after CloseAll")
stopObserving()
local finalObservationCount = observationCount
empty.Manager.Open("Settings")
empty.Manager.CloseAll()
assert(observationCount == finalObservationCount, "Disconnected observers must not run")
restoreHud()

-- A custom root must work without MainGui and keep its camera settings.
local custom = fixture()
local customRoot = instance("CustomWindows", "Folder", custom.PlayerGui)
local customWindow = instance("Menu", "Frame", customRoot)
custom.Manager.Init({ Root = customRoot })
custom.Manager.Configure("Menu", { CameraEffects = false })
assert(custom.Manager.Toggle("Menu") and customWindow.Visible)
assert(not custom.CameraEnabled(), "Per-window camera opt-out must be honored")
assert(custom.Manager.Toggle("Menu") and not customWindow.Visible)

-- Also retain compatibility with RV's direct MainGui.Windows hierarchy.
local direct = fixture()
local directGui = instance("MainGui", "ScreenGui", direct.PlayerGui)
local directRoot = instance("Windows", "Folder", directGui)
local directWindow = instance("Menu", "Frame", directRoot)
direct.Manager.Init()
assert(direct.Manager.Open(directWindow) and directWindow.Visible)
direct.Manager.CloseAll()
print("Window manager tests passed")
