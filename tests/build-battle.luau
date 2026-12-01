local vectorMeta = {}
local function vec(x, y, z) return setmetatable({ X = x, Y = y, Z = z, Kind = "Vector3" }, vectorMeta) end
vectorMeta.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
vectorMeta.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
vectorMeta.__mul = function(a, b) return vec(a.X * b, a.Y * b, a.Z * b) end
vectorMeta.__index = function(a, name) if name == "Magnitude" then return math.sqrt(a.X ^ 2 + a.Y ^ 2 + a.Z ^ 2) end end
local function kind(value) return if type(value) == "table" and value.Kind then value.Kind else typeof(value) end
local vectorApi = { new = vec }
local base = getfenv()
local function environment(values) return setmetatable(values, { __index = base }) end
setfenv(loadRules, environment({ Vector3 = vectorApi, typeof = kind }))
setfenv(loadBattleConfig, environment({ Vector3 = vectorApi }))
local Rules = loadRules()
local Config = loadBattleConfig()
assert(Config.MinPlayers == 2 and #loadThemes() > 0)
assert(Rules.ValidCell(vec(0, 0, 0), 33, 33, 24))
for _, cell in { vec(-1, 0, 0), vec(33, 0, 0), vec(0, 24, 0), vec(0.5, 0, 0), vec(0/0, 0, 0), vec(0, math.huge, 0) } do
	assert(not Rules.ValidCell(cell, 33, 33, 24), "Invalid cells must never reach placement")
end
for _, cell in { vec(0, 0, 0), vec(16, 5, 17), vec(32, 23, 32) } do
	local position = Rules.LocalPosition(cell, 33, 33, 3, 1)
	local fromTop = Rules.CellFromHit(position + vec(0, 1.5, 0), vec(0, 1, 0), 33, 33, 3, 1)
	assert(fromTop.X == cell.X and fromTop.Y == cell.Y + 1 and fromTop.Z == cell.Z)
	local fromSide = Rules.CellFromHit(position + vec(1.5, 0, 0), vec(1, 0, 0), 33, 33, 3, 1)
	assert(fromSide.X == cell.X + 1 and fromSide.Y == cell.Y)
end
local floorCell = Rules.CellFromHit(vec(0, 0.5, 0), vec(0, 1, 0), 33, 33, 3, 1)
assert(floorCell.X == 16 and floorCell.Y == 0 and floorCell.Z == 16)
assert(Rules.ValidStyle("Wood", 1, vec(1, 0, 0), Config.Materials))
for _, style in { { "Air", 0, vec(1, 0, 0) }, { "Wood", 1.1, vec(1, 0, 0) }, { "Wood", 0/0, vec(1, 0, 0) }, { "Wood", 0, vec(2, 0, 0) }, { "Wood", 0, vec(0/0, 0, 0) } } do
	assert(not Rules.ValidStyle(style[1], style[2], style[3], Config.Materials))
end
assert(Rules.CanVote("Voting", 1, 2, 3, 3, 1, 2, 2, true, 5))
assert(not Rules.CanVote("Voting", 2, 2, 3, 3, 1, 2, 2, true, 5), "Deadline is exclusive")
assert(not Rules.CanVote("Voting", 1, 2, 3, 3, 2, 2, 2, true, 5), "No self votes")
assert(not Rules.CanVote("Voting", 1, 2, 2, 3, 1, 2, 2, true, 5), "No stale rounds")
assert(not Rules.CanVote("Voting", 1, 2, 3, 3, 1, 2, 9, true, 5), "No other plot votes")
assert(not Rules.CanVote("Voting", 1, 2, 3, 3, 1, 2, 2, false, 5), "No spectators")
for _, rating in { 0, 6, 1.5, 0/0 } do assert(not Rules.CanVote("Voting", 1, 2, 3, 3, 1, 2, 2, true, rating)) end
local Voting = loadVoting()
local entries = {
	{ Eligible = true, BlockCount = 1, Votes = { [1] = 4, [2] = 4 } },
	{ Eligible = true, BlockCount = 2, Votes = { [1] = 5 } },
	{ Eligible = true, BlockCount = 0, Votes = { [1] = 5 } },
	{ Eligible = false, BlockCount = 2, Votes = { [1] = 5 } },
}
assert(Rules.Winner(entries, function() return 1 end) == entries[2], "Use averages and ignore empty/departed plots")
Voting.Set(entries[2].Votes, 1, 2)
assert(Rules.Winner(entries, function() return 1 end) == entries[1], "Vote changes replace the original rating")
Voting.RemoveVoter(entries, 2)
assert(entries[1].Votes[2] == nil)
assert(Rules.Winner({}, function() error("No random call for no candidates") end) == nil)
local tied = { { Eligible = true, BlockCount = 1, Votes = {} }, { Eligible = true, BlockCount = 1, Votes = {} } }
assert(Rules.Winner(tied, function(count) assert(count == 2); return 2 end) == tied[2], "A tie has one selected winner")

local limiter = loadRateLimiter().create(10, 2)
assert(limiter.Allow("player", 0) and limiter.Allow("player", 0) and not limiter.Allow("player", 0))
assert(limiter.Allow("other", 0) and limiter.Allow("player", 0.1))
limiter.Remove("player")
assert(limiter.Allow("player", 0.1))

local function signal()
	local listeners = {}
	return {
		Connect = function(_, callback)
			local pair = { Active = true, Callback = callback }
			table.insert(listeners, pair)
			return { Disconnect = function() pair.Active = false end }
		end,
		Fire = function(_, ...)
			for _, pair in table.clone(listeners) do if pair.Active then pair.Callback(...) end end
		end,
	}
end
local function node(name)
	local result = { Name = name, Attributes = {} }
	function result:SetAttribute(key, value) self.Attributes[key] = value end
	function result:GetAttribute(key) return self.Attributes[key] end
	function result:FindFirstChild(key) return self[key] end
	function result:WaitForChild(key) return assert(self[key], key) end
	return result
end

-- Exercise real BuildService guards against malformed, stale, and foreign edits.
do
	local allowed = true
	local blocks = {}
	local record = { Columns = 33, Depth = 33, Blocks = blocks }
	local root = { Position = vec(0, 0, 0) }
	local character = node("Character")
	character.HumanoidRootPart = root
	function character:FindFirstChildOfClass() return { Health = 100 } end
	local player = { UserId = 1, Character = character }
	local placed, deleted = 0, 0
	local plots = {
		Get = function() return record end,
		Position = function() return { Position = vec(0, 0, 0) } end,
		Place = function(_, cell, material, transparency)
			assert(cell.X == 1 and material == "Wood" and transparency == 0.5)
			placed += 1; return true, "Placed"
		end,
		Delete = function() deleted += 1; return true, "Deleted" end,
	}
	local replicated = { Shared = { BuildBattle = { Config = Config, Rules = Rules } } }
	setfenv(loadBuildService, environment({
		game = { GetService = function(_, service) return if service == "ReplicatedStorage" then replicated else {} end },
		require = function(value) return value end, typeof = kind,
		script = { Parent = { PlotService = plots, RoundService = { CanEdit = function(_, session) return allowed and session == 9 end }, Parent = { Network = {} } }, RateLimiter = loadRateLimiter() },
	}))
	local service = loadBuildService()
	local request = { Action = "Place", SessionId = 9, Cell = vec(1, 0, 0), Material = "Wood", Transparency = 0.5, Tint = vec(1, 0, 0) }
	assert(service.Handle(player, request) and placed == 1)
	request.SessionId = 8; assert(not service.Handle(player, request)); request.SessionId = 9
	allowed = false; assert(not service.Handle(player, request)); allowed = true
	request.Cell = vec(100, 0, 0); assert(not service.Handle(player, request)); request.Cell = vec(1, 0, 0)
	request.Material = "Air"; assert(not service.Handle(player, request)); request.Material = "Wood"
	root.Position = vec(1000, 0, 0); assert(not service.Handle(player, request)); root.Position = vec(0, 0, 0)
	request.Action = "Delete"
	local target = { Kind = "Instance", Position = vec(0, 0, 0), Parent = {} }
	function target:IsA(class) return class == "BasePart" end
	request.Target = target
	assert(not service.Handle(player, request), "Foreign blocks cannot be deleted")
	target.Parent = blocks
	assert(service.Handle(player, request) and deleted == 1)
	assert(placed == 1, "Rejected requests did not mutate the plot")
end

-- Exercise real saved-value awards and leaderstats synchronization.
do
	local players = { PlayerAdded = signal(), PlayerRemoving = signal(), List = {} }
	function players:GetPlayers() return self.List end
	local player = node("Player")
	player.UserId, player.Parent = 1, players
	local amount, listeners = 7, {}
	local saved = setmetatable({ Changed = function(callback)
		table.insert(listeners, callback)
		return function() table.clear(listeners) end
	end }, { __call = function(_, change)
		if change then amount = change(amount); for _, callback in listeners do callback(amount) end end
		return amount
	end })
	local created = {}
	local replicated = { Shared = { Data = { server = { Service = { waitForData = function() return { Statistics = { Wins = saved } } end } } } } }
	players.List = { player }
	setfenv(loadWinsService, environment({
		game = { GetService = function(_, service) return if service == "Players" then players else replicated end },
		require = function(value) return value end,
		Instance = { new = function(class) local object = node(class); table.insert(created, object); return object end },
		task = { spawn = function(callback) callback() end },
	}))
	local wins = loadWinsService()
	wins.Start(); wins.Start()
	assert(wins.IsReady(player) and created[2].Name == "Wins" and created[2].Value == 7)
	assert(wins.Award(player, 1) and amount == 8 and created[2].Value == 8)
	assert(not wins.Award(player, 1) and not wins.Award(player, 0) and amount == 8)
	assert(wins.Award(player, 2) and amount == 9)
	players.PlayerRemoving:Fire(player)
	assert(not wins.Award(player, 3) and amount == 9)
end

-- Drive the actual round coroutine with a fake clock; never run Studio gameplay.
do
	local now = 0
	local players = { PlayerAdded = signal(), PlayerRemoving = signal(), List = {} }
	function players:GetPlayers() return table.clone(self.List) end
	local function makePlayer(id)
		local player = node("Player" .. id)
		player.UserId, player.DisplayName, player.Parent = id, "Builder" .. id, players
		player.CharacterAdded = signal()
		player.Character = node("Character")
		player.Character.HumanoidRootPart = { Position = vec(0, 0, 0) }
		return player
	end
	local first, second, spectator = makePlayer(1), makePlayer(2), makePlayer(3)
	players.List = { first }
	local state = node("BuildBattleState")
	local replicated = node("ReplicatedStorage")
	replicated.BuildBattleState = state
	replicated.Shared = { BuildBattle = { Config = Config, Themes = loadThemes(), Rules = Rules } }
	local prompt = { Triggered = signal(), MaxActivationDistance = 12, Parent = { Position = vec(0, 0, 0), IsA = function() return false end } }
	local soloPart = { FindFirstChildWhichIsA = function() return prompt end }
	local lobby = node("Lobby"); lobby.Solopart = soloPart
	local world = { Lobby = lobby, GetServerTimeNow = function() return now end }
	local records, nextSession, teleports, cleared = {}, 0, {}, 0
	local plots = { Init = function() end }
	function plots.Get(id) return records[id] end
	function plots.Destroy(id)
		local record = records[id]
		if record then record.Player:SetAttribute("BuildMode", ""); record.Player:SetAttribute("BuildSessionId", 0) end
		records[id] = nil
	end
	function plots.Clear()
		local ids = {}; for id in records do table.insert(ids, id) end
		for _, id in ids do plots.Destroy(id) end
		cleared += 1
	end
	function plots.Create(player, _, mode)
		nextSession += 1
		local record = { Player = player, Mode = mode, SessionId = nextSession, BlockCount = 1 }
		records[player.UserId] = record
		player:SetAttribute("BuildMode", mode); player:SetAttribute("BuildSessionId", nextSession)
		return record
	end
	function plots.Teleport(player, record, viewing) table.insert(teleports, { Player = player, Record = record, Viewing = viewing }) end
	local awards = {}
	local wins = { Start = function() end, IsReady = function(player) return player.Parent == players end,
		Award = function(player, round) table.insert(awards, { player, round }); return true end }
	local thread
	local warnings = {}
	setfenv(loadRoundService, environment({
		game = { GetService = function(_, service) return ({ Players = players, ReplicatedStorage = replicated, Workspace = world })[service] end },
		require = function(value) return value end,
		script = { Parent = { PlotService = plots, WinsService = wins }, Voting = Voting },
		Random = { new = function() return { NextInteger = function(_, minimum) return minimum end } end },
		task = {
			spawn = function(callback)
				assert(not thread, "Only the round loop spawns a task in this scenario")
				thread = coroutine.create(callback)
				local ok, failure = coroutine.resume(thread); assert(ok, failure)
			end,
			wait = function(duration) coroutine.yield(duration) end,
		},
		warn = function(message) table.insert(warnings, message) end,
	}))
	local rounds = loadRoundService()
	rounds.Init(); rounds.Start(); rounds.Start()
	assert(state:GetAttribute("Phase") == "Lobby" and prompt.Enabled)
	prompt.Triggered:Fire(first)
	local sandboxSession = records[1].SessionId
	assert(first:GetAttribute("BuildMode") == "Sandbox" and rounds.CanEdit(first, sandboxSession))
	assert(#awards == 0, "Sandbox never awards wins")
	assert(not rounds.LeaveSandbox(first, sandboxSession + 1) and records[1], "Stale sessions cannot exit a sandbox")
	assert(not rounds.LeaveSandbox(second, sandboxSession) and records[1], "Other players cannot exit this sandbox")
	assert(rounds.LeaveSandbox(first, sandboxSession))
	assert(records[1] == nil and first:GetAttribute("BuildMode") == "" and first:GetAttribute("BuildSessionId") == 0)
	assert(teleports[#teleports].Player == first and teleports[#teleports].Record == nil, "Back sends the builder to the lobby")
	assert(not rounds.LeaveSandbox(first, sandboxSession), "Duplicate exits are harmless")
	prompt.Triggered:Fire(first)
	assert(records[1] and records[1].SessionId ~= sandboxSession, "The prompt can start a fresh sandbox after leaving")
	assert(not rounds.LeaveSandbox(first, sandboxSession), "An old back request cannot close the new sandbox")
	sandboxSession = records[1].SessionId
	players.List = { first, second }; players.PlayerAdded:Fire(second)
	local function step()
		now += 0.2
		local ok, failure = coroutine.resume(thread)
		assert(ok, failure)
		assert(#warnings == 0, warnings[1])
	end
	step()
	assert(first:GetAttribute("BuildMode") == "" and not rounds.CanEdit(first, sandboxSession))
	assert(not prompt.Enabled and state:GetAttribute("EndsAt") > 0, "A second player closes sandbox and starts lobby countdown")
	for _ = 1, 100 do if state:GetAttribute("Phase") == "Build" then break end; step() end
	assert(state:GetAttribute("Phase") == "Build" and records[1] and records[2])
	local firstRoundSession = records[1].SessionId
	assert(not rounds.LeaveSandbox(first, firstRoundSession) and records[1], "Back requests cannot remove a normal round plot")
	assert(rounds.CanEdit(first, firstRoundSession) and not rounds.CanEdit(first, sandboxSession))
	assert(state:GetAttribute("Theme") ~= nil and state:GetAttribute("Theme") ~= "")
	players.List = { first, second, spectator }; players.PlayerAdded:Fire(spectator)
	assert(records[3] == nil, "Late joiners wait for the next round")
	local visited, lastOwner = {}, 0
	for _ = 1, 1300 do
		step()
		local phase = state:GetAttribute("Phase")
		if phase == "Voting" then
			assert(not rounds.CanEdit(first, firstRoundSession), "Build requests freeze when voting begins")
			local owner = state:GetAttribute("PlotOwnerUserId")
			if owner ~= lastOwner then
				visited[owner], lastOwner = true, owner
				local voter = if owner == 1 then second else first
				local rating = if owner == 1 then 3 else 5
				local request = { RoundId = 1, OwnerUserId = owner, Rating = rating }
				assert(rounds.Rate(voter, request))
				assert(not rounds.Rate(if owner == 1 then first else second, request), "Owners cannot vote for themselves")
				assert(not rounds.Rate(spectator, request), "Late joiners cannot vote")
				request.RoundId = 0; assert(not rounds.Rate(voter, request)); request.RoundId = 1
			end
		elseif phase == "Results" then break end
	end
	assert(visited[1] and visited[2], "The tour visits every participant plot")
	assert(state:GetAttribute("Phase") == "Results" and #awards == 1)
	assert(awards[1][1] == second and awards[1][2] == 1 and state:GetAttribute("WinnerUserId") == 2)
	for _ = 1, 160 do if state:GetAttribute("RoundId") == 2 and state:GetAttribute("Phase") == "Build" then break end; step() end
	assert(state:GetAttribute("RoundId") == 2 and records[3], "The loop repeats and includes waiting players")
	assert(records[1].SessionId ~= firstRoundSession and cleared >= 2 and #awards == 1)
	players.PlayerRemoving:Fire(first)
	assert(records[1] == nil and not rounds.CanEdit(first, firstRoundSession), "Leaving destroys the player's plot")
end

print("Build Battle: grid/hologram math, edit validation, vote rules, rate limits, saved wins, sandbox handoff, full round tour and repeat passed")
