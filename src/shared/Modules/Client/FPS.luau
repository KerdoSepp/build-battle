local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local WindowManager = require(ReplicatedStorage:WaitForChild("Ui"):WaitForChild("WindowManager"))

local FORCED_THIRD_PERSON_DISTANCE = 8
local DEFAULT_FIELD_OF_VIEW = Config.FieldOfView
local DEFAULT_CAMERA_MODE = if Config.FirstPerson then Enum.CameraMode.LockFirstPerson else Enum.CameraMode.Classic

local FPS = {}
local player = Players.LocalPlayer
local initialized = false
local characterConnection: RBXScriptConnection? = nil
local ragdollConnection: RBXScriptConnection? = nil
local isDowned = false
local isWindowOpen = false
local isPromptOpen = false
local isMouseUnlocked = false
local isVehicleThirdPerson = false
local isVehicleCameraActive = false
local savedCameraMode: Enum.CameraMode? = nil
local savedMinZoomDistance: number? = nil
local crosshairGui: GuiObject? = nil
local savedCrosshairVisible: boolean? = nil
local boundCharacter: Model? = nil
local cameraBindGeneration = 0

local function resetFieldOfView()
	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = DEFAULT_FIELD_OF_VIEW
	end
end

local function bindCharacterCamera(player: Player, character: Model)
	cameraBindGeneration += 1
	local generation = cameraBindGeneration

	task.spawn(function()
		local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 10)
		if
			generation ~= cameraBindGeneration
			or player.Character ~= character
			or isVehicleCameraActive
			or not humanoid
			or not humanoid:IsA("Humanoid")
		then
			return
		end

		local camera = Workspace.CurrentCamera
		if camera then
			camera.CameraSubject = humanoid
			camera.CameraType = Enum.CameraType.Custom
		end
	end)
end

local function updateMouseIcon()
	UserInputService.MouseIconEnabled = not Config.FirstPerson or isDowned or isWindowOpen or isPromptOpen or isMouseUnlocked or isVehicleThirdPerson
end

local function updateCrosshair()
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local mainGui = playerGui and playerGui:FindFirstChild("MainGui")
	local main = mainGui and mainGui:FindFirstChild("Main")
	local crosshair = (mainGui and mainGui:FindFirstChild("Crosshair")) or (main and main:FindFirstChild("Crosshair"))
	if not (crosshair and crosshair:IsA("GuiObject")) then
		return
	end

	if crosshairGui ~= crosshair then
		crosshairGui = crosshair
		savedCrosshairVisible = nil
	end

	if isVehicleThirdPerson or isDowned or isPromptOpen then
		if savedCrosshairVisible == nil then
			savedCrosshairVisible = crosshair.Visible
		end
		crosshair.Visible = false
	elseif savedCrosshairVisible ~= nil then
		crosshair.Visible = savedCrosshairVisible
		savedCrosshairVisible = nil
	end
end

local function setDownedState(player: Player, downed: boolean)
	if downed == isDowned then
		updateCrosshair()
		updateMouseIcon()
		return
	end

	isDowned = downed
	updateCrosshair()
	updateMouseIcon()
	if downed then
		savedCameraMode = player.CameraMode
		savedMinZoomDistance = player.CameraMinZoomDistance
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMinZoomDistance = math.min(FORCED_THIRD_PERSON_DISTANCE, player.CameraMaxZoomDistance)
		return
	end

	player.CameraMode = savedCameraMode or DEFAULT_CAMERA_MODE
	if savedMinZoomDistance then
		player.CameraMinZoomDistance = savedMinZoomDistance
	end
	savedCameraMode = nil
	savedMinZoomDistance = nil
end

function FPS.SetWindowOpen(open: boolean)
	isWindowOpen = open
	updateMouseIcon()
end

function FPS.SetPromptOpen(open: boolean)
	isPromptOpen = open
	updateCrosshair()
	updateMouseIcon()
end

function FPS.SetMouseUnlocked(unlocked: boolean)
	isMouseUnlocked = unlocked
	updateMouseIcon()
end

function FPS.SetVehicleThirdPerson(enabled: boolean)
	isVehicleThirdPerson = enabled
	if not enabled then
		Players.LocalPlayer.CameraMode = if isDowned then Enum.CameraMode.Classic else DEFAULT_CAMERA_MODE
	end
	updateCrosshair()
	updateMouseIcon()
end

function FPS.SetVehicleCameraActive(enabled: boolean)
	isVehicleCameraActive = enabled
	if not enabled and boundCharacter then
		bindCharacterCamera(Players.LocalPlayer, boundCharacter)
	end
end

local function bindCharacter(player: Player, character: Model)
	if characterConnection then
		characterConnection:Disconnect()
	end
	if ragdollConnection then
		ragdollConnection:Disconnect()
	end

	boundCharacter = character
	bindCharacterCamera(player, character)

	local function updateDownedState()
		setDownedState(player, character:GetAttribute("Damage_IsDowned") == true or character:GetAttribute("Ragdolled") == true)
	end

	characterConnection = character:GetAttributeChangedSignal("Damage_IsDowned"):Connect(updateDownedState)
	ragdollConnection = character:GetAttributeChangedSignal("Ragdolled"):Connect(updateDownedState)
	updateDownedState()
end

function FPS.Init()
	if initialized then
		return
	end
	initialized = true
	player.CameraMode = DEFAULT_CAMERA_MODE
	resetFieldOfView()
	WindowManager.Observe(function(window)
		FPS.SetWindowOpen(window ~= nil)
	end)

	player.CharacterAdded:Connect(function(character)
		bindCharacter(player, character)
	end)

	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		resetFieldOfView()
		if boundCharacter then
			bindCharacterCamera(player, boundCharacter)
		end
	end)

	if player.Character then
		bindCharacter(player, player.Character)
	end
end

return FPS
