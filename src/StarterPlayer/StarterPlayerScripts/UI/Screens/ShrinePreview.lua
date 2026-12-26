--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/ShrinePreview

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage.Shared.Configurations
local Bases = require(Config.Bases)
local Shrines = require(Config.Shrines)
local Ui = script.Parent.Parent
local Preview = require(Ui.EquipmentPreviewUtil)
local ElementIcon = require(Ui.Components.ElementIcon)
local Primitives = require(Ui.Components.Panel.Primitives)

return function(art: ImageLabel, id: string)
	local assets = ReplicatedStorage.Assets:FindFirstChild("Shrines")
	local template = Bases.shrineTemplates[id]
	local model = assets and template and assets:FindFirstChild(template)
	local box = Primitives.NewFrame("Model", art)
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromScale(1, 1)
	Instance.new("UIAspectRatioConstraint").Parent = box
	if not Preview.Render(box, model, CFrame.Angles(math.rad(22), math.rad(158), 0)) then
		ElementIcon.Set(art, Shrines[id].element)
	end
end
