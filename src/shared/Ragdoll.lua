-- Ragdoll: shared bits of the melee knockdown ragdoll.
-- The server makes the joints loose and throws the body (Combat.RagdollKnock); whoever owns
-- the body (the player's own client, or the server for dummies) stands it back up here.

local Ragdoll = {}

-- Where a body that lay on the ground should stand: on the ground below it, upright,
-- facing roughly the way it was lying
function Ragdoll.StandUpCFrame(root: BasePart, hum: Humanoid): CFrame
	local flat = Vector3.new(1, 0, 1)
	local look = root.CFrame.LookVector * flat
	if look.Magnitude < 0.2 then
		look = root.CFrame.UpVector * flat
	end
	if look.Magnitude < 0.2 then
		look = Vector3.new(0, 0, -1)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { root.Parent :: Instance }
	local hit = workspace:Raycast(root.Position + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), params)
	local y = if hit then hit.Position.Y + hum.HipHeight + root.Size.Y / 2 + 0.1 else root.Position.Y + 2
	local pos = Vector3.new(root.Position.X, y, root.Position.Z)
	return CFrame.lookAt(pos, pos + look.Unit)
end

return Ragdoll
