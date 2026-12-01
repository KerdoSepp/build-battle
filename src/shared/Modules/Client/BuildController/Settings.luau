local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Packages.signal)
local Config = require(ReplicatedStorage.Shared.BuildBattle.Config)

local Settings = { Changed = Signal.new() }
local current = {
	Tool = "Place", Material = "SmoothPlastic", Transparency = 0,
	Color = Color3.fromRGB(96, 151, 242), Message = "Click to place · Hold 0.5s and drag to paint",
}

function Settings.Get()
	return current
end

function Settings.SetTool(tool)
	if tool ~= "Place" and tool ~= "Delete" and tool ~= "Pick" then return end
	current.Tool = tool
	current.Message = ({ Place = "Click to place · Hold 0.5s and drag to paint",
		Delete = "Click one of your blocks to delete it.", Pick = "Click a block to copy its color, material and transparency." })[tool]
	Settings.Changed:Fire()
end

function Settings.SetStyle(material, transparency, color)
	if not table.find(Config.Materials, material) or typeof(color) ~= "Color3" then return end
	current.Material = material
	current.Transparency = math.clamp(transparency, 0, 1)
	current.Color = color
	Settings.Changed:Fire()
end

function Settings.SetMessage(message)
	if current.Message == message then return end
	current.Message = message
	Settings.Changed:Fire()
end

return Settings
