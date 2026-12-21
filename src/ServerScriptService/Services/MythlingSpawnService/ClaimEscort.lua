--!strict
-- ServerScriptService/Services/MythlingSpawnService/ClaimEscort
-- Idle and escort presentation have encounter-owned, cancellable lifetimes.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local ServerTypes = require(ServerScriptService.Shared.Types)
local Journey = require(ReplicatedStorage.Shared.Configurations.MythlingJourney)
local LogUtil = require(ServerScriptService.Infrastructure.LogUtil)
local log = LogUtil.For("MythlingSpawnService.ClaimEscort")
local ClaimEscort = {}

-- Tries to create or find an Animator on the model (Humanoid or AnimationController).
local function getAnimator(model: Model): Animator?
	if not model then
		return nil
	end

	-- Prefer an existing Humanoid
	local humanoid = model:FindFirstChildWhichIsA("Humanoid")
	if humanoid then
		local animator = humanoid:FindFirstChildWhichIsA("Animator")
		if animator then
			return animator
		end
		local newAnimator = Instance.new("Animator")
		newAnimator.Parent = humanoid
		return newAnimator
	end

	-- Fallback to an AnimationController
	local controller: AnimationController? = model:FindFirstChildWhichIsA("AnimationController")
	if not controller then
		local created = Instance.new("AnimationController")
		created.Name = "AnimationController"
		created.Parent = model
		controller = created
	end
	assert(controller, "[MythlingSpawnService.ClaimEscort] Animation controller is unavailable")
	local animator = controller:FindFirstChildWhichIsA("Animator")
	if animator then
		return animator
	end
	local newAnimator = Instance.new("Animator")
	newAnimator.Parent = controller
	return newAnimator
end

-- Optional clips are authored on the template; their playback belongs to the cloned model.
local function playAnimation(
	model: Model,
	animationName: string,
	priority: Enum.AnimationPriority
): ((() -> ())?, AnimationTrack?)
	local animationsFolder = model:FindFirstChild("Animations") or model:FindFirstChild("Animation")
	local animation = animationsFolder and animationsFolder:FindFirstChild(animationName)
	if not (animation and animation:IsA("Animation")) or not animation.AnimationId:match("%S") then
		return nil, nil
	end

	local animator = getAnimator(model)
	if not animator then
		return nil, nil
	end

	local loaded, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not loaded or not track then
		log.warn(`Could not load {animationName} animation for {model.Name}: {track}`)
		return nil, nil
	end

	local isCleaned = false
	local destroyingConn: RBXScriptConnection?
	local function cleanup()
		if isCleaned then
			return
		end
		isCleaned = true
		if destroyingConn then
			destroyingConn:Disconnect()
			destroyingConn = nil
		end
		pcall(function()
			track:Stop(0)
		end)
		pcall(function()
			track:Destroy()
		end)
	end
	destroyingConn = model.Destroying:Connect(cleanup)

	local started, startProblem = pcall(function()
		track.Looped = animationName ~= "Happy"
		track.Priority = priority
		track:Play(0.15, 1, if animationName == "Walking" then 0 else 1)
	end)
	if not started then
		cleanup()
		log.warn(`Could not play {animationName} animation for {model.Name}: {startProblem}`)
		return nil, nil
	end
	return cleanup, track
end

function ClaimEscort.StartIdle(model: Model): (() -> ())?
	local cleanup = playAnimation(model, "Idle", Enum.AnimationPriority.Idle)
	return cleanup
end

-- Base and arch suffixes differ. Snap the actual island bearing to the nearest staircase.
function ClaimEscort.Entrance(bounds: BasePart, base: Vector3): CFrame?
	local offset = bounds.CFrame:PointToObjectSpace(base) * Vector3.new(1, 0, 1)
	if offset.Magnitude < Journey.portalDistanceStuds then
		return nil
	end
	local sector = 2 * math.pi / Journey.entrances
	local angle = math.round(math.atan2(offset.Z, offset.X) / sector) * sector
	local facing =
		bounds.CFrame:VectorToWorldSpace(Vector3.new(math.cos(angle), 0, math.sin(angle)))
	local floor = bounds.Position + Vector3.yAxis * (bounds.Size.Y / 2)
	return CFrame.lookAlong(floor + facing * Journey.portalDistanceStuds, facing)
end

-- All capture centers and the first step share an unobstructed, flat floor. Round the
-- final bend so even a side approach crosses the vertical portal head on.
local function walk(model: Model, portal: CFrame, owner: Trove.Trove)
	local start = model:GetPivot()
	local outward = portal.LookVector
	local corner = portal.Position - outward * 10
	local approach = corner - start.Position
	local length = approach.Magnitude
	if length < 6 then
		return
	end
	local incoming = approach.Unit
	local turn = CFrame.lookAlong(start.Position, incoming)
	local from = corner - incoming * 6
	local to = corner + outward * 6
	local function pose(distance: number): CFrame
		local along = distance - length
		if along <= -6 then
			return turn + incoming * distance
		elseif along >= 6 then
			return portal + outward * (along - 10)
		end
		local t = (along + 6) / 12
		local a, b = from:Lerp(corner, t), corner:Lerp(to, t)
		return CFrame.lookAlong(a:Lerp(b, t), b - a)
	end

	local speed = Journey.walkStudsPerSecond
	local ramp = Journey.accelerationSeconds
	local distance = length + 11 -- finish one stud through the portal, still below the step
	local startAt = workspace:GetServerTimeNow() + Journey.turnSeconds
	local arriveAt = startAt + distance / speed + ramp / 2
	model:SetAttribute("PortalFrame", portal)
	model:SetAttribute("PortalOpensAt", arriveAt - Journey.openSeconds - Journey.crossSeconds)
	local stop, track = playAnimation(model, "Walking", Enum.AnimationPriority.Movement)
	if stop then
		owner:Add(function()
			stop()
		end)
	end
	local clip = track and track.Animation
	local authored = clip and clip:GetAttribute("StudsPerSecond")
	local rate = if type(authored) == "number" and authored > 0 then speed / authored else 1.75
	local atSpeed = false
	while model.Parent and model.PrimaryPart do
		local now = workspace:GetServerTimeNow()
		local elapsed = now - startAt
		if elapsed < 0 then
			local t = math.clamp(1 + elapsed / Journey.turnSeconds, 0, 1)
			model:PivotTo(start:Lerp(turn, t * t * (3 - 2 * t)))
		else
			local factor = math.min(elapsed / ramp, 1)
			if track and not atSpeed then
				track:AdjustSpeed(rate * factor)
				atSpeed = factor == 1
			end
			local traveled = if elapsed < ramp
				then speed * elapsed * factor / 2
				else speed * (elapsed - ramp / 2)
			model:PivotTo(pose(math.min(traveled, distance)))
			if now >= arriveAt then
				task.wait(Journey.closeSeconds + Journey.sparkSeconds)
				return
			end
		end
		RunService.Heartbeat:Wait()
	end
end

-- Both arrivals and wins play this one-shot over the current pose. The caller
-- owns the yielding task so removing an encounter also cancels playback.
function ClaimEscort.PlayHappy(model: Model, owner: Trove.Trove)
	local clips = model:FindFirstChild("Animations")
	local happy = clips and clips:FindFirstChild("Happy")
	local duration = happy and happy:GetAttribute("DurationSeconds")
	if type(duration) ~= "number" or not (duration > 0 and duration < math.huge) then
		return
	end
	local stopHappy = playAnimation(model, "Happy", Enum.AnimationPriority.Action)
	if stopHappy then
		local function cleanupHappy()
			stopHappy()
		end
		owner:Add(cleanupHappy)
		task.wait(duration)
		owner:Remove(cleanupHappy)
	end
end

function ClaimEscort.Start(
	entry: ServerTypes.SpawnEntry,
	portal: CFrame,
	owner: Trove.Trove,
	onComplete: () -> ()
)
	-- Encounter teardown cancels this task and both tracks, including mid-celebration.
	owner:Add(task.defer(function()
		local model = entry.model
		ClaimEscort.PlayHappy(model, owner)
		if model.Parent and model.PrimaryPart then
			model:SetAttribute("EscortOwnerId", entry.ownerUserId)
			walk(model, portal, owner)
		end
		owner:Pop(coroutine.running())
		onComplete()
	end))
end

return ClaimEscort
