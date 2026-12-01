local BlockVisuals = {}

local PROPERTIES = {
	"CFrame", "Size", "Color", "Material", "MaterialVariant", "Transparency", "Reflectance", "Shape",
}

function BlockVisuals.PreviewTransparency(selectedTransparency, time)
	-- Always keep a visible, translucent preview, even for fully invisible blocks.
	local base = 0.45 + math.clamp(selectedTransparency, 0, 1) * 0.25
	return base + math.sin(time * math.pi * 2 / 1.3) * 0.12
end

function BlockVisuals.Snapshot(block)
	local snapshot = {}
	for _, property in PROPERTIES do snapshot[property] = block[property] end
	return snapshot
end

function BlockVisuals.Prepare(block)
	block.Anchored, block.CanCollide, block.CanTouch, block.CanQuery = true, false, false, false
	block.CastShadow = false
	block.LocalTransparencyModifier = 0
	for _, child in block:GetDescendants() do
		if child:IsA("LuaSourceContainer") then child:Destroy()
		elseif child:IsA("BasePart") then
			child.Anchored, child.CanCollide, child.CanTouch, child.CanQuery = true, false, false, false
		end
	end
end

return BlockVisuals
