--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ReactionRig
-- Changing even a noncolliding limb on the live rig changes its inertia during
-- a tumble. Only pose a local, nonqueryable copy with an anchored root.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)

type Joint = AnimationConstraint | Motor6D
export type Channel = { name: string, source: Joint, visual: Joint }
export type Rig = {
	root: BasePart,
	channels: { Channel },
	leftFoot: BasePart?,
	rightFoot: BasePart?,
}

local ReactionRig = {}

local function isBodyItem(item: Instance): boolean
	return item:IsA("Accessory")
		or item:IsA("Clothing")
		or item:IsA("BodyColors")
		or item:IsA("Humanoid")
		or item.Name == "EquippedEquipment"
		or (item:IsA("BasePart") and item.Name ~= "ShieldBubble")
end

-- Measure the planted sole after the joints have posed. The previous
-- root transform still carries the feet until PreRender places the copy.
function ReactionRig.Sole(cf: CFrame, size: Vector3): number
	local extent = math.abs(cf.RightVector.Y) * size.X
		+ math.abs(cf.UpVector.Y) * size.Y
		+ math.abs(cf.LookVector.Y) * size.Z
	return cf.Position.Y - 0.5 * extent
end

function ReactionRig.Create(owner: Trove.Trove, character: Model): Rig?
	local archivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = archivable
	if not copy then
		return nil
	end
	owner:Add(copy)
	copy.Name = "KnockbackPose"
	local root = copy:FindFirstChild("HumanoidRootPart")
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		return nil
	end
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.BreakJointsOnDeath = false
	humanoid:ClearAllChildren()
	for _, item in copy:GetChildren() do
		if not isBodyItem(item) then
			item:Destroy()
		end
	end
	local channels: { Channel } = {}
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = item == root
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
		elseif item:IsA("Motor6D") or item:IsA("AnimationConstraint") then
			local source = character:FindFirstChild(item.Name, true)
			if source and (source:IsA("AnimationConstraint") or source:IsA("Motor6D")) then
				table.insert(channels, { name = item.Name, source = source, visual = item })
			end
		elseif
			item:IsA("LuaSourceContainer")
			or item:IsA("Sound")
			or item:IsA("LayerCollector")
			or item:IsA("Trail")
			or item:IsA("ParticleEmitter")
			or item:IsA("BodyMover")
			or item:IsA("VectorForce")
			or item:IsA("LinearVelocity")
			or item:IsA("Highlight")
		then
			item:Destroy()
		end
	end

	local hidden: { [BasePart | Decal]: number } = {}
	for _, item in character:GetChildren() do
		if isBodyItem(item) then
			if item:IsA("BasePart") then
				hidden[item] = item.LocalTransparencyModifier
			end
			for _, child in item:GetDescendants() do
				if child:IsA("BasePart") or child:IsA("Decal") then
					hidden[child] = child.LocalTransparencyModifier
				end
			end
		end
	end
	owner:Add(function()
		for part, transparency in hidden do
			if part.Parent and part.LocalTransparencyModifier == 1 then
				part.LocalTransparencyModifier = transparency
			end
		end
	end)
	copy.Parent = workspace
	-- Parenting a Humanoid can switch torso collision back on. Clear it in
	-- the same task, before the first physics step or spatial query.
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide = false
			item.CanQuery = false
		end
	end
	for part in hidden do
		part.LocalTransparencyModifier = 1
	end
	local highlight = character:FindFirstChild("CombatHitFlash")
	if highlight and highlight:IsA("Highlight") then
		highlight.Adornee = copy
	end
	-- Immunity can outlast a short Shield slide, or arrive after the rig was cloned.
	local outline = character:FindFirstChild("KnockbackImmunity")
	if outline and outline:IsA("Highlight") then
		outline.Adornee = copy
		owner:Add(function()
			if outline.Parent and outline.Adornee == copy then
				outline.Adornee = character
			end
		end)
	end
	-- A late block can arrive after the bubble has closed. Its fallback
	-- Shield face or torso is hidden by this pose. The live shell stays visible.
	local block = character:FindFirstChild("ShieldImpactFlash")
	if block and block:IsA("Highlight") then
		local part = block.Adornee
		if part and part:IsA("BasePart") and hidden[part] ~= nil then
			block.Adornee = copy:FindFirstChild(part.Name, true) or copy
		end
	end
	local left = copy:FindFirstChild("LeftFoot")
	local right = copy:FindFirstChild("RightFoot")
	return {
		root = root,
		channels = channels,
		leftFoot = if left and left:IsA("BasePart") then left else nil,
		rightFoot = if right and right:IsA("BasePart") then right else nil,
	}
end

return table.freeze(ReactionRig)
