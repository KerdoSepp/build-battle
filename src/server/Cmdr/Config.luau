-- Use 0 for the group that owns this experience, or set a specific group ID.
local GROUP_ID = 0

return table.freeze({
	GroupId = GROUP_ID,

	-- Role names must match the names in your Roblox group.
	RolePriorities = table.freeze({
		Tester = 1,
		Owner = 2,
	}),

	CommandPriorities = table.freeze({
		Tester = 1,
		Owner = 2,
	}),

	PublicCommandGroups = table.freeze({
		Help = true,
	}),
})
