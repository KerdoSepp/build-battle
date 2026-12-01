local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WindowAnimationPresets = require(script.Parent.WindowManager:WaitForChild("WindowAnimationPresets"))
local Audio = require(ReplicatedStorage.Shared.Modules.Client.Helpers.Audio)

local HOVER_TWEEN_INFO = TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local PRESS_TWEEN_INFO = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local RELEASE_TWEEN_INFO = TweenInfo.new(0.16, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local SPIN_DEGREES_PER_SECOND = 45

local UIEffects = {}

local function playSound(name)
	Audio.Play(name)
end

function UIEffects.AnimateSpin(guiObject: GuiObject)
	local originalRotation = guiObject.Rotation
	local rotation = originalRotation
	local cleaned = false
	local connection = RunService.RenderStepped:Connect(function(deltaTime)
		rotation = (rotation + SPIN_DEGREES_PER_SECOND * deltaTime) % 360
		guiObject.Rotation = rotation
	end)

	return function()
		if cleaned then
			return
		end

		cleaned = true
		connection:Disconnect()

		if guiObject.Parent then
			guiObject.Rotation = originalRotation
		end
	end
end

local function scaleSize(size, factor)
	return UDim2.new(size.X.Scale * factor, size.X.Offset * factor, size.Y.Scale * factor, size.Y.Offset * factor)
end
--[[
function UIEffects.oldAnimateSinkButtonPress(button: GuiButton)
	local color = button:FindFirstChild("Color")
	assert(color and color:IsA("GuiObject"), `AnimateSinkButton requires {button:GetFullName()}.Color to be a GuiObject`)

	local originalSize = button.Size
	local originalColorPosition = color.Position
	local sizeTween
	local colorTween
	local connections = {}
	local cleaned = false

	local function tweenSize(size, tweenInfo)
		if sizeTween then
			sizeTween:Cancel()
		end

		sizeTween = TweenService:Create(button, tweenInfo, { Size = size })
		sizeTween:Play()
	end

	local function tweenColor(position)
		if colorTween then
			colorTween:Cancel()
		end

		colorTween = TweenService:Create(color, PRESS_TWEEN_INFO, { Position = position })
		colorTween:Play()
	end

	table.insert(connections, button.MouseButton1Down:Connect(function()
		tweenSize(scaleSize(originalSize, 0.9), PRESS_TWEEN_INFO)
		tweenColor(UDim2.new(originalColorPosition.X.Scale, originalColorPosition.X.Offset, 0.5, 0))
	end))

	table.insert(connections, button.MouseButton1Up:Connect(function()
		tweenSize(originalSize, PRESS_TWEEN_INFO)
		tweenColor(originalColorPosition)
	end))

	table.insert(connections, button.MouseEnter:Connect(function()
		tweenSize(scaleSize(originalSize, 1.06), HOVER_TWEEN_INFO)
	end))

	table.insert(connections, button.MouseLeave:Connect(function()
		tweenSize(originalSize, HOVER_TWEEN_INFO)
		tweenColor(originalColorPosition)
	end))

	return function()
		if cleaned then
			return
		end

		cleaned = true

		for _, connection in connections do
			connection:Disconnect()
		end

		if sizeTween then
			sizeTween:Cancel()
		end
		if colorTween then
			colorTween:Cancel()
		end

		if button.Parent then
			button.Size = originalSize
		end
		if color.Parent then
			color.Position = originalColorPosition
		end
	end
end
]]

function UIEffects.AnimateSinkButtonPress(button: GuiButton)
	local top = button:FindFirstChild("Top")
	local base = button:FindFirstChild("Base")

	if not top then
		return
	end
	if not base then
		return
	end

	local originalSize = button.Size
	local originalTopPosition = top.Position
	local originalBasePosition = base.Position
	local positionTween
	local colorTween
	local connections = {}
	local cleaned = false

	local function tweenPosition(position, tweenInfo)
		if positionTween then
			positionTween:Cancel()
		end
		positionTween = TweenService:Create(top, tweenInfo, { Position = position })
		positionTween:Play()
	end

	table.insert(
		connections,
		button.MouseButton1Down:Connect(function()
			playSound("Click")
			tweenPosition(originalBasePosition, PRESS_TWEEN_INFO)
		end)
	)

	table.insert(
		connections,
		button.MouseButton1Up:Connect(function()
			tweenPosition(originalTopPosition, RELEASE_TWEEN_INFO)
		end)
	)

	table.insert(
		connections,
		button.MouseEnter:Connect(function()
			playSound("Hover")
			--tweenSize(scaleSize(originalSize, 1.06), HOVER_TWEEN_INFO)
		end)
	)

	table.insert(
		connections,
		button.MouseLeave:Connect(function()
			--tweenSize(originalSize, HOVER_TWEEN_INFO)
			tweenPosition(originalTopPosition, HOVER_TWEEN_INFO)
		end)
	)

	return function()
		if cleaned then
			return
		end

		cleaned = true

		for _, connection in connections do
			connection:Disconnect()
		end

		if positionTween then
			positionTween:Cancel()
		end

		if button.Parent then
			button.Size = originalSize
		end
		if top.Parent then
			top.Position = originalTopPosition
		end
	end
end

function UIEffects.AnimateButtonPress(button: GuiButton)
	local originalSize = button.Size
	local hoverSize = scaleSize(originalSize, 1.04)
	local mouseHovered = false
	local controllerSelected = false
	local hoverActive = false
	local sizeTween
	local connections = {}
	local cleaned = false

	local function tweenSize(size, tweenInfo)
		if sizeTween then
			sizeTween:Cancel()
		end

		sizeTween = TweenService:Create(button, tweenInfo, { Size = size })
		sizeTween:Play()
	end

	local function updateHover()
		local shouldHover = mouseHovered or controllerSelected
		if shouldHover == hoverActive then
			return
		end

		hoverActive = shouldHover
		tweenSize(if shouldHover then hoverSize else originalSize, HOVER_TWEEN_INFO)
		playSound("Hover")
	end

	table.insert(
		connections,
		button.MouseButton1Down:Connect(function()
			tweenSize(scaleSize(originalSize, 0.94), PRESS_TWEEN_INFO)
			playSound("Click")
		end)
	)

	table.insert(
		connections,
		button.MouseButton1Up:Connect(function()
			tweenSize(if hoverActive then hoverSize else originalSize, RELEASE_TWEEN_INFO)
		end)
	)

	table.insert(
		connections,
		button.MouseEnter:Connect(function()
			mouseHovered = true
			updateHover()
		end)
	)

	table.insert(
		connections,
		button.MouseLeave:Connect(function()
			mouseHovered = false
			updateHover()
		end)
	)

	table.insert(
		connections,
		button.SelectionGained:Connect(function()
			controllerSelected = true
			updateHover()
		end)
	)

	table.insert(
		connections,
		button.SelectionLost:Connect(function()
			controllerSelected = false
			updateHover()
		end)
	)

	return function()
		if cleaned then
			return
		end

		cleaned = true

		for _, connection in connections do
			connection:Disconnect()
		end

		if sizeTween then
			sizeTween:Cancel()
		end

		if button.Parent then
			button.Size = originalSize
		end
	end
end

local DEFAULT_WINDOW_ANIMATION_PRESET = "Window"
local WINDOW_ANIMATION_SCALE_NAME = "WindowAnimationScale"
local DEFAULT_OPEN_TWEEN_INFO = TweenInfo.new(0.24, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local DEFAULT_CLOSE_TWEEN_INFO = TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local warnedMissingPresets = {}

UIEffects.WindowAnimationPresets = WindowAnimationPresets

function UIEffects.RegisterWindowAnimationPreset(name, preset)
	assert(type(name) == "string" and name ~= "", "Animation preset name must be a non-empty string")
	assert(
		type(preset) == "table" and type(preset.Open) == "table" and type(preset.Close) == "table",
		"Animation preset must contain Open and Close tables"
	)

	WindowAnimationPresets[name] = preset
end

local function getPreset(guiObject, requestedPresetName)
	local presetName = requestedPresetName
	if type(presetName) ~= "string" or presetName == "" then
		presetName = guiObject:GetAttribute("WindowAnimationPreset")
	end
	if type(presetName) ~= "string" or presetName == "" then
		presetName = DEFAULT_WINDOW_ANIMATION_PRESET
	end

	local preset = WindowAnimationPresets[presetName]
	if preset then
		return preset
	end

	if not warnedMissingPresets[presetName] then
		warn(`[UI EFFECTS]: Unknown WindowAnimationPreset "{presetName}"; using "{DEFAULT_WINDOW_ANIMATION_PRESET}"`)
		warnedMissingPresets[presetName] = true
	end

	return WindowAnimationPresets[DEFAULT_WINDOW_ANIMATION_PRESET]
end

local function resolvePresetValue(value, fallback, guiObject, expectedType)
	if type(value) == "function" then
		value = value(fallback, guiObject)
	end

	if typeof(value) ~= expectedType then
		return fallback
	end

	if expectedType == "number" and (value ~= value or value <= -math.huge or value >= math.huge) then
		return fallback
	end

	return value
end

-- An explicit preset keeps managed window behavior in code. The attribute
-- remains a fallback for standalone animations that do not provide one.
function UIEffects.CreateWindowAnimator(guiObject: GuiObject, requestedPresetName: string?)
	local defaultOpenPosition = guiObject.Position
	local scale = guiObject:FindFirstChild(WINDOW_ANIMATION_SCALE_NAME)
	if scale and not scale:IsA("UIScale") then
		scale = nil
	end

	local defaultOpenScale = if scale then scale.Scale else 1
	local defaultOpenTransparency = if guiObject:IsA("CanvasGroup") then guiObject.GroupTransparency else 0
	local desiredVisible = guiObject.Visible
	local tweens = {}
	local generation = 0
	local cleaned = false

	local animator = {}

	local function cancelTweens()
		for _, tween in tweens do
			tween:Cancel()
		end
		table.clear(tweens)
	end

	local function getScale(usesScale)
		if not scale and usesScale then
			scale = Instance.new("UIScale")
			scale.Name = WINDOW_ANIMATION_SCALE_NAME
			scale.Scale = defaultOpenScale
			scale.Parent = guiObject
		end

		return scale
	end

	local function getStateSettings(definition, fallbackTweenInfo)
		local tweenInfo = definition.TweenInfo
		if typeof(tweenInfo) ~= "TweenInfo" then
			tweenInfo = fallbackTweenInfo
		end

		return {
			TweenInfo = tweenInfo,
			Position = resolvePresetValue(definition.Position, defaultOpenPosition, guiObject, "UDim2"),
			Scale = resolvePresetValue(definition.Scale, defaultOpenScale, guiObject, "number"),
			Transparency = math.clamp(
				resolvePresetValue(definition.Transparency, defaultOpenTransparency, guiObject, "number"),
				0,
				1
			),
		}
	end

	local function getSettings()
		local preset = getPreset(guiObject, requestedPresetName)
		local openDefinition = if type(preset.Open) == "table" then preset.Open else {}
		local closeDefinition = if type(preset.Close) == "table" then preset.Close else {}

		return {
			Open = getStateSettings(openDefinition, DEFAULT_OPEN_TWEEN_INFO),
			Close = getStateSettings(closeDefinition, DEFAULT_CLOSE_TWEEN_INFO),
			UsesScale = openDefinition.Scale ~= nil or closeDefinition.Scale ~= nil,
		}
	end

	local function applyPresentation(settings, isVisible)
		local stateSettings = if isVisible then settings.Open else settings.Close
		guiObject.Position = stateSettings.Position

		local scaleObject = getScale(settings.UsesScale)
		if scaleObject then
			scaleObject.Scale = stateSettings.Scale
		end

		if guiObject:IsA("CanvasGroup") then
			guiObject.GroupTransparency = stateSettings.Transparency
		end
	end

	local function tweenPresentation(settings, isVisible)
		local stateSettings = if isVisible then settings.Open else settings.Close
		local guiProperties = {
			Position = stateSettings.Position,
		}

		if guiObject:IsA("CanvasGroup") then
			guiProperties.GroupTransparency = stateSettings.Transparency
		end

		local guiTween = TweenService:Create(guiObject, stateSettings.TweenInfo, guiProperties)
		table.insert(tweens, guiTween)
		guiTween:Play()

		local scaleObject = getScale(settings.UsesScale)
		if scaleObject then
			local scaleTween = TweenService:Create(scaleObject, stateSettings.TweenInfo, {
				Scale = stateSettings.Scale,
			})
			table.insert(tweens, scaleTween)
			scaleTween:Play()
		end

		return guiTween
	end

	function animator.SetVisible(isVisible)
		if cleaned then
			return
		end

		desiredVisible = isVisible == true
		generation += 1
		local currentGeneration = generation
		cancelTweens()

		local settings = getSettings()
		if desiredVisible then
			if not guiObject.Visible then
				applyPresentation(settings, false)
				guiObject.Visible = true
			end
		elseif not guiObject.Visible then
			applyPresentation(settings, false)
			return
		end

		local targetSettings = if desiredVisible then settings.Open else settings.Close
		if targetSettings.TweenInfo.Time == 0 then
			applyPresentation(settings, desiredVisible)
			guiObject.Visible = desiredVisible
			return
		end

		local guiTween = tweenPresentation(settings, desiredVisible)
		guiTween.Completed:Once(function(playbackState)
			if cleaned or generation ~= currentGeneration or playbackState ~= Enum.PlaybackState.Completed then
				return
			end

			if not desiredVisible then
				guiObject.Visible = false
			end
			table.clear(tweens)
		end)
	end

	function animator.GetDesiredVisible()
		return desiredVisible
	end

	function animator.Cleanup()
		if cleaned then
			return
		end

		cleaned = true
		generation += 1
		cancelTweens()

		if guiObject.Parent then
			applyPresentation(getSettings(), true)
			guiObject.Visible = desiredVisible
		end
	end

	return animator
end

return UIEffects
