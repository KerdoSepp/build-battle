local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")

local NameTags = require(script.NameTags)

local COLLISION_GROUP = "Players"

local PlayersManager = {}
local playersRegistered = {}
local started = false

local function disconnect(connections)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

local function setCollisionGroup(instance)
	if instance:IsA("BasePart") then
		instance.CollisionGroup = COLLISION_GROUP
	end
end

local function onCharacterAdded(player, character)
	local state = playersRegistered[player]
	if not state or state.Character == character then
		return
	end
	disconnect(state.CharacterConnections)
	state.Character = character
	table.insert(state.CharacterConnections, character.DescendantAdded:Connect(setCollisionGroup))
	for _, descendant in character:GetDescendants() do
		setCollisionGroup(descendant)
	end
	task.spawn(function()
		if playersRegistered[player] == state and state.Character == character then
			NameTags.Create(player, character)
		end
	end)
end

local function onPlayerAdded(player)
	if playersRegistered[player] or player.Parent ~= Players then
		return
	end
	local state = { Connections = {}, CharacterConnections = {}, Character = nil }
	playersRegistered[player] = state
	table.insert(state.Connections, player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end))
	table.insert(state.Connections, player.CharacterRemoving:Connect(function(character)
		if state.Character == character then
			disconnect(state.CharacterConnections)
			state.Character = nil
		end
	end))
	task.spawn(function()
		if playersRegistered[player] == state then
			NameTags.Bind(player)
		end
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

local function onPlayerRemoving(player)
	local state = playersRegistered[player]
	if not state then
		return
	end
	playersRegistered[player] = nil
	disconnect(state.Connections)
	disconnect(state.CharacterConnections)
	NameTags.Unbind(player)
end

function PlayersManager.Init()
	if not PhysicsService:IsCollisionGroupRegistered(COLLISION_GROUP) then
		PhysicsService:RegisterCollisionGroup(COLLISION_GROUP)
	end
	if PhysicsService:IsCollisionGroupRegistered("Viewmodel") then
		PhysicsService:CollisionGroupSetCollidable(COLLISION_GROUP, "Viewmodel", false)
	end
end

function PlayersManager.Start()
	if started then
		return
	end
	started = true
	PlayersManager.Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return PlayersManager
