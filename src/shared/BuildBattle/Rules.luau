--!strict

local Rules = {}

function Rules.IsFinite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

function Rules.IsInteger(value: any): boolean
	return Rules.IsFinite(value) and value % 1 == 0
end

function Rules.ValidCell(cell: Vector3, columns: number, depth: number, layers: number): boolean
	return Rules.IsInteger(cell.X) and Rules.IsInteger(cell.Y) and Rules.IsInteger(cell.Z)
		and cell.X >= 0 and cell.X < columns and cell.Y >= 0 and cell.Y < layers
		and cell.Z >= 0 and cell.Z < depth
end

function Rules.Key(cell: Vector3): string
	return `{cell.X},{cell.Y},{cell.Z}`
end

function Rules.LocalPosition(cell: Vector3, columns: number, depth: number, size: number, groundHeight: number): Vector3
	return Vector3.new((cell.X - (columns - 1) / 2) * size,
		groundHeight / 2 + (cell.Y + 0.5) * size, (cell.Z - (depth - 1) / 2) * size)
end

function Rules.CellFromHit(position: Vector3, normal: Vector3, columns: number, depth: number, size: number, groundHeight: number): Vector3
	local point = position + normal * 0.02
	return Vector3.new(math.floor((point.X + columns * size / 2) / size),
		math.floor((point.Y - groundHeight / 2) / size), math.floor((point.Z + depth * size / 2) / size))
end

function Rules.ValidStyle(material: any, transparency: any, tint: any, materials: { string }): boolean
	if type(material) ~= "string" or not table.find(materials, material) then return false end
	if not Rules.IsFinite(transparency) or transparency < 0 or transparency > 1 then return false end
	if typeof(tint) ~= "Vector3" then return false end
	for _, component in { tint.X, tint.Y, tint.Z } do
		if not Rules.IsFinite(component) or component < 0 or component > 1 then return false end
	end
	return true
end

function Rules.CanVote(phase: string, now: number, deadline: number, roundId: number, expectedRound: number,
	voterId: number, ownerId: number, expectedOwner: number, participant: boolean, rating: any): boolean
	return phase == "Voting" and now < deadline and roundId == expectedRound
		and participant and voterId ~= ownerId and ownerId == expectedOwner
		and Rules.IsInteger(rating) and rating >= 1 and rating <= 5
end

-- Average ratings keep plots comparable if a voter leaves midway through the tour.
-- Empty builds are ineligible. One random tie-break chooses a single winner.
function Rules.Winner(entries, randomIndex: (number) -> number)
	local bestScore = -1
	local candidates = {}
	for _, entry in entries do
		if entry.Eligible and entry.BlockCount > 0 then
			local total, count = 0, 0
			for _, rating in entry.Votes do total += rating; count += 1 end
			local score = if count > 0 then total / count else 0
			if score > bestScore then bestScore = score; table.clear(candidates) end
			if score == bestScore then table.insert(candidates, entry) end
		end
	end
	if #candidates == 0 then return nil, 0 end
	return candidates[randomIndex(#candidates)], bestScore
end

return table.freeze(Rules)
