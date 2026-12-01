local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Rig = require(script.Rig)

local Ragdoll = {}
local ATTRIBUTE = "Ragdolled"
local DEFAULT_DURATION = 2
local active = {}
local started = false

local function debugRagdoll(message)
	if Config.DebugRagdoll then print(`[Ragdoll] {message}`) end
end

local function reject(reason)
	debugRagdoll(`Rejected: {reason}`)
	return false, reason
end

local function setServerOwner(character)
	for _, body in Rig.GetBodies(character) do
		if body:CanSetNetworkOwnership() then body:SetNetworkOwner(nil) end
	end
end

local function push(character, velocity)
	if not velocity then return end
	for _, body in Rig.GetBodies(character) do
		local mass = body.AssemblyMass
		if mass > 0 and mass < math.huge then
			body:ApplyImpulse((velocity - body.AssemblyLinearVelocity) * mass)
		end
	end
end

function Ragdoll.IsActive(character)
	return active[character] ~= nil
end

function Ragdoll.Recover(character)
	local state = active[character]
	if not state then return end
	active[character] = nil
	state.Died:Disconnect()
	state.Ancestry:Disconnect()
	Rig.Destroy(state.Rig)
	local humanoid, root = state.Humanoid, state.Root
	if humanoid.Parent then
		humanoid.RequiresNeck = state.RequiresNeck
		humanoid.AutoRotate = state.AutoRotate
		humanoid.PlatformStand = state.PlatformStand
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, state.GettingUp)
		if humanoid.Health > 0 and character:IsDescendantOf(Workspace) then
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
	if root:IsDescendantOf(Workspace) and root:CanSetNetworkOwnership() then
		if state.Automatic then
			root:SetNetworkOwnershipAuto()
		else
			local owner = state.Owner
			root:SetNetworkOwner(if owner and owner.Parent then owner else nil)
		end
	end
	character:SetAttribute(ATTRIBUTE, nil)
end

-- Server API for both R6 and R15. Velocity is the desired knockback velocity.
-- Reapplying extends the current fall without rebuilding its constraints.
function Ragdoll.Apply(character, duration, velocity)
	debugRagdoll(`Apply entered: {if character then character.Name else "<nil>"}`)
	if not character or not character:IsDescendantOf(Workspace) then return reject("Character is not in Workspace") end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 then return reject("Humanoid is missing or dead") end
	if not root or not root:IsA("BasePart") or root.Anchored then return reject("HumanoidRootPart is missing or anchored") end
	duration = duration or DEFAULT_DURATION
	if type(duration) ~= "number" or duration ~= duration or duration <= 0 or duration == math.huge then return reject("Invalid duration") end
	if velocity and (typeof(velocity) ~= "Vector3" or velocity.Magnitude ~= velocity.Magnitude
		or velocity.Magnitude == math.huge) then return reject("Invalid knockback velocity") end
	local state = active[character]
	if state then
		state.Until = math.max(state.Until, os.clock() + duration)
		push(character, velocity)
		return true
	end
	local rig = Rig.Create(character, root)
	if not rig then return reject("No enabled body Motor6D or AnimationConstraint joints found") end
	debugRagdoll(`Rig ready: {character.Name}, body joints={#rig.Joints}, sockets={#rig.Sockets}`)
	state = {
		Rig = rig, Humanoid = humanoid, Root = root, Until = os.clock() + duration,
		RequiresNeck = humanoid.RequiresNeck, AutoRotate = humanoid.AutoRotate,
		PlatformStand = humanoid.PlatformStand,
		GettingUp = humanoid:GetStateEnabled(Enum.HumanoidStateType.GettingUp),
		Automatic = root:GetNetworkOwnershipAuto(), Owner = root:GetNetworkOwner(),
	}
	active[character] = state
	humanoid.RequiresNeck = false
	humanoid.AutoRotate, humanoid.PlatformStand = false, true
	humanoid.Sit = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	Rig.SetEnabled(rig, true)
	setServerOwner(character)
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	character:SetAttribute(ATTRIBUTE, true)
	state.Died = humanoid.Died:Connect(function() Ragdoll.Recover(character) end)
	state.Ancestry = character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(Workspace) then Ragdoll.Recover(character) end
	end)
	push(character, velocity)
	Ragdoll.Start()
	return true
end

function Ragdoll.Start()
	if started then return end
	started = true
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for character, state in active do
			if now >= state.Until then Ragdoll.Recover(character) end
		end
	end)
end

return Ragdoll
