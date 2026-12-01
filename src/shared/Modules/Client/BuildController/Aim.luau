local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Aim = {}

function Aim.UsesReticle()
	local preferred = UserInputService.PreferredInput
	return preferred == Enum.PreferredInput.Touch or preferred == Enum.PreferredInput.Gamepad
end

function Aim.GetRay(camera, screenPoint)
	if not screenPoint and Aim.UsesReticle() then
		local center = camera.ViewportSize / 2
		return camera:ViewportPointToRay(center.X, center.Y)
	end
	-- Mouse/tap positions include the top bar. ScreenPointToRay adds the GUI
	-- inset back; ViewportPointToRay must not receive these adjusted coordinates.
	local point = (screenPoint or UserInputService:GetMouseLocation()) - GuiService:GetGuiInset()
	return camera:ScreenPointToRay(point.X, point.Y)
end

function Aim.ReticlePosition(camera)
	local center = camera.ViewportSize / 2
	local ray = camera:ViewportPointToRay(center.X, center.Y)
	local projected = camera:WorldToScreenPoint(ray.Origin + ray.Direction * 10)
	return UDim2.fromOffset(projected.X, projected.Y)
end

return Aim
