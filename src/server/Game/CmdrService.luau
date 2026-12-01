local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Cmdr = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("cmdr"))
local cmdrRoot = ServerScriptService:WaitForChild("Server"):WaitForChild("Cmdr")
local commands = cmdrRoot:WaitForChild("Commands")
local config = require(cmdrRoot:WaitForChild("Config"))

local CmdrService = {}
local initialized = false
local warnedAboutMissingGroup = false

local function getGroupId(): number?
	if config.GroupId > 0 then return config.GroupId end
	if game.CreatorType == Enum.CreatorType.Group then return game.CreatorId end
	if not warnedAboutMissingGroup then
		warn("[CMDR]: Set Server/Cmdr/Config.GroupId to your Roblox group ID")
		warnedAboutMissingGroup = true
	end
	return nil
end

local function getPlayerPriority(player: Player): (number, string?)
	local groupId = getGroupId()
	if not groupId then return 0, "The Cmdr group has not been configured." end
	local success, role = pcall(player.GetRoleInGroup, player, groupId)
	if not success then
		warn(`[CMDR]: Could not read {player.Name}'s role in group {groupId}: {role}`)
		return 0, "Your group role could not be verified. Try again shortly."
	end
	return config.RolePriorities[role] or 0, nil
end

local function permissionHook(context): string?
	if RunService:IsStudio() then return nil end
	if config.PublicCommandGroups[context.Group] then return nil end
	local requiredPriority = config.CommandPriorities[context.Group]
	if not requiredPriority then return "This command group is restricted." end
	local playerPriority, errorMessage = getPlayerPriority(context.Executor)
	if errorMessage then return errorMessage end
	if playerPriority < requiredPriority then
		return `You need the {context.Group} group role to run this command.`
	end
	return nil
end

function CmdrService.Init()
	if initialized then return end
	initialized = true
	Cmdr.Registry:RegisterDefaultCommands({ "Help" })
	Cmdr.Registry:RegisterCommandsIn(commands)
	Cmdr.Registry:RegisterHook("BeforeRun", permissionHook)
end

return CmdrService
