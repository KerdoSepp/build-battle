local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local EFFECT_NAME = "WindowManagerBlur"

local CameraEffects = {}

local function playTween(instance, duration, properties)
	if duration == 0 then
		for property, value in properties do
			instance[property] = value
		end
		return nil
	end

	local tween = TweenService:Create(
		instance,
		TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		properties
	)
	tween:Play()
	return tween
end

function CameraEffects.new(options)
	local blurSize = options.BlurSize
	local fieldOfView = options.FieldOfView
	local duration = options.TweenDuration

	local existingBlur = Lighting:FindFirstChild(EFFECT_NAME)
	local blur = if existingBlur and existingBlur:IsA("BlurEffect") then existingBlur else Instance.new("BlurEffect")
	blur.Name = EFFECT_NAME
	blur.Size = 0
	blur.Enabled = false
	blur.Parent = Lighting

	local enabled = false
	local generation = 0
	local baseCamera
	local baseFieldOfView
	local blurTween
	local cameraTween

	local controller = {}

	local function cancelTweens()
		if blurTween then
			blurTween:Cancel()
			blurTween = nil
		end
		if cameraTween then
			cameraTween:Cancel()
			cameraTween = nil
		end
	end

	local function restoreCamera()
		if baseCamera and baseCamera.Parent and baseFieldOfView then
			baseCamera.FieldOfView = baseFieldOfView
		end
	end

	local function enable()
		local currentCamera = Workspace.CurrentCamera
		cancelTweens()

		if baseCamera ~= currentCamera then
			restoreCamera()
			baseCamera = currentCamera
			baseFieldOfView = if currentCamera then currentCamera.FieldOfView else nil
		end

		blur.Enabled = blurSize > 0
		blurTween = playTween(blur, duration, { Size = blurSize })
		if currentCamera then
			cameraTween = playTween(currentCamera, duration, { FieldOfView = fieldOfView })
		end
	end

	function controller.SetEnabled(isEnabled)
		isEnabled = isEnabled == true
		if enabled == isEnabled then
			return
		end

		enabled = isEnabled
		generation += 1
		local currentGeneration = generation

		if enabled then
			enable()
			return
		end

		cancelTweens()
		blurTween = playTween(blur, duration, { Size = 0 })
		if baseCamera and baseCamera.Parent and baseFieldOfView then
			cameraTween = playTween(baseCamera, duration, { FieldOfView = baseFieldOfView })
		end

		local function finish()
			if enabled or generation ~= currentGeneration then
				return
			end

			blur.Enabled = false
			blurTween = nil
			cameraTween = nil
			baseCamera = nil
			baseFieldOfView = nil
		end

		if duration == 0 then
			finish()
		else
			task.delay(duration, finish)
		end
	end

	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		if enabled then
			enable()
		end
	end)

	return controller
end

return CameraEffects
