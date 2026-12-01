local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local qDevice = require(script.Parent:WaitForChild("Helpers"):WaitForChild("qDevice"))
local UIEffects = require(script.Parent:WaitForChild("UIEffects"))
local CameraEffects = require(script:WaitForChild("CameraEffects"))

local DEFAULT_ANIMATION_PRESET = "Window"
local BACK_ACTION_NAME = "CloseUiWindow"
local BACK_ACTION_PRIORITY = Enum.ContextActionPriority.High.Value
local PC_BACK_IMAGE = "rbxassetid://97005399597680"
local XBOX_BACK_IMAGE = "rbxassetid://72163506883184"
local PLAYSTATION_BACK_IMAGE = "rbxassetid://96513228382416"

local WindowManager = {
	AnimationPresets = UIEffects.WindowAnimationPresets,
}

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local initialized = false
local windowRoot
local rootConnection
local pendingOptions = {}
local animationPreset = DEFAULT_ANIMATION_PRESET
local activeWindow
local modalStack = {}
local cameraEffects

local windowsByName = {}
local optionsByName = {}
local animators = setmetatable({}, { __mode = "k" })
local hiddenGuiStates = setmetatable({}, { __mode = "k" })
local windowObservers = {}

local function getCurrentWindow()
	return modalStack[#modalStack] or activeWindow
end

local function handleBackAction(_actionName, inputState)
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end

	local currentWindow = getCurrentWindow()
	if not currentWindow then
		return Enum.ContextActionResult.Pass
	end

	local options = optionsByName[currentWindow.Name]
	if not options then
		return Enum.ContextActionResult.Pass
	end

	if type(options.BackAction) == "function" then
		options.BackAction()
		return Enum.ContextActionResult.Sink
	end

	if options.CloseOnBack == true then
		WindowManager.Close(currentWindow)
		return Enum.ContextActionResult.Sink
	end

	return Enum.ContextActionResult.Pass
end

local function isGamepadInput(inputType)
	return string.sub(inputType.Name, 1, 7) == "Gamepad"
end

local function usesGamepadPrompts()
	if qDevice.IsConsole() then
		return true
	end

	return qDevice.IsControllerOnPC() and isGamepadInput(UserInputService:GetLastInputType())
end

local function isVisibleInWindow(guiObject, window)
	local current = guiObject
	while current and current ~= window do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		end
		current = current.Parent
	end

	return current == window and window.Visible
end

local function getFirstSelectableButton(window)
	local buttons = {}

	for _, descendant in window:GetDescendants() do
		if descendant:IsA("GuiButton")
			and descendant.Active
			and descendant.Interactable
			and descendant.Selectable
			and isVisibleInWindow(descendant, window)
		then
			table.insert(buttons, descendant)
		end
	end

	table.sort(buttons, function(a, b)
		local aIsExit = a.Name == "ExitButton"
		local bIsExit = b.Name == "ExitButton"
		if aIsExit ~= bIsExit then
			return not aIsExit
		end
		if a.SelectionOrder ~= b.SelectionOrder then
			return a.SelectionOrder < b.SelectionOrder
		end
		if a.LayoutOrder ~= b.LayoutOrder then
			return a.LayoutOrder < b.LayoutOrder
		end
		if a.AbsolutePosition.Y ~= b.AbsolutePosition.Y then
			return a.AbsolutePosition.Y < b.AbsolutePosition.Y
		end
		if a.AbsolutePosition.X ~= b.AbsolutePosition.X then
			return a.AbsolutePosition.X < b.AbsolutePosition.X
		end
		return a:GetFullName() < b:GetFullName()
	end)

	return buttons[1]
end

local function refreshGamepadSelection()
	local currentWindow = getCurrentWindow()
	local selectedObject = GuiService.SelectedObject

	if not usesGamepadPrompts() or not currentWindow then
		if selectedObject and windowRoot and selectedObject:IsDescendantOf(windowRoot) then
			GuiService.SelectedObject = nil
		end
		return
	end

	if selectedObject
		and selectedObject:IsDescendantOf(currentWindow)
		and selectedObject:IsA("GuiButton")
		and selectedObject.Active
		and selectedObject.Interactable
		and selectedObject.Selectable
		and isVisibleInWindow(selectedObject, currentWindow)
	then
		return
	end

	task.defer(function()
		if getCurrentWindow() ~= currentWindow or not usesGamepadPrompts() then
			return
		end

		GuiService.SelectedObject = getFirstSelectableButton(currentWindow)
	end)
end

local function updateExitButtonImage(window)
	local exitButton = window:FindFirstChild("ExitButton", true)
	if not exitButton then
		return
	end

	local imageLabel = exitButton:FindFirstChild("ImageLabel", true)
	if not imageLabel or not imageLabel:IsA("ImageLabel") then
		return
	end

	if usesGamepadPrompts() then
		imageLabel.Image = if qDevice.GetControllerDevice() == "PlayStation"
			then PLAYSTATION_BACK_IMAGE
			else XBOX_BACK_IMAGE
		imageLabel.Visible = true
	else
		imageLabel.Image = PC_BACK_IMAGE
		imageLabel.Visible = true
	end
end

local function updateExitButtonImages()
	for _, window in windowsByName do
		updateExitButtonImage(window)
	end
end

local function updateInputMode()
	updateExitButtonImages()
	refreshGamepadSelection()
end

local function getAnimator(guiObject, presetName)
	local animator = animators[guiObject]
	if not animator then
		animator = UIEffects.CreateWindowAnimator(guiObject, presetName)
		animators[guiObject] = animator
	end
	return animator
end

local function setWindowVisible(window, isVisible)
	getAnimator(window, animationPreset).SetVisible(isVisible)
end

local function setHiddenGuiVisible(guiObject, state, isVisible)
	if state.Animator then
		state.Animator.SetVisible(isVisible)
	else
		guiObject.Visible = isVisible
	end
end

local function refresh()
	local currentWindow = getCurrentWindow()
	local hasOpenWindow = currentWindow ~= nil

	for guiObject, state in hiddenGuiStates do
		local shouldHide = hasOpenWindow and state.Windows[currentWindow.Name] == true
		if shouldHide and not state.Hidden then
			state.VisibleBeforeHide = if state.Animator
				then state.Animator.GetDesiredVisible()
				else guiObject.Visible
			state.Hidden = true
			setHiddenGuiVisible(guiObject, state, false)
		elseif not shouldHide and state.Hidden then
			state.Hidden = false
			setHiddenGuiVisible(guiObject, state, state.VisibleBeforeHide)
		end
	end

	if cameraEffects then
		local options = if currentWindow then optionsByName[currentWindow.Name] else nil
		cameraEffects.SetEnabled(hasOpenWindow and (not options or options.CameraEffects ~= false))
	end

	refreshGamepadSelection()
	for observer in windowObservers do
		observer(currentWindow)
	end
end

local function unregisterWindow(window)
	for name, registeredWindow in windowsByName do
		if registeredWindow == window then
			windowsByName[name] = nil
		end
	end

	local animator = animators[window]
	if animator then
		animator.Cleanup()
		animators[window] = nil
	end

	if activeWindow == window then
		activeWindow = nil
	end

	local removedTopModal = false
	for index = #modalStack, 1, -1 do
		if modalStack[index] == window then
			removedTopModal = index == #modalStack
			table.remove(modalStack, index)
		end
	end

	if removedTopModal and modalStack[#modalStack] then
		setWindowVisible(modalStack[#modalStack], true)
	end

	refresh()
end

local function registerWindow(window)
	if not window:IsA("GuiObject") or window.Parent ~= windowRoot then
		return
	end

	local existingWindow = windowsByName[window.Name]
	if existingWindow
		and existingWindow ~= window
		and existingWindow.Parent == windowRoot
		and existingWindow.Name == window.Name
	then
		warn(`[WINDOWS]: More than one window is named "{window.Name}"`)
	else
		windowsByName[window.Name] = window
	end

	if window.Visible and not getCurrentWindow() then
		activeWindow = window
	else
		window.Visible = false
	end

	getAnimator(window, animationPreset)
	updateExitButtonImage(window)
end

local function ensureInitialized()
	if not initialized then
		WindowManager.Init()
	end
end

local function resolveWindow(target)
	ensureInitialized()
	if not windowRoot then
		warn("[WINDOWS]: Add MainGui.Windows or MainGui.Main.Windows, or pass a Root to WindowManager.Init")
		return nil
	end

	if type(target) == "string" then
		local window = windowsByName[target]
		if window and window.Parent == windowRoot and window.Name == target then
			return window
		end

		window = windowRoot:FindFirstChild(target)
		if window and window:IsA("GuiObject") then
			windowsByName[target] = window
			return window
		end
	end

	if typeof(target) == "Instance" and target:IsA("GuiObject") and target.Parent == windowRoot then
		return target
	end

	warn(`[WINDOWS]: Could not find window "{tostring(target)}" in {windowRoot:GetFullName()}`)
	return nil
end

function WindowManager.Init(options)
	if initialized then
		return
	end

	if type(options) == "table" then
		pendingOptions = options
	end
	options = pendingOptions

	local mainGui = playerGui:FindFirstChild("MainGui")
	local main = mainGui and mainGui:FindFirstChild("Main")
	windowRoot = options.Root
		or (mainGui and mainGui:FindFirstChild("Windows"))
		or (main and main:FindFirstChild("Windows"))
	if not windowRoot then
		-- Empty places and UI inserted later must not hold up the client loader.
		if not rootConnection then
			rootConnection = playerGui.DescendantAdded:Connect(function(descendant)
				if descendant.Name == "MainGui" or descendant.Name == "Main" or descendant.Name == "Windows" then
					task.defer(WindowManager.Init)
				end
			end)
		end
		return
	end
	assert(windowRoot:IsA("GuiObject") or windowRoot:IsA("Folder"), "Window root must be a GuiObject or Folder")
	if rootConnection then
		rootConnection:Disconnect()
		rootConnection = nil
	end

	animationPreset = if type(options.AnimationPreset) == "string"
		then options.AnimationPreset
		else DEFAULT_ANIMATION_PRESET
	cameraEffects = CameraEffects.new({
		BlurSize = if type(options.BlurSize) == "number" then math.clamp(options.BlurSize, 0, 56) else 12,
		FieldOfView = if type(options.FieldOfView) == "number" then math.clamp(options.FieldOfView, 1, 120) else 70,
		TweenDuration = if type(options.TweenDuration) == "number" then math.max(0, options.TweenDuration) else 0.24,
	})

	local windows = {}
	for _, child in windowRoot:GetChildren() do
		if child:IsA("GuiObject") then
			table.insert(windows, child)
		end
	end
	table.sort(windows, function(a, b)
		return if a.LayoutOrder == b.LayoutOrder then a.Name < b.Name else a.LayoutOrder < b.LayoutOrder
	end)

	for _, window in windows do
		registerWindow(window)
	end

	windowRoot.ChildAdded:Connect(registerWindow)
	windowRoot.ChildRemoved:Connect(function(child)
		if child:IsA("GuiObject") then
			unregisterWindow(child)
		end
	end)
	UserInputService.LastInputTypeChanged:Connect(updateInputMode)
	UserInputService.GamepadConnected:Connect(updateInputMode)
	UserInputService.GamepadDisconnected:Connect(updateInputMode)

	initialized = true
	ContextActionService:BindActionAtPriority(
		BACK_ACTION_NAME,
		handleBackAction,
		false,
		BACK_ACTION_PRIORITY,
		Enum.KeyCode.ButtonB
	)
	refresh()
end

function WindowManager.HideForWindows(guiObject, windowNames, options)
	assert(typeof(guiObject) == "Instance" and guiObject:IsA("GuiObject"), "HideForWindows expects a GuiObject")
	assert(type(windowNames) == "table", "HideForWindows expects a list of window names")
	options = if type(options) == "table" then options else {}

	local windows = {}
	for _, windowName in windowNames do
		if type(windowName) == "string" then
			windows[windowName] = true
		end
	end

	local state = {
		Animator = if options.Animate == true
			then UIEffects.CreateWindowAnimator(guiObject, options.AnimationPreset)
			else nil,
		Windows = windows,
		Hidden = false,
		VisibleBeforeHide = guiObject.Visible,
	}
	hiddenGuiStates[guiObject] = state

	if initialized then
		refresh()
	end

	return function()
		if hiddenGuiStates[guiObject] ~= state then
			return
		end

		if state.Hidden and guiObject.Parent then
			setHiddenGuiVisible(guiObject, state, state.VisibleBeforeHide)
		end
		if state.Animator then
			state.Animator.Cleanup()
		end
		hiddenGuiStates[guiObject] = nil
	end
end

-- Observe the active window without coupling shared UI to a place controller.
-- Like HideForWindows, this returns a function that disconnects the observer.
function WindowManager.Observe(callback)
	ensureInitialized()
	windowObservers[callback] = true
	callback(getCurrentWindow())
	return function()
		windowObservers[callback] = nil
	end
end

function WindowManager.GetCurrent()
	ensureInitialized()
	return getCurrentWindow()
end

function WindowManager.Get(name)
	assert(type(name) == "string" and name ~= "", "Get expects a window name")
	local window = resolveWindow(name)
	assert(window, `Window "{name}" does not exist`)
	return window
end

function WindowManager.Configure(name, options)
	assert(type(name) == "string" and name ~= "", "Configure expects a window name")
	assert(type(options) == "table", "Configure expects an options table")

	optionsByName[name] = table.clone(options)
	if initialized then
		refresh()
	end
end

function WindowManager.Open(target)
	local window = resolveWindow(target)
	if not window or #modalStack > 0 then
		return false
	end
	if activeWindow == window then
		return true
	end

	if activeWindow then
		setWindowVisible(activeWindow, false)
	end
	activeWindow = window
	setWindowVisible(window, true)
	refresh()
	return true
end

function WindowManager.OpenModal(target)
	local window = resolveWindow(target)
	if not window then
		return false
	end

	local currentModal = modalStack[#modalStack]
	if currentModal == window then
		return true
	end

	if activeWindow then
		setWindowVisible(activeWindow, false)
		activeWindow = nil
	end
	if currentModal then
		setWindowVisible(currentModal, false)
	end

	local existingIndex = table.find(modalStack, window)
	if existingIndex then
		table.remove(modalStack, existingIndex)
	end
	table.insert(modalStack, window)

	setWindowVisible(window, true)
	refresh()
	return true
end

function WindowManager.ReplaceModal(target)
	local window = resolveWindow(target)
	if not window then
		return false
	end

	local currentModal = modalStack[#modalStack]
	if not currentModal then
		return WindowManager.OpenModal(window)
	end
	if currentModal == window then
		return true
	end

	setWindowVisible(currentModal, false)
	local existingIndex = table.find(modalStack, window)
	if existingIndex then
		table.remove(modalStack, existingIndex)
	end
	modalStack[#modalStack] = window
	setWindowVisible(window, true)
	refresh()
	return true
end

function WindowManager.CloseModal()
	ensureInitialized()

	local currentModal = table.remove(modalStack)
	if not currentModal then
		return false
	end

	setWindowVisible(currentModal, false)
	if modalStack[#modalStack] then
		setWindowVisible(modalStack[#modalStack], true)
	end
	refresh()
	return true
end

function WindowManager.Close(target)
	ensureInitialized()

	if target == nil then
		if #modalStack > 0 then
			return WindowManager.CloseModal()
		end
		target = activeWindow
	end

	if not target then
		return false
	end

	local window = resolveWindow(target)
	if not window then
		return false
	end

	if activeWindow == window then
		setWindowVisible(window, false)
		activeWindow = nil
		refresh()
		return true
	end

	local modalIndex = table.find(modalStack, window)
	if not modalIndex then
		return false
	end

	local wasTopModal = modalIndex == #modalStack
	setWindowVisible(window, false)
	table.remove(modalStack, modalIndex)
	if wasTopModal and modalStack[#modalStack] then
		setWindowVisible(modalStack[#modalStack], true)
	end

	refresh()
	return true
end

function WindowManager.Toggle(target)
	return if WindowManager.IsOpen(target) then WindowManager.Close(target) else WindowManager.Open(target)
end

function WindowManager.IsOpen(target)
	local window = resolveWindow(target)
	return window ~= nil and (activeWindow == window or table.find(modalStack, window) ~= nil)
end

function WindowManager.CloseAll()
	ensureInitialized()

	if activeWindow then
		setWindowVisible(activeWindow, false)
		activeWindow = nil
	end
	for _, window in modalStack do
		setWindowVisible(window, false)
	end
	table.clear(modalStack)
	refresh()
end

function WindowManager.RegisterAnimationPreset(name, preset)
	UIEffects.RegisterWindowAnimationPreset(name, preset)
end

return WindowManager
