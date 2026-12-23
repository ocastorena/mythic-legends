--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/AttackTap
-- Observe playfield touches without consuming Roblox's camera or movement input.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local tuning = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).attackTap

local AttackTap = {}

-- A canceled finger still belongs to a drag or pinch until it lifts. UI and
-- thumbstick fingers never enter this table, so movement can accompany a tap.
export type Touches<T> = { [T]: { origin: Vector3, startedAt: number } | false }

function AttackTap.Begin<T>(
	touches: Touches<T>,
	finger: T,
	position: Vector3,
	now: number,
	eligible: boolean
)
	if next(touches) then
		for other in touches do
			touches[other] = false
		end
		eligible = false
	end
	touches[finger] = if eligible then { origin = position, startedAt = now } else false
end

function AttackTap.Move<T>(touches: Touches<T>, finger: T, position: Vector3)
	local tap = touches[finger]
	if tap and (position - tap.origin).Magnitude > tuning.maxTravelPixels then
		touches[finger] = false
	end
end

function AttackTap.Finish<T>(touches: Touches<T>, finger: T, position: Vector3, now: number): boolean
	AttackTap.Move(touches, finger, position)
	local tap = touches[finger]
	touches[finger] = nil
	return if tap then now - tap.startedAt <= tuning.maxSeconds else false
end

function AttackTap.Bind(owner: Trove.Trove, canStart: () -> boolean, attack: () -> ())
	-- The first real touch can arrive before TouchEnabled changes at startup.
	local ModalState = require(script.Parent.Parent.Parent.UI.State.ModalState)
	local player = Players.LocalPlayer
	local playerGui = player.PlayerGui
	local touches: Touches<InputObject> = {}

	local function blocked(position: Vector3): boolean
		if
			GuiService.MenuIsOpen
			or ModalState.AnyOpen()
			or UserInputService:GetFocusedTextBox()
		then
			return true
		end
		-- The dynamic stick can reserve a finger before it starts moving.
		-- Ignore passive, full-screen containers behind the actual controls.
		for _, object in playerGui:GetGuiObjectsAtPosition(position.X, position.Y) do
			local screen = object:FindFirstAncestorOfClass("ScreenGui")
			if
				object:IsA("GuiButton")
				or object:IsA("TextBox")
				or (screen and (screen.Name == "HUDGui" or screen.Name == "StaminaGui"))
				or object.Name == "DynamicThumbstickFrame"
				or object.Name == "ThumbstickFrame"
			then
				return true
			end
		end
		return false
	end

	local function clear()
		table.clear(touches)
	end

	owner:Connect(UserInputService.TouchStarted, function(touch: InputObject, processed: boolean)
		if not processed and not blocked(touch.Position) then
			AttackTap.Begin(touches, touch, touch.Position, os.clock(), canStart())
		end
	end)
	owner:Connect(UserInputService.TouchMoved, function(touch: InputObject)
		AttackTap.Move(touches, touch, touch.Position)
	end)
	owner:Connect(UserInputService.TouchEnded, function(touch: InputObject, processed: boolean)
		if
			AttackTap.Finish(touches, touch, touch.Position, os.clock())
			and touch.UserInputState == Enum.UserInputState.End
			and not processed
			and not blocked(touch.Position)
			and canStart()
		then
			attack()
		end
	end)
	owner:Connect(UserInputService.WindowFocusReleased, clear)
	owner:Connect(UserInputService:GetPropertyChangedSignal("TouchEnabled"), function()
		if not UserInputService.TouchEnabled then
			clear()
		end
	end)
	owner:Connect(UserInputService.TextBoxFocused, clear)
	owner:Connect(GuiService.MenuOpened, clear)
	owner:Connect(player.CharacterRemoving, clear)
	local disconnectModal = ModalState.OnChanged(clear)
	owner:Add(function()
		disconnectModal()
		clear()
	end)
end

return table.freeze(AttackTap)
