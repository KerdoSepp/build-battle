-- Sample the replicated snapshot together so attribute replication cannot replay
-- a fanfare on every property change or emit a burst of missed countdown ticks.
local RoundSoundCues = {}

function RoundSoundCues.new(userId)
	local previous
	local object = {}
	function object.Update(snapshot, now)
		local cues = {}
		local remaining = math.max(0, math.ceil(snapshot.EndsAt - now))
		if previous then
			local phaseChanged = snapshot.Phase ~= previous.Phase or snapshot.RoundId ~= previous.RoundId
			local timerChanged = phaseChanged or snapshot.EndsAt ~= previous.EndsAt
			if phaseChanged and snapshot.Phase == "Build" then table.insert(cues, "RoundStart")
			elseif snapshot.Phase == "Voting" and (phaseChanged or snapshot.Owner ~= previous.Owner) then
				table.insert(cues, if phaseChanged then "VotingStart" else "PlotReveal")
			elseif phaseChanged and snapshot.Phase == "Results" then
				table.insert(cues, if snapshot.Winner == userId then "Win" else "Results")
			elseif snapshot.Phase == "Lobby" then
				if snapshot.Mode == "Sandbox" and previous.Mode ~= "Sandbox" then table.insert(cues, "SandboxEnter")
				elseif phaseChanged or (previous.Mode == "Sandbox" and snapshot.Mode ~= "Sandbox") then table.insert(cues, "LobbyReturn") end
			end
			local active = snapshot.Phase == "Lobby" or (snapshot.Mode == "Round" and (snapshot.Phase == "Build" or snapshot.Phase == "Voting"))
			if active and not timerChanged and snapshot.EndsAt > 0 and remaining >= 1 and remaining <= 5 and remaining < previous.Remaining then
				table.insert(cues, "Countdown")
			end
		end
		snapshot.Remaining = remaining
		previous = snapshot
		return cues
	end
	return object
end

return RoundSoundCues
