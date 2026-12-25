--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/CombatFraming
-- Fit both fighters in the player's current view without changing its orientation.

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
	widen: number,
}

function CombatFraming.new(): State
	return { opponent = nil, defending = false, age = 0, hold = 0, offset = Vector3.zero, widen = 0 }
end

local function weight(state: State): number
	local t = math.clamp((state.age - state.hold) / tuning.returnSeconds, 0, 1)
	return 1 - t * t * (3 - 2 * t)
end

function CombatFraming.Contact(state: State, opponent: Model, blocked: boolean, defending: boolean)
	-- A sweep can confirm several targets. Prefer a launch over a slide,
	-- and always give a hit on the local player priority.
	local hold = if blocked then tuning.blockHoldSeconds else tuning.hitHoldSeconds
	if
		state.opponent
		and state.age < runtime.hitStop.durationSeconds
		and not defending
		and (state.defending or hold <= state.hold)
	then
		return
	end
	-- A second hit can interrupt the return. Start from the visible position.
	local remaining = weight(state)
	state.offset *= remaining
	state.widen *= remaining
	state.opponent = opponent
	state.defending = defending
	state.age = 0
	state.hold = hold
end

-- Positions are in camera space, looking down -Z. At each fighter's own
-- depth, fit a padded body inside the horizontal AND vertical screen margins.
function CombatFraming.Fit(
	viewport: Vector2,
	fov: number,
	home: Vector3,
	away: Vector3,
	homeHeight: number,
	awayHeight: number
): (Vector3, number)
	if viewport.X < 1 or viewport.Y < 1 or home.Z >= 0 then
		return Vector3.zero, 0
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
	x = math.clamp(x, -tuning.maxSideStuds, tuning.maxSideStuds)
	y = math.clamp(y, -tuning.maxLiftStuds, tuning.maxLiftStuds)

	local function extent(point: Vector3, height: number): number
		return math.max(
			(math.abs(point.X - x) + height * 0.65) / (aspect * tuning.safeWidth),
			(math.abs(point.Y - y) + height) / tuning.safeHeight
		)
	end
	local a, b = extent(home, homeHeight), extent(away, awayHeight)
	local function pullback(degrees: number): number
		local slope = math.tan(math.rad(degrees * 0.5))
		return math.max(0, a / slope + home.Z, b / slope + away.Z)
	end

	-- Share the extra room between a modest lens change and a physical pullback.
	local widen = math.min(tuning.maxWidenDegrees, 120 - fov, pullback(fov))
	local z = math.min(tuning.maxPullbackStuds, pullback(fov + widen))
	-- When both cannot fit (portrait or a very close zoom), protect the local fighter.
	local half = (z - home.Z) * math.tan(math.rad((fov + widen) * 0.5))
	local side = half * aspect * 0.62
	local lift = half * 0.58
	return Vector3.new(
		math.clamp(x, home.X - side, home.X + side),
		math.clamp(y, home.Y - lift, home.Y + lift),
		z
	),
		widen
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

function CombatFraming.Step(
	state: State,
	character: Model,
	camera: Camera,
	dt: number
): (Vector3, number)
	local view = camera.CFrame
	local home, h1 = fighter(character)
	local away, h2 = fighter(state.opponent)
	if
		home
		and away
		and (home.Position - away.Position).Magnitude <= tuning.maxSeparationStuds
		-- An incoming fighter can pass the original camera while still in view.
		and view:PointToObjectSpace(away.Position).Z < state.offset.Z
		and state.age < state.hold
	then
		local lead = (away.AssemblyLinearVelocity - home.AssemblyLinearVelocity)
			* tuning.leadSeconds
		if lead.Magnitude > tuning.maxLeadStuds then
			lead = lead.Unit * tuning.maxLeadStuds
		end
		local goal, widen = CombatFraming.Fit(
			camera.ViewportSize,
			camera.FieldOfView,
			view:PointToObjectSpace(home.Position),
			view:PointToObjectSpace(away.Position + lead),
			h1,
			h2
		)
		local alpha = 1 - math.exp(-dt / tuning.responseSeconds)
		state.offset = state.offset:Lerp(goal, alpha)
		state.widen += (widen - state.widen) * alpha
	else
		-- Stop following immediately. Ease out the last offset without chasing
		-- a despawned, teleported or now behind-camera opponent.
		state.opponent = nil
		state.hold = math.min(state.hold, state.age)
	end
	state.age += dt
	local remaining = weight(state)
	return state.offset * remaining, state.widen * remaining
end

return table.freeze(CombatFraming)
