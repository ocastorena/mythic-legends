--!strict
-- ReplicatedStorage/Shared/Configurations/ElementVisuals
-- Design system 1.1, icons/*.png and tokens/Elements.json. Images contain their own facets.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)
local Types = require(script.Parent.Parent.Types)

export type Visual = {
	image: string,
	core: Color3,
	shadow: Color3,
	depth: Color3,
	edge: Color3,
	tint: Color3,
}

local visuals: { [Types.Element]: Visual } = {
	Fire = {
		image = "rbxassetid://90333319943737",
		core = Color3.fromHex("FF4805"),
		shadow = Color3.fromHex("910422"),
		depth = Color3.fromHex("E80809"),
		edge = Color3.fromHex("FF9C26"),
		tint = Color3.fromHex("FFBD5C"),
	},
	Water = {
		image = "rbxassetid://78496099314575",
		core = Color3.fromHex("0082FF"),
		shadow = Color3.fromHex("0717A2"),
		depth = Color3.fromHex("0034DA"),
		edge = Color3.fromHex("12E1FF"),
		tint = Color3.fromHex("A6F9FF"),
	},
	Earth = {
		image = "rbxassetid://121812636628039",
		core = Color3.fromHex("0CC33D"),
		shadow = Color3.fromHex("005838"),
		depth = Color3.fromHex("007C33"),
		edge = Color3.fromHex("86ED1C"),
		tint = Color3.fromHex("D2FF6A"),
	},
	Air = {
		image = "rbxassetid://130370522736598",
		core = Color3.fromHex("FFFFFF"),
		shadow = Color3.fromHex("909BB0"),
		depth = Color3.fromHex("BBC6D7"),
		edge = Color3.fromHex("E0E7F2"),
		tint = Color3.fromHex("F5F8FF"),
	},
	Light = {
		image = "rbxassetid://112346759599742",
		core = Color3.fromHex("FFD315"),
		shadow = Color3.fromHex("A43804"),
		depth = Color3.fromHex("FF9E00"),
		edge = Color3.fromHex("FFF056"),
		tint = Color3.fromHex("FFFFBD"),
	},
	Dark = {
		image = "rbxassetid://129564447166581",
		core = Color3.fromHex("9E28FF"),
		shadow = Color3.fromHex("310180"),
		depth = Color3.fromHex("6507DE"),
		edge = Color3.fromHex("DA67FF"),
		tint = Color3.fromHex("F5C1FF"),
	},
}

return FreezeUtil.DeepFreeze(visuals)
