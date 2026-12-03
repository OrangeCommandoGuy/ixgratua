include("shared.lua")

ENT.storedPanels = {
	["ixGCBountyTerminal"] = {
		pos = Vector(-3.5, -11, 50.25),
		ang = Angle(0, 90, 28),
		res = 0.01
	}
}

ENT.shots = {
	[1] = {
		pos = Vector(14.221917152405, -4.8555345535278, 64.773551940918),
		ang = Angle(56.090930938721, -177.98606872559, 0),
		fov = 50.7,
		associatedPanels = {"ixGCBountyTerminal"}
	}
}
