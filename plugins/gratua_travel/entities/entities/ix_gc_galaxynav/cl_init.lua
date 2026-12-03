include("shared.lua")

ENT.shots = {
	[1] = {
		pos = Vector(-35.49435043335, 10.108860015869, 47.562362670898),
		ang = Angle(12.754422187805, -0.16244305670261, 0.032680239528418),
		fov = 49,
		associatedPanels = {"ixGCGalaxyNav"},
		excludedPanels = {},
		onSwitch = function(self)

		end
	}
}

ENT.storedPanels = {
	["ixGCGalaxyNav"] = {
		pos = Vector(-9.8, 17.6, 47),
		ang = Angle(0, -90, 68),
		res = 0.01
	}
}
