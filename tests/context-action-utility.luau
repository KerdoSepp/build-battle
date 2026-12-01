-- Standalone service mocks; the runner injects both real module sources.
local deferSignals = false
local deferred = {}
local function flushDeferred()
	while #deferred > 0 do table.remove(deferred, 1)() end
end
local function signal()
	local listeners = {}
	return {
		Connect = function(_, callback)
			local connection = { Connected = true, Callback = callback }
			function connection:Disconnect() self.Connected = false end
			table.insert(listeners, connection)
			return connection
		end,
		Fire = function(_, ...)
			for _, listener in table.clone(listeners) do
				if listener.Connected then
					if deferSignals then
						local arguments = table.pack(...)
						table.insert(deferred, function()
							if listener.Connected then listener.Callback(table.unpack(arguments, 1, arguments.n)) end
						end)
					else
						listener.Callback(...)
					end
				end
			end
		end,
		Count = function()
			local count = 0
			for _, listener in listeners do
				if listener.Connected then count += 1 end
			end
			return count
		end,
	}
end

local function instance(className, name)
	local props = {
		ClassName = className, Name = name or className,
		Visible = true, Enabled = true, DisplayOrder = 0,
		AbsolutePosition = { X = 600, Y = 400 }, AbsoluteSize = { X = 100, Y = 100 },
	}
	if className == "ScreenGui" then props.AbsolutePosition = { X = 0, Y = -36 } end
	local children = {}
	local propertySignals = {}
	local object = {}
	function props:GetChildren() return table.clone(children) end
	function props:IsA(class)
		return class == className or (class == "GuiObject" and (className == "Frame" or className == "ImageButton" or className == "TextLabel"))
	end
	function props:GetPropertyChangedSignal(property)
		if not propertySignals[property] then propertySignals[property] = signal() end
		return propertySignals[property]
	end
	function props:FindFirstChild(childName)
		for _, child in children do if child.Name == childName then return child end end
		return nil
	end
	function props:FindFirstChildOfClass(class)
		for _, child in children do if child:IsA(class) then return child end end
		return nil
	end
	function props:IsDescendantOf(ancestor)
		local parent = props.Parent
		while parent do
			if parent == ancestor then return true end
			parent = parent.Parent
		end
		return false
	end
	function props:Destroy()
		object.Parent = nil
		for _, child in table.clone(children) do child:Destroy() end
		props.Destroyed = true
	end
	for _, event in { "InputBegan", "DescendantAdded", "DescendantRemoving", "ChildAdded" } do
		props[event] = signal()
	end
	local function propagate(parent, event, descendant)
		while parent do
			parent[event]:Fire(descendant)
			parent = parent.Parent
		end
	end
	props.RemoveChild = function(child)
		local index = table.find(children, child)
		if index then table.remove(children, index) end
	end
	props.AddChild = function(child) table.insert(children, child) end
	return setmetatable(object, {
		__index = props,
		__newindex = function(_, key, value)
			local previous = props[key]
			assert(not (key == "Parent" and props.Destroyed), "Cannot reparent a destroyed instance")
			if key == "Parent" and value ~= props.Parent then
				local old = props.Parent
				if old then
					propagate(old, "DescendantRemoving", object)
					old.RemoveChild(object)
				end
				props.Parent = value
				if value then
					value.AddChild(object)
					value.ChildAdded:Fire(object)
					local function added(descendant)
						propagate(value, "DescendantAdded", descendant)
						for _, child in descendant:GetChildren() do added(child) end
					end
					added(object)
				end
			else
				props[key] = value
			end
			if previous ~= value and propertySignals[key] then propertySignals[key]:Fire() end
		end,
	})
end

local function setup(touchEnabled)
	local calls, warnings = {}, {}
	local player = instance("Player")
	local input = { TouchEnabled = touchEnabled, InputChanged = signal(), InputEnded = signal(), WindowFocusReleased = signal() }
	local gui = { MenuOpened = signal() }
	local render = signal()
	local cas = { LocalToolEquipped = signal(), LocalToolUnequipped = signal() }
	for _, method in { "BindAction", "BindActionAtPriority", "UnbindAction" } do
		cas[method] = function(_, ...) table.insert(calls, { method, ... }) end
	end
	local services = {
		ContextActionService = cas, UserInputService = input, GuiService = gui,
		Players = { LocalPlayer = player }, RunService = { IsClient = function() return true end, PreRender = render },
	}
	local constructors = { new = function(...) return { ... } end, fromScale = function(...) return { ... } end, fromOffset = function(...) return { ... } end, fromRGB = function(...) return { ... } end }
	local touchModule, layoutModule = {}, {}
	local env = setmetatable({
		game = { GetService = function(_, name) return assert(services[name], name) end },
		Instance = { new = instance }, UDim2 = constructors, Vector2 = constructors,
		UDim = constructors, Color3 = constructors,
		Enum = {
			UserInputState = { Begin = "Begin", Change = "Change", End = "End", Cancel = "Cancel" },
			UserInputType = { Touch = "Touch", MouseButton1 = "MouseButton1" },
			Font = { SourceSansBold = "SourceSansBold" },
		},
		script = { TouchButtons = touchModule, Parent = { TouchLayout = layoutModule } },
		warn = function(message) table.insert(warnings, message) end,
		task = { spawn = function(callback)
			local thread = coroutine.create(callback)
			local ok, message = coroutine.resume(thread)
			assert(ok, message)
			return thread
		end },
	}, { __index = getfenv() })
	local requires = 0
	env.require = function(module)
		if module == layoutModule then
			setfenv(loadTouchLayout, env)
			return loadTouchLayout()
		end
		assert(module == touchModule)
		requires += 1
		setfenv(loadTouchButtons, env)
		return loadTouchButtons()
	end
	setfenv(loadContextActionUtility, env)
	return loadContextActionUtility(), player, input, gui, calls, warnings, function() return requires end, render
end

local desktop, _, _, _, calls, _, requires = setup(false)
desktop:BindActionAtPriority("Back", function() end, true, 3000, "ButtonB", "Escape")
assert(calls[1][1] == "BindActionAtPriority" and calls[1][4] == false and calls[1][5] == 3000)
assert(calls[1][6] == "ButtonB" and calls[1][7] == "Escape", "Priority must not be passed as an input type")
desktop:DisableAction("Missing")
desktop:UnbindAction("Missing")
assert(requires() == 0 and desktop:GetButton("Back") == nil, "Desktop must never wait for mobile GUI")

local utility, player, input, gui, mobileCalls, warnings, touchRequires, render = setup(true)
local events = {}
local function callback(name, state, object) table.insert(events, { name, state, object }) end
utility:BindAction("Horn", callback, true, "H")
local button = assert(utility:GetButton("Horn"))
assert(button.Parent.Parent.Parent == nil and touchRequires() == 1, "Binding must work before PlayerGui exists")
assert(mobileCalls[1][1] == "BindAction" and mobileCalls[1][4] == false and mobileCalls[1][5] == "H")
utility:SetTitle("Horn", "Honk")
local pressed, released = {}, {}
utility:SetPressedColor("Horn", pressed)
utility:SetReleasedColor("Horn", released)
utility:SetImage("Horn", "rbxassetid://5743593320")
assert(button.ImageColor3 == released and button:FindFirstChild("title").Text == "Honk")
button:FindFirstChildOfClass("UICorner"):Destroy()
utility:MakeButtonRound("Horn", 0.25)
assert(button:FindFirstChildOfClass("UICorner").CornerRadius[1] == 0.25, "Missing corner must be recreated")
utility:MakeButtonSquare("Horn")
assert(button:FindFirstChildOfClass("UICorner").CornerRadius[1] == 0)

local playerGui = instance("PlayerGui")
playerGui.Parent = player
local function touchGui()
	local screen = instance("ScreenGui", "TouchGui")
	local frame = instance("Frame", "TouchControlFrame")
	frame.Parent = screen
	local jump = instance("ImageButton", "JumpButton")
	jump.Parent = frame
	screen.Parent = playerGui
	render:Fire()
	return screen, jump
end
local screen, jump = touchGui()
local anchor = button.Parent
assert(anchor.Parent.Parent == playerGui and not button:IsDescendantOf(screen), "Action buttons must survive independently of default controls")
assert(anchor.Position[1] == 600 and anchor.Position[2] == 436 and anchor.Size[1] == 100, "Layout must account for GUI insets")
local function touch(state)
	local object = instance("InputObject")
	object.UserInputType = "Touch"
	object.UserInputState = state or "Begin"
	return object
end
local finger, other = touch(), touch()
button.InputBegan:Fire({ UserInputType = "MouseMovement" })
gui.MenuOpened:Fire()
assert(#events == 0, "Hover and idle menu events must not invoke actions")
button.InputBegan:Fire(finger)
button.InputBegan:Fire(other)
input.InputEnded:Fire(other)
assert(#events == 1 and button.ImageColor3 == pressed, "Other fingers must not release an active action")
input.InputChanged:Fire(finger)
input.InputEnded:Fire(finger)
assert(#events == 3 and events[3][2] == "End" and events[3][3] == finger)
assert(button.ImageColor3 == released and button:FindFirstChild("title").TextColor3 == released)
button.InputBegan:Fire(finger)
gui.MenuOpened:Fire()
assert(events[#events][2] == "Cancel" and events[#events][3] == finger)
button.InputBegan:Fire(finger)
input.WindowFocusReleased:Fire()
assert(events[#events][2] == "Cancel")
button.InputBegan:Fire(finger)
utility:DisableAction("Horn")
assert(events[#events][2] == "Cancel" and input.InputEnded:Count() == 0 and gui.MenuOpened:Count() == 0)
assert(utility:GetButton("Horn") == button and not button.Active, "Disable must retain styling and release all input listeners")
local count = #events
button.InputBegan:Fire(finger)
assert(#events == count)
utility:BindAction("Horn", callback, true, "H")
assert(utility:GetButton("Horn") == button and button.Active and input.InputEnded:Count() == 1)
utility:BindAction("Horn", callback, true, "H")
assert(input.InputEnded:Count() == 1, "Rebinding must not duplicate listeners")
button.InputBegan:Fire(finger)
screen:Destroy()
render:Fire()
assert(not button.Destroyed and not anchor.Parent.Enabled and events[#events][2] == "Cancel")
local _, newJump = touchGui()
assert(button.Parent == anchor and anchor.Parent.Enabled, "Replacement controls must preserve button configuration")
for index = 2, 7 do utility:BindAction("Action" .. index, callback, true, "H") end
assert(#warnings == 1 and utility:GetButton("Action7") == nil, "Slot overflow must not throw or overlap buttons")
utility:UnbindAction("Action2")
utility:BindAction("Action7", callback, true, "H")
assert(utility:GetButton("Action7"), "Unbinding must free a slot")
utility:BindAction("Horn", callback, false, "H")
assert(utility:GetButton("Horn") == nil and button.Destroyed, "Rebinding without touch must remove the old button")
for index = 2, 7 do utility:UnbindAction("Action" .. index) end
assert(input.InputEnded:Count() == 0 and gui.MenuOpened:Count() == 0, "Unbinding must release action connections")
assert(render:Count() == 0 and playerGui:FindFirstChild("ContextActionUtilityGui") == nil, "Last unbind must remove the layout and its render connection")
utility:DisableAction("Missing")
utility:SetTitle("Missing", "Unused")

-- Cancellation handlers may change their own binding. The nested operation wins.
utility:BindAction("Reentrant", function(_, state)
	if state == "Cancel" then utility:UnbindAction("Reentrant") end
end, true, "R")
utility:GetButton("Reentrant").InputBegan:Fire(finger)
utility:BindAction("Reentrant", callback, true, "R")
assert(utility:GetButton("Reentrant") == nil and input.InputEnded:Count() == 0,
	"A Cancel handler that unbinds must not leave a replacement's input connections behind")

utility:BindAction("Throwing", function(_, state)
	if state == "Cancel" then error("intentional callback error") end
end, true, "T")
local throwing = utility:GetButton("Throwing")
throwing.InputBegan:Fire(finger)
assert(pcall(function() utility:UnbindAction("Throwing") end), "Callback errors must not interrupt cleanup")
assert(throwing.Destroyed and input.InputEnded:Count() == 0)
assert(string.find(warnings[#warnings], "intentional callback error", 1, true), "Callback failures must remain visible in warnings")

local tapEvents = {}
utility:BindAction("Tap", function(_, state) table.insert(tapEvents, state) end, true, "T")
local tapButton = utility:GetButton("Tap")
gui.MenuIsOpen = true
tapButton.InputBegan:Fire(touch())
assert(#tapEvents == 0, "Touches delivered while the Roblox menu is open must be ignored")
gui.MenuIsOpen = false
local cancelled = touch()
tapButton.InputBegan:Fire(cancelled)
cancelled.UserInputState = "Cancel"
assert(tapEvents[2] == "Cancel" and cancelled:GetPropertyChangedSignal("UserInputState"):Count() == 0,
	"InputObject cancellation must release the action without a global InputEnded event")
input.InputEnded:Fire(cancelled)
assert(#tapEvents == 2, "Cancellation must be delivered only once")

local quick = touch()
deferSignals = true
tapButton.InputBegan:Fire(quick)
quick.UserInputState = "End"
deferSignals = false
flushDeferred()
assert(tapEvents[3] == "Begin" and tapEvents[4] == "End", "Deferred quick taps must not stay pressed")

local held = touch()
tapButton.InputBegan:Fire(held)
tapButton.Active = false
render:Fire()
assert(tapEvents[#tapEvents] == "Cancel", "Making an action inactive must cancel a held input")
tapButton.Active = true
tapButton.InputBegan:Fire(touch())
tapButton.Visible = false
render:Fire()
assert(tapEvents[#tapEvents] == "Cancel", "Hiding an action must cancel a held input")
tapButton.Visible = true
local controls = newJump.Parent
for _, property in { "Visible", "Enabled" } do
	local target = if property == "Visible" then controls else controls.Parent
	tapButton.InputBegan:Fire(touch())
	target[property] = false
	render:Fire()
	assert(tapEvents[#tapEvents] == "Cancel" and not tapButton.Parent.Parent.Enabled,
		"Hiding Roblox's controls must cancel and hide the action GUI")
	target[property] = true
	render:Fire()
end
newJump.AbsolutePosition = { X = 800, Y = 500 }
newJump.AbsoluteSize = { X = 80, Y = 80 }
render:Fire()
assert(tapButton.Parent.Position[1] == 800 and tapButton.Parent.Position[2] == 536 and tapButton.Parent.Size[1] == 80,
	"Orientation and jump-button layout changes must move and resize the action anchor")
tapButton.InputBegan:Fire(touch())
deferSignals = true
controls.Parent:Destroy()
deferSignals = false
assert(not tapButton.Destroyed, "Deferred destruction must not destroy action buttons")
flushDeferred()
render:Fire()
assert(tapEvents[#tapEvents] == "Cancel" and not tapButton.Parent.Parent.Enabled)
touchGui()
assert(tapButton.Parent.Parent.Enabled and tapButton.Image == "rbxassetid://5713982324")
utility:UnbindAction("Tap")

utility:BindAction("ReplaceOnCancel", function(_, state)
	if state == "Cancel" then utility:BindAction("ReplaceOnCancel", callback, true, "R") end
end, true, "R")
local oldButton = utility:GetButton("ReplaceOnCancel")
oldButton.InputBegan:Fire(touch())
utility:UnbindAction("ReplaceOnCancel")
assert(oldButton.Destroyed and utility:GetButton("ReplaceOnCancel") ~= oldButton and input.InputEnded:Count() == 1,
	"A callback may create a replacement after the old binding has been fully removed")
utility:UnbindAction("ReplaceOnCancel")

utility:BindAction("Yielding", function(_, state)
	if state == "Cancel" then coroutine.yield() end
end, true, "Y")
local yielding = utility:GetButton("Yielding")
yielding.InputBegan:Fire(touch())
utility:UnbindAction("Yielding")
assert(yielding.Destroyed and render:Count() == 0 and input.InputEnded:Count() == 0,
	"A yielding callback must not delay destruction or keep render/input connections alive")
print("ContextActionUtility tests passed")
