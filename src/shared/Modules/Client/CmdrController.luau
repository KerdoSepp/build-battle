local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CmdrController = {}
local initialized = false

local function initializeClient()
	local Cmdr = require(ReplicatedStorage:WaitForChild("CmdrClient"))
	Cmdr:SetActivationKeys({ Enum.KeyCode.F2 })
	-- The server checks permissions; local commands such as help need a client hook.
	Cmdr.Registry:RegisterHook("BeforeRun", function() return nil end)
end

function CmdrController.Init()
	if initialized then return end
	initialized = true
	-- Waiting for Cmdr's replicated client must not hold up the other features.
	task.spawn(initializeClient)
end

return CmdrController
