--!strict
-- ReplicatedStorage/Shared/SwordContact
-- A visual reference to a sampled limb or guard. Never used to decide whether a swing hit.

local Types = require(script.Parent.Types)
local SwordContact = {}

function SwordContact.Sample(
	part: BasePart,
	pose: CFrame,
	point: Vector3,
	radius: number?
): Types.SwordContact
	local localPoint = pose:PointToObjectSpace(point)
	if radius then
		return { part = part, offset = localPoint / math.max(radius, localPoint.Magnitude) }
	end
	local offset = localPoint / (part.Size * 0.5)
	return { part = part, offset = offset:Max(-Vector3.one):Min(Vector3.one) }
end

-- Only relay the two recognized fields, even for a report queued before activation.
-- Missing, stale or malformed data falls back to the ordinary impact location.
function SwordContact.Validate(
	character: Model,
	raw: unknown,
	blocked: boolean?
): Types.SwordContact?
	if type(raw) ~= "table" then
		return nil
	end
	local value = raw :: { [string]: unknown }
	local part, offset = value.part, value.offset
	if
		typeof(part) ~= "Instance"
		or not part:IsA("BasePart")
		or part.Parent ~= character
		or part.Name == "HumanoidRootPart"
		or typeof(offset) ~= "Vector3"
		or not (math.abs(offset.X) <= 1 and math.abs(offset.Y) <= 1 and math.abs(offset.Z) <= 1)
	then
		return nil
	end
	-- Queued reports have no result yet. Recheck against the accepted outcome
	-- so a late guard transition cannot put a body strike on a bubble or vice versa.
	local bubble = part.Name == "ShieldBubble"
	if blocked ~= nil and blocked ~= bubble then
		return nil
	end
	if bubble then
		if
			not part:IsA("Part")
			or part.Shape ~= Enum.PartType.Ball
			or offset.Magnitude > 1.0001
		then
			return nil
		end
	else
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid:GetBodyPartR15(part) == Enum.BodyPartR15.Unknown then
			return nil
		end
	end
	return { part = part, offset = offset }
end

function SwordContact.Position(contact: Types.SwordContact): Vector3
	return contact.part.CFrame * (contact.offset * contact.part.Size * 0.5)
end

return table.freeze(SwordContact)
