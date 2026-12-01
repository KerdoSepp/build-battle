--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DataServiceTyped = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("dataservicetyped"))
local Config = require(script.Parent:WaitForChild("Config"))
local Template = require(script:WaitForChild("Template"))

local data = DataServiceTyped({
	template = Template,
	profileStoreIndex = Config.DataStoreName .. (if RunService:IsStudio() then "_Test" else "_Live"),
	profileStoreDataPrefix = "Player_",
})

if RunService:IsServer() then
	data.server.Service:init()
end

return data
