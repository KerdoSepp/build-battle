-- Run the actual Cmdr entry points and permission configuration with service mocks.
local function node(name, parent)
	local result = { Name = name, Children = {} }
	if parent then parent[name] = result; table.insert(parent.Children, result) end
	function result:WaitForChild(childName) return assert(self[childName], `Missing {name}.{childName}`) end
	return result
end

local function scenario(options)
	options = options or {}
	local state = { Warnings = {}, Tasks = {}, DefaultRegistrations = 0, CommandRegistrations = 0, ServerHooks = 0, ClientHooks = 0, RoleReads = 0 }
	local storage = node("ReplicatedStorage")
	local packageNode = node("cmdr", node("Packages", storage))
	local clientNode = node("CmdrClient", storage)
	local serverScripts = node("ServerScriptService")
	local root = node("Cmdr", node("Server", serverScripts))
	local commands = node("Commands", root)
	local configNode = node("Config", root)
	local config = table.clone(loadConfig())
	config.GroupId = options.GroupId or 0
	local registry = {}
	function registry:RegisterDefaultCommands(groups)
		state.DefaultRegistrations += 1
		assert(#groups == 1 and groups[1] == "Help", "Only Glide's public Help defaults should be registered")
	end
	function registry:RegisterCommandsIn(folder)
		assert(folder == commands)
		state.CommandRegistrations += 1
		local ping = loadPing()
		assert(ping.Name == "ping" and ping.Group == "Tester" and #ping.Args == 0)
		assert(loadPingServer()() == "Pong!")
	end
	function registry:RegisterHook(name, callback)
		assert(name == "BeforeRun")
		state.ServerHooks += 1
		state.Permission = callback
	end
	local serverCmdr = { Registry = registry }
	local clientCmdr = { Registry = { RegisterHook = function(_, name, callback)
		assert(name == "BeforeRun" and callback() == nil)
		state.ClientHooks += 1
	end }, SetActivationKeys = function(_, keys)
		assert(#keys == 1 and keys[1] == "F2")
		state.Keys = keys
	end }
	local gameMock = { CreatorType = options.CreatorType or "Group", CreatorId = 1234 }
	function gameMock:GetService(name)
		return if name == "ReplicatedStorage" then storage elseif name == "ServerScriptService" then serverScripts
			elseif name == "RunService" then { IsStudio = function() return options.Studio == true end } else nil
	end
	local clientRequires = 0
	local environment = setmetatable({
		game = gameMock,
		Enum = { CreatorType = { Group = "Group" }, KeyCode = { F2 = "F2" } },
		task = { spawn = function(callback) table.insert(state.Tasks, callback) end },
		warn = function(message) table.insert(state.Warnings, message) end,
		require = function(at)
			if at == packageNode then return serverCmdr end
			if at == configNode then return config end
			if at == clientNode then clientRequires += 1; return clientCmdr end
			error("Unexpected require")
		end,
	}, { __index = getfenv() })
	setfenv(loadService, environment)
	state.Service = loadService()
	state.Service.Init()
	state.Service.Init()
	assert(state.DefaultRegistrations == 1 and state.CommandRegistrations == 1 and state.ServerHooks == 1)
	setfenv(loadController, environment)
	state.Controller = loadController()
	state.Controller.Init()
	state.Controller.Init()
	assert(#state.Tasks == 1 and clientRequires == 0, "Cmdr client loading must not block other features")
	table.remove(state.Tasks, 1)()
	assert(clientRequires == 1 and state.ClientHooks == 1 and state.Keys[1] == "F2")
	local executor = { Name = "Tester" }
	function executor:GetRoleInGroup(groupId)
		state.RoleReads += 1
		state.GroupId = groupId
		if options.RoleError then error("Unavailable") end
		return options.Role or "Tester"
	end
	function state.Check(group) return state.Permission({ Group = group, Executor = executor }) end
	return state
end

local tester = scenario()
assert(tester.Check("Help") == nil and tester.RoleReads == 0)
assert(tester.Check("Tester") == nil and tester.GroupId == 1234)
assert(type(tester.Check("Owner")) == "string", "Testers must not run Owner commands")
assert(type(tester.Check("Unknown")) == "string", "Unconfigured command groups must be restricted")
local owner = scenario({ Role = "Owner", GroupId = 5678 })
assert(owner.Check("Owner") == nil and owner.Check("Tester") == nil and owner.GroupId == 5678)
local guest = scenario({ Role = "Guest" })
assert(type(guest.Check("Tester")) == "string")
local failed = scenario({ RoleError = true })
assert(type(failed.Check("Tester")) == "string" and #failed.Warnings == 1, "Role lookup errors must deny access")
local missing = scenario({ CreatorType = "User" })
assert(missing.Check("Help") == nil)
assert(type(missing.Check("Tester")) == "string" and type(missing.Check("Tester")) == "string")
assert(#missing.Warnings == 1 and missing.RoleReads == 0, "Missing group configuration must warn once and deny protected commands")
local studio = scenario({ Studio = true, CreatorType = "User", RoleError = true })
assert(studio.Check("Tester") == nil and studio.Check("Owner") == nil and studio.RoleReads == 0)
print("Cmdr F2 initialization, generic help/ping registration, role permissions, and denied-access checks passed")
