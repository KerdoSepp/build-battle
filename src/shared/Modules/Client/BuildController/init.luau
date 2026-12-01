local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local Settings = require(script.Settings)
local Preview = require(script.Preview)
local HoldPlacement = require(script.HoldPlacement)
local PlacementInput = require(script.PlacementInput)
local Config = require(ReplicatedStorage.Shared.BuildBattle.Config)
local Rules = require(ReplicatedStorage.Shared.BuildBattle.Rules)
local Network = require(ReplicatedStorage.Shared.Network.Client)
local ActionResults = require(script.Parent.Helpers.ActionResults)
local SoundFeedback = require(script.Parent.Helpers.SoundFeedback)

local BuildController = {}
local player = Players.LocalPlayer
local state
local preview
local started = false
local requestId = 0
local pending = {}
local pendingCells = {}
local hold = HoldPlacement.new(Config.AutoPlaceDelay, Config.AutoPlaceInterval)
local lastAction = -math.huge

function BuildController.GetPlot()
	local gameFolder = Workspace:FindFirstChild("Game")
	local plots = gameFolder and gameFolder:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild(tostring(player.UserId))
	return if plot and plot:GetAttribute("SessionId") == player:GetAttribute("BuildSessionId") then plot else nil
end

function BuildController.IsEnabled()
	if not state then return false end
	local mode, phase = player:GetAttribute("BuildMode"), state:GetAttribute("Phase")
	if mode == "Sandbox" then return phase == "Lobby" end
	return mode == "Round" and phase == "Build" and Workspace:GetServerTimeNow() < (state:GetAttribute("EndsAt") or 0)
end

function BuildController.Act(screenPoint, stroke)
	if not preview or not BuildController.IsEnabled() or UserInputService:GetFocusedTextBox() then return end
	local style = Settings.Get()
	-- Recast at click time, after the camera/input moved since the last frame.
	preview.SetPlot(BuildController.GetPlot())
	preview.Update(style, true, screenPoint, if stroke then stroke.Plane else nil)
	if not preview.Valid then
		if not stroke then
			Settings.SetMessage("Aim at a free space on your plot, or one of your blocks.")
			SoundFeedback.Play("Error")
		end
		return
	end
	if style.Tool == "Pick" then
		local target = preview.Target
		if target then
			Settings.SetStyle(target.Material.Name, target.Transparency, target.Color)
			Settings.SetTool("Place")
			Settings.SetMessage("Block style copied. Click to build with it.")
			SoundFeedback.Play("Pick")
		end
		return
	end
	local now = os.clock()
	if now - lastAction < 0.12 then return end
	local sessionId = player:GetAttribute("BuildSessionId") or 0
	local key = if style.Tool == "Place" then Rules.Key(preview.Cell) else nil
	local cellKey = if key then `{sessionId}:{key}` else nil
	if cellKey and pendingCells[cellKey] then return end
	if stroke and (style.Tool ~= "Place" or not hold.Mark(key, now)) then return end
	lastAction = now
	requestId = (requestId + 1) % 4294967296
	pending[requestId] = { Time = now, SessionId = sessionId, CellKey = cellKey, Action = style.Tool }
	if cellKey then pendingCells[cellKey] = requestId end
	Network.BuildRequest.Fire({
		RequestId = requestId, SessionId = sessionId,
		Action = style.Tool, Target = preview.Target, Cell = preview.Cell,
		Material = style.Material, Transparency = style.Transparency,
		Tint = Vector3.new(style.Color.R, style.Color.G, style.Color.B),
	})
	Network.StepReplication()
	return true, key, preview.Surface
end

local function beginHold(input, button)
	if hold.Get() or PlacementInput.Blocked(player, input, button) then return end
	local tool = Settings.Get().Tool
	local sent, key, surface = BuildController.Act()
	if tool ~= "Place" or not sent or not surface then return end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return end
	hold.Begin(input, player:GetAttribute("BuildSessionId"), character, surface, key, Settings.Get(), os.clock(), button)
end

function BuildController.BindUseButton(button)
	-- Holding a world touch could be a camera drag. Only the explicit Use button
	-- arms touch auto-place; ordinary world taps stay single placements.
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then beginHold(input, button) end
	end)
	button.Activated:Connect(function(input)
		if input and input.UserInputType == Enum.UserInputType.Touch then return end
		BuildController.Act()
	end)
end

local function startController()
	state = ReplicatedStorage:WaitForChild("BuildBattleState")
	preview = Preview.new()
	ActionResults.Received:Connect(function(result)
		local request = pending[result.RequestId]
		if result.Kind ~= "Build" or not request then return end
		pending[result.RequestId] = nil
		if request.CellKey and pendingCells[request.CellKey] == result.RequestId then pendingCells[request.CellKey] = nil end
		if not result.Success and hold.Get() and hold.Get().SessionId == request.SessionId then hold.Stop() end
		if request.SessionId == player:GetAttribute("BuildSessionId") and BuildController.IsEnabled() then
			Settings.SetMessage(result.Message)
			SoundFeedback.Play(if result.Success then request.Action else "Error")
		end
	end)
	RunService:BindToRenderStep("BuildBattlePlacementPreview", Enum.RenderPriority.Camera.Value + 1, function()
		local stroke = hold.Get()
		if stroke then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not BuildController.IsEnabled() or stroke.SessionId ~= player:GetAttribute("BuildSessionId")
				or character ~= stroke.Character or not humanoid or humanoid.Health <= 0
				or not hold.MatchesStyle(Settings.Get()) or not PlacementInput.StillDown(stroke.Input)
				or PlacementInput.Blocked(player, stroke.Input, stroke.Button) then hold.Stop(); stroke = nil end
		end
		preview.SetPlot(BuildController.GetPlot())
		preview.Update(Settings.Get(), BuildController.IsEnabled(), nil, if stroke then stroke.Plane else nil)
		for id, request in pending do
			if os.clock() - request.Time > 5 then
				pending[id] = nil
				if request.CellKey and pendingCells[request.CellKey] == id then pendingCells[request.CellKey] = nil end
				hold.Stop()
				if BuildController.IsEnabled() then Settings.SetMessage("No response yet. Try again.") end
			end
		end
		if hold.Ready(os.clock()) then
			-- Do not queue a stream of placements during latency or replay missed ticks.
			for _, request in pending do
				if request.Action == "Place" and request.SessionId == stroke.SessionId then return end
			end
			BuildController.Act(nil, stroke)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			local stroke = hold.Get()
			if not stroke or not stroke.Button or not PlacementInput.SameInput(stroke.Input, input) then hold.Stop() end
			return
		end
		if UserInputService:GetFocusedTextBox() or not BuildController.IsEnabled() then hold.Stop(); return end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then hold.Stop(); return end
		local tool = ({ [Enum.KeyCode.One] = "Place", [Enum.KeyCode.Two] = "Delete", [Enum.KeyCode.Three] = "Pick" })[input.KeyCode]
		if tool then hold.Stop(); Settings.SetTool(tool); SoundFeedback.Play("Click")
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			beginHold(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local stroke = hold.Get()
		if stroke and PlacementInput.SameInput(stroke.Input, input) then hold.Stop() end
	end)
	UserInputService.WindowFocusReleased:Connect(hold.Stop)
	UserInputService.TextBoxFocused:Connect(hold.Stop)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(hold.Stop)
	GuiService.MenuOpened:Connect(hold.Stop)
	player.CharacterRemoving:Connect(hold.Stop)
	player:GetAttributeChangedSignal("BuildSessionId"):Connect(hold.Stop)
	player:GetAttributeChangedSignal("BuildMode"):Connect(hold.Stop)
	state:GetAttributeChangedSignal("Phase"):Connect(hold.Stop)
	Settings.Changed:Connect(function() if hold.Get() and not hold.MatchesStyle(Settings.Get()) then hold.Stop() end end)
	UserInputService.TouchTapInWorld:Connect(function(position, processed)
		if processed or hold.Get() or not BuildController.IsEnabled() then return end
		BuildController.Act(position)
	end)
end

function BuildController.Start()
	if started then return end
	started = true
	-- Replication/streaming waits must not hold up the other client features.
	task.spawn(startController)
end

return BuildController
