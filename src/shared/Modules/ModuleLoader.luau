--!strict
-- Lifecycle utility used by both server and client loaders.

local ModuleLoader = {}

function ModuleLoader.create(roots: { Instance }, initialModules: { [string]: any }, context: string)
	local Loader = { Modules = table.clone(initialModules) }
	local started = false
	local starting = false
	local failure: string? = nil

	function Loader.Start()
		if failure then
			error(failure, 0)
		end
		if started or starting then
			return Loader.Modules
		end
		starting = true

		local modules: { ModuleScript } = {}
		local success, message = xpcall(function()
			local names: { [string]: boolean } = {}
			for _, root in roots do
				-- Direct service/controller entry points only; their children are dependencies.
				for _, child in root:GetChildren() do
					if child:IsA("ModuleScript") then
						assert(not names[child.Name] and Loader.Modules[child.Name] == nil,
							`Duplicate {context} module: {child.Name}`)
						names[child.Name] = true
						table.insert(modules, child)
					end
				end
			end
			table.sort(modules, function(a, b)
				local aPriority = a:GetAttribute("Priority") or math.huge
				local bPriority = b:GetAttribute("Priority") or math.huge
				return if aPriority == bPriority then a:GetFullName() < b:GetFullName() else aPriority < bPriority
			end)

			for _, moduleScript in modules do
				Loader.Modules[moduleScript.Name] = require(moduleScript)
			end
			for _, moduleScript in modules do
				local value = Loader.Modules[moduleScript.Name]
				if type(value) == "table" and type(value.Init) == "function" then
					value.Init()
				end
			end
			for _, moduleScript in modules do
				local value = Loader.Modules[moduleScript.Name]
				if type(value) == "table" and type(value.Start) == "function" then
					value.Start()
				end
			end
		end, debug.traceback)

		starting = false
		if not success then
			failure = tostring(message)
			error(failure :: string, 0)
		end
		started = true
		print(`[LOADER]: Loaded {#modules} {context} modules`)
		return Loader.Modules
	end

	return Loader
end

return ModuleLoader
