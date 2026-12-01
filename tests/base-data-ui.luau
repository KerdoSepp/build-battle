local function node(name, className, parent)
	local object = { Name = name, ClassName = className, Parent = parent }
	if parent then parent[name] = object end
	function object:FindFirstChild(childName) return self[childName] end
	function object:WaitForChild(childName) return assert(self[childName], childName) end
	function object:FindFirstChildOfClass(class)
		for _, child in self do
			if type(child) == "table" and child.ClassName == class then return child end
		end
		return nil
	end
	function object:IsA(class) return self.ClassName == class end
	return object
end

local function signal()
	local callbacks = {}
	return {
		Connect = function(_, callback)
			local connection = { Connected = true }
			function connection:Disconnect() self.Connected = false end
			table.insert(callbacks, { callback, connection })
			return connection
		end,
		Fire = function(_, ...)
			for _, pair in callbacks do
				if pair[2].Connected then pair[1](...) end
			end
		end,
	}
end

local config = loadConfig()
local template = loadTemplate()
assert(config.DataStoreName == "BuildBattle" and config.ExperienceName == "Build Battle")
assert(template.Global.Cash == 0 and template.Global.Diamonds == 0)
assert(template.ProgressByOwner == nil and template.Global.SelectedMap == nil)
assert(template.Badges.Equipped == 0 and template.Settings.Music == true)
assert(template.Statistics.Wins == 0, "New and reconciled profiles start with zero wins")
local badges = loadBadges()
assert(#badges.GetBadgeIds() == 0 and badges.GetBadge(3053267011911968) == nil)

for _, scenario in { { true, true, "_Test" }, { true, false, "_Live" }, { false, false, "_Live" } } do
	local server, studio, suffix = unpack(scenario)
	local initialized = 0
	local storage = node("ReplicatedStorage", "ReplicatedStorage")
	local packages = node("Packages", "Folder", storage)
	packages.dataservicetyped = function(options)
		assert(options.template == template)
		assert(options.profileStoreIndex == "BuildBattle" .. suffix)
		assert(options.profileStoreDataPrefix == "Player_")
		return { server = { Service = { init = function() initialized += 1 end } }, client = {} }
	end
	local shared = node("Shared", "Folder", storage)
	shared.Config = config
	local dataScript = node("Data", "ModuleScript", shared)
	dataScript.Template = template
	setfenv(loadData, setmetatable({
		script = dataScript, require = function(value) return value end,
		game = { GetService = function(_, name)
			return if name == "ReplicatedStorage" then storage else {
				IsServer = function() return server end, IsStudio = function() return studio end,
			}
		end },
	}, { __index = getfenv() }))
	loadData()
	assert(initialized == (if server then 1 else 0), "Only the server initializes profile persistence")
end

local function value(initial)
	local changed = signal()
	local current = initial
	local result = { Changed = function(callback) return changed:Connect(callback) end }
	function result.Set(nextValue) current = nextValue; changed:Fire(nextValue) end
	return setmetatable(result, { __call = function() return current end })
end

local player = node("Player", "Player")
player.ChildAdded, player.ChildRemoved = signal(), signal()
local storage = { Shared = { Data = { client = { Global = { Cash = value(5), Diamonds = value(3) } } } } }
storage.Shared.CurrencyFormat = { Decimal = tostring, Integer = tostring }
local data = storage.Shared.Data.client
local animatedLabel, animatedAmount
local animation = { new = function()
	return { Update = function(label, amount)
		animatedLabel, animatedAmount = label, amount
		if label then label.Text = tostring(amount) end
	end }
end }
local deferred = {}
local function flush()
	while #deferred > 0 do table.remove(deferred, 1)() end
end
setfenv(loadCurrency, setmetatable({
	require = function(module) return module end,
	script = { Parent = { Helpers = { CashGainAnimation = animation } } },
	game = { GetService = function(_, name)
		return if name == "Players" then { LocalPlayer = player } else storage
	end },
	task = { defer = function(callback) table.insert(deferred, callback) end },
}, { __index = getfenv() }))
local currency = loadCurrency()
currency.Start()
currency.Start()
flush()
assert(animatedLabel == nil and animatedAmount == 5, "Missing authored UI must not block startup")

local function gui()
	local root = node("PlayerGui", "PlayerGui", player)
	root.DescendantAdded, root.DescendantRemoving = signal(), signal()
	local values = node("Values", "Folder", node("Currency", "Frame", node("Main", "Frame", node("MainGui", "ScreenGui", root))))
	local cash = node("CurrencyLabel", "TextLabel", node("Cash", "Frame", values))
	local gems = node("CurrencyLabel", "TextLabel", node("Gems", "Frame", values))
	return root, cash, gems
end
local root, cash, gems = gui()
player.ChildAdded:Fire(root)
flush()
assert(cash.Text == "5" and gems.Text == "3", "Late UI reads the global balances")
data.Global.Cash.Set(42)
data.Global.Diamonds.Set(9)
assert(#deferred == 1, "Balance updates are batched and subscriptions are not duplicated")
flush()
assert(cash.Text == "42" and gems.Text == "9")
player.PlayerGui = nil
player.ChildRemoved:Fire(root)
flush()
local replacement, newCash, newGems = gui()
player.ChildAdded:Fire(replacement)
flush()
assert(newCash.Text == "42" and newGems.Text == "9", "Replacement UI rebinds after respawn")
print("Build Battle data isolation, clean template, and global currency UI checks passed")
