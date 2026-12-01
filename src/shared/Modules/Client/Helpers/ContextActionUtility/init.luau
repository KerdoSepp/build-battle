-- ContextActionUtility, adapted from PseudoPerson's v.0.20.10.3.
-- Original: https://devforum.roblox.com/t/easy-mobile-buttons-contextactionutility/804219
-- CC BY 4.0: https://creativecommons.org/licenses/by/4.0/
-- Client-only helper. Require explicitly from client controllers in either place.

local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

assert(RunService:IsClient(), "ContextActionUtility must be required on the client")

local ContextActionUtility = {
	Archivable = ContextActionService.Archivable,
	ClassName = ContextActionService.ClassName,
	Name = ContextActionService.Name,
	Parent = ContextActionService.Parent,
	LocalToolEquipped = ContextActionService.LocalToolEquipped,
	LocalToolUnequipped = ContextActionService.LocalToolUnequipped,
}
local touchButtons = nil

local function updateTouchButton(actionName, callback, createTouchButton)
	if createTouchButton and UserInputService.TouchEnabled then
		if not touchButtons then
			touchButtons = require(script.TouchButtons)
		end
		touchButtons.Bind(actionName, callback)
	elseif touchButtons then
		touchButtons.Unbind(actionName)
	end
end

function ContextActionUtility:BindAction(actionName, functionToBind, createTouchButton, ...)
	ContextActionService:BindAction(actionName, functionToBind, false, ...)
	updateTouchButton(actionName, functionToBind, createTouchButton)
end

function ContextActionUtility:BindActionAtPriority(actionName, functionToBind, createTouchButton, priorityLevel, ...)
	ContextActionService:BindActionAtPriority(actionName, functionToBind, false, priorityLevel, ...)
	updateTouchButton(actionName, functionToBind, createTouchButton)
end

function ContextActionUtility:UnbindAction(actionName)
	ContextActionService:UnbindAction(actionName)
	if touchButtons then
		touchButtons.Unbind(actionName)
	end
end

-- Unbind inputs while retaining the styled button and its layout slot.
function ContextActionUtility:DisableAction(actionName)
	ContextActionService:UnbindAction(actionName)
	if touchButtons then
		touchButtons.Disable(actionName)
	end
end

function ContextActionUtility:GetButton(actionName)
	return if touchButtons then touchButtons.GetButton(actionName) else nil
end

function ContextActionUtility:SetTitle(actionName, title)
	if touchButtons then
		touchButtons.SetTitle(actionName, title or actionName)
	end
end

function ContextActionUtility:SetImage(actionName, image)
	local button = self:GetButton(actionName)
	if button then
		button.Image = image
	end
end

function ContextActionUtility:SetPressedColor(actionName, color)
	if touchButtons then
		touchButtons.SetColor(actionName, true, color)
	end
end

function ContextActionUtility:SetReleasedColor(actionName, color)
	if touchButtons then
		touchButtons.SetColor(actionName, false, color)
	end
end

function ContextActionUtility:MakeButtonRound(actionName, amount)
	local button = self:GetButton(actionName)
	if button then
		local corner = button:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
		corner.CornerRadius = UDim.new(amount or 0.5, 0)
		corner.Parent = button
	end
end

function ContextActionUtility:MakeButtonSquare(actionName)
	self:MakeButtonRound(actionName, 0)
end

return ContextActionUtility
