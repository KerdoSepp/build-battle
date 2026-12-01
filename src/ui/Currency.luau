--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Data).client
local CurrencyFormat = require(ReplicatedStorage.Shared.CurrencyFormat)
local CashGainAnimation = require(script.Parent.Helpers.CashGainAnimation)

local player = Players.LocalPlayer
local Currency = {}
local started = false
local updateQueued = false
local playerGui: PlayerGui? = nil
local guiConnections: { RBXScriptConnection } = {}
local watchedNames = {
	MainGui = true, Main = true, Currency = true, Values = true,
	Cash = true, Gems = true, CurrencyLabel = true,
}
local cashAnimator = CashGainAnimation.new(CurrencyFormat.Decimal)

local function findLabel(name: string): TextLabel?
	local mainGui = playerGui and playerGui:FindFirstChild("MainGui")
	local main = mainGui and mainGui:FindFirstChild("Main")
	local currency = main and main:FindFirstChild("Currency")
	local values = currency and currency:FindFirstChild("Values")
	local frame = values and values:FindFirstChild(name)
	local label = frame and frame:FindFirstChild("CurrencyLabel")
	return if label and label:IsA("TextLabel") then label else nil
end

local function update()
	updateQueued = false
	cashAnimator.Update(findLabel("Cash"), Data.Global.Cash(), "Global")
	local gems = findLabel("Gems")
	if gems then gems.Text = CurrencyFormat.Integer(Data.Global.Diamonds()) end
end

local function queueUpdate()
	if updateQueued then return end
	updateQueued = true
	task.defer(update)
end

local function guiChanged(instance: Instance)
	if watchedNames[instance.Name] then queueUpdate() end
end

local function bindGui(gui: PlayerGui?)
	if playerGui == gui then return end
	for _, connection in guiConnections do connection:Disconnect() end
	table.clear(guiConnections)
	playerGui = gui
	if gui then
		table.insert(guiConnections, gui.DescendantAdded:Connect(guiChanged))
		table.insert(guiConnections, gui.DescendantRemoving:Connect(guiChanged))
	end
	queueUpdate()
end

function Currency.Start()
	if started then return end
	started = true
	Data.Global.Cash.Changed(queueUpdate)
	Data.Global.Diamonds.Changed(queueUpdate)
	player.ChildAdded:Connect(function(child)
		if child:IsA("PlayerGui") then bindGui(child) end
	end)
	player.ChildRemoved:Connect(function(child)
		if child == playerGui then bindGui(player:FindFirstChildOfClass("PlayerGui")) end
	end)
	bindGui(player:FindFirstChildOfClass("PlayerGui"))
	queueUpdate()
end

return Currency
