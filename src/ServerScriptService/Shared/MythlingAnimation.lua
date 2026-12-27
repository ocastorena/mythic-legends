--!strict
-- ServerScriptService/Shared/MythlingAnimation
-- Animation tracks belong to a single Arena or Shrine clone and end with that model.

local ServerScriptService = game:GetService("ServerScriptService")
local LogUtil = require(ServerScriptService.Infrastructure.LogUtil)
local log = LogUtil.For("MythlingAnimation")
local MythlingAnimation = {}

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
function MythlingAnimation.Play(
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

return table.freeze(MythlingAnimation)
