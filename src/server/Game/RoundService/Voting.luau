--!strict

local Voting = {}

function Voting.Set(votes, voterId: number, rating: number)
	-- A changed rating replaces the previous vote; it never creates another vote.
	votes[voterId] = rating
end

function Voting.RemoveVoter(entries, voterId: number)
	for _, entry in entries do entry.Votes[voterId] = nil end
end

return Voting
