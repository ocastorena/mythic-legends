--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/PotionArt

local Configurations = game:GetService("ReplicatedStorage").Shared.Configurations
local Crafted = require(Configurations.CraftedPotions)
local Samples = require(Configurations.StudioPotions)
local canvas = require(script.Parent.FacetCanvas)
local PotionArt = {}

-- Each outline follows the flask clockwise from the top left. The glass rim and
-- liquid use concentric versions of it, with the stopper and glyph layered above.
local shapes: { [string]: { { number } } } = {
	studio_stamina = {
		{ 39, 29 },
		{ 61, 29 },
		{ 79, 42 },
		{ 86, 60 },
		{ 81, 79 },
		{ 66, 93 },
		{ 34, 93 },
		{ 19, 79 },
		{ 14, 60 },
		{ 21, 42 },
	},
	studio_force = {
		{ 40, 29 },
		{ 60, 29 },
		{ 89, 49 },
		{ 78, 83 },
		{ 50, 97 },
		{ 22, 83 },
		{
			11,
			49,
		},
	},
	studio_speed = {
		{ 41, 30 },
		{ 59, 30 },
		{ 70, 53 },
		{ 63, 84 },
		{ 50, 98 },
		{ 37, 84 },
		{
			30,
			53,
		},
	},
	studio_guard = {
		{ 36, 28 },
		{ 64, 28 },
		{ 85, 39 },
		{ 85, 78 },
		{ 74, 93 },
		{ 26, 93 },
		{
			15,
			78,
		},
		{
			15,
			39,
		},
	},
	studio_recovery = { { 41, 31 }, { 59, 31 }, { 88, 78 }, { 80, 93 }, { 20, 93 }, { 12, 78 } },
	studio_resistance = {
		{ 40, 28 },
		{ 60, 28 },
		{ 78, 44 },
		{ 74, 73 },
		{ 50, 98 },
		{ 26, 73 },
		{
			22,
			44,
		},
	},
}

-- Reuse the glass outlines independently of the liquid and sigil.
shapes.ember_tonic = shapes.studio_stamina
shapes.tide_elixir = shapes.studio_resistance
shapes.moss_brew = shapes.studio_guard
shapes.gale_flask = shapes.studio_recovery
shapes.dawn_tonic = shapes.studio_force
shapes.dusk_elixir = shapes.studio_stamina

function PotionArt.Render(image: ImageLabel, id: string?)
	if image:GetAttribute("PotionId") == id then
		return
	end
	image:SetAttribute("PotionId", id)
	local old = image:FindFirstChild("Potion")
	if old then
		old:Destroy()
	end
	image.Image = ""
	if not id or not shapes[id] then
		return
	end
	local tint = Color3.fromHex((Crafted[id] or Samples[id]).color)
	local palette = {
		tint:Lerp(Color3.fromHex("100934"), 0.65):ToHex(),
		tint:Lerp(Color3.fromHex("19074b"), 0.35):ToHex(),
		tint:ToHex(),
		tint:Lerp(Color3.new(1, 1, 1), 0.45):ToHex(),
		"e0f8ff",
		"ffffff",
		"8196c8",
		"40517e",
		"ffd582",
		"cd712c",
		"854123",
		"fff3bb",
	}
	local cut = canvas(image, "Potion", palette)
	local function gem(x: number, y: number, w: number, h: number, a: number, b: number)
		cut(x, y, { { x, y - h, a }, { x + w, y, b }, { x, y + h, b }, { x - w, y, a } })
	end
	if id == "studio_speed" then
		for _, sign in { -1, 1 } do
			for i = 0, 2 do
				local x = 50 + sign * (39 - i * 4)
				local y = 33 + i * 11
				cut(50 + sign * 24, y + 14, {
					{ 50 + sign * 14, y + 10, 6 },
					{ x, y, 5 },
					{ x - sign * 5, y + 13, 4 },
					{
						50 + sign * 14,
						y + 24,
						3,
					},
				})
			end
		end
	elseif id == "studio_resistance" then
		gem(18, 43, 8, 16, 4, 2)
		gem(82, 43, 8, 16, 4, 2)
		gem(50, 11, 12, 10, 4, 2)
	end
	local outer, inner = {}, {}
	for _, point in shapes[id] do
		local x, y = point[1], point[2]
		table.insert(outer, { x, y, if y < 41 then 5 elseif x < 50 then 7 else 8 })
		table.insert(inner, {
			50 + (x - 50) * 0.84,
			62 + (y - 62) * 0.85,
			if y < 45 then 4 elseif x < 50 then 3 elseif y > 80 then 1 else 2,
		})
	end
	cut(50, 62, outer)
	cut(50, 60, inner)
	local w = if id == "studio_speed" then 11 elseif id == "studio_guard" then 18 else 14
	local function band(y: number, width: number, height: number, a: number, b: number, c: number)
		cut(50, y + height * 0.5, {
			{ 50 - width, y, a },
			{ 50 + width, y, b },
			{ 49 + width, y + height, c },
			{
				51 - width,
				y + height,
				a,
			},
		})
	end
	band(8, w - 3, 11, 9, 11, 10)
	band(6, w - 2, 5, 12, 10, 9)
	band(18, w - 2, 15, 5, 8, 7)
	band(16, w + 2, 6, 6, 7, 5)
	band(27, w + 2, 7, 12, 10, 9)
	gem(50, 31, 5, 6, 4, 2)
	if id == "studio_stamina" then
		cut(47, 57, { { 53, 41, 6 }, { 39, 64, 5 }, { 50, 64, 6 }, { 56, 41, 6 } })
		cut(52, 64, { { 51, 57, 6 }, { 62, 57, 6 }, { 44, 83, 12 }, { 48, 64, 12 } })
	elseif id == "ember_tonic" then
		cut(51, 67, {
			{ 51, 43, 12 },
			{ 62, 59, 6 },
			{ 61, 71, 12 },
			{ 54, 77, 6 },
			{ 42, 75, 12 },
			{ 37, 66, 12 },
			{ 41, 55, 6 },
			{ 45, 63, 6 },
		})
		gem(50, 72, 4, 8, 3, 2)
	elseif id == "tide_elixir" then
		cut(50, 65, {
			{ 50, 42, 6 },
			{ 62, 63, 5 },
			{ 59, 73, 5 },
			{ 50, 77, 6 },
			{ 41, 73, 6 },
			{ 38, 63, 6 },
		})
		gem(54, 66, 3, 6, 3, 2)
	elseif id == "moss_brew" then
		cut(50, 64, {
			{ 34, 78, 6 },
			{ 37, 59, 6 },
			{ 49, 50, 5 },
			{ 66, 46, 5 },
			{ 63, 66, 12 },
			{ 52, 76, 12 },
		})
		cut(44, 69, { { 32, 80, 2 }, { 44, 65, 2 }, { 59, 54, 3 }, { 47, 71, 3 } })
	elseif id == "gale_flask" then
		for i = 0, 2 do
			local y = 60 + 9 * i
			cut(49, y, {
				{ 35 - i * 3, y + 2, 6 },
				{ 46, y - 4, 6 },
				{ 64 + i * 2, y - 1, 5 },
				{ 54, y + 3, 5 },
			})
		end
	elseif id == "dusk_elixir" then
		cut(41, 62, { { 51, 45, 6 }, { 46, 59, 5 }, { 52, 71, 6 }, { 34, 65, 6 }, { 36, 53, 5 } })
		cut(49, 72, { { 34, 65, 6 }, { 52, 68, 6 }, { 65, 68, 5 }, { 52, 79, 5 }, { 40, 76, 5 } })
		gem(58, 54, 5, 8, 6, 12)
	elseif id == "studio_force" or id == "dawn_tonic" then
		for i = 0, 7 do
			local angle = math.pi * i / 4
			local x, y = math.cos(angle), math.sin(angle)
			local r = if i % 2 == 0 then 19 else 16
			cut(50 + 8 * x, 62 + 8 * y, {
				{ 50 + r * x, 62 + r * y, 6 },
				{ 50 + 5 * x - 5 * y, 62 + 5 * y + 5 * x, 12 },
				{
					50,
					62,
					12,
				},
				{
					50 + 5 * x + 5 * y,
					62 + 5 * y - 5 * x,
					6,
				},
			})
		end
	elseif id == "studio_guard" then
		for _, sign in { -1, 1 } do
			band(if sign == 1 then 38 else 78, 35, 5, 9, 10, 11)
		end
		cut(50, 60, {
			{ 50, 46, 6 },
			{ 66, 51, 5 },
			{ 62, 68, 5 },
			{ 50, 77, 6 },
			{ 38, 68, 6 },
			{ 34, 51, 6 },
		})
		gem(50, 60, 7, 10, 3, 2)
	elseif id == "studio_recovery" then
		for _, sign in { -1, 1 } do
			local function p(x: number, y: number): { number }
				return { 50 + x * sign, 67 + y * sign, 6 }
			end
			cut(
				50 + sign * 10,
				67 - sign * 9,
				{ p(-8, -12), p(2, -16), p(13, -10), p(15, 0), p(10, 0), p(7, -7), p(0, -11) }
			)
			cut(50 + sign * 12, 67 + sign, { p(4, -1), p(20, -3), p(14, 7) })
		end
	elseif id == "studio_speed" then
		gem(50, 60, 9, 19, 6, 5)
		gem(50, 61, 4, 9, 3, 2)
	else
		gem(50, 60, 16, 22, 6, 4)
		gem(50, 60, 11, 16, 2, 1)
		gem(50, 60, 5, 9, 6, 5)
	end
	local left = shapes[id][#shapes[id]]
	gem(left[1] + 9, left[2] + 2, 3, 6, 6, 5)
	gem(79, 20, 4, 7, 6, 5)
	gem(87, 28, 2, 3, 6, 5)
end

return PotionArt
