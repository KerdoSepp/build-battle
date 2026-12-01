local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local RagdollController = {}
local player = Players.LocalPlayer
local started = false
local state = nil

local function restore()
	if not state then return end
	local humanoid = state.Humanoid
	if humanoid.Parent then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, state.GettingUp)
		if humanoid.Health > 0 then humanoid:ChangeState(Enum.HumanoidStateType.GettingUp) end
	end
	state = nil
end

local function update()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if state and (state.Humanoid ~= humanoid or not character or character:GetAttribute("Ragdolled") ~= true
		or humanoid.Health <= 0) then restore() end
	if not humanoid or humanoid.Health <= 0 or character:GetAttribute("Ragdolled") ~= true then return end
	if not state then
		state = { Humanoid = humanoid, GettingUp = humanoid:GetStateEnabled(Enum.HumanoidStateType.GettingUp) }
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	end
	-- State-enabled flags do not replicate, so also suppress local auto-recovery.
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
end

function RagdollController.Start()
	if started then return end
	started = true
	player.CharacterRemoving:Connect(restore)
	RunService.PreSimulation:Connect(update)
end

return RagdollController
