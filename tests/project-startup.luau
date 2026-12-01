-- Exercise the real bootstraps/loaders against the hierarchy emitted by Rojo.
-- Feature lifecycles and Data are stubs; their behavior has separate suites.
local function node(name, className, parent, source)
	local object = { Name = name, ClassName = className, Parent = parent, Source = source, Children = {} }
	if parent then parent[name] = object; table.insert(parent.Children, object) end
	function object:WaitForChild(childName)
		local child = self[childName]
		assert(child, `Missing {self:GetFullName()}.{childName}`)
		return child
	end
	function object:GetChildren() return self.Children end
	function object:GetAttribute() return nil end
	function object:IsA(class) return self.ClassName == class end
	function object:GetFullName() return if parent then parent:GetFullName() .. "." .. name else name end
	function object:GetDescendants()
		local descendants = {}
		for _, child in self.Children do
			table.insert(descendants, child)
			for _, descendant in child:GetDescendants() do table.insert(descendants, descendant) end
		end
		return descendants
	end
	return object
end

local function verifyStartup(buildTree, factories)
	for _, side in { "server", "client" } do
		local tree = buildTree()
		local storage, server = tree.ReplicatedStorage, tree.ServerScriptService.Server
		local shared = storage:WaitForChild("Shared")
		assert(storage and server and server:IsA("Folder"))
		assert(server.Start:IsA("Script") and server.Loader:IsA("ModuleScript"))
		assert(shared:IsA("Folder") and not storage.Place and not tree.ServerScriptService.Place)
		for _, child in storage:GetChildren() do
			assert(child.Name == "Shared" or child.Name == "Ui" or child.Name == "Packages",
				`Source leaked into ReplicatedStorage root: {child.Name}`)
		end
		assert(storage.Ui:IsA("ModuleScript"))
		assert(shared.Modules.Client.Helpers.ContextActionUtility, "Client input helper is not under Client.Helpers")
		assert(storage.Ui.Helpers.qDevice and storage.Ui.Helpers.UiLoader, "UI helpers are not under Ui.Helpers")
		assert(not shared.Modules.ContextActionUtility and not shared.Modules.qDevice,
			"Client-only helpers remain in shared module roots")
		local cache, loaded, lifecycleCalls = {}, {}, {}
		cache[shared.Data] = { server = {}, client = {} }
		local function execute(object)
			assert(not loaded[object], `Repeated execution: {object:GetFullName()}`)
			loaded[object] = true
			local factory = assert(factories[object.Source], object.Source)
			local env = setmetatable({
				script = object,
				game = { GetService = function(_, name) return tree:WaitForChild(name) end },
				require = function(dependency)
					assert(dependency and dependency:IsA("ModuleScript"), "Invalid require")
					if cache[dependency] == nil then
						if factories[dependency.Source] then
							cache[dependency] = execute(dependency)
						else
							local calls = { Init = 0, Start = 0 }
							lifecycleCalls[dependency] = calls
							cache[dependency] = {
								Init = function() calls.Init += 1 end,
								Start = function() calls.Start += 1 end,
							}
						end
					end
					return cache[dependency]
				end,
			}, { __index = getfenv() })
			setfenv(factory, env)
			return factory()
		end
		local bootstrap = if side == "server" then server.Start else tree.StarterPlayer.StarterPlayerScripts.Client
		execute(bootstrap)
		local loaderNode = if side == "server" then server.Loader else shared.Modules.Loader.Loader
		local loader = assert(cache[loaderNode], "Bootstrap did not start the loader")
		loader.Start()
		assert(loader.Modules.Data == cache[shared.Data][side])
		local root = if side == "server" then server.Game else shared.Modules.Client
		for _, feature in root:GetChildren() do
			if feature:IsA("ModuleScript") then
				assert(loader.Modules[feature.Name] == cache[feature], `Feature not loaded: {feature.Name}`)
			end
		end
		if side == "client" then
			assert(loader.Modules.Helpers == nil, "Client helper folder must not be auto-started")
			assert(cache[shared.Modules.Client.Helpers.ContextActionUtility] == nil,
				"Nested client helpers must only load through their owning controllers")
			assert(loader.Modules.Ui == cache[storage.Ui], "Client did not start the unified UI")
			for _, module in storage.Ui:GetDescendants() do
				if module:IsA("ModuleScript") then assert(cache[module], `UI module skipped: {module.Name}`) end
			end
		end
		for module, calls in lifecycleCalls do
			assert(calls.Init == 1 and calls.Start == 1, `Duplicate/missing lifecycle: {module:GetFullName()}`)
		end
	end
	print("Single-place Rojo hierarchy, server/client bootstraps, feature discovery, and UI startup passed")
end
