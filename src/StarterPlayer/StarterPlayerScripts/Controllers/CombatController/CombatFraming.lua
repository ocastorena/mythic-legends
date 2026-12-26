--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/CombatFraming
-- Pan within the current view. The local fighter takes priority at close zoom.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local tuning = runtime.impactCamera.framing

local CombatFraming = {}

export type State = {
	opponent: Model?,
	defending: boolean,
	age: number,
	hold: number,
	offset: Vector3,
}

function CombatFraming.new(): State
	return { opponent = nil, defending = false, age = 0, hold = 0, offset = Vector3.zero }
end

local function weight(state: State): number
	local t = math.clamp((state.age - state.hold) / tuning.returnSeconds, 0, 1)
	return 1 - t * t * (3 - 2 * t)
end

function CombatFraming.Contact(state: State, opponent: Model, blocked: boolean, defending: boolean)
	-- A sweep can confirm several targets. Prefer a launch over a block,
	-- and always give a hit on the local player priority.
	local hold = if blocked then tuning.blockHoldSeconds else tuning.hitHoldSeconds
	if
		state.opponent
		and state.age < tuning.contactGroupSeconds
		and not defending
		and (state.defending or hold <= state.hold)
	then
		return
	end
	-- A second hit can interrupt the return. Start from the visible position.
	local remaining = weight(state)
	state.offset *= remaining
	state.opponent = opponent
	state.defending = defending
	state.age = 0
	state.hold = hold
end

-- Positions are in camera space, looking down -Z. At the chosen zoom, each
-- fighter's depth and body size set how far we can pan and keep them visible.
function CombatFraming.Fit(
	viewport: Vector2,
	fov: number,
	home: Vector3,
	away: Vector3,
	homeHeight: number,
	awayHeight: number
): Vector3
	if viewport.X < 1 or viewport.Y < 1 or home.Z >= 0 then
		return Vector3.zero
	end
	local aspect = viewport.X / viewport.Y
	-- Foreshortening already keeps distant launches close to screen center.
	local depthScale = if away.Z < home.Z then home.Z / away.Z else 1
	local gap = away * depthScale - home
	local x = gap.X * tuning.opponentWeight
	local y = gap.Y * tuning.opponentWeight
	-- A small over-the-shoulder view separates silhouettes along the sight line.
	local separation = Vector2.new(gap.X, gap.Y).Magnitude
	local overlap = math.clamp(1 - separation / (homeHeight + awayHeight), 0, 1)
	x += tuning.shoulderStuds * overlap * math.min(1, math.abs(away.Z - home.Z) / 8)
	local slope = math.tan(math.rad(fov * 0.5))
	local function margins(point: Vector3, height: number): (number, number)
		local half = -point.Z * slope
		return math.max(0, half * aspect - height * 0.65) * tuning.safeWidth,
			math.max(0, half - height) * tuning.safeHeight
	end
	-- Try to keep the opponent visible, then protect the local fighter even
	-- when a long launch carries the opponent past the edge of the viewport.
	local side, lift = margins(away, awayHeight)
	x = math.clamp(x, away.X - side, away.X + side)
	y = math.clamp(y, away.Y - lift, away.Y + lift)
	side, lift = margins(home, homeHeight)
	x = math.clamp(x, home.X - side, home.X + side)
	y = math.clamp(y, home.Y - lift, home.Y + lift)
	return Vector3.new(
		math.clamp(x, -tuning.maxSideStuds, tuning.maxSideStuds),
		math.clamp(y, -tuning.maxLiftStuds, tuning.maxLiftStuds),
		0
	)
end

local function fighter(model: Model?): (BasePart?, number)
	if model and model:IsDescendantOf(workspace) then
		local root = model:FindFirstChild("HumanoidRootPart")
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			-- Stable through crouches, sword swings and oversized accessories.
			return root, math.clamp(humanoid.HipHeight + root.Size.Y * 0.5, 2.5, 5)
		end
	end
	return nil, 0
end

function CombatFraming.Step(state: State, character: Model, camera: Camera, dt: number): Vector3
	local view = camera.CFrame
	local home, h1 = fighter(character)
	local away, h2 = fighter(state.opponent)
	if
		home
		and away
		and (home.Position - away.Position).Magnitude <= tuning.maxSeparationStuds
		and view:PointToObjectSpace(away.Position).Z < 0
		and state.age < state.hold
	then
		local lead = (away.AssemblyLinearVelocity - home.AssemblyLinearVelocity)
			* tuning.leadSeconds
		if lead.Magnitude > tuning.maxLeadStuds then
			lead = lead.Unit * tuning.maxLeadStuds
		end
		local goal = CombatFraming.Fit(
			camera.ViewportSize,
			camera.FieldOfView,
			view:PointToObjectSpace(home.Position),
			view:PointToObjectSpace(away.Position + lead),
			h1,
			h2
		)
		local alpha = 1 - math.exp(-dt / tuning.responseSeconds)
		state.offset = state.offset:Lerp(goal, alpha)
	else
		-- Stop following immediately. Ease out the last offset without chasing
		-- a despawned, teleported or now behind-camera opponent.
		state.opponent = nil
		state.hold = math.min(state.hold, state.age)
	end
	state.age += dt
	return state.offset * weight(state)
end

return table.freeze(CombatFraming)
