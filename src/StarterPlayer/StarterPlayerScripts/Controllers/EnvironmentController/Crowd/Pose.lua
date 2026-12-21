--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/EnvironmentController/Crowd/Pose
-- Pose the anchored spectator parts locally, using the authored posture as the rest pose.

local Pose = {}

type Piece = {
	part: BasePart,
	rest: CFrame,
	last: CFrame?,
}
type Group = { Piece }
type Shoulder = { pivot: CFrame, rest: CFrame, pieces: Group }
export type Fan = {
	body: Group,
	head: Group,
	left: Shoulder,
	right: Shoulder,
	waist: CFrame,
	neck: CFrame,
	action: "Clap" | "Wave" | "Cheer" | "Idle",
	side: number,
	start: number,
	duration: number,
	speed: number,
}

local ARM = { Arm = true, Sleeve = true, Cuff = true }
local FLAG = { Pole = true, Pennant = true, Sun = true, Edging = true }
local TORSO = { Tunic = true, Sash = true, Clasp = true, Collar = true }
local LEGS = { Thigh = true, Boot = true, Leg = true, Shin = true, Belt = true }

local function shoulder(): Shoulder
	return { pivot = CFrame.identity, rest = CFrame.identity, pieces = {} }
end

function Pose.create(model: Model, now: number, random: Random): Fan?
	local torso = model.PrimaryPart
	local head = model:FindFirstChild("Head")
	if not torso or not head or not head:IsA("BasePart") then
		return nil
	end
	local body: Group = {}
	local hair: Group = {}
	local left, right = shoulder(), shoulder()
	local scale = torso.Size.Y / 1.95
	local base = torso.CFrame
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") or LEGS[part.Name] then
			continue
		end
		local group = hair
		if ARM[part.Name] then
			-- Each side uses the same part names. The sleeve is centered just below its joint.
			local arm = if base:PointToObjectSpace(part.Position).X < 0 then left else right
			if part.Name == "Sleeve" then
				arm.rest = part.CFrame * CFrame.new(0, 0.17 * scale, 0)
				arm.pivot = CFrame.new(arm.rest.Position) * base.Rotation
			end
			group = arm.pieces
		elseif FLAG[part.Name] then
			group = right.pieces
		elseif TORSO[part.Name] then
			group = body
		end
		table.insert(group, { part = part, rest = part.CFrame })
	end
	if left.rest == CFrame.identity or right.rest == CFrame.identity then
		return nil
	end

	local raisedLeft = left.rest.UpVector.Y < 0
	local raisedRight = right.rest.UpVector.Y < 0
	local roll = random:NextNumber()
	local action: "Clap" | "Wave" | "Cheer" | "Idle"
	if model:GetAttribute("Pose") == "banner" then
		action = "Wave"
	elseif roll < 0.2 then
		action = "Idle"
	elseif raisedLeft or raisedRight then
		action = if raisedLeft and raisedRight then "Cheer" else "Wave"
	elseif roll < 0.74 then
		action = "Clap"
	else
		action = "Cheer"
	end
	return {
		body = body,
		head = hair,
		left = left,
		right = right,
		waist = base * CFrame.new(0, -0.65 * scale, 0),
		neck = base * CFrame.new(0, 0.95 * scale, 0),
		action = action,
		side = if raisedRight then 1 else -1,
		start = now,
		duration = random:NextNumber(2.4, 4.8),
		speed = random:NextNumber(0.83, 1.18),
	}
end

local function move(group: Group, delta: CFrame, parts: { BasePart }, frames: { CFrame })
	for _, piece in group do
		local frame = delta * piece.rest
		piece.last = frame
		table.insert(parts, piece.part)
		table.insert(frames, frame)
	end
end

local function gesture(
	fan: Fan,
	arm: Shoulder,
	side: number,
	t: number,
	weight: number,
	energy: number
): CFrame
	local target = arm.rest
	if fan.action == "Clap" then
		-- Close the hands in front of the chest, with a quick contact and slower release.
		local opening = (0.5 + 0.5 * math.cos(t * 13)) ^ 1.5
		target = arm.pivot * CFrame.Angles(1.32, 0, side * (opening * 0.64 - 0.63))
	elseif fan.action == "Cheer" then
		local lift = 2.34 + 0.37 * math.sin(t * 8.2)
		target = arm.pivot * CFrame.Angles(-0.36, 0, side * lift)
	elseif fan.action == "Wave" and side == fan.side then
		target = arm.pivot * CFrame.Angles(-0.46, 0, side * (2.59 + 0.31 * math.sin(t * 6.7)))
	end
	if energy > 0.01 then
		-- Keep some fans clapping while their neighbours throw both hands up.
		if fan.action == "Clap" and fan.speed < 1 then
			target *= CFrame.Angles(0.42 * energy, 0, 0)
		else
			local lift = 2.63 + 0.31 * math.sin(t * 10)
			local rally = arm.pivot * CFrame.Angles(-0.48, 0, side * lift)
			target = target:Lerp(rally, energy)
		end
	end
	return arm.rest:Lerp(target, weight) * arm.rest:Inverse()
end

function Pose.draw(fan: Fan, now: number, parts: { BasePart }, frames: { CFrame }, energy: number)
	local age = now - fan.start
	local t = age * fan.speed
	local blend = math.min(1, age / 0.42, (fan.duration - age) / 0.42)
	local weight = blend * blend * (3 - 2 * blend)
	local nod = math.sin(t * 4.1)
	local lean = if fan.action == "Cheer" then math.sin(t * 8.2) * 0.09 else nod * 0.045
	lean += energy * (math.sin(t * 10) * 0.08 - 0.09)
	local sway = math.sin(t * 3.2) * 0.065
	local body = fan.waist * CFrame.Angles(lean * weight, 0, sway * weight) * fan.waist:Inverse()
	local head = fan.neck
		* CFrame.Angles(0.08 * nod * weight, 0.24 * math.sin(t * 2.2) * weight, 0)
		* fan.neck:Inverse()
	move(fan.body, body, parts, frames)
	move(fan.head, body * head, parts, frames)
	move(fan.left.pieces, body * gesture(fan, fan.left, -1, t, weight, energy), parts, frames)
	move(fan.right.pieces, body * gesture(fan, fan.right, 1, t, weight, energy), parts, frames)
end

function Pose.restore(fan: Fan)
	for _, group in { fan.body, fan.head, fan.left.pieces, fan.right.pieces } do
		for _, piece in group do
			if piece.last and piece.part.CFrame:FuzzyEq(piece.last, 0.0001) then
				piece.part.CFrame = piece.rest
			end
		end
	end
end

return table.freeze(Pose)
