--!strict
-- Client-only bootstrap loader, matching Glide's Modules/Loader layout.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ModuleLoader = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("ModuleLoader"))
local Data = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data")).client

local Loader = ModuleLoader.create({
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Client"),
}, { Data = Data }, `{Config.ExperienceName} client`)

return Loader
