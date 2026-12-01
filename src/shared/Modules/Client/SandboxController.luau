local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icon = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("topbarplus"))
local Network = require(ReplicatedStorage.Shared.Network.Client)

local SandboxController = {}
local player = Players.LocalPlayer
local state
local backIcon
local started = false
local lastRequest = -math.huge

local function inSandbox()
	return player:GetAttribute("BuildMode") == "Sandbox" and state:GetAttribute("Phase") == "Lobby"
end

local function update()
	backIcon:setEnabled(inSandbox())
end

local function returnToLobby()
	if not inSandbox() or os.clock() - lastRequest < 0.5 then return end
	local sessionId = player:GetAttribute("BuildSessionId")
	if not sessionId or sessionId == 0 then return end
	lastRequest = os.clock()
	Network.LeaveSandbox.Fire({ SessionId = sessionId })
	Network.StepReplication()
end

function SandboxController.Start()
	if started then return end
	started = true
	state = ReplicatedStorage:WaitForChild("BuildBattleState")
	backIcon = Icon.new()
		:setName("SandboxBack")
		:setLabel("Back to Lobby")
		:setCaption("Leave the sandbox and return to the lobby")
		:setLeft()
		:setOrder(3)
		:setDestroyOnRespawn(false)
		:modifyTheme({
			{ "IconCorners", "CornerRadius", UDim.new(0, 3) },
			{ "IconButton", "BackgroundColor3", Color3.fromRGB(65, 177, 229) },
			{ "IconButton", "BackgroundTransparency", 0 },
			{ "IconButton", "BorderSizePixel", 2 },
			{ "IconButton", "BorderColor3", Color3.fromRGB(18, 24, 30) },
			{ "IconLabel", "FontFace", Font.fromEnum(Enum.Font.GothamBlack) },
			{ "IconLabel", "TextStrokeTransparency", 0 },
			{ "IconLabel", "TextStrokeColor3", Color3.fromRGB(18, 24, 30) },
			{ "IconGradient", "Enabled", true },
			{ "IconGradient", "Rotation", 90 },
			{ "IconGradient", "Color", ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(152, 165, 178)) },
		})
		:setEnabled(false)
		:oneClick()
		:bindEvent("selected", returnToLobby)
	player:GetAttributeChangedSignal("BuildMode"):Connect(update)
	state:GetAttributeChangedSignal("Phase"):Connect(update)
	update()
end

return SandboxController
