local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SoundFeedback = require(script.Parent.Helpers.SoundFeedback)
local RoundSoundCues = require(script.Parent.Helpers.RoundSoundCues)

local RoundAudioController = {}
local player = Players.LocalPlayer
local cues = RoundSoundCues.new(player.UserId)
local started = false

function RoundAudioController.Start()
	if started then return end
	started = true
	SoundFeedback.Preload()
	local state = ReplicatedStorage:WaitForChild("BuildBattleState")
	local elapsed = 0
	local function update()
		for _, name in cues.Update({
			Phase = state:GetAttribute("Phase") or "Lobby", EndsAt = state:GetAttribute("EndsAt") or 0,
			RoundId = state:GetAttribute("RoundId") or 0, Owner = state:GetAttribute("PlotOwnerUserId") or 0,
			Winner = state:GetAttribute("WinnerUserId") or 0, Mode = player:GetAttribute("BuildMode") or "",
		}, Workspace:GetServerTimeNow()) do SoundFeedback.Play(name) end
	end
	update()
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then return end
		elapsed = 0
		update()
	end)
end

return RoundAudioController
