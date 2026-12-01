--!strict
-- Key/button artwork only; action bindings belong to the calling controller.

local UserInputService = game:GetService("UserInputService")

local qDevice = require(script.Parent.qDevice)

export type ControllerStyle = "Xbox" | "PlayStation"
export type Input = Enum.KeyCode | Enum.UserInputType

local KEY_BACKGROUND = "rbxasset://textures/ui/Controls/key_single@2x.png"

local Xbox: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.ButtonA] = "rbxasset://textures/ui/Controls/XboxController/ButtonA@2x.png",
	[Enum.KeyCode.ButtonB] = "rbxasset://textures/ui/Controls/XboxController/ButtonB@2x.png",
	[Enum.KeyCode.ButtonX] = "rbxasset://textures/ui/Controls/XboxController/ButtonX@2x.png",
	[Enum.KeyCode.ButtonY] = "rbxasset://textures/ui/Controls/XboxController/ButtonY@2x.png",
	[Enum.KeyCode.ButtonL1] = "rbxasset://textures/ui/Controls/XboxController/ButtonLB@2x.png",
	[Enum.KeyCode.ButtonL2] = "rbxasset://textures/ui/Controls/XboxController/ButtonLT@2x.png",
	[Enum.KeyCode.ButtonL3] = "rbxasset://textures/ui/Controls/XboxController/ButtonLS@2x.png",
	[Enum.KeyCode.ButtonR1] = "rbxasset://textures/ui/Controls/XboxController/ButtonRB@2x.png",
	[Enum.KeyCode.ButtonR2] = "rbxasset://textures/ui/Controls/XboxController/ButtonRT@2x.png",
	[Enum.KeyCode.ButtonR3] = "rbxasset://textures/ui/Controls/XboxController/ButtonRS@2x.png",
	[Enum.KeyCode.ButtonStart] = "rbxasset://textures/ui/Controls/XboxController/ButtonStart@2x.png",
	[Enum.KeyCode.ButtonSelect] = "rbxasset://textures/ui/Controls/XboxController/ButtonSelect@2x.png",
	[Enum.KeyCode.DPadUp] = "rbxasset://textures/ui/Controls/XboxController/DPadUp@2x.png",
	[Enum.KeyCode.DPadDown] = "rbxasset://textures/ui/Controls/XboxController/DPadDown@2x.png",
	[Enum.KeyCode.DPadLeft] = "rbxasset://textures/ui/Controls/XboxController/DPadLeft@2x.png",
	[Enum.KeyCode.DPadRight] = "rbxasset://textures/ui/Controls/XboxController/DPadRight@2x.png",
	[Enum.KeyCode.Thumbstick1] = "rbxasset://textures/ui/Controls/XboxController/Thumbstick1@2x.png",
	[Enum.KeyCode.Thumbstick2] = "rbxasset://textures/ui/Controls/XboxController/Thumbstick2@2x.png",
}

local PlayStation: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.ButtonA] = "rbxasset://textures/ui/Controls/PlayStationController/ButtonCross@2x.png",
	[Enum.KeyCode.ButtonB] = "rbxasset://textures/ui/Controls/PlayStationController/ButtonCircle@2x.png",
	[Enum.KeyCode.ButtonX] = "rbxasset://textures/ui/Controls/PlayStationController/ButtonSquare@2x.png",
	[Enum.KeyCode.ButtonY] = "rbxasset://textures/ui/Controls/PlayStationController/ButtonTriangle@2x.png",
	[Enum.KeyCode.ButtonL1] = "rbxasset://textures/ui/Controls/PlayStationController/ButtonL1@2x.png",
	[Enum.KeyCode.ButtonL2] = "rbxasset://textures/ui/Controls/PlayStationController/ButtonL2@2x.png",
	[Enum.KeyCode.ButtonL3] = "rbxasset://textures/ui/Controls/PlayStationController/ButtonL3@2x.png",
	[Enum.KeyCode.ButtonR1] = "rbxasset://textures/ui/Controls/PlayStationController/ButtonR1@2x.png",
	[Enum.KeyCode.ButtonR2] = "rbxasset://textures/ui/Controls/PlayStationController/ButtonR2@2x.png",
	[Enum.KeyCode.ButtonR3] = "rbxasset://textures/ui/Controls/PlayStationController/ButtonR3@2x.png",
	[Enum.KeyCode.ButtonStart] = "rbxasset://textures/ui/Controls/PlayStationController/PS4/ButtonOptions@2x.png",
	[Enum.KeyCode.ButtonSelect] = "rbxasset://textures/ui/Controls/PlayStationController/PS4/ButtonTouchpad@2x.png",
	[Enum.KeyCode.DPadUp] = "rbxasset://textures/ui/Controls/PlayStationController/DPadUp@2x.png",
	[Enum.KeyCode.DPadDown] = "rbxasset://textures/ui/Controls/PlayStationController/DPadDown@2x.png",
	[Enum.KeyCode.DPadLeft] = "rbxasset://textures/ui/Controls/PlayStationController/DPadLeft@2x.png",
	[Enum.KeyCode.DPadRight] = "rbxasset://textures/ui/Controls/PlayStationController/DPadRight@2x.png",
	[Enum.KeyCode.Thumbstick1] = "rbxasset://textures/ui/Controls/PlayStationController/Thumbstick1@2x.png",
	[Enum.KeyCode.Thumbstick2] = "rbxasset://textures/ui/Controls/PlayStationController/Thumbstick2@2x.png",
}

local Keyboard: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Backspace] = "rbxasset://textures/ui/Controls/backspace@2x.png",
	[Enum.KeyCode.Return] = "rbxasset://textures/ui/Controls/return@2x.png",
	[Enum.KeyCode.KeypadEnter] = "rbxasset://textures/ui/Controls/return@2x.png",
	[Enum.KeyCode.LeftShift] = "rbxasset://textures/ui/Controls/shift@2x.png",
	[Enum.KeyCode.RightShift] = "rbxasset://textures/ui/Controls/shift@2x.png",
	[Enum.KeyCode.Space] = "rbxasset://textures/ui/Controls/spacebar@2x.png",
	[Enum.KeyCode.Tab] = "rbxasset://textures/ui/Controls/tab@2x.png",
}

-- Roblox's keyboard codes precede the gamepad codes. Letter/number keys
-- use a blank keycap with the layout-aware text returned by Get().
for _, keyCode in Enum.KeyCode:GetEnumItems() do
	if keyCode.Value > 0 and keyCode.Value < Enum.KeyCode.ButtonX.Value and not Keyboard[keyCode] then
		Keyboard[keyCode] = KEY_BACKGROUND
	end
end

local Touch: { [Enum.UserInputType]: string } = {
	[Enum.UserInputType.Touch] = "rbxasset://textures/ui/Controls/TouchTapIcon@2x.png",
}

local InputIcons = {
	Xbox = Xbox,
	PlayStation = PlayStation,
	Keyboard = Keyboard,
	Touch = Touch,
}

-- Returns image, overlay text. Clear the text label when the second value is "".
-- Omit controllerStyle to detect PlayStation, with Xbox as the fallback.
-- Unsupported inputs return nil, "" so callers can hide their prompt.
function InputIcons.Get(input: Input, controllerStyle: ControllerStyle?): (string?, string)
	if input.EnumType == Enum.UserInputType then
		return Touch[input :: Enum.UserInputType], ""
	end

	local keyCode = input :: Enum.KeyCode
	local keyboardImage = Keyboard[keyCode]
	if keyboardImage then
		local text = if keyboardImage == KEY_BACKGROUND then UserInputService:GetStringForKeyCode(keyCode) else ""
		return keyboardImage, text
	end

	local style = controllerStyle or qDevice.GetControllerDevice()
	local controllerIcons = if style == "PlayStation" then PlayStation else Xbox
	return controllerIcons[keyCode], ""
end

return InputIcons
