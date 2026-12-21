--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/FacetCanvas
-- A static square viewport for layered polygons on a 100 x 100 artboard.

-- Two right wedges meet at the altitude to the longest edge. Flat lighting keeps
-- tiny facets legible regardless of the time of day in the world.
local function facet(view: ViewportFrame, a: Vector3, b: Vector3, c: Vector3, color: Color3)
	local ab, ac, bc = (b - a).Magnitude, (c - a).Magnitude, (c - b).Magnitude
	if ab > ac and ab > bc then
		a, c = c, a
	elseif ac > bc then
		a, b = b, a
	end
	local back = (c - b).Unit
	local right = (c - a):Cross(b - a).Unit
	local up = back:Cross(right)
	local height = math.abs((b - a):Dot(up))
	local function half(point: Vector3, sign: number)
		local length = math.abs((point - a):Dot(back))
		if length < 0.01 then
			return
		end
		local wedge = Instance.new("WedgePart")
		wedge.Anchored = true
		wedge.CastShadow = false
		wedge.Size = Vector3.new(0.02, height + 0.24, length + 0.24)
		wedge.CFrame = CFrame.fromMatrix((a + point) / 2, right * sign, up, back * sign)
		wedge.Color = color
		wedge.Parent = view
	end
	half(b, 1)
	half(c, -1)
end

return function(image: GuiObject, name: string, palette: { string })
	local view = Instance.new("ViewportFrame")
	view.Name = name
	view.BackgroundTransparency = 1
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = UDim2.fromScale(0.5, 0.5)
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.new(1, 1, 1)
	view.LightColor = Color3.new(0, 0, 0)
	Instance.new("UIAspectRatioConstraint").Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = 6
	camera.CFrame = CFrame.new(0, 0, 50 / math.tan(math.rad(3)))
	camera.Parent = view
	view.CurrentCamera = camera

	local layer = 0
	-- Each outline vertex gives the shade of the facet leading to the next vertex.
	local function cut(x: number, y: number, rim: { { number } })
		layer += 0.1
		local function point(p: { number }): Vector3
			return Vector3.new(p[1] - 50, 50 - p[2], layer)
		end
		local pivot = Vector3.new(x - 50, 50 - y, layer)
		for i, v in rim do
			facet(view, pivot, point(v), point(rim[i % #rim + 1]), Color3.fromHex(palette[v[3]]))
		end
	end
	view.Parent = image
	return cut
end
