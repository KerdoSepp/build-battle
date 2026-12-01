-- Touch-button support for ContextActionUtility (PseudoPerson, CC BY 4.0).
-- https://creativecommons.org/licenses/by/4.0/

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local TouchLayout = require(script.Parent.TouchLayout)

local TouchButtons = {}
local buttons = {}
local layout = nil
local layoutConnection = nil

-- Fill priority and positions are relative to the default jump button.
local BUTTON_POSITIONS = {
	UDim2.fromScale(-0.4169, 0.715),
	UDim2.fromScale(-0.165, -0.165),
	UDim2.fromScale(0.715, -0.4169),
	UDim2.fromScale(-1.1077, -0.0396),
	UDim2.fromScale(-0.858, -0.858),
	UDim2.fromScale(-0.0396, -1.1077),
}

local function updateColor(data)
	local button = data.Button
	local color = if data.Input then button.BorderColor3 else button.BackgroundColor3
	button.ImageColor3 = color
	local title = button:FindFirstChild("title")
	if title then
		title.TextColor3 = color
	end
end

local function dispatch(callback, actionName, state, input)
	-- A yielding or failing action must not interrupt other actions or cleanup.
	task.spawn(function()
		local success, message = xpcall(callback, debug.traceback, actionName, state, input)
		if not success then
			warn(`ContextActionUtility: {actionName} callback failed: {message}`)
		end
	end)
end

local function releaseInput(data)
	local input = data.Input
	data.Input = nil
	if data.InputConnection then
		data.InputConnection:Disconnect()
		data.InputConnection = nil
	end
	updateColor(data)
	return input
end

local function finishInput(data, state)
	local input = releaseInput(data)
	if input then
		dispatch(data.Callback, data.Name, state, input)
	end
end

local function disconnectButton(data)
	for _, connection in data.Connections do
		connection:Disconnect()
	end
	data.Connections = {}
	data.Button.Active = false
	return releaseInput(data)
end

local function cancelUnavailableInputs(cancelAll)
	local cancelled = nil
	for _, data in buttons do
		if data.Input and (cancelAll or not data.Button.Visible or not data.Button.Active) then
			cancelled = cancelled or {}
			table.insert(cancelled, { data.Callback, data.Name, releaseInput(data) })
		end
	end
	-- Finish all internal state changes before callbacks can rebind any actions.
	if cancelled then
		for _, action in cancelled do
			dispatch(action[1], action[2], Enum.UserInputState.Cancel, action[3])
		end
	end
end

local function updateLayout()
	local current = layout
	local visible, changed = current.Update()
	cancelUnavailableInputs(not visible or changed)
	return layout == current and visible
end

local function stopLayoutIfUnused()
	if next(buttons) == nil and layout then
		layoutConnection:Disconnect()
		local previous = layout
		layout = nil
		layoutConnection = nil
		previous.Destroy()
	end
end

local function getNextSlot()
	local taken = {}
	for _, data in buttons do
		taken[data.Slot] = true
	end
	for slot = 1, #BUTTON_POSITIONS do
		if not taken[slot] then
			return slot
		end
	end
	return nil
end

local function newButton(actionName, slot)
	local button = Instance.new("ImageButton")
	button.Name = actionName .. "Button"
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(0.8, 0.8)
	button.Position = BUTTON_POSITIONS[slot]
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Image = "rbxassetid://5713982324"
	button.ImageTransparency = 0.5
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	button.BorderColor3 = Color3.fromRGB(125, 125, 125)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	return button
end

function TouchButtons.Bind(actionName, callback)
	local data = buttons[actionName]
	local previousInput, previousCallback
	if data then
		previousCallback = data.Callback
		previousInput = disconnectButton(data)
	else
		local slot = getNextSlot()
		if not slot then
			warn(`ContextActionUtility: no free touch-button slot for {actionName} (maximum {#BUTTON_POSITIONS})`)
			return
		end
		data = { Name = actionName, Slot = slot, Button = newButton(actionName, slot), Connections = {} }
		buttons[actionName] = data
	end
	data.Callback = callback
	data.Button.Active = true
	if not layout then
		layout = TouchLayout.new()
		layoutConnection = RunService.PreRender:Connect(updateLayout)
	end
	data.Button.Parent = layout.Container
	local connections = data.Connections
	local function isCurrent()
		return buttons[actionName] == data and data.Connections == connections
	end

	table.insert(data.Connections, data.Button.InputBegan:Connect(function(input)
		if not isCurrent() or not data.Button.Active or not data.Button.Visible or data.Input or GuiService.MenuIsOpen
			or (input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1) then
			return
		end
		if not updateLayout() or not isCurrent() or data.Input or not data.Button.Active or not data.Button.Visible then
			return
		end
		data.Input = input
		local function checkInputState()
			if not isCurrent() or data.Input ~= input then
				return
			end
			local state = input.UserInputState
			if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				finishInput(data, state)
			end
		end
		data.InputConnection = input:GetPropertyChangedSignal("UserInputState"):Connect(checkInputState)
		updateColor(data)
		dispatch(callback, actionName, Enum.UserInputState.Begin, input)
		-- A quick tap may already have ended when a deferred InputBegan runs.
		checkInputState()
	end))
	-- Global input events ensure release is delivered even outside the button.
	table.insert(data.Connections, UserInputService.InputChanged:Connect(function(input)
		if isCurrent() and input == data.Input then
			if input.UserInputState == Enum.UserInputState.Cancel then
				finishInput(data, Enum.UserInputState.Cancel)
			else
				dispatch(callback, actionName, Enum.UserInputState.Change, input)
			end
		end
	end))
	table.insert(data.Connections, UserInputService.InputEnded:Connect(function(input)
		if isCurrent() and input == data.Input then
			finishInput(data, if input.UserInputState == Enum.UserInputState.Cancel then Enum.UserInputState.Cancel else Enum.UserInputState.End)
		end
	end))
	table.insert(data.Connections, GuiService.MenuOpened:Connect(function()
		if isCurrent() then finishInput(data, Enum.UserInputState.Cancel) end
	end))
	table.insert(data.Connections, UserInputService.WindowFocusReleased:Connect(function()
		if isCurrent() then finishInput(data, Enum.UserInputState.Cancel) end
	end))
	updateLayout()
	if previousInput then
		dispatch(previousCallback, actionName, Enum.UserInputState.Cancel, previousInput)
	end
end

function TouchButtons.Unbind(actionName)
	local data = buttons[actionName]
	if data then
		buttons[actionName] = nil
		local input = disconnectButton(data)
		data.Button:Destroy()
		stopLayoutIfUnused()
		if input then
			dispatch(data.Callback, actionName, Enum.UserInputState.Cancel, input)
		end
	end
end

function TouchButtons.Disable(actionName)
	local data = buttons[actionName]
	if data then
		local input = disconnectButton(data)
		if input then
			dispatch(data.Callback, actionName, Enum.UserInputState.Cancel, input)
		end
	end
end

function TouchButtons.GetButton(actionName)
	local data = buttons[actionName]
	return if data then data.Button else nil
end

function TouchButtons.SetTitle(actionName, text)
	local data = buttons[actionName]
	if not data then
		return
	end
	local title = data.Button:FindFirstChild("title")
	if not title then
		title = Instance.new("TextLabel")
		title.Name = "title"
		title.AnchorPoint = Vector2.new(0.5, 0.5)
		title.Position = UDim2.fromScale(0.5, 0.5)
		title.Size = UDim2.fromScale(0.75, 0.45)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.SourceSansBold
		title.TextScaled = true
		title.TextTransparency = 0.5
		title.Parent = data.Button
	end
	title.Text = text
	title.Visible = true
	updateColor(data)
end

function TouchButtons.SetColor(actionName, pressed, color)
	local data = buttons[actionName]
	if data then
		if pressed then
			data.Button.BorderColor3 = color
		else
			data.Button.BackgroundColor3 = color
		end
		updateColor(data)
	end
end

return TouchButtons
