--!strict
-- qDevice
-- Original implementation credited to break-core.
-- Client-only device and input-capability helpers.

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local qDevice = {}

export type ConsoleDevice = "Xbox" | "PlayStation" | "None"
export type ControllerDevice = "Xbox" | "PlayStation" | "Unknown" | "None"
export type MobileDevice = "Phone" | "Tablet" | "None"

local function getViewportSize(): Vector2
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.zero
end

function qDevice.IsOrientationLandscape(): boolean
	local viewportSize = getViewportSize()
	return UserInputService.TouchEnabled and viewportSize.X > viewportSize.Y
end

function qDevice.IsOrientationPortrait(): boolean
	local viewportSize = getViewportSize()
	return UserInputService.TouchEnabled and viewportSize.X < viewportSize.Y
end

function qDevice.GetDeviceOrientation(): Enum.ScreenOrientation?
	if qDevice.IsOrientationLandscape() then
		return Enum.ScreenOrientation.LandscapeSensor
	elseif qDevice.IsOrientationPortrait() then
		return Enum.ScreenOrientation.Portrait
	end

	return nil
end

function qDevice.IsConsole(): boolean
	return GuiService:IsTenFootInterface()
end

function qDevice.IsXbox(): boolean
	return qDevice.IsConsole() and UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA) == "ButtonA"
end

function qDevice.IsPlayStation(): boolean
	return qDevice.IsConsole() and UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA) == "ButtonCross"
end

function qDevice.GetControllerDevice(): ControllerDevice
	if not UserInputService.GamepadEnabled then
		return "None"
	end

	local buttonA = UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA)
	if buttonA == "ButtonA" then
		return "Xbox"
	elseif buttonA == "ButtonCross" then
		return "PlayStation"
	end

	return "Unknown"
end

function qDevice.GetConsoleDevice(): ConsoleDevice
	if not qDevice.IsConsole() then
		return "None"
	end

	local controller = qDevice.GetControllerDevice()
	if controller == "Xbox" or controller == "PlayStation" then
		return controller
	end

	return "None"
end

function qDevice.GetMobileDevice(): MobileDevice
	if not UserInputService.TouchEnabled then
		return "None"
	end

	local viewportSize = getViewportSize()
	local shortestSide = math.min(viewportSize.X, viewportSize.Y)
	if shortestSide == 0 then
		return "None"
	end

	return if shortestSide < 600 then "Phone" else "Tablet"
end

function qDevice.IsPhone(): boolean
	return qDevice.GetMobileDevice() == "Phone"
end

function qDevice.IsTablet(): boolean
	return qDevice.GetMobileDevice() == "Tablet"
end

function qDevice.IsVR(): boolean
	return UserInputService.VREnabled
end

function qDevice.IsPC(): boolean
	return not (qDevice.IsVR() or qDevice.IsPhone() or qDevice.IsTablet() or qDevice.IsConsole())
end

function qDevice.IsControllerOnPC(): boolean
	return qDevice.IsPC() and UserInputService.GamepadEnabled
end

return qDevice
