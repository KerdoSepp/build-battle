-- Run with the standalone Luau CLI: luau tests/ui-loader.luau
local UiLoader = require("../src/ui/Helpers/UiLoader")
local events = {}

-- Substitute module requires without needing Roblox or authored ScreenGuis.
getfenv(UiLoader.create).require = function(module)
	table.insert(events, "require:" .. module.Name)
	if module.failure then
		error(module.failure)
	end
	return module.value
end

local function entry(name, priority, path, value)
	return {
		Name = name,
		value = value,
		IsA = function(_, className) return className == "ModuleScript" end,
		GetAttribute = function(_, attribute) return if attribute == "Priority" then priority else nil end,
		GetFullName = function() return path end,
	}
end

local function root(descendants)
	return { GetDescendants = function() return descendants end }
end

local function lifecycle(name)
	return {
		Init = function() table.insert(events, "init:" .. name) end,
		Start = function() table.insert(events, "start:" .. name) end,
	}
end

local function expectFailure(callback, expected)
	local success, message = pcall(callback)
	assert(not success and string.find(tostring(message), expected, 1, true), tostring(message))
end

local loader = UiLoader.create({
	root({
		entry("Shared", 1, "Ui.Common.Shared", lifecycle("Shared")),
		{ IsA = function() return false end },
	}),
	root({
		entry("Last", "invalid", "Ui.Place.Menus.Last", lifecycle("Last")),
		entry("Hud", 1, "Ui.Place.HUD.Hud", lifecycle("Hud")),
		entry("Setup", -1, "Ui.Place.Setup", function() table.insert(events, "init:Setup") end),
		entry("Config", nil, "Ui.Place.Config", { Theme = "Default" }),
	}),
})

local modules = loader.Init()
local expected = "require:Setup,require:Shared,require:Hud,require:Config,require:Last,init:Setup,init:Shared,init:Hud,init:Last"
assert(table.concat(events, ",") == expected, table.concat(events, ","))
assert(modules.Config.Theme == "Default", "Modules without lifecycle methods must be available")
assert(loader.Init() == modules and #events == 9, "Init must only connect UI once")

assert(loader.Start() == modules, "Start must return the same UI registry")
expected ..= ",start:Shared,start:Hud,start:Last"
assert(table.concat(events, ",") == expected, table.concat(events, ","))
loader.Start()
loader.Init()
assert(#events == 12, "Repeated startup must not reconnect or restart UI")

table.clear(events)
local automatic = UiLoader.create({ root({ entry("Auto", nil, "Ui.Place.Auto", lifecycle("Auto")) }) })
automatic.Start()
assert(table.concat(events, ",") == "require:Auto,init:Auto,start:Auto", "Start must initialize UI first")

table.clear(events)
local duplicate = UiLoader.create({
	root({ entry("Same", nil, "Ui.Common.Same", {}) }),
	root({ entry("Same", nil, "Ui.Place.Menus.Same", {}) }),
})
expectFailure(duplicate.Init, 'Duplicate UI module name "Same"')
expectFailure(duplicate.Start, 'Duplicate UI module name "Same"')
assert(#events == 0, "Duplicate names must fail before requiring any module")

for _, phase in { "require", "Init", "Start" } do
	table.clear(events)
	local value = lifecycle("Broken")
	local broken = entry("Broken", 0, "Ui.Place.Broken", value)
	if phase == "require" then
		broken.failure = "require failed"
	else
		value[phase] = function() error(phase .. " failed") end
	end
	local failed = UiLoader.create({ root({ broken, entry("Later", 1, "Ui.Place.Later", lifecycle("Later")) }) })
	expectFailure(failed.Start, phase .. " failed")
	local eventCount = #events
	expectFailure(failed.Init, phase .. " failed")
	expectFailure(failed.Start, phase .. " failed")
	assert(#events == eventCount, "Failed UI startup must not retry")
	for _, event in events do
		assert(event ~= "start:Later", "UI after a failed module must not start")
	end
end

table.clear(events)
local reentrant
reentrant = UiLoader.create({ root({ entry("Reentrant", nil, "Ui.Place.Reentrant", {
	Init = function()
		table.insert(events, "init")
		reentrant.Init()
		reentrant.Start()
	end,
	Start = function()
		table.insert(events, "start")
		reentrant.Start()
	end,
}) }) })
reentrant.Start()
assert(table.concat(events, ",") == "require:Reentrant,init,start", "Reentrant startup must run each phase once")

local empty = UiLoader.create({ root({}), root({}) })
assert(next(empty.Start()) == nil, "Empty common and place UI folders must start successfully")
print("UI loader tests passed")
