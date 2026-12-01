local CollectionService = game:GetService("CollectionService")

local DEFAULT_OFFSET_X = 2
local DEFAULT_OFFSET_Y = 2
local SHADOW_ATTRIBUTE = "IsTextDropShadow"

local TextEffects = {}

local mirroredProperties = {
	"AnchorPoint",
	"AutomaticSize",
	"FontFace",
	"LineHeight",
	"MaxVisibleGraphemes",
	"Position",
	"Rotation",
	"Size",
	"Text",
	"TextScaled",
	"TextSize",
	"TextTransparency",
	"TextWrapped",
	"TextXAlignment",
	"TextYAlignment",
	"Visible",
}

local mirroredStrokeProperties = {
	"ApplyStrokeMode",
	"Color",
	"Enabled",
	"LineJoinMode",
	"Thickness",
	"Transparency",
}

local function findBorderStroke(textObject)
	local parent = textObject.Parent
	local candidates = { textObject, parent }

	for _, candidate in candidates do
		if not candidate then
			continue
		end

		local namedBorder = candidate:FindFirstChild("UIBorder")
		if namedBorder and namedBorder:IsA("UIStroke") then
			return namedBorder
		end

		local stroke = candidate:FindFirstChildOfClass("UIStroke")
		if stroke then
			return stroke
		end
	end

	return nil
end

local function getOffset(textObject, attributeName, defaultValue)
	local value = textObject:GetAttribute(attributeName)
	return if type(value) == "number" then value else defaultValue
end

local function offsetPosition(textObject)
	local position = textObject.Position
	local offsetX = getOffset(textObject, "DropShadowOffsetX", DEFAULT_OFFSET_X)
	local offsetY = getOffset(textObject, "DropShadowOffsetY", DEFAULT_OFFSET_Y)

	return UDim2.new(
		position.X.Scale,
		position.X.Offset + offsetX,
		position.Y.Scale,
		position.Y.Offset + offsetY
	)
end

local function removeTags(instance)
	for _, tag in CollectionService:GetTags(instance) do
		CollectionService:RemoveTag(instance, tag)
	end

	for _, descendant in instance:GetDescendants() do
		for _, tag in CollectionService:GetTags(descendant) do
			CollectionService:RemoveTag(descendant, tag)
		end
	end
end

function TextEffects.AddDropShadow(textObject)
	local stroke = findBorderStroke(textObject)
	assert(stroke, `TextDropShadow requires a UIStroke on {textObject:GetFullName()} or its parent`)

	local shadow = textObject:Clone()
	shadow.Name = `{textObject.Name}_DropShadow`
	shadow:SetAttribute(SHADOW_ATTRIBUTE, true)
	removeTags(shadow)

	for _, descendant in shadow:GetDescendants() do
		if descendant:IsA("UIStroke") or descendant:IsA("UIGradient") then
			descendant:Destroy()
		end
	end

	local shadowStroke = stroke:Clone()
	shadowStroke.Name = "DropShadowStroke"
	removeTags(shadowStroke)
	shadowStroke.Parent = shadow

	shadow.Active = false
	shadow.Selectable = false
	shadow.BackgroundTransparency = 1
	shadow.RichText = false
	shadow.TextColor3 = stroke.Color
	shadow.TextStrokeTransparency = 1
	shadow.Position = offsetPosition(textObject)
	shadow.ZIndex = math.max(0, textObject.ZIndex - 1)

	if shadow:IsA("GuiButton") then
		shadow.AutoButtonColor = false
	end
	if shadow:IsA("TextBox") then
		shadow.TextEditable = false
	end

	local connections = {}
	local cleaned = false

	for _, propertyName in mirroredProperties do
		table.insert(connections, textObject:GetPropertyChangedSignal(propertyName):Connect(function()
			shadow[propertyName] = textObject[propertyName]

			if propertyName == "Position" then
				shadow.Position = offsetPosition(textObject)
			end
		end))
	end

	table.insert(connections, textObject:GetPropertyChangedSignal("ZIndex"):Connect(function()
		shadow.ZIndex = math.max(0, textObject.ZIndex - 1)
	end))
	table.insert(connections, textObject:GetAttributeChangedSignal("DropShadowOffsetX"):Connect(function()
		shadow.Position = offsetPosition(textObject)
	end))
	table.insert(connections, textObject:GetAttributeChangedSignal("DropShadowOffsetY"):Connect(function()
		shadow.Position = offsetPosition(textObject)
	end))

	for _, propertyName in mirroredStrokeProperties do
		table.insert(connections, stroke:GetPropertyChangedSignal(propertyName):Connect(function()
			shadowStroke[propertyName] = stroke[propertyName]

			if propertyName == "Color" then
				shadow.TextColor3 = stroke.Color
			end
		end))
	end

	shadow.Parent = textObject.Parent

	return function()
		if cleaned then
			return
		end

		cleaned = true

		for _, connection in connections do
			connection:Disconnect()
		end

		shadow:Destroy()
	end
end

return TextEffects
