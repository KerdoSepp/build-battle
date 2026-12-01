local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local TextEffects = require(script.Parent:WaitForChild("TextEffects"))
local UIEffects = require(script.Parent:WaitForChild("UIEffects"))

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local Animator = {}

local function isButton(instance)
	return instance:IsA("GuiButton")
end

local function isTextObject(instance)
	return instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox")
end

local function isGuiObject(instance)
	return instance:IsA("GuiObject")
end

-- Earlier definitions take precedence within the same group.
local effectDefinitions = {
	{
		Tag = "AnimateSpin",
		Matches = isGuiObject,
		Apply = UIEffects.AnimateSpin,
	},
	{
		Tag = "AnimateSinkButton",
		Group = "ButtonAnimation",
		Matches = isButton,
		Apply = UIEffects.AnimateSinkButtonPress,
	},
	{
		Tag = "AnimateButton",
		Group = "ButtonAnimation",
		Matches = isButton,
		Apply = UIEffects.AnimateButtonPress,
	},
	{
		Tag = "TextDropShadow",
		Matches = isTextObject,
		Apply = TextEffects.AddDropShadow,
	},
}

local appliedEffects = setmetatable({}, { __mode = "k" })
local connections = {}
local initialized = false

local function findGroupEffect(effects, group)
	for tag, effect in effects do
		if effect.Group == group then
			return tag, effect
		end
	end

	return nil, nil
end

function Animator.Apply(instance)
	if not instance:IsDescendantOf(playerGui) then
		return false
	end

	local effects = appliedEffects[instance] or {}
	local handledGroups = {}
	local appliedAny = false

	for _, definition in effectDefinitions do
		if not definition.Matches(instance) or not CollectionService:HasTag(instance, definition.Tag) then
			continue
		end

		if definition.Group then
			if handledGroups[definition.Group] then
				continue
			end
			handledGroups[definition.Group] = true

			local currentTag, currentEffect = findGroupEffect(effects, definition.Group)
			if currentTag ~= definition.Tag then
				if currentEffect then
					currentEffect.Cleanup()
					effects[currentTag] = nil
				end

				local cleanup = definition.Apply(instance)
				if type(cleanup) == "function" then
					effects[definition.Tag] = {
						Group = definition.Group,
						Cleanup = cleanup,
					}
					appliedAny = true
				end
			end
		elseif not effects[definition.Tag] then
			local cleanup = definition.Apply(instance)
			if type(cleanup) == "function" then
				effects[definition.Tag] = { Cleanup = cleanup }
				appliedAny = true
			end
		end
	end

	if next(effects) then
		appliedEffects[instance] = effects
	end

	return appliedAny
end


function Animator.Remove(instance, tag)
	local effects = appliedEffects[instance]
	if not effects then
		return false
	end

	local removedAny = false

	if tag then
		local effect = effects[tag]
		if effect then
			effect.Cleanup()
			effects[tag] = nil
			removedAny = true
		end
	else
		for _, effect in effects do
			effect.Cleanup()
			removedAny = true
		end
		table.clear(effects)
	end

	if not next(effects) then
		appliedEffects[instance] = nil
	end

	return removedAny
end


local function watchTag(definition)
	table.insert(connections, CollectionService:GetInstanceAddedSignal(definition.Tag):Connect(Animator.Apply))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(definition.Tag):Connect(function(instance)
		if Animator.Remove(instance, definition.Tag) then
			-- Re-evaluate grouped effects in case a lower-priority tag is still present.
			Animator.Apply(instance)
		end
	end))
end

function Animator.Init()
	if initialized then
		return
	end

	initialized = true

	table.insert(connections, playerGui.DescendantAdded:Connect(Animator.Apply))
	table.insert(connections, playerGui.DescendantRemoving:Connect(Animator.Remove))

	for _, definition in effectDefinitions do
		watchTag(definition)
	end

	for _, descendant in playerGui:GetDescendants() do
		Animator.Apply(descendant)
	end
end

return Animator
