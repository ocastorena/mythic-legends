--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/Stamina

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(script.Parent.Parent.Parent.Types)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)
local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local ShieldPressure = require(ReplicatedStorage.Shared.ShieldPressure)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
type TroveInstance = Trove.Trove

local Stamina = {}

local isInitialized = false
local isRunning = false
local view: Types.StaminaView?
local lifecycleTrove: TroveInstance?
local characterTrove: TroveInstance?
local guardPressure = 0

-- Reuse the HUD's replicated equipment and Stamina updates for touch feedback.
function Stamina.GuardPressure(): number
	return guardPressure
end

local function profile(character: Model, side: string)
	local finish = character:GetAttribute(side .. "EquipmentFinishId")
	local item = EquipmentCatalog.Resolve(
		character:GetAttribute(side .. "Equipped"),
		if finish == "" then nil else finish
	)
	return if item then item.profile else nil
end

local function update()
	guardPressure = 0
	local currentView = view
	if not isRunning or not currentView then
		return
	end
	local player = Players.LocalPlayer
	local character = player.Character
	local inArena = character ~= nil and character:GetAttribute("CombatReady") == true
	currentView.container.Visible = inArena
		or (character ~= nil and character:GetAttribute("HasStaminaBurn") == true)
	currentView.fill.BackgroundColor3 = Theme.accent.green
	local stamina = player:GetAttribute("CombatStamina")
	local maximum = player:GetAttribute("MaxCombatStamina")
	if type(stamina) ~= "number" or type(maximum) ~= "number" or maximum <= 0 then
		currentView.fill.Size = UDim2.fromScale(1, 1)
		return
	end
	currentView.fill.Size = UDim2.fromScale(math.clamp(stamina / maximum, 0, 1), 1)
	if not inArena or not character then
		return
	end
	local sword, shield = profile(character, "Right"), profile(character, "Left")
	if shield and shield.impactStaminaCost then
		local cost = shield.impactStaminaCost
		guardPressure =
			ShieldPressure.Level(stamina, maximum, cost, shield.minimumGuardStamina or cost)
	end
	local attackLow = sword and stamina < (sword.staminaCost or 0)
	local guardLow = shield
		and stamina < (shield.minimumGuardStamina or shield.impactStaminaCost or 0)
	if attackLow or guardLow then
		currentView.fill.BackgroundColor3 = if attackLow
			then Theme.accent.red
			else Theme.accent.gold
	elseif character:GetAttribute("ShieldGuarding") == true then
		-- The thumb can obscure the button during a hold. Mirror confirmed pressure here.
		currentView.fill.BackgroundColor3 = ShieldPressure.Color(guardPressure)
			or Theme.accent.green
	end
end

local function bindCharacter(character: Model)
	local currentCharacterTrove = characterTrove
	if not currentCharacterTrove then
		return
	end
	currentCharacterTrove:Clean()
	for _, name in
		{
			"CombatReady",
			"HasStaminaBurn",
			"ShieldGuarding",
			"RightEquipped",
			"LeftEquipped",
			"RightEquipmentFinishId",
			"LeftEquipmentFinishId",
		}
	do
		currentCharacterTrove:Connect(character:GetAttributeChangedSignal(name), update)
	end
	currentCharacterTrove:Add(task.defer(update))
end

function Stamina.Init(_context: Types.ClientContext)
	isInitialized = true
end

function Stamina.BindView(newView: Types.StaminaView): () -> ()
	assert(isInitialized, "[CombatController.Stamina] Init must run before BindView")
	assert(
		view == nil or view == newView,
		"[CombatController.Stamina] A Stamina view is already bound"
	)
	view = newView
	return function()
		if view == newView then
			view = nil
		end
	end
end

function Stamina.Start()
	assert(isInitialized, "[CombatController.Stamina] Init must run before Start")
	assert(view, "[CombatController.Stamina] Stamina view must be bound before Start")
	if isRunning then
		return
	end
	isRunning = true
	local player = Players.LocalPlayer
	local trove = Trove.new()
	lifecycleTrove = trove
	characterTrove = trove:Extend()
	trove:Connect(player:GetAttributeChangedSignal("CombatStamina"), update)
	trove:Connect(player:GetAttributeChangedSignal("MaxCombatStamina"), update)
	trove:Connect(player.CharacterAdded, bindCharacter)
	if player.Character then
		bindCharacter(player.Character)
	end
	update()
end

function Stamina.Stop()
	if not isRunning then
		return
	end
	isRunning = false
	guardPressure = 0
	if lifecycleTrove then
		lifecycleTrove:Destroy()
		lifecycleTrove = nil
		characterTrove = nil
	end
	if view then
		view.container.Visible = false
	end
end

return Stamina
