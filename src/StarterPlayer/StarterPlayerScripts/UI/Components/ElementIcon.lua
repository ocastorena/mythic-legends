--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/ElementIcon
-- Full-colour gems are independent of rarity rings, selection and category colours.

local ContentProvider = game:GetService("ContentProvider")
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local Theme = require(script.Parent.Parent.Theme)

local ElementIcon = {}

function ElementIcon.Create(parent: Instance): ImageLabel
	local icon = Instance.new("ImageLabel")
	icon.Name = "ElementIcon"
	icon.BackgroundTransparency = 1
	icon.BorderSizePixel = 0
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ImageColor3 = Color3.new(1, 1, 1)
	icon.Visible = false
	icon.Parent = parent
	return icon
end

function ElementIcon.Set(icon: ImageLabel, element: Types.Element?)
	local visual = Theme.Element(element)
	icon.Image = if visual then visual.image else ""
	icon.Visible = visual ~= nil
end

-- Keep the existing text row's size and anchor when the screen reflows. Returning to a
-- starter item or a legacy form releases the inset as well as clearing the previous icon.
function ElementIcon.Bind(label: TextLabel)
	local padding = label:FindFirstChildOfClass("UIPadding") or Theme.Padding(label, 0, 0, 0, 0)
	local inset = padding.PaddingLeft
	local compact = label.AutomaticSize == Enum.AutomaticSize.X
	local size = if compact then 16 else 22
	local gap = if compact then 3 else 5
	local icon = ElementIcon.Create(label)
	icon.Size = UDim2.new(0, size, 1, 0)
	icon.AnchorPoint = Vector2.new(1, 0.5)
	icon.Position = UDim2.new(0, -gap, 0.5, 0)
	return function(element: Types.Element?, text: string)
		local visual = Theme.Element(element)
		ElementIcon.Set(icon, element)
		padding.PaddingLeft = if visual then inset + UDim.new(0, size + gap) else inset
		label.Text = text
		label.TextColor3 = if visual then visual.tint else Theme.accent.gold
	end
end

-- Static gallery cards can appear before their assets arrive. Keep an identifier visible
-- even on a failed request, without blocking startup or preloading unopened menus.
function ElementIcon.Fallback(image: ImageLabel, element: Types.Element, text: string)
	local asset = image.Image
	if
		image.IsLoaded
		or ContentProvider:GetAssetFetchStatus(asset) == Enum.AssetFetchStatus.Success
	then
		return
	end
	local fallback = Instance.new("TextLabel")
	fallback.Name = "ElementFallback"
	fallback.Text = text
	fallback.BackgroundTransparency = 1
	fallback.Size = UDim2.fromScale(1, 1)
	fallback.FontFace = Theme.font.extraBold
	fallback.TextSize = 14
	local visual = Theme.Element(element)
	fallback.TextColor3 = if visual then visual.tint else Theme.textColors.body
	fallback.Parent = image
	-- IsLoaded can change without a property signal on cached images.
	local signal = ContentProvider:GetAssetFetchStatusChangedSignal(asset)
	local connection = signal:Connect(function(status)
		if status == Enum.AssetFetchStatus.Success then
			fallback:Destroy()
		end
	end)
	fallback.Destroying:Once(function()
		connection:Disconnect()
	end)
end

-- The top-left corner is clear of level, quantity and equipped indicators.
function ElementIcon.Badge(card: GuiObject, element: Types.Element?)
	if not element or not Theme.Element(element) then
		return
	end
	local field = Instance.new("Frame")
	field.Name = "ElementBadge"
	field.BorderSizePixel = 0
	field.BackgroundColor3 = Theme.surface.scrim.color
	field.Position = UDim2.fromOffset(4, 4)
	field.Size = UDim2.fromOffset(24, 24)
	Theme.Corner(field, 7)
	field.Parent = card
	local icon = ElementIcon.Create(field)
	icon.Position = UDim2.fromOffset(3, 3)
	icon.Size = UDim2.fromOffset(18, 18)
	ElementIcon.Set(icon, element)
	ElementIcon.Fallback(icon, element, string.sub(element, 1, 1))
end

return table.freeze(ElementIcon)
