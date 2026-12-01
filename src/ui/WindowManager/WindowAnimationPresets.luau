local function offsetPosition(position, xScale, xOffset, yScale, yOffset)
	return UDim2.new(
		position.X.Scale + xScale,
		position.X.Offset + xOffset,
		position.Y.Scale + yScale,
		position.Y.Offset + yOffset
	)
end

-- Each preset describes the visible target (Open) and hidden target (Close).
-- Position and Scale may be values or functions that receive the object's
-- original value, which keeps presets reusable across differently sized UI.
return {
	Window = {
		Open = {
			TweenInfo = TweenInfo.new(0.24, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		},
		Close = {
			TweenInfo = TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			Position = function(openPosition)
				return offsetPosition(openPosition, 0, 0, 0.05, 0)
			end,
			Scale = function(openScale)
				return openScale * 0.96
			end,
		},
	},

	BottomBar = {
		Open = {
			TweenInfo = TweenInfo.new(0.24, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		},
		Close = {
			TweenInfo = TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			Position = function(openPosition)
				return offsetPosition(openPosition, 0, 0, 0.12, 0)
			end,
		},
	},

	TopBar = {
		Open = {
			TweenInfo = TweenInfo.new(0.24, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		},
		Close = {
			TweenInfo = TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			Position = function(openPosition)
				return offsetPosition(openPosition, 0, 0, -0.12, 0)
			end,
		},
	},

	CashFrame = {
		Open = {
			TweenInfo = TweenInfo.new(0.24, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		},
		Close = {
			TweenInfo = TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			Position = function(openPosition)
				return offsetPosition(openPosition, -0.22, 0, 0, 0)
			end,
		},
	},
}
