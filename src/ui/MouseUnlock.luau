local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local FPS = require(ReplicatedStorage.Shared.Modules.Client.FPS)
local qDevice = require(script.Parent.Helpers.qDevice)

local MouseUnlock = {}
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local watchedNames = { MainGui = true, Main = true, MouseUnlock = true, Button = true, TextLabel = true }
local unlocked = false
local started = false
local queued = false

local function update()
	queued = false
	local isPC = Config.FirstPerson and qDevice.IsPC()
	if not isPC then unlocked = false end
	local gui = playerGui:FindFirstChild("MainGui")
	local main = gui and gui:FindFirstChild("Main")
	local frame = main and main:FindFirstChild("MouseUnlock")
	local button = frame and frame:FindFirstChild("Button")
	local label = frame and frame:FindFirstChild("TextLabel")
	if frame and frame:IsA("GuiObject") then
		frame.Visible = isPC
	end
	local canUnlock = isPC and frame ~= nil and button ~= nil and button:IsA("GuiButton")
	if button and button:IsA("GuiButton") then
		-- A visible modal button releases Roblox's first-person mouse lock.
		button.Modal = true
		button.Visible = canUnlock and unlocked
	end
	if label and label:IsA("TextLabel") then
		label.Text = if unlocked then "Press Alt to lock mouse" else "Press Alt to unlock mouse"
	end
	FPS.SetMouseUnlocked(canUnlock and unlocked)
end

local function queueUpdate(object)
	if queued or (object and not watchedNames[object.Name]) then return end
	queued = true
	task.defer(update)
end

function MouseUnlock.Start()
	if started then return end
	started = true
	playerGui.DescendantAdded:Connect(queueUpdate)
	playerGui.DescendantRemoving:Connect(queueUpdate)
	UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(queueUpdate)
	UserInputService:GetPropertyChangedSignal("VREnabled"):Connect(queueUpdate)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not Config.FirstPerson then return end
		if processed or UserInputService:GetFocusedTextBox() or not qDevice.IsPC() then return end
		if input.KeyCode ~= Enum.KeyCode.LeftAlt and input.KeyCode ~= Enum.KeyCode.RightAlt then return end
		unlocked = not unlocked
		update()
	end)
	update()
end

return MouseUnlock
