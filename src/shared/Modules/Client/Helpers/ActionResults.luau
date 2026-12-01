local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Packages.signal)
local Network = require(ReplicatedStorage.Shared.Network.Client)

-- Blink SingleAsync events have one receiver. Fan out locally for build/vote UI.
local ActionResults = { Received = Signal.new() }
Network.ActionResult.On(function(result) ActionResults.Received:Fire(result) end)

return ActionResults
