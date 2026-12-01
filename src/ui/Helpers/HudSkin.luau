local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundFeedback = require(ReplicatedStorage.Shared.Modules.Client.Helpers.SoundFeedback)

local HudSkin = {}
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.fromRGB(20, 25, 30)
local bound = setmetatable({}, { __mode = "k" })

function HudSkin.SetText(button, value)
	button.Label.Text = value
end

function HudSkin.SetSelected(button, selected, enabled)
	local base = button:GetAttribute("Tint") or Color3.fromRGB(70, 120, 155)
	button.Face.BackgroundColor3 = if enabled == false then base:Lerp(Color3.fromRGB(80, 85, 95), 0.7) else base
	button.Border.Color = if selected then WHITE else BLACK
	button.Border.Thickness = if selected then 3 else 2
	if button:FindFirstChild("Check") then button.Check.Visible = selected end
	button.Label.TextTransparency = if enabled == false then 0.35 else 0
end

function HudSkin.BindButtons(gui)
	for _, button in gui:GetDescendants() do
		local scale = button:FindFirstChild("FeedbackScale")
		if not button:IsA("GuiButton") or not scale or bound[button] then continue end
		bound[button] = true
		local hovered = false
		local tween
		local function animate(value)
			if tween then tween:Cancel() end
			tween = TweenService:Create(scale, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = value })
			tween:Play()
		end
		button.MouseEnter:Connect(function()
			hovered = true; animate(1.035)
			if button.Active then SoundFeedback.Play("Hover") end
		end)
		button.MouseLeave:Connect(function() hovered = false; animate(1) end)
		button.SelectionGained:Connect(function() animate(1.035) end)
		button.SelectionLost:Connect(function() animate(1) end)
		button.MouseButton1Down:Connect(function() animate(0.95) end)
		button.MouseButton1Up:Connect(function() animate(if hovered then 1.035 else 1) end)
		button.Activated:Connect(function()
			-- Apply and ratings have authoritative success/error sounds instead.
			if button.Active and button.Name ~= "Apply" and button.Parent.Name ~= "Ratings" then SoundFeedback.Play("Click") end
		end)
		button.Destroying:Connect(function() if tween then tween:Cancel() end end)
	end
end

return HudSkin
