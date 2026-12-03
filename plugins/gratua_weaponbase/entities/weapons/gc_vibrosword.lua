SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "gc_saber_base"
SWEP.saberStyle = "SS_MEDIUM"
SWEP.saberLocomotion = true
SWEP.saberMaxPlaybackRate = 1.6
SWEP.saberMaxRunPlaybackRate = 1
SWEP.IsAlwaysRaised = true

SWEP.PrintName = "Vibrosword"
SWEP.Category = "[Gra'tua Cuun] Weapons"
SWEP.Slot = 3
SWEP.Author = "Naast"
SWEP.Purpose = ""

if (CLIENT) then
	SWEP.Purpose = L("saberVibroswordPurpose")
	SWEP.Instructions = L("saberVibroswordControls")
end

SWEP.ViewModel = nil
SWEP.WorldModel = "models/Gibs/HGIBS_rib.mdl"
SWEP.HoldType = "knife"
SWEP.ShowWorldModel = false

SWEP.WElements = {
	["b"] = {
		type = "Model",
		model = "models/epangelmatikes/vsword/vsword.mdl",
		bone = "ValveBiped.Bip01_R_Hand",
		rel = "",
		pos = Vector(5, 1.5, -9),
		angle = Angle(0, 80, 80),
		size = Vector(0.6, 0.6, 0.6),
		color = Color(255, 255, 255, 255),
		surpresslightning = false,
		material = "",
		skin = 0,
		bodygroup = {}
	}
}

SWEP.trailElement = "b"
SWEP.trailAxis = "right"
SWEP.trailLength = 33
