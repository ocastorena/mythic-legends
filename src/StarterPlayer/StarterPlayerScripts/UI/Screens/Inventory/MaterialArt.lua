--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/MaterialArt
-- Static faceted silhouettes. Coordinates share a 100 x 100 artboard in every preview.

local MaterialArt = {}
local palettes: { [string]: { string } } = {
	Fire = { "b51c36", "ed3425", "ff6022", "ff9639", "ffd35a", "fff4b1" },
	Water = { "1744b9", "1964ea", "258ffe", "3cbfff", "86edff", "e1ffff" },
	Earth = { "195742", "268755", "4bad5c", "8ad65a", "c8f682", "f3ffbe" },
	Air = { "3377a0", "459cb6", "62cacc", "8debe3", "c6fffb", "ffffff" },
	Light = { "cc681a", "f39425", "ffc43e", "ffe361", "fff4a6", "ffffff" },
	Dark = { "20143d", "402473", "6533a7", "9351e0", "c789ff", "f5dfff" },
}

local canvas = require(script.Parent.FacetCanvas)

function MaterialArt.Render(image: ImageLabel, element: string?, thumbnail: string)
	local previous = image:FindFirstChild("Crystal")
	if previous then
		previous:Destroy()
	end
	image.Image = thumbnail
	if thumbnail ~= "" or not element then
		return
	end
	local palette = palettes[element]
	if not palette then
		return
	end
	local cut = canvas(image, "Crystal", palette)
	local function shard(x: number, y: number, w: number, h: number, lean: number)
		cut(
			x,
			y,
			{ { x + lean, y - h, 4 }, { x + w, y, 2 }, { x - lean, y + h, 3 }, { x - w, y, 5 } }
		)
	end
	local function shine(x: number, y: number, r: number)
		cut(x, y, {
			{ x, y - r, 6 },
			{ x + r * 0.24, y - r * 0.25, 6 },
			{ x + r * 0.8, y, 6 },
			{ x + r * 0.24, y + r * 0.25, 5 },
			{ x, y + r, 5 },
			{ x - r * 0.24, y + r * 0.25, 5 },
			{ x - r * 0.8, y, 6 },
			{ x - r * 0.24, y - r * 0.25, 6 },
		})
	end
	if element == "Fire" then
		cut(51, 61, {
			{ 45, 3, 3 },
			{ 68, 29, 4 },
			{ 68, 44, 2 },
			{ 78, 33, 3 },
			{ 87, 62, 2 },
			{ 77, 84, 1 },
			{ 51, 97, 2 },
			{ 24, 85, 3 },
			{ 13, 63, 4 },
			{ 23, 35, 2 },
			{ 31, 48, 3 },
			{ 47, 23, 4 },
		})
		cut(48, 73, {
			{ 54, 34, 5 },
			{ 66, 58, 4 },
			{ 71, 77, 3 },
			{ 51, 97, 5 },
			{ 32, 82, 4 },
			{ 29, 58, 5 },
			{
				41,
				65,
				6,
			},
		})
		cut(53, 83, { { 48, 65, 6 }, { 61, 84, 5 }, { 51, 97, 6 }, { 42, 83, 5 } })
		shard(29, 22, 4, 9, 2)
	elseif element == "Water" then
		cut(47, 54, {
			{ 50, 3, 4 },
			{ 69, 33, 3 },
			{ 82, 55, 2 },
			{ 81, 72, 1 },
			{ 69, 89, 2 },
			{ 51, 96, 3 },
			{ 32, 91, 4 },
			{ 18, 74, 3 },
			{ 17, 57, 4 },
			{ 29, 35, 5 },
		})
		cut(44, 66, {
			{ 47, 54, 4 },
			{ 82, 55, 3 },
			{ 65, 77, 2 },
			{ 51, 96, 4 },
			{ 32, 91, 5 },
			{ 18, 74, 4 },
		})
		cut(32, 48, { { 50, 3, 5 }, { 37, 45, 6 }, { 23, 61, 5 }, { 29, 35, 4 } })
		shine(34, 62, 9)
	elseif element == "Earth" then
		cut(30, 64, { { 6, 37, 5 }, { 26, 40, 3 }, { 49, 70, 2 }, { 43, 92, 1 }, { 12, 78, 4 } })
		cut(69, 65, { { 71, 42, 5 }, { 96, 32, 3 }, { 90, 69, 2 }, { 59, 94, 1 }, { 50, 76, 4 } })
		cut(51, 34, {
			{ 47, 5, 5 },
			{ 70, 25, 3 },
			{ 65, 77, 2 },
			{ 49, 94, 3 },
			{ 31, 75, 4 },
			{ 28, 24, 6 },
		})
		cut(50, 77, { { 51, 34, 3 }, { 70, 25, 2 }, { 65, 77, 1 }, { 49, 94, 2 }, { 31, 75, 3 } })
		cut(31, 77, { { 17, 62, 5 }, { 39, 67, 4 }, { 49, 94, 3 }, { 22, 87, 2 } })
		shard(73, 77, 15, 16, 9)
	elseif element == "Air" then
		shard(25, 36, 13, 21, 11)
		shard(48, 41, 17, 36, 20)
		shard(74, 55, 14, 23, 12)
		shard(41, 81, 9, 14, 7)
		shine(80, 19, 9)
		shine(16, 69, 7)
	elseif element == "Light" then
		for i = 0, 7 do
			local a = math.pi * i / 4
			local x, y = math.cos(a), math.sin(a)
			local r = if i % 2 == 0 then 48 else 43
			cut(50 + 23 * x, 50 + 23 * y, {
				{ 50 + r * x, 50 + r * y, 5 },
				{ 50 + 14 * x - 9 * y, 50 + 14 * y + 9 * x, 3 },
				{ 50, 50, 2 },
				{ 50 + 14 * x + 9 * y, 50 + 14 * y - 9 * x, 4 },
			})
		end
		shard(50, 50, 23, 29, 0)
		shine(50, 50, 20)
	else
		cut(47, 42, {
			{ 61, 3, 4 },
			{ 80, 33, 2 },
			{ 72, 68, 1 },
			{ 45, 97, 2 },
			{ 22, 74, 3 },
			{ 24, 37, 5 },
		})
		cut(53, 63, { { 61, 3, 3 }, { 80, 33, 2 }, { 72, 68, 1 }, { 45, 97, 3 }, { 47, 42, 4 } })
		cut(38, 47, { { 61, 3, 5 }, { 47, 42, 4 }, { 45, 97, 2 }, { 22, 74, 1 }, { 24, 37, 3 } })
		shard(14, 32, 6, 12, 2)
		shard(85, 75, 6, 13, 3)
		shine(48, 31, 8)
	end
end
return MaterialArt
