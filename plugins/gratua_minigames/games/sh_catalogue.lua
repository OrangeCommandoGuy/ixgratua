ix.minigame:Register("ixGCMG_MiningCut", {
	name = "mgCutter",
	timeRestriction = 75,
	accent = "amber",
	showTimer = true,
	barLeft = "mgCutterMkIv",
	barRight = "mgProtocol01Cut",
	soundSuccess = "",
	difficulty = 1.6
})

ix.minigame:Register("ixGCMG_Reclamator", {
	name = "mgReclamator",
	timeRestriction = 60,
	accent = "green",
	showTimer = false,
	barLeft = "mgReclamatorMkIv",
	barRight = "mgProtocol0x5cAct"
})

ix.minigame:Register("ixGCMG_Attune", {
	name = "mgDamper",
	timeRestriction = 90,
	accent = "green",
	showTimer = true,
	barLeft = "mgDamperMkIv",
	barRight = "mgProtocol02Airwaves"
})

ix.minigame:Register("ixGCMG_Sonar", {
	name = "mgSonar",
	timeRestriction = 60,
	accent = "green",
	showTimer = false,
	barLeft = "mgSonarMkIv",
	barRight = "mgProtocol03Echo"
})

ix.minigame:Register("ixGCMG_Trace", {
	name = "mgTrace",
	timeRestriction = 70,
	accent = "green",
	showTimer = false,
	barLeft = "mgTraceMkIv",
	barRight = "mgProtocol04Grid"
})

ix.minigame:Register("ixGCMG_Siphon", {
	name = "mgStabiliser",
	timeRestriction = 120,
	accent = "green",
	showTimer = false,
	barLeft = "mgStabiliserMkIv",
	barRight = "mgProtocol05Core"
})

ix.minigame:Register("ixGCMG_Magnet", {
	name = "mgMagnet",
	timeRestriction = 60,
	accent = "green",
	showTimer = false,
	barLeft = "mgMagnetMkIv",
	barRight = "mgProtocol06Field"
})
