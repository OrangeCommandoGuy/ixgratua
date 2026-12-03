SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "gc_base"

SWEP.PrintName = "EE-3"
SWEP.Category = "[Gra'tua Cuun] Weapons"
SWEP.Slot = 3
SWEP.Author = "Naast"
SWEP.Purpose = "..."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire."
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/imp_rifle_ee3.mdl"

SWEP.Primary.Damage = 4
SWEP.Primary.RPM = 200
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "AR2"
SWEP.Primary.ClipSize = 30
SWEP.Primary.DefaultClip = 0
SWEP.tracer = "effect_astw2_swbf_laser_red"

SWEP.sound = "w/ee3.wav"
SWEP.soundMagout = "everfall/weapons/handling/reload_heavy/mag_eject/023d-00000073.mp3"
SWEP.soundMagin = "everfall/weapons/handling/reload_heavy/mag_load/0215-00001e9a.mp3"
SWEP.soundBoltpull = "everfall/weapons/handling/reload_heavy/locknload/023d-000008a0.mp3"
SWEP.animReload = ACT_HL2MP_GESTURE_RELOAD_SMG1
SWEP.animShoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2

SWEP.soundVol = 100
SWEP.soundPitch = 95
SWEP.soundDraw = "everfall/weapons/handling/reload_gentle/locknload/023d-00000871.mp3"

SWEP.reloadTime = 2.5
SWEP.spread = Vector(0.0025, 0.0025, 0)
SWEP.recoil = 1
SWEP.HoldType = "ar2"
SWEP.holdTypeAim = "rpg"

SWEP.burst = 4
SWEP.burstInterval = 0.075
SWEP.burstCooldown = 0.25

SWEP.scope = true
SWEP.scopeFOV = 25
SWEP.scopeType = "mildot"
SWEP.scopeSway = 0.7
SWEP.scopeSwaySteady = 0.1
SWEP.scopeHoldDrain = 30
SWEP.scopeBreathRecover = 2

SWEP.charge = {
	time = 1,
	minFrac = 0.25,
	damageMul = 3,
	scaleMul = 2.2,
	speedMul = 1.35,
	chargedType = "ricochet",
	sound = "weapons/physcannon/energy_sing_loop4.wav",
	cooldown = 0.15,
	holdDelay = 0.6,
	doubleTap = 0.2
}
