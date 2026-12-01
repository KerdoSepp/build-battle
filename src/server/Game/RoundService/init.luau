local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.BuildBattle.Config)
local Themes = require(ReplicatedStorage.Shared.BuildBattle.Themes)
local Rules = require(ReplicatedStorage.Shared.BuildBattle.Rules)
local PlotService = require(script.Parent.PlotService)
local WinsService = require(script.Parent.WinsService)
local Voting = require(script.Voting)

local RoundService = {}
local random = Random.new()
local state
local soloPrompt
local phase = "Lobby"
local deadline = 0
local roundId = 0
local entries = {}
local currentOwner = 0
local canSandbox = false
local started = false
local lastTheme

local function readyPlayers()
	local list = {}
	for _, player in Players:GetPlayers() do
		if WinsService.IsReady(player) then table.insert(list, player) end
	end
	table.sort(list, function(a, b) return a.UserId < b.UserId end)
	return list
end

local function activeEntries()
	local list = {}
	for _, entry in entries do
		if entry.Player.Parent == Players and entry.Eligible then table.insert(list, entry) end
	end
	return list
end

local function publish(nextPhase, duration, message)
	phase = nextPhase
	deadline = if duration > 0 then Workspace:GetServerTimeNow() + duration else 0
	state:SetAttribute("EndsAt", deadline)
	state:SetAttribute("Message", message or "")
	state:SetAttribute("RoundId", roundId)
	state:SetAttribute("Phase", phase)
end

function RoundService.SendPlayer(player, spread)
	local record
	local viewing = phase == "Voting" or phase == "Results"
	if viewing then record = PlotService.Get(currentOwner)
	elseif phase == "Build" or player:GetAttribute("BuildMode") == "Sandbox" then record = PlotService.Get(player.UserId) end
	PlotService.Teleport(player, record, viewing, spread)
end

local function teleportAll()
	for index, player in Players:GetPlayers() do RoundService.SendPlayer(player, index - 1) end
end

local function cancelSandboxes()
	for _, player in Players:GetPlayers() do
		local record = PlotService.Get(player.UserId)
		if record and record.Mode == "Sandbox" then
			PlotService.Teleport(player, nil, false, 0)
			PlotService.Destroy(player.UserId)
		end
	end
end

function RoundService.CanEdit(player, sessionId)
	local record = PlotService.Get(player.UserId)
	if not record or record.SessionId ~= sessionId then return false end
	if record.Mode == "Sandbox" then
		return phase == "Lobby" and canSandbox and #Players:GetPlayers() == 1
	end
	return phase == "Build" and Workspace:GetServerTimeNow() < deadline and entries[player.UserId] ~= nil
end

function RoundService.LeaveSandbox(player, sessionId)
	local record = PlotService.Get(player.UserId)
	if player.Parent ~= Players or phase ~= "Lobby" or not record or record.Player ~= player
		or record.Mode ~= "Sandbox" or record.SessionId ~= sessionId then return false end
	-- Clear the session even if the character is respawning; its next spawn goes to the lobby.
	PlotService.Teleport(player, nil, false, 0)
	PlotService.Destroy(player.UserId)
	return true
end

function RoundService.Rate(player, request)
	local entry = entries[request.OwnerUserId]
	local voter = entries[player.UserId]
	if not entry or not entry.Eligible or entry.Player.Parent ~= Players then return false, "This plot is no longer in the round." end
	local valid = Rules.CanVote(phase, Workspace:GetServerTimeNow(), deadline, request.RoundId, roundId,
		player.UserId, request.OwnerUserId, currentOwner,
		voter ~= nil and voter.Eligible and voter.Player == player, request.Rating)
	if not valid then return false, "Rate another player's plot while its voting timer is running." end
	Voting.Set(entry.Votes, player.UserId, request.Rating)
	return true, `Rating saved: {request.Rating} / 5`
end

local function enterSandbox(player)
	if not canSandbox or phase ~= "Lobby" or #Players:GetPlayers() ~= 1 or not WinsService.IsReady(player) then return end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local parent = soloPrompt.Parent
	local position = if parent:IsA("Attachment") then parent.WorldPosition else parent.Position
	if not root or (root.Position - position).Magnitude > soloPrompt.MaxActivationDistance + 3 then return end
	if PlotService.Get(player.UserId) then return end
	local record = PlotService.Create(player, 1, "Sandbox")
	PlotService.Teleport(player, record, false, 0)
end

local function waitPhase(duration, stop)
	local untilTime = Workspace:GetServerTimeNow() + duration
	while Workspace:GetServerTimeNow() < untilTime do
		if stop and stop() then return false end
		task.wait(0.2)
	end
	return true
end

local function lobby()
	currentOwner = 0
	state:SetAttribute("PlotOwnerUserId", 0)
	state:SetAttribute("WinnerUserId", 0)
	state:SetAttribute("WinnerName", "")
	state:SetAttribute("Theme", "")
	publish("Lobby", 0, "Waiting for another builder. Try the solo sandbox!")
	teleportAll()
	PlotService.Clear()
	table.clear(entries)
	while true do
		canSandbox = #Players:GetPlayers() == 1
		soloPrompt.Enabled = canSandbox
		if #readyPlayers() >= Config.MinPlayers then
			canSandbox = false
			soloPrompt.Enabled = false
			cancelSandboxes()
			teleportAll()
			publish("Lobby", Config.LobbyDuration, "Get ready to build!")
			if waitPhase(Config.LobbyDuration, function() return #readyPlayers() < Config.MinPlayers end) then break end
			publish("Lobby", 0, "Waiting for another builder. Try the solo sandbox!")
		end
		-- Someone joining ends sandbox immediately, including while their profile loads.
		if #Players:GetPlayers() > 1 then cancelSandboxes() end
		task.wait(0.2)
	end
end

local function build()
	roundId += 1
	local choices = {}
	for _, theme in Themes do if theme ~= lastTheme then table.insert(choices, theme) end end
	if #choices == 0 then choices = Themes end
	lastTheme = choices[random:NextInteger(1, #choices)]
	state:SetAttribute("Theme", lastTheme)
	for index, player in readyPlayers() do
		local record = PlotService.Create(player, index, "Round")
		entries[player.UserId] = { Player = player, Record = record, Votes = {}, Eligible = true, BlockCount = 0 }
	end
	publish("Build", Config.BuildDuration, "Bring the theme to life!")
	teleportAll()
	waitPhase(Config.BuildDuration, function() return #activeEntries() == 0 end)
end

local function vote()
	local tour = activeEntries()
	-- Shuffle so the same person is not always first.
	for index = #tour, 2, -1 do
		local swap = random:NextInteger(1, index)
		tour[index], tour[swap] = tour[swap], tour[index]
	end
	state:SetAttribute("PlotCount", #tour)
	for index, entry in tour do
		if entry.Eligible and entry.Player.Parent == Players then
			currentOwner = entry.Player.UserId
			entry.BlockCount = entry.Record.BlockCount
			state:SetAttribute("PlotOwnerUserId", currentOwner)
			state:SetAttribute("PlotOwnerName", entry.Player.DisplayName)
			state:SetAttribute("PlotIndex", index)
			publish("Voting", Config.VoteDuration, "Look around and rate this build.")
			teleportAll()
			waitPhase(Config.VoteDuration, function() return not entry.Eligible or #activeEntries() == 0 end)
		end
	end
end

local function results()
	local winner, score = Rules.Winner(entries, function(count) return random:NextInteger(1, count) end)
	local message = "No completed builds this round. Let's try again!"
	currentOwner = 0
	if winner and WinsService.Award(winner.Player, roundId) then
		currentOwner = winner.Player.UserId
		state:SetAttribute("WinnerUserId", currentOwner)
		state:SetAttribute("WinnerName", winner.Player.DisplayName)
		message = `{winner.Player.DisplayName} wins! +1 Win · Rating {string.format("%.1f", score)} / 5`
	end
	publish("Results", Config.ResultsDuration, message)
	teleportAll()
	waitPhase(Config.ResultsDuration, function() return #Players:GetPlayers() == 0 end)
end

local function bindPlayer(player)
	player.CharacterAdded:Connect(function(character)
		task.spawn(function()
			local root = character:WaitForChild("HumanoidRootPart", 10)
			if root and player.Parent == Players and player.Character == character then RoundService.SendPlayer(player, 0) end
		end)
	end)
	if player.Character then RoundService.SendPlayer(player, 0) end
end

function RoundService.Init()
	if state then return end
	PlotService.Init()
	state = ReplicatedStorage:FindFirstChild("BuildBattleState") or Instance.new("Folder")
	state.Name = "BuildBattleState"
	state.Parent = ReplicatedStorage
	local soloPart = Workspace.Lobby:FindFirstChild("SoloPart") or Workspace.Lobby:FindFirstChild("Solopart")
	assert(soloPart, "Workspace.Lobby needs a SoloPart with a ProximityPrompt")
	soloPrompt = soloPart:FindFirstChildWhichIsA("ProximityPrompt", true)
	assert(soloPrompt, "Lobby.SoloPart needs a ProximityPrompt")
	soloPrompt.Enabled = false
	soloPrompt.Triggered:Connect(enterSandbox)
	publish("Lobby", 0, "Waiting for builders…")
end

function RoundService.Start()
	if started then return end
	started = true
	WinsService.Start()
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player)
		local entry = entries[player.UserId]
		if entry then entry.Eligible = false end
		Voting.RemoveVoter(entries, player.UserId)
		PlotService.Destroy(player.UserId)
	end)
	for _, player in Players:GetPlayers() do bindPlayer(player) end
	task.spawn(function()
		while true do
			local ok, message = xpcall(function() lobby(); build(); vote(); results() end, debug.traceback)
			if not ok then
				warn(`[BUILD BATTLE]: {message}`)
				canSandbox = false
				currentOwner = 0
				publish("Lobby", 0, "Round restarting…")
				teleportAll()
				PlotService.Clear()
				task.wait(3)
			end
		end
	end)
end

return RoundService
