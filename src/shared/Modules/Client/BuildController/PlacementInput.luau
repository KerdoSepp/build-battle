local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local PlacementInput = {}

function PlacementInput.StillDown(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		return UserInputService:IsGamepadButtonDown(input.UserInputType, Enum.KeyCode.ButtonR2)
	end
	return input.UserInputState == Enum.UserInputState.Begin or input.UserInputState == Enum.UserInputState.Change
end

function PlacementInput.Blocked(player, input, button)
	if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then return true end
	local camera = Workspace.CurrentCamera
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not camera or not playerGui then return true end
	local point
	if input.KeyCode == Enum.KeyCode.ButtonR2 then
		if GuiService.SelectedObject then return true end
		local screen = camera:WorldToScreenPoint(camera.CFrame.Position + camera.CFrame.LookVector * 10)
		point = Vector2.new(screen.X, screen.Y)
	else
		local screen = if input.UserInputType == Enum.UserInputType.Touch then Vector2.new(input.Position.X, input.Position.Y)
			else UserInputService:GetMouseLocation()
		point = screen - GuiService:GetGuiInset()
	end
	if point.X < 0 or point.Y < 0 or point.X > camera.ViewportSize.X or point.Y > camera.ViewportSize.Y then return true end
	if button then
		if not button:IsDescendantOf(playerGui) or not button.Visible then return true end
		local ancestor = button.Parent
		while ancestor and ancestor ~= playerGui do
			if (ancestor:IsA("GuiObject") and not ancestor.Visible) or (ancestor:IsA("LayerCollector") and not ancestor.Enabled) then return true end
			ancestor = ancestor.Parent
		end
		local min, size = button.AbsolutePosition, button.AbsoluteSize
		if point.X < min.X or point.Y < min.Y or point.X > min.X + size.X or point.Y > min.Y + size.Y then return true end
	end
	for _, gui in playerGui:GetGuiObjectsAtPosition(point.X, point.Y) do
		if button and (gui == button or gui:IsDescendantOf(button) or button:IsDescendantOf(gui)) then continue end
		if gui:IsA("GuiButton") or gui:IsA("TextBox") or gui.Active or gui.BackgroundTransparency < 1 then return true end
	end
	return false
end

function PlacementInput.SameInput(a, b)
	if a == b then return true end
	if a.UserInputType == Enum.UserInputType.Touch or b.UserInputType == Enum.UserInputType.Touch then return false end
	return a.UserInputType == b.UserInputType and a.KeyCode == b.KeyCode
end

return PlacementInput
