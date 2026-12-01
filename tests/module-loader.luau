-- Run with the standalone Luau CLI: luau tests/module-loader.luau
local ModuleLoader = require("../src/shared/Modules/ModuleLoader")
local events = {}

-- Replace only this module's require so no Roblox runtime is needed.
getfenv(ModuleLoader.create).require = function(module)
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

local function root(children)
	return { GetChildren = function() return children end }
end

local function lifecycle(name)
	return {
		Init = function() table.insert(events, "init:" .. name) end,
		Start = function() table.insert(events, "start:" .. name) end,
	}
end

local function expectFailure(loader, expected)
	local success, message = pcall(loader.Start)
	assert(not success and string.find(tostring(message), expected, 1, true), tostring(message))
end

local seed = { Data = {} }
local ignored = { IsA = function() return false end }
local loader = ModuleLoader.create({
	root({ entry("Last", nil, "Shared.Last", lifecycle("Last")), ignored }),
	root({
		entry("Second", 1, "Place.Z", lifecycle("Second")),
		entry("First", 1, "Place.A", lifecycle("First")),
	}),
}, seed, "test")

local modules = loader.Start()
local expected = "require:First,require:Second,require:Last,init:First,init:Second,init:Last,start:First,start:Second,start:Last"
assert(table.concat(events, ",") == expected, table.concat(events, ","))
assert(modules.Data == seed.Data and seed.First == nil, "Seed registry must be copied")
assert(loader.Start() == modules and #events == 9, "Startup must be idempotent")

table.clear(events)
local duplicate = ModuleLoader.create({
	root({ entry("Same", nil, "Shared.Same", {}) }),
	root({ entry("Same", nil, "Place.Same", {}) }),
}, {}, "test")
expectFailure(duplicate, "Duplicate test module: Same")
assert(#events == 0, "Duplicates must fail before any require")

local reserved = ModuleLoader.create({ root({ entry("Data", nil, "Place.Data", {}) }) }, seed, "test")
expectFailure(reserved, "Duplicate test module: Data")

local broken = entry("Broken", 0, "Place.Broken", {})
broken.failure = "require failed"
local failed = ModuleLoader.create({ root({ broken, entry("Later", 1, "Place.Later", {}) }) }, {}, "test")
expectFailure(failed, "require failed")
expectFailure(failed, "require failed")
assert(table.concat(events, ",") == "require:Broken", "Failed startup must not retry or run later modules")

table.clear(events)
local initFailure = ModuleLoader.create({ root({
	entry("BrokenInit", nil, "Place.BrokenInit", {
		Init = function() error("init failed") end,
		Start = function() error("Start must not run after failed Init") end,
	}),
}) }, {}, "test")
expectFailure(initFailure, "init failed")
expectFailure(initFailure, "init failed")
assert(#events == 1, "Initialization failure must stay failed")

table.clear(events)
local empty = ModuleLoader.create({ root({}) }, seed, "test")
assert(empty.Start().Data == seed.Data, "Empty folders must preserve Data")
print("Module loader tests passed")
