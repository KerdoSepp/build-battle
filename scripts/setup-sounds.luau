-- Run in Studio EDIT mode after Rojo sync. Authors silent templates only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Definitions = require(ReplicatedStorage.Shared.BuildBattle.SoundDefinitions)

local folder = SoundService:FindFirstChild("SFX") or Instance.new("Folder")
folder.Name, folder.Parent = "SFX", SoundService
local count = 0
for name, definition in Definitions do
	local sound = folder:FindFirstChild(name) or Instance.new("Sound")
	assert(sound:IsA("Sound"), "SFX." .. name .. " must be a Sound")
	sound.Name = name
	sound.SoundId = "rbxassetid://" .. definition.Id
	sound.Volume, sound.PlaybackSpeed = definition.Volume, definition.Pitch
	sound.Looped, sound.PlayOnRemove = false, false
	sound:SetAttribute("PitchMin", if name == "Place" or name == "Delete" then 0.94 else 1)
	sound:SetAttribute("PitchMax", if name == "Place" or name == "Delete" then 1.06 else 1)
	sound:SetAttribute("MaxConcurrent", definition.Voices)
	sound:SetAttribute("Lifetime", 8)
	sound.Parent = folder
	count += 1
end
return { Templates = count, Path = folder:GetFullName() }
