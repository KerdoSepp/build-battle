--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ModuleLoader = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("ModuleLoader"))
local Data = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data")).server

local Loader = ModuleLoader.create({
	script.Parent:WaitForChild("Game"),
}, { Data = Data }, "server")

return Loader
