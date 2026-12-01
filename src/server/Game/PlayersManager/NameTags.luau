local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Data).server
local Badges = require(ReplicatedStorage.Shared.Modules.Badges)

local NameTags = {}
local subscriptions = {}
local warnedMissingTemplate = false

local function updateBadge(nameTag, badgeId)
	local badgeData = Badges.GetBadge(badgeId)
	local badge = nameTag.Main.Badge
	badge.Visible = badgeData ~= nil
	if badgeData then
		badge.BadgeName.Text = badgeData.Name
		badge.BadgeImageLabel.BadgeImage.Image = badgeData.Image
	end
end

local function updatePlayerBadge(player, badgeId)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local nameTag = root and root:FindFirstChild("NameTag")
	if nameTag then
		updateBadge(nameTag, badgeId)
	end
end

function NameTags.Create(player, character)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("NameTag")
	if not template then
		if not warnedMissingTemplate then
			warn("[PLAYERS MANAGER]: Missing authored ReplicatedStorage.Assets.NameTag template")
			warnedMissingTemplate = true
		end
		return
	end

	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not root or player.Parent ~= Players or player.Character ~= character then
		return
	end
	local current = root:FindFirstChild(template.Name)
	if current then
		current:Destroy()
	end
	local nameTag = template:Clone()
	local playerData = Data[player]
	nameTag.Main:WaitForChild("Name").NameLabel.Text = player.DisplayName
	updateBadge(nameTag, if playerData then playerData.Badges.Equipped() else 0)
	nameTag.Adornee = root
	nameTag.Parent = root
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
end

function NameTags.Bind(player)
	if subscriptions[player] or player.Parent ~= Players then
		return
	end
	local state = {}
	subscriptions[player] = state
	local playerData = Data.Service:waitForData(player)
	if not playerData or subscriptions[player] ~= state or player.Parent ~= Players then
		if subscriptions[player] == state then
			subscriptions[player] = nil
		end
		return
	end
	local equipped = playerData.Badges.Equipped
	state.Disconnect = equipped.Changed(function(badgeId)
		updatePlayerBadge(player, badgeId)
	end)
	updatePlayerBadge(player, equipped())
end

function NameTags.Unbind(player)
	local state = subscriptions[player]
	subscriptions[player] = nil
	if state and state.Disconnect then
		state.Disconnect()
	end
end

return NameTags
