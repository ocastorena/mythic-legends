--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/GuardShell
-- Show confirmed protection independently of the server's blade contact geometry.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local guard = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).guard
local Motion = require(script.Parent.Parent.Parent.UI.Motion)

local GuardShell = {}

function GuardShell.Bind(owner: Trove.Trove, character: Model)
	local scope = owner:Extend()
	local current: BasePart? = nil
	local function refresh()
		-- Either the replicated flag or the contact part can arrive first.
		local bubble = character:FindFirstChild("ShieldBubble")
		if
			character:GetAttribute("ShieldGuarding") ~= true
			or not bubble
			or not bubble:IsA("BasePart")
		then
			current = nil
			scope:Clean()
			return
		end
		if current == bubble then
			return
		end
		scope:Clean()
		current = bubble
		local shell = scope:Add(Instance.new("Part"))
		shell.Name = "GuardShell"
		shell.Shape = Enum.PartType.Ball
		shell.Color = Color3.fromRGB(104, 213, 255)
		shell.Material = Enum.Material.ForceField
		shell.Transparency = 0.48
		shell.CastShadow = false
		shell.CanCollide = false
		shell.CanTouch = false
		shell.CanQuery = false
		shell.Massless = true
		shell.CFrame = bubble.CFrame
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = bubble
		weld.Part1 = shell
		weld.Parent = shell
		local size = Vector3.one * guard.diameterStuds
		local reduced = Motion.IsReduced()
		shell.Size = if reduced then size else size * guard.shellStartFraction
		shell.Parent = bubble
		if not reduced then
			local info = TweenInfo.new(
				guard.shellExpansionSeconds,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			)
			-- A single bright edge settles as the field opens. No flash on reduced motion.
			shell.Transparency = 0.32
			local tween =
				scope:Add(TweenService:Create(shell, info, { Size = size, Transparency = 0.48 }))
			tween:Play()
		end
	end
	local function onChild(child: Instance)
		if child.Name == "ShieldBubble" then
			refresh()
		end
	end
	owner:Connect(character.ChildAdded, onChild)
	owner:Connect(character.ChildRemoved, onChild)
	owner:Connect(character:GetAttributeChangedSignal("ShieldGuarding"), refresh)
	refresh()
end

return table.freeze(GuardShell)
