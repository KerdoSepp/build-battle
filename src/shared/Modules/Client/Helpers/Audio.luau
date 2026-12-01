--!strict

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local DEFAULT_PITCH_MIN = 0.95
local DEFAULT_PITCH_MAX = 1.05
local DEFAULT_MAX_CONCURRENT = 8
local LOAD_TIMEOUT = 30

export type Options = {
	Parent: Instance?,
	Pitch: number?,
	PitchMin: number?,
	PitchMax: number?,
	Volume: number?,
	MaxConcurrent: number?,
	Lifetime: number?,
}

local Audio = {}
local random = Random.new()
local active: { [Sound]: { Sound } } = {}
local stoppers: { [Sound]: () -> () } = {}
local runtime: Folder? = nil

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function setting(sound: Sound, options: any, name: string, default: number): number
	local value = options[name]
	if value == nil then value = sound:GetAttribute(name) end
	return if finite(value) then value else default
end

local function resolve(source: string | Sound): Sound?
	if typeof(source) == "Instance" then
		return if source:IsA("Sound") then source else nil
	end
	local sfx = SoundService:FindFirstChild("SFX")
	local template = sfx and sfx:FindFirstChild(source)
	if not template then template = SoundService:FindFirstChild(source) end
	return if template and template:IsA("Sound") then template else nil
end

local function getRuntime(): Folder
	if not runtime or runtime.Parent ~= SoundService then
		local folder = Instance.new("Folder")
		folder.Name = "LocalSFX"
		folder.Parent = SoundService
		runtime = folder
	end
	return runtime :: Folder
end

-- One-shot client effects. Pitch is PlaybackSpeed; omitted pitch varies automatically.
function Audio.Play(source: string | Sound, options: Options?): Sound?
	local template = resolve(source)
	if not template or not template.Archivable or template.SoundId == "" then return nil end
	local settings = options or {}
	local parent = settings.Parent
	if parent and (not (parent:IsA("BasePart") or parent:IsA("Attachment")) or not parent:IsDescendantOf(Workspace)) then return nil end
	local pitch = settings.Pitch
	if not finite(pitch) then
		local minimum = math.clamp(setting(template, settings, "PitchMin", DEFAULT_PITCH_MIN), 0.05, 4)
		local maximum = math.clamp(setting(template, settings, "PitchMax", DEFAULT_PITCH_MAX), 0.05, 4)
		if minimum > maximum then minimum, maximum = maximum, minimum end
		pitch = template.PlaybackSpeed * random:NextNumber(minimum, maximum)
	end
	local limit = math.clamp(math.floor(setting(template, settings, "MaxConcurrent", DEFAULT_MAX_CONCURRENT)), 1, 32)
	local queue = active[template] or {}
	-- Start every requested hit; replace the oldest voice when the limit is reached.
	while #queue >= limit do
		local oldest = table.remove(queue, 1)
		local stop = stoppers[oldest]
		if stop then stop() end
	end
	local sound = template:Clone()
	sound.Looped, sound.PlayOnRemove, sound.TimePosition = false, false, 0
	sound.PlaybackSpeed = math.clamp(pitch :: number, 0.05, 4)
	if settings.Volume ~= nil and finite(settings.Volume) then sound.Volume = math.clamp(settings.Volume, 0, 10) end
	for _, object in { sound, table.unpack(sound:GetDescendants()) } do
		for _, tag in object:GetTags() do object:RemoveTag(tag) end
		if object:IsA("LuaSourceContainer") then object:Destroy() end
	end
	local connections: { RBXScriptConnection } = {}
	local released = false
	local function release(destroy: boolean)
		if released then return end
		released = true
		stoppers[sound] = nil
		for _, connection in connections do connection:Disconnect() end
		local index = table.find(queue, sound)
		if index then table.remove(queue, index) end
		if #queue == 0 then active[template] = nil end
		if destroy then sound:Destroy() end
	end
	table.insert(connections, sound.Ended:Connect(function() release(true) end))
	table.insert(connections, sound.Stopped:Connect(function() release(true) end))
	table.insert(connections, sound.Destroying:Connect(function() release(false) end))
	stoppers[sound] = function() release(true) end
	table.insert(queue, sound)
	active[template] = queue
	sound.Parent = parent or getRuntime()
	local duration = if sound.TimeLength > 0 then sound.TimeLength / sound.PlaybackSpeed + 2 else LOAD_TIMEOUT
	Debris:AddItem(sound, math.clamp(setting(template, settings, "Lifetime", duration), 0.1, 300))
	sound:Play()
	return sound
end

function Audio.Preload(sources: { string | Sound })
	local sounds = {}
	for _, source in sources do
		local template = resolve(source)
		if template then table.insert(sounds, template) end
	end
	if #sounds > 0 then
		-- An unavailable asset must not interrupt gameplay or future play attempts.
		pcall(function() ContentProvider:PreloadAsync(sounds) end)
	end
end

function Audio.StopAll()
	local sounds = {}
	for _, queue in active do
		for _, sound in queue do table.insert(sounds, sound) end
	end
	for _, sound in sounds do
		local stop = stoppers[sound]
		if stop then stop() end
	end
end

return Audio
