local Rig = {}

local function getJointParts(joint)
	if joint:IsA("Motor6D") then return joint.Part0, joint.Part1, joint.C1 end
	if joint:IsA("AnimationConstraint") then
		local a, b = joint.Attachment0, joint.Attachment1
		if a and b then return a.Parent, b.Parent, b.CFrame end
	end
	return nil, nil, nil
end

local function findSocket(descendants, first, second)
	for _, socket in descendants do
		if not socket:IsA("BallSocketConstraint") then continue end
		local a, b = socket.Attachment0, socket.Attachment1
		if a and b and ((a.Parent == first and b.Parent == second) or (a.Parent == second and b.Parent == first)) then
			return socket
		end
	end
	return nil
end

function Rig.Create(character, root)
	local rig = { Joints = {}, Sockets = {}, Parts = {}, Instances = {} }
	local bodyParts = {}
	local pairsSeen = {}
	local descendants = character:GetDescendants()
	for _, joint in descendants do
		if not (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) or not joint.Enabled then continue end
		local first, second, secondFrame = getJointParts(joint)
		-- Leave the root joint intact, and never detach tools or accessories.
		if not first or not second or not first:IsA("BasePart") or not second:IsA("BasePart")
			or first.Parent ~= character or second.Parent ~= character
			or first == root or second == root then continue end
		table.insert(rig.Joints, joint)
		bodyParts[first], bodyParts[second] = true, true
		-- Converted rigs can contain both joint types for the same limb.
		if pairsSeen[first] and pairsSeen[first][second] then continue end
		pairsSeen[first], pairsSeen[second] = pairsSeen[first] or {}, pairsSeen[second] or {}
		pairsSeen[first][second], pairsSeen[second][first] = true, true
		local existing = findSocket(descendants, first, second)
		if existing then
			table.insert(rig.Sockets, { Constraint = existing, Enabled = existing.Enabled })
			continue
		end
		local pivot = second.CFrame * secondFrame
		local a = Instance.new("Attachment")
		a.Name, a.CFrame = "RagdollJoint", first.CFrame:ToObjectSpace(pivot)
		a.Parent = first
		local b = Instance.new("Attachment")
		b.Name, b.CFrame = "RagdollJoint", secondFrame
		b.Parent = second
		local socket = Instance.new("BallSocketConstraint")
		socket.Name = "RagdollSocket"
		socket.Enabled = false
		socket.Attachment0, socket.Attachment1 = a, b
		socket.LimitsEnabled, socket.UpperAngle = true, 65
		socket.TwistLimitsEnabled = true
		socket.TwistLowerAngle, socket.TwistUpperAngle = -45, 45
		socket.Parent = first
		table.insert(rig.Instances, socket)
		table.insert(rig.Instances, a)
		table.insert(rig.Instances, b)
		table.insert(rig.Sockets, { Constraint = socket, Enabled = false })
	end
	if #rig.Joints == 0 then return nil end
	for part in bodyParts do
		table.insert(rig.Parts, { Part = part, CanCollide = part.CanCollide })
		part.CanCollide = true
	end
	-- Limbs collide with the world, without fighting the rest of their own rig.
	local parts = { root }
	for part in bodyParts do table.insert(parts, part) end
	for index, first in parts do
		for other = index + 1, #parts do
			local constraint = Instance.new("NoCollisionConstraint")
			constraint.Name = "RagdollNoCollision"
			constraint.Part0, constraint.Part1 = first, parts[other]
			constraint.Parent = first
			table.insert(rig.Instances, constraint)
		end
	end
	return rig
end

function Rig.SetEnabled(rig, enabled)
	for _, joint in rig.Joints do
		if joint.Parent then joint.Enabled = not enabled end
	end
	for _, saved in rig.Sockets do
		if saved.Constraint.Parent then saved.Constraint.Enabled = if enabled then true else saved.Enabled end
	end
end

function Rig.GetBodies(character)
	local bodies, seen = {}, {}
	for _, part in character:GetDescendants() do
		if not part:IsA("BasePart") or part.Anchored then continue end
		local body = part.AssemblyRootPart or part
		if not seen[body] then
			seen[body] = true
			table.insert(bodies, body)
		end
	end
	return bodies
end

function Rig.Destroy(rig)
	Rig.SetEnabled(rig, false)
	for _, saved in rig.Parts do
		if saved.Part.Parent then saved.Part.CanCollide = saved.CanCollide end
	end
	for _, instance in rig.Instances do instance:Destroy() end
end

return Rig
