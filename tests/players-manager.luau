local function signal()
	local listeners = {}
	return {
		Connect = function(_, callback)
			local connection = { Connected = true, Callback = callback }
			function connection:Disconnect() self.Connected = false end
			table.insert(listeners, connection)
			return connection
		end,
		Fire = function(_, ...)
			for _, connection in table.clone(listeners) do
				if connection.Connected then connection.Callback(...) end
			end
		end,
		Count = function()
			local count = 0
			for _, connection in listeners do
				if connection.Connected then count += 1 end
			end
			return count
		end,
	}
end

local function part()
	return { CollisionGroup = "Default", IsA = function(_, class) return class == "BasePart" end }
end

local function character()
	local root = part()
	local hum = {}
	local object = { DescendantAdded = signal(), Root = root, Humanoid = hum }
	function root:FindFirstChild(name) return self[name] end
	function object:GetDescendants() return { root } end
	function object:WaitForChild(name) return if name == "Humanoid" then hum else root end
	function object:FindFirstChild(name) return if name == "HumanoidRootPart" then root else nil end
	return object
end

local players = { PlayerAdded = signal(), PlayerRemoving = signal(), List = {} }
function players:GetPlayers() return self.List end
local function player()
	return {
		Parent = players, DisplayName = "Cart Tester", Character = character(),
		CharacterAdded = signal(), CharacterRemoving = signal(),
	}
end
local groups = { Viewmodel = true }
local viewmodelDisabled = false
local physics = {
	IsCollisionGroupRegistered = function(_, name) return groups[name] == true end,
	RegisterCollisionGroup = function(_, name) assert(not groups[name]); groups[name] = true end,
	CollisionGroupSetCollidable = function(_, a, b, collidable)
		assert(a == "Players" and b == "Viewmodel" and not collidable)
		viewmodelDisabled = true
	end,
}
local data = { Service = {} }
local dataResult
function data.Service:waitForData() return dataResult end
local template
local assets = { FindFirstChild = function(_, name) return if name == "NameTag" then template else nil end }
local replicated = {
	Shared = {
		Data = { server = data }, Modules = { Badges = {
			GetBadge = function(id) return if id == 5 then { Name = "Badge", Image = "image" } else nil end,
		} },
	},
	FindFirstChild = function(_, name) return if name == "Assets" then assets else nil end,
}
local services = { Players = players, PhysicsService = physics, ReplicatedStorage = replicated }
local tasks = {}
local warnings = 0
local env = setmetatable({
	game = { GetService = function(_, name) return assert(services[name]) end },
	require = function(value) return value end,
	task = { spawn = function(callback) table.insert(tasks, callback) end },
	warn = function() warnings += 1 end,
	Enum = { HumanoidDisplayDistanceType = { None = "None" } },
}, { __index = getfenv() })
local function flush()
	while #tasks > 0 do table.remove(tasks, 1)() end
end
setfenv(loadManager, env)
setfenv(loadNameTags, env)
local tags = loadNameTags()
env.script = { NameTags = tags }
local existing = player()
players.List = { existing }
local manager = loadManager()
manager.Init()
manager.Start()
manager.Start()
assert(players.PlayerAdded:Count() == 1 and players.PlayerRemoving:Count() == 1,
	"repeated startup cannot duplicate player listeners")
assert(viewmodelDisabled and existing.Character.Root.CollisionGroup == "Players")
local accessoryHandle = part()
existing.Character.DescendantAdded:Fire(accessoryHandle)
assert(accessoryHandle.CollisionGroup == "Players", "late accessories get the group")
local old = existing.Character
existing.CharacterRemoving:Fire(old)
existing.Character = character()
existing.CharacterAdded:Fire(existing.Character)
assert(existing.Character.Root.CollisionGroup == "Players", "respawn is registered")
local detached = part()
old.DescendantAdded:Fire(detached)
assert(detached.CollisionGroup == "Default", "old character listeners disconnect")
players.PlayerRemoving:Fire(existing)
local departed = part()
existing.Character.DescendantAdded:Fire(departed)
assert(departed.CollisionGroup == "Default", "leave cleans listeners")

-- The single manager also owns the name-tag/badge callbacks.
local present = player()
players.PlayerAdded:Fire(present)
flush()
assert(warnings == 1 and existing.Character.Humanoid.DisplayDistanceType == nil,
	"missing authored template keeps default names visible")

template = { Name = "NameTag" }
function template:Clone()
	local main = { Name = { NameLabel = {} }, Badge = { BadgeName = {}, BadgeImageLabel = { BadgeImage = {} } } }
	function main:WaitForChild(name) return self[name] end
	local tag = { Main = main }
	function tag:Destroy() self.Destroyed = true end
	return setmetatable(tag, { __newindex = function(self, key, value)
		rawset(self, key, value)
		if key == "Parent" then value.NameTag = self end
	end })
end
local p = player()
local changed
local unsubscribed = false
local equipped = setmetatable({
	Changed = function(callback)
		changed = callback
		return function() unsubscribed = true end
	end,
}, { __call = function() return 5 end })
dataResult = { Badges = { Equipped = equipped } }
tags.Create(p, p.Character)
local tag = p.Character.Root.NameTag
assert(tag.Main.Name.NameLabel.Text == p.DisplayName and not tag.Main.Badge.Visible)
assert(tag.Adornee == p.Character.Root and p.Character.Humanoid.DisplayDistanceType == "None")
tags.Bind(p)
assert(tag.Main.Badge.Visible and tag.Main.Badge.BadgeName.Text == "Badge", "loaded data refreshes tag")
changed(0)
assert(not tag.Main.Badge.Visible, "unequipping clears badge")
tags.Unbind(p)
assert(unsubscribed, "leave unsubscribes data callback")
data[p] = dataResult
tags.Create(p, p.Character)
assert(tag.Destroyed and p.Character.Root.NameTag.Main.Badge.Visible, "loaded data and replacement tag")

local leaving = player()
local before = leaving.Character
before.WaitForChild = function()
	leaving.Character = character()
	return {}
end
tags.Create(leaving, before)
assert(before.Root.NameTag == nil, "stale character cannot receive a name tag")
dataResult = nil
tags.Bind(player()) -- DataServiceTyped returns nil when loading is interrupted by leaving.
local late = player()
players.PlayerAdded:Fire(late)
players.PlayerRemoving:Fire(late)
late.Parent = nil
flush()
assert(late.Character.Root.NameTag == nil, "queued callbacks cannot revive a removed player")

-- Join, respawn, badge updates, and leave go through the actual manager handlers.
local managed = player()
dataResult = { Badges = { Equipped = equipped } }
data[managed] = dataResult
unsubscribed = false
players.PlayerAdded:Fire(managed)
players.PlayerAdded:Fire(managed)
flush()
assert(managed.CharacterAdded:Count() == 1 and managed.CharacterRemoving:Count() == 1,
	"duplicate joins cannot duplicate character listeners")
assert(managed.Character.Root.NameTag.Main.Badge.Visible, "manager creates the equipped badge on join")
local priorCharacter = managed.Character
managed.CharacterRemoving:Fire(priorCharacter)
managed.Character = character()
managed.CharacterAdded:Fire(managed.Character)
flush()
assert(managed.Character.Root.CollisionGroup == "Players" and managed.Character.Root.NameTag,
	"manager configures collisions and name tags after respawn")
changed(0)
assert(not managed.Character.Root.NameTag.Main.Badge.Visible, "manager keeps badge updates bound after respawn")
players.PlayerRemoving:Fire(managed)
assert(unsubscribed and managed.CharacterAdded:Count() == 0 and managed.CharacterRemoving:Count() == 0,
	"manager removes character listeners and badge subscription on leave")
local afterLeave = part()
managed.Character.DescendantAdded:Fire(afterLeave)
assert(afterLeave.CollisionGroup == "Default", "manager disconnects character descendants on leave")
print("Player manager: lifecycle, collision groups, name tags, badge updates, and cleanup passed")
