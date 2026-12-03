SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "gc_base"

SWEP.PrintName = "Liquidator"
SWEP.Category = "[Gra'tua Cuun] Weapons"
SWEP.Slot = 2
SWEP.Author = "Naast"
SWEP.Purpose = "..."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire. Barrels alternate."
SWEP.ViewModel = nil

SWEP.WorldModel = "models/weapons/star_wars_battlefront/msm_blaster_intimidator.mdl"

SWEP.Primary.Damage = 2
SWEP.Primary.RPM = 550
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "pistol"
SWEP.Primary.ClipSize = 60
SWEP.Primary.DefaultClip = 0
SWEP.tracer = "effect_astw2_swbf_laser_blue"

SWEP.guns = {
	{
		bone = "ValveBiped.Bip01_R_Hand",
		sound = {
			{"weapons/gc/gc_liquidator_shot1.mp3", "weapons/star_wars_battlefront/bh/a1_load_00117.wav"}
		},
		damageMul = 1,
		pitchMin = 102,
		pitchMax = 112
	},
	{
		bone = "ValveBiped.Bip01_L_Hand",
		sound = {
			{"weapons/gc/gc_liquidator_shot2.mp3", "weapons/star_wars_battlefront/bh/a1_load_00118.wav"}
		},
		damageMul = 1.35,
		pitchMin = 86,
		pitchMax = 96
	}
}

SWEP.dualMirrorRoll = true
SWEP.dualOffset = Vector(0, 2, -7)
SWEP.dualAngleOffset = nil

SWEP.sound = "weapons/star_wars_battlefront/cw/wpn_cis_blaster_fire.wav"
SWEP.soundVol = 55
SWEP.soundPitchMin = nil
SWEP.soundPitchMax = nil
SWEP.soundMagout = "weapon_hand/reload_heavy/mag_eject/023d-00000e58.mp3"
SWEP.soundMagin = "shared/overheat/overheat_fix_3.wav"
SWEP.soundBoltpull = "weapon_hand/reload_heavy/locknload/023d-00000f56.mp3"
SWEP.soundDraw = "weapon_hand/reload_gentle/locknload/023d-00000920.mp3"
SWEP.soundReloadEnd = "weapon_hand/reload_shells/alien_shells/02fa-00000a43.mp3"

SWEP.animReload = ACT_HL2MP_GESTURE_RELOAD_DUEL
SWEP.animShoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_DUEL
SWEP.gestureWeightShoot = 0.75
SWEP.gestureRateShoot  = 2
SWEP.HoldType = "duel"
SWEP.holdTypeAim = "duel"

SWEP.reloadTime = 3
SWEP.spread = Vector(0.021, 0.021, 0)
SWEP.recoil = 0.8
SWEP.magCaliber = "blaster"
SWEP.deployTime = 1

SWEP.chargeStatusEffects = {"fire", "bleeding"}
SWEP.statusChargeMin = 12
SWEP.statusChargeMax = 15
SWEP.projectile = "seeker"
