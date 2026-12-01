local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.BuildBattle.Config)
local Rules = require(ReplicatedStorage.Shared.BuildBattle.Rules)
local Network = require(script.Parent.Parent.Network)
local PlotService = require(script.Parent.PlotService)
local RoundService = require(script.Parent.RoundService)
local RateLimiter = require(script.RateLimiter)

local BuildService = {}
local limiter = RateLimiter.create(Config.RequestRate, Config.RequestBurst)
local initialized = false

function BuildService.Handle(player, request)
	if not RoundService.CanEdit(player, request.SessionId) then return false, "Building is closed for this plot." end
	local record = PlotService.Get(player.UserId)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then return false, "Wait for your character to respawn." end
	if request.Action == "Delete" then
		local target = request.Target
		if typeof(target) ~= "Instance" or not target:IsA("BasePart") or target.Parent ~= record.Blocks then
			return false, "You can only delete your own blocks."
		end
		if (root.Position - target.Position).Magnitude > Config.MaxEditDistance then return false, "Move closer to that block." end
		return PlotService.Delete(record, target)
	end
	if request.Action ~= "Place" or typeof(request.Cell) ~= "Vector3"
		or not Rules.ValidCell(request.Cell, record.Columns, record.Depth, Config.MaxLayers) then
		return false, "Place the block inside your plot's building area."
	end
	if not Rules.ValidStyle(request.Material, request.Transparency, request.Tint, Config.Materials) then
		return false, "Choose a valid block style."
	end
	local destination = PlotService.Position(record, request.Cell)
	if (root.Position - destination.Position).Magnitude > Config.MaxEditDistance then return false, "Move closer to that position." end
	return PlotService.Place(record, request.Cell, request.Material, request.Transparency, request.Tint)
end

function BuildService.Init()
	if initialized then return end
	initialized = true
	Network.BuildRequest.On(function(player, request)
		if not limiter.Allow(player, os.clock()) then return end
		local success, message = BuildService.Handle(player, request)
		Network.ActionResult.Fire(player, { RequestId = request.RequestId, Kind = "Build", Success = success, Message = message })
	end)
	Network.RatePlot.On(function(player, request)
		if not limiter.Allow(player, os.clock()) then return end
		local success, message = RoundService.Rate(player, request)
		Network.ActionResult.Fire(player, { RequestId = request.RequestId, Kind = "Vote", Success = success, Message = message })
	end)
	Network.LeaveSandbox.On(function(player, request)
		if not limiter.Allow(player, os.clock()) then return end
		RoundService.LeaveSandbox(player, request.SessionId)
	end)
	Players.PlayerRemoving:Connect(limiter.Remove)
end

return BuildService
