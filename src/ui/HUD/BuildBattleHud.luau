local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.BuildBattle.Config)
local Data = require(ReplicatedStorage.Shared.Data).client
local BuildController = require(ReplicatedStorage.Shared.Modules.Client.BuildController)
local Aim = require(ReplicatedStorage.Shared.Modules.Client.BuildController.Aim)
local Settings = require(ReplicatedStorage.Shared.Modules.Client.BuildController.Settings)
local ActionResults = require(ReplicatedStorage.Shared.Modules.Client.Helpers.ActionResults)
local SoundFeedback = require(ReplicatedStorage.Shared.Modules.Client.Helpers.SoundFeedback)
local Network = require(ReplicatedStorage.Shared.Network.Client)
local HudSkin = require(script.Parent.Parent.Helpers.HudSkin)
local HudLayout = require(script.Parent.Parent.Helpers.HudLayout)

local BuildBattleHud = {}
local player = Players.LocalPlayer
local phaseColors = {
	Lobby = Color3.fromRGB(65, 177, 229), Build = Color3.fromRGB(114, 208, 63),
	Voting = Color3.fromRGB(173, 86, 220), Results = Color3.fromRGB(255, 192, 65),
}
local gui, state, builder, top, voting
local initialized = false
local voteContext = ""
local selectedRating = 0
local voteId = 0
local pendingVotes = {}
local durations = { Lobby = Config.LobbyDuration, Build = Config.BuildDuration, Voting = Config.VoteDuration, Results = Config.ResultsDuration }

local function displaySettings()
	if not builder then return end
	local style = Settings.Get()
	for _, tool in { "Place", "Delete", "Pick" } do
		local button = builder.Tools[tool]
		HudSkin.SetSelected(button, style.Tool == tool)
	end
	local materialName = style.Material:gsub("(%l)(%u)", "%1 %2")
	HudSkin.SetText(builder.Properties.Material, "MATERIAL: " .. materialName:upper() .. "  ›")
	builder.Properties.Alpha.Value.Text = `{math.floor(style.Transparency * 100 + 0.5)}%`
	if not builder.Properties.Hex:IsFocused() then builder.Properties.Hex.Text = "#" .. style.Color:ToHex():upper() end
	builder.Preview.BackgroundColor3 = style.Color
	builder.Message.Text = style.Message
	for _, swatch in builder.Palette:GetChildren() do
		if swatch:IsA("GuiButton") then
			local stroke = swatch:FindFirstChildOfClass("UIStroke")
			local selected = swatch.Name:upper() == style.Color:ToHex():upper()
			if stroke then
				stroke.Thickness = if selected then 3 else 1
				stroke.Color = if selected then Color3.new(1, 1, 1) else Color3.fromRGB(18, 24, 30)
			end
			if swatch:FindFirstChild("Check") then swatch.Check.Visible = selected end
		end
	end
end

local function canVote()
	return state:GetAttribute("Phase") == "Voting"
		and Workspace:GetServerTimeNow() < (state:GetAttribute("EndsAt") or 0)
		and player:GetAttribute("BuildMode") == "Round"
		and state:GetAttribute("PlotOwnerUserId") ~= player.UserId
end

local function displayVotes()
	local allowed = canVote()
	for rating = 1, 5 do
		local button = voting.Ratings[tostring(rating)]
		button.Active = allowed
		button.AutoButtonColor = allowed
		button.Selectable = allowed
		HudSkin.SetSelected(button, selectedRating == rating, allowed)
	end
end

local function update()
	if not gui then return end
	local phase = state:GetAttribute("Phase") or "Lobby"
	local sandbox = player:GetAttribute("BuildMode") == "Sandbox" and phase == "Lobby"
	local deadline = state:GetAttribute("EndsAt") or 0
	local remaining = math.max(0, math.ceil(deadline - Workspace:GetServerTimeNow()))
	top.Phase.Text = if sandbox then "SANDBOX" else string.upper(phase)
	top.Header.BackgroundColor3 = phaseColors[phase] or phaseColors.Lobby
	top.Timer.Text = if deadline == 0 then (if sandbox then "∞" else "WAIT") else string.format("%02d:%02d", math.floor(remaining / 60), remaining % 60)
	local theme = state:GetAttribute("Theme") or ""
	if sandbox then top.Detail.Text = "Free build · a new player starts the next round"
	elseif phase == "Build" then top.Detail.Text = "THEME  /  " .. theme
	elseif phase == "Voting" then
		top.Detail.Text = `{state:GetAttribute("PlotOwnerName") or "Builder"}'s plot · {state:GetAttribute("PlotIndex") or 1}/{state:GetAttribute("PlotCount") or 1} · {theme}`
	else top.Detail.Text = state:GetAttribute("Message") or "Waiting for builders…" end
	top.Progress.Fill.Size = UDim2.fromScale(if deadline > 0 then math.clamp((deadline - Workspace:GetServerTimeNow()) / (durations[phase] or 1), 0, 1) else 0, 1)
	builder.Visible = BuildController.IsEnabled()
	local plot = BuildController.GetPlot()
	builder.Count.Text = `{if plot then plot:GetAttribute("BlockCount") or 0 else 0} / {Config.MaxBlocks} blocks`
	voting.Visible = phase == "Voting"
	local context = `{state:GetAttribute("RoundId")}:{state:GetAttribute("PlotOwnerUserId")}`
	if context ~= voteContext then
		voteContext, selectedRating = context, 0
		voting.Message.Text = "Choose 1–5 stars. You can change your rating."
	end
	if phase == "Voting" then
		if state:GetAttribute("PlotOwnerUserId") == player.UserId then voting.Message.Text = "This is your build. Let the other builders rate it!"
		elseif player:GetAttribute("BuildMode") ~= "Round" then voting.Message.Text = "Enjoy the tour! You'll join the next round."
		elseif remaining == 0 then voting.Message.Text = "Voting closed." end
	end
	for id, request in pendingVotes do
		if os.clock() - request.Time > 5 then
			pendingVotes[id] = nil
			if request.Context == voteContext and canVote() then voting.Message.Text = "No response yet. Please rate again." end
		end
	end
	displayVotes()
	gui.Aim.Visible = builder.Visible and Aim.UsesReticle()
	if gui.Aim.Visible and Workspace.CurrentCamera then gui.Aim.Position = Aim.ReticlePosition(Workspace.CurrentCamera) end
	gui.Stats.Value.Text = tostring(Data.Statistics.Wins())
end

local function changeAlpha(delta)
	local style = Settings.Get()
	Settings.SetStyle(style.Material, math.clamp(math.round(style.Transparency * 100 + delta) / 100, 0, 1), style.Color)
end

local function bindHud()
	local playerGui = player:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("BuildBattleGui")
	state = ReplicatedStorage:WaitForChild("BuildBattleState")
	builder, top, voting = gui:WaitForChild("Builder"), gui:WaitForChild("Top"), gui:WaitForChild("Voting")
	HudLayout.Bind(gui)
	HudSkin.BindButtons(gui)
	for _, tool in { "Place", "Delete", "Pick" } do
		builder.Tools[tool].Activated:Connect(function() Settings.SetTool(tool) end)
	end
	BuildController.BindUseButton(builder.Tools.Apply)
	builder.Properties.Material.Activated:Connect(function()
		local style = Settings.Get()
		local index = table.find(Config.Materials, style.Material) or 1
		Settings.SetStyle(Config.Materials[index % #Config.Materials + 1], style.Transparency, style.Color)
	end)
	builder.Properties.Alpha.Less.Activated:Connect(function() changeAlpha(-10) end)
	builder.Properties.Alpha.More.Activated:Connect(function() changeAlpha(10) end)
	builder.Properties.Hex.FocusLost:Connect(function()
		local hex = builder.Properties.Hex.Text:gsub("#", ""):gsub("%s", "")
		local style = Settings.Get()
		if #hex == 6 and hex:match("^%x+$") then
			Settings.SetStyle(style.Material, style.Transparency, Color3.fromHex(hex))
		else
			Settings.SetMessage("Use a 6-digit color, for example #6097F2.")
			SoundFeedback.Play("Error")
			displaySettings()
		end
	end)
	for _, swatch in builder.Palette:GetChildren() do
		if swatch:IsA("GuiButton") then
			swatch.Activated:Connect(function()
				local style = Settings.Get()
				Settings.SetStyle(style.Material, style.Transparency, swatch.BackgroundColor3)
				SoundFeedback.Play("Click")
			end)
		end
	end
	for rating = 1, 5 do
		voting.Ratings[tostring(rating)].Activated:Connect(function()
			if not canVote() then return end
			voteId = (voteId + 1) % 4294967296
			pendingVotes[voteId] = { Rating = rating, Context = voteContext, Time = os.clock() }
			Network.RatePlot.Fire({ RequestId = voteId, RoundId = state:GetAttribute("RoundId"),
				OwnerUserId = state:GetAttribute("PlotOwnerUserId"), Rating = rating })
			Network.StepReplication()
			voting.Message.Text = "Saving your rating…"
		end)
	end
	ActionResults.Received:Connect(function(result)
		local request = pendingVotes[result.RequestId]
		if result.Kind ~= "Vote" or not request then return end
		pendingVotes[result.RequestId] = nil
		if request.Context ~= voteContext or not canVote() then return end
		if result.Success then selectedRating = request.Rating end
		SoundFeedback.Play(if result.Success then "Vote" else "Error")
		voting.Message.Text = result.Message
		displayVotes()
	end)
	Settings.Changed:Connect(displaySettings)
	displaySettings()
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then return end
		elapsed = 0
		update()
	end)
	update()
end

function BuildBattleHud.Init()
	if initialized then return end
	initialized = true
	-- Replication/streaming waits must not hold up the other client features.
	task.spawn(bindHud)
end

return BuildBattleHud
