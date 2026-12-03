SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "gc_base"

SWEP.PrintName = "Taskmaster-2"
SWEP.Category = "[Gra'tua Cuun] Weapons"
SWEP.Slot = 3
SWEP.Author = "Naast"
SWEP.Purpose = "..."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire."
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/imp_blaster_old.mdl"

SWEP.Primary.Damage = 8
SWEP.Primary.RPM = 350
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "AR2"
SWEP.Primary.ClipSize = 25
SWEP.Primary.DefaultClip = 0
SWEP.tracer = "effect_astw2_swbf_laser_red"

SWEP.sound = "everfall/weapons/republic/dc-17 heavy.wav"
SWEP.soundMagout = "everfall/weapons/handling/reload_gentle/drum/023d-000008bf.mp3"
SWEP.soundMagin = "everfall/weapons/handling/reload_gentle/mag_load/023d-00000658.mp3"
SWEP.animReload = ACT_HL2MP_GESTURE_RELOAD_SHOTGUN
SWEP.animShoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2

SWEP.soundVol = 100
SWEP.soundPitch = 95
SWEP.soundDraw = "everfall/weapons/handling/reload_gentle/other/023d-00000f2f.mp3"

SWEP.reloadTime = 2.1
SWEP.spread = Vector(0.005, 0.025, 0)
SWEP.recoil = 1.5
SWEP.HoldType = "ar2"
SWEP.holdTypeAim = "rpg"
SWEP.Primary.Num = 1
SWEP.projectile = "boomerang"

SWEP.charge = {
	time = 0.8,
	minFrac = 0.3,
	damageMul = 1.5,
	scaleMul = 1.3,
	speedMul = 1.2,
	cooldown = 0.2,
	holdDelay = 0.25,
	burst = 3,
	burstInterval = 0.08,
	burstCooldown = 0.3
}
