--!strict

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CashMath = require(ReplicatedStorage.Shared.CashMath)

local COUNT_DURATION = 0.35
local PULSE_DURATION = 0.45
local PULSE_SCALE = 0.08
local GAIN_COLOR = Color3.fromRGB(105, 255, 145)

local CashGainAnimation = {}

function CashGainAnimation.new(formatAmount: (number?) -> string)
	local label: TextLabel? = nil
	local context: string? = nil
	local target = 0
	local displayed = 0
	local from = 0
	local elapsed = 0
	local originalColor: Color3? = nil
	local scale: UIScale? = nil
	local originalScale = 1
	local ownsScale = false
	local connection: RBXScriptConnection? = nil
	local animator = {}

	local function stop()
		if connection then connection:Disconnect(); connection = nil end
		if label and label.Parent and originalColor then label.TextColor3 = originalColor end
		if scale then
			if ownsScale then scale:Destroy() elseif scale.Parent then scale.Scale = originalScale end
			scale = nil
		end
		ownsScale = false
	end

	local function step(deltaTime: number)
		local currentLabel = label
		if not currentLabel or not currentLabel.Parent then stop(); return end
		elapsed += deltaTime
		local count = math.min(elapsed / COUNT_DURATION, 1)
		local eased = 1 - (1 - count) ^ 3
		displayed = if count == 1 then target else math.floor(from + (target - from) * eased + 0.5)
		currentLabel.Text = formatAmount(CashMath.FromCents(displayed))
		local pulse = math.sin(math.min(elapsed / PULSE_DURATION, 1) * math.pi)
		if scale then scale.Scale = originalScale * (1 + PULSE_SCALE * pulse) end
		if originalColor then currentLabel.TextColor3 = originalColor:Lerp(GAIN_COLOR, pulse) end
		if elapsed >= PULSE_DURATION then stop() end
	end

	function animator.Update(nextLabel: TextLabel?, amount: number, nextContext: string?, snap: boolean?)
		-- Interpolate integer cents, while keeping the public API in saved dollars.
		amount = CashMath.ToCents(amount) or 0
		if nextLabel ~= label or nextContext ~= context or snap then
			stop()
			label, context = nextLabel, nextContext
			originalColor = if label then label.TextColor3 else nil
			target, displayed = amount, amount
			if label then label.Text = formatAmount(CashMath.FromCents(amount)) end
			return
		end
		if not label or amount == target then return end
		if amount < target then
			stop()
			target, displayed = amount, amount
			label.Text = formatAmount(CashMath.FromCents(amount))
			return
		end

		from, target, elapsed = displayed, amount, 0
		if not connection then originalColor = label.TextColor3 end
		if not scale then
			local existing = label:FindFirstChildOfClass("UIScale") :: UIScale?
			local currentScale = existing or Instance.new("UIScale")
			scale = currentScale
			originalScale = currentScale.Scale
			ownsScale = existing == nil
			if ownsScale then currentScale.Name = "CashGainScale"; currentScale.Parent = label end
		end
		if not connection then connection = RunService.RenderStepped:Connect(step) end
	end

	function animator.Destroy()
		stop()
		label, context = nil, nil
	end

	return animator
end

return CashGainAnimation
