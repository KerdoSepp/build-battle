local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(script.Parent.Audio)
local Definitions = require(ReplicatedStorage.Shared.BuildBattle.SoundDefinitions)

local SoundFeedback = {}
local lastPlayed = {}

function SoundFeedback.Play(name)
	local definition = Definitions[name]
	if not definition then return end
	local now = os.clock()
	if now - (lastPlayed[name] or -math.huge) < definition.Cooldown then return end
	lastPlayed[name] = now
	return Audio.Play(name)
end

function SoundFeedback.Preload()
	local names = {}
	for name in Definitions do table.insert(names, name) end
	task.spawn(Audio.Preload, names)
end

return SoundFeedback
