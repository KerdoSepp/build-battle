-- Own the action GUI separately from Roblox's replaceable touch controls.
local Players = game:GetService("Players")

local TouchLayout = {}
local player = Players.LocalPlayer

function TouchLayout.new()
	local screen = Instance.new("ScreenGui")
	screen.Name = "ContextActionUtilityGui"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.Enabled = false

	local anchor = Instance.new("Frame")
	anchor.Name = "ActionButtons"
	anchor.BackgroundTransparency = 1
	anchor.BorderSizePixel = 0
	anchor.Parent = screen

	local previousJump = nil
	local layout = { Container = anchor, Visible = false }

	function layout.Update()
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local touchGui = playerGui and playerGui:FindFirstChild("TouchGui")
		local controls = touchGui and touchGui:FindFirstChild("TouchControlFrame")
		local jump = controls and controls:FindFirstChild("JumpButton")
		if not (touchGui and touchGui:IsA("ScreenGui") and controls and controls:IsA("GuiObject") and jump and jump:IsA("GuiObject")) then
			jump = nil
		end

		local changed = previousJump ~= jump
		previousJump = jump
		local visible = jump ~= nil and touchGui.Enabled and controls.Visible and jump.Visible
		if visible then
			local size = jump.AbsoluteSize
			visible = size.X > 0 and size.Y > 0
		end
		-- These objects survive destruction of TouchGui, including deferred signals.
		screen.Parent = playerGui
		screen.Enabled = visible
		layout.Visible = visible
		if visible then
			screen.DisplayOrder = touchGui.DisplayOrder
			local position = jump.AbsolutePosition
			local origin = screen.AbsolutePosition
			anchor.Position = UDim2.fromOffset(position.X - origin.X, position.Y - origin.Y)
			anchor.Size = UDim2.fromOffset(jump.AbsoluteSize.X, jump.AbsoluteSize.Y)
		end
		return visible, changed
	end

	function layout.Destroy()
		screen:Destroy()
	end

	return layout
end

return TouchLayout
