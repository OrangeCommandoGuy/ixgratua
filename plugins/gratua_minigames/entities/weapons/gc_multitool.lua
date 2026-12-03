AddCSLuaFile()

SWEP.Base = "gc_tool_base"

SWEP.PrintName = "Мультитул"
SWEP.Author = "Naast"
SWEP.Category = "[Gra'tua Cuun]"
SWEP.Spawnable = true
SWEP.AdminOnly = true

SWEP.Slot = 1
SWEP.SlotPos = 0

SWEP.WElements = {
	["fusioncutter"] = {
		type = "Model",
		model = "models/cosmo/starwarscutter.mdl",
		bone = "ValveBiped.Bip01_R_Hand",
		rel = "",
		pos = Vector(2.596, 4.675, 3.635),
		angle = Angle(-8.183, -17.532, -146.105),
		size = Vector(0.885, 0.885, 0.885),
		color = Color(255, 255, 255, 255),
		surpresslightning = false,
		material = "",
		skin = 0,
		bodygroup = {}
	},
	["lighteffect"] = {
		type = "Sprite",
		sprite = "sprites/animglow02",
		bone = "ValveBiped.Bip01_R_Hand",
		rel = "",
		pos = Vector(16.104, -1.558, -12.988),
		size = {x = 10, y = 10},
		color = Color(255, 0, 0, 255),
		nocull = true,
		additive = true,
		vertexalpha = true,
		vertexcolor = true,
		ignorez = false
	}
}

SWEP.MinigameHook = "GetMultitoolMinigame"
SWEP.AllowedGames = {"ixGCMG_MiningCut"}
SWEP.CAM_ID = "ixMultitool"

SWEP.sndDraw = "gratua.mg.draw"
SWEP.sndDetectLoop = "gratua.mg.detect"
SWEP.sndMiss = "gratua.mg.miss"
SWEP.sndFireLoop = "gratua.mg.fireLoop"
SWEP.sndSplineLoop = "gratua.mg.splineLoop"

SWEP.BeamFx = true
SWEP.MuzzleElement = "lighteffect"
SWEP.MuzzleOffset = Vector(0, 0, 0)
SWEP.BeamColorHot = Color(120, 225, 255)
SWEP.BeamColorCold = Color(255, 150, 60)
SWEP.BeamWidth = 2.4

SWEP.ForceSequence = "fixit"

SWEP.ScreenElement = "fusioncutter"
SWEP.SCREEN_POS = Vector(-2, 0, 24)
SWEP.SCREEN_ANG = Angle(150, 90, -90)
SWEP.CAM_DIST = 20
SWEP.CAM_FOV = 55
SWEP.CAM_POS_OFFSET = Vector(3, 9, 0)
SWEP.CAM_ANG_OFFSET = Angle(24, 15, 0)
SWEP.SCREEN_SMOOTH = 1
SWEP.SCREEN_MAXSPEED = 80
