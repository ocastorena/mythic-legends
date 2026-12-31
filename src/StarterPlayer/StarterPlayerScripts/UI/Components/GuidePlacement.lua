--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/GuidePlacement

local GuidePlacement = {}

local function clamp(point: Vector2, low: Vector2, high: Vector2): Vector2
	return Vector2.new(math.clamp(point.X, low.X, high.X), math.clamp(point.Y, low.Y, high.Y))
end

local function clear(point: Vector2, half: Vector2, obstacles: { Rect }): boolean
	for _, rect in obstacles do
		local low, high = rect.Min - half, rect.Max + half
		if
			rect.Width > 0
			and rect.Height > 0
			and point.X > low.X
			and point.X < high.X
			and point.Y > low.Y
			and point.Y < high.Y
		then
			return false
		end
	end
	return true
end

local function nearestClear(
	goal: Vector2,
	half: Vector2,
	limit: Vector2,
	obstacles: { Rect }
): Vector2?
	if clear(goal, half, obstacles) then
		return goal
	end

	-- At the closest fit each axis either stays put or touches a HUD edge.
	-- Cross both sets of edges so overlapping panels can't trap the marker.
	local xs, ys = { goal.X }, { goal.Y }
	for _, rect in obstacles do
		local low, high = rect.Min - half, rect.Max + half
		table.insert(xs, low.X)
		table.insert(xs, high.X)
		table.insert(ys, low.Y)
		table.insert(ys, high.Y)
	end
	local best: Vector2? = nil
	local distance = math.huge
	for _, x in xs do
		for _, y in ys do
			if x >= half.X and x <= limit.X and y >= half.Y and y <= limit.Y then
				local candidate = Vector2.new(x, y)
				local gap = (candidate - goal).Magnitude
				if gap < distance and clear(candidate, half, obstacles) then
					best, distance = candidate, gap
				end
			end
		end
	end
	return best
end

local function edgeScale(origin: number, direction: number, low: number, high: number): number
	if direction == 0 then
		return math.huge
	end
	return ((if direction < 0 then low else high) - origin) / direction
end

function GuidePlacement.Place(
	size: Vector2,
	projected: Vector3,
	center: Vector2,
	markerSize: Vector2,
	obstacles: { Rect },
	aim: Vector2?
): (Vector2?, number?)
	local half = markerSize / 2
	local limit = size - half
	if half.X > limit.X or half.Y > limit.Y then
		return nil, nil
	end

	local target = Vector2.new(projected.X, projected.Y)
	local origin = clamp(center, half, limit)
	local front = projected.Z > 0 and target.Magnitude < math.huge
	local goal = target
	local direction = target - origin
	if not front then
		-- Perspective reverses both axes behind the camera. Directly behind
		-- or at a singularity, point down to cue the player to turn around.
		direction = center - target
		if not (direction.Magnitude > 0 and direction.Magnitude < math.huge) then
			direction = Vector2.yAxis
		end
	end
	if not front or clamp(target, half, limit) ~= target then
		local scale = math.min(
			edgeScale(origin.X, direction.X, half.X, limit.X),
			edgeScale(origin.Y, direction.Y, half.Y, limit.Y)
		)
		goal = clamp(origin + direction * scale, half, limit)
	end

	local position = nearestClear(goal, half, limit, obstacles)
	if not position or (front and position == target) then
		return position, nil
	end
	-- When moved to the side of a ring, point at its occupant, not the empty
	-- space above the clock where the badge would normally float.
	local arrow = if front then (aim or target) - position else direction
	return position, math.deg(math.atan2(arrow.X, -arrow.Y)) % 360
end

return GuidePlacement
