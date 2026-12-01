--!strict
-- Client-only UI lifecycle helper.

local UiLoader = {}

local function getPriority(moduleScript: ModuleScript): number
	local priority = moduleScript:GetAttribute("Priority")
	return if type(priority) == "number" then priority else math.huge
end

function UiLoader.create(roots: { Instance })
	local Ui = { Modules = {} :: { [string]: any } }
	local orderedModules: { ModuleScript } = {}
	local initialized = false
	local initializing = false
	local started = false
	local starting = false
	local failure: string? = nil

	function Ui.Init()
		if failure then
			error(failure, 0)
		end
		if initialized or initializing then
			return Ui.Modules
		end
		initializing = true

		local success, message = xpcall(function()
			local names: { [string]: boolean } = {}
			for _, root in roots do
				for _, descendant in root:GetDescendants() do
					if descendant:IsA("ModuleScript") then
						assert(not names[descendant.Name],
							`Duplicate UI module name "{descendant.Name}" at {descendant:GetFullName()}`)
						names[descendant.Name] = true
						table.insert(orderedModules, descendant)
					end
				end
			end
			table.sort(orderedModules, function(a, b)
				local aPriority = getPriority(a)
				local bPriority = getPriority(b)
				return if aPriority == bPriority then a:GetFullName() < b:GetFullName() else aPriority < bPriority
			end)

			-- Match RV Lost Recode: require all UI modules before initializing any.
			for _, moduleScript in orderedModules do
				Ui.Modules[moduleScript.Name] = require(moduleScript)
			end
			for _, moduleScript in orderedModules do
				local value = Ui.Modules[moduleScript.Name]
				if type(value) == "function" then
					value()
				elseif type(value) == "table" and type(value.Init) == "function" then
					value.Init()
				end
			end
		end, debug.traceback)

		initializing = false
		if not success then
			failure = tostring(message)
			error(failure :: string, 0)
		end
		initialized = true
		return Ui.Modules
	end

	function Ui.Start()
		Ui.Init()
		if started or starting or not initialized then
			return Ui.Modules
		end
		starting = true

		local success, message = xpcall(function()
			for _, moduleScript in orderedModules do
				local value = Ui.Modules[moduleScript.Name]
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
		print(`[UI]: Loaded {#orderedModules} UI modules`)
		return Ui.Modules
	end

	return Ui
end

return UiLoader
