--!strict
-- ServerStorage/Tests/__tests__/ShrinePreview.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local ShrinePreview = require(StarterPlayer.StarterPlayerScripts.UI.Screens.ShrinePreview)
local ElementVisuals = require(ReplicatedStorage.Shared.Configurations.ElementVisuals)
local expect, it = JestGlobals.expect, JestGlobals.it

local assets = Instance.new("Folder")
local art = Instance.new("ImageLabel")
JestGlobals.afterAll(function()
	assets:Destroy()
	art:Destroy()
end)

it("switches between supported Shrine previews and recovers from missing art", function()
	-- The disposable test place has no authored assets.
	assert(not ReplicatedStorage:FindFirstChild("Assets"), "Expected a disposable test place")
	ShrinePreview(art, "water_shrine")
	expect(art.Image).toBe(ElementVisuals.Water.image)
	assets.Name = "Assets"
	assets.Parent = ReplicatedStorage
	local shrines = Instance.new("Folder")
	shrines.Name = "Shrines"
	shrines.Parent = assets
	for _, element in { "Fire", "Water", "Earth", "Air" } do
		local model = Instance.new("Model")
		model.Name = `{element}ShrineLevel1`
		model.Parent = shrines
		local part = Instance.new("Part")
		part.Name = element
		part.Parent = model
	end

	ShrinePreview(art, "water_shrine")
	local water = assert(art:FindFirstChild("Model"))
	expect(water:FindFirstChild("Water", true) ~= nil).toBe(true)
	expect(art.Image).toBe("")
	ShrinePreview(art, "water_shrine")
	expect(art:FindFirstChild("Model")).toBe(water)

	ShrinePreview(art, "fire_shrine")
	expect(water.Parent).toBeNil()
	expect(art:FindFirstChild("Fire", true) ~= nil).toBe(true)
	ShrinePreview(art, "earth_shrine")
	expect(art:FindFirstChild("Fire", true)).toBeNil()
	expect(art:FindFirstChild("Earth", true) ~= nil).toBe(true)
	ShrinePreview(art, "air_shrine")
	expect(art:FindFirstChild("Earth", true)).toBeNil()
	expect(art:FindFirstChild("Air", true) ~= nil).toBe(true)
	ShrinePreview(art, "water_shrine")
	expect(art:FindFirstChild("Air", true)).toBeNil()
	expect(art:FindFirstChild("Water", true) ~= nil).toBe(true)
	expect(#art:GetChildren()).toBe(1)
end)
