local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Data).server
local WinsService = {}
local states = {}
local awardedRounds = {}
local started = false

local function bind(player)
	if states[player] then return end
	local leaderstats = player:FindFirstChild("leaderstats") or Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player
	local wins = leaderstats:FindFirstChild("Wins") or Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Parent = leaderstats
	local state = { Wins = wins }
	states[player] = state
	task.spawn(function()
		local playerData = Data.Service:waitForData(player)
		if not playerData or states[player] ~= state or player.Parent ~= Players then return end
		state.Data = playerData
		wins.Value = playerData.Statistics.Wins()
		state.Disconnect = playerData.Statistics.Wins.Changed(function(value)
			wins.Value = value
		end)
		player:SetAttribute("BuildDataReady", true)
	end)
end

function WinsService.IsReady(player)
	local state = states[player]
	return player.Parent == Players and state ~= nil and state.Data ~= nil
end

function WinsService.Award(player, roundId)
	if not WinsService.IsReady(player) or (awardedRounds[player.UserId] or 0) >= roundId then return false end
	local state = states[player]
	state.Data.Statistics.Wins(function(previous) return previous + 1 end)
	awardedRounds[player.UserId] = roundId
	return true
end

function WinsService.Start()
	if started then return end
	started = true
	Players.PlayerAdded:Connect(bind)
	Players.PlayerRemoving:Connect(function(player)
		local state = states[player]
		states[player] = nil
		if state and state.Disconnect then state.Disconnect() end
	end)
	for _, player in Players:GetPlayers() do bind(player) end
end

return WinsService
