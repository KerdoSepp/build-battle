--!strict
-- Add this experience's badge definitions here. Cart's badge IDs are not reused.

export type Badge = {
	Name: string,
	Description: string,
	Image: string,
}

local definitions: { [number]: Badge } = {}
local Badges = {}

function Badges.GetBadge(badgeId: number | string): Badge?
	local id = tonumber(badgeId)
	return if id then definitions[id] else nil
end

function Badges.GetBadgeIds(): { number }
	local ids = {}
	for id in definitions do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

return table.freeze(Badges)
