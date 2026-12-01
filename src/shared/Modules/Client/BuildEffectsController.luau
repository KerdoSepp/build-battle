local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BlockVisuals = require(script.Parent.BuildController.BlockVisuals)
local BlockEffects = require(script.Parent.BuildController.BlockEffects)

local BuildEffectsController = {}
local watchers = {}
local effects
local plots
local started = false

local function unwatch(plot)
	local watcher = watchers[plot]
	if not watcher then return end
	watchers[plot] = nil
	for _, connection in watcher.Connections do connection:Disconnect() end
	for _, record in watcher.Blocks do if record.Cancel then record.Cancel() end end
end

local function watch(plot)
	if watchers[plot] then return end
	local watcher = { Connections = {}, Blocks = {} }
	watchers[plot] = watcher
	task.spawn(function()
		local blocks = plot:WaitForChild("Blocks", 10)
		if not blocks or watchers[plot] ~= watcher or plot.Parent ~= plots then return end
		local function added(block, animate)
			if not block:IsA("Part") or watcher.Blocks[block] then return end
			local record = { Snapshot = BlockVisuals.Snapshot(block) }
			watcher.Blocks[block] = record
			if animate then
				task.defer(function()
					if watchers[plot] ~= watcher or watcher.Blocks[block] ~= record or block.Parent ~= blocks then return end
					record.Snapshot = BlockVisuals.Snapshot(block)
					record.Cancel = effects.Place(block)
				end)
			end
		end
		table.insert(watcher.Connections, blocks.ChildAdded:Connect(function(block) added(block, true) end))
		table.insert(watcher.Connections, blocks.ChildRemoved:Connect(function(block)
			local record = watcher.Blocks[block]
			if not record then return end
			watcher.Blocks[block] = nil
			if record.Cancel then record.Cancel() end
			-- A destroyed plot is round cleanup, not hundreds of individual deletes.
			if plot.Parent == plots and blocks.Parent == plot then effects.Delete(record.Snapshot, block) end
		end))
		for _, block in blocks:GetChildren() do added(block, false) end
	end)
end

local function startEffects()
	local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Block")
	effects = BlockEffects.new(template)
	plots = Workspace:WaitForChild("Game"):WaitForChild("Plots")
	plots.ChildAdded:Connect(watch)
	plots.ChildRemoved:Connect(unwatch)
	for _, plot in plots:GetChildren() do watch(plot) end
end

function BuildEffectsController.Start()
	if started then return end
	started = true
	-- Replication/streaming waits must not hold up the other client features.
	task.spawn(startEffects)
end

return BuildEffectsController
