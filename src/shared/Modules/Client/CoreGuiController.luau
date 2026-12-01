--!strict

local StarterGui = game:GetService("StarterGui")

local CoreGuiController = {}

function CoreGuiController.Init()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
end

return CoreGuiController
