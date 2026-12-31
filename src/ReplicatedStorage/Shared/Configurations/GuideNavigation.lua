--!strict
-- ReplicatedStorage/Shared/Configurations/GuideNavigation

-- Authored walking surfaces in studs, relative to the Base pivot. Positive Z faces
-- the Shrine bridge. These hints do not define gameplay or interaction boundaries.
return table.freeze({
	frontDoor = Vector3.new(0, 6, -30),
	rearDoor = Vector3.new(0, 6, 38),
	bridgeEndZ = -195,
	bridgeStartZ = -72,
	bridgeHalfWidth = 10,
	arrivalStuds = 7,
	arenaInsetStuds = 16,
})
