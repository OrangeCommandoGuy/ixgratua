SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "gc_base"

SWEP.PrintName = "NR-38 Marksman Rifle"
SWEP.Category = "[Gra'tua Cuun] Weapons"
SWEP.Slot = 3
SWEP.Author = "Naast"
SWEP.Purpose = "..."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire."
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/reb_rifle.mdl"

SWEP.Primary.Damage = 15
SWEP.Primary.RPM = 125
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "AR2"
SWEP.Primary.ClipSize = 10
SWEP.Primary.DefaultClip = 0
SWEP.tracer = "effect_astw2_swbf_laser_red"

SWEP.sound = "weapons/star_wars_battlefront/gcw/wpn_all_sniperrifle_fire.wav"
SWEP.soundMagout = "everfall/weapons/handling/reload_techy/0215-00001ef7.mp3"
SWEP.soundMagin = "everfall/weapons/handling/reload_techy/023d-000000ec.mp3"
SWEP.soundBoltpull = "everfall/weapons/handling/reload_techy/023d-0000092f.mp3"
SWEP.animReload = ACT_HL2MP_GESTURE_RELOAD_SMG1
SWEP.animShoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_REVOLVER

SWEP.soundVol = 100
SWEP.soundPitch = 95
SWEP.soundDraw = "everfall/weapons/handling/reload_techy/023d-00000463.mp3"

SWEP.reloadTime = 2.5
SWEP.spread = Vector(0, 0, 0)
SWEP.recoil = 5
SWEP.HoldType = "ar2"
SWEP.boltAction = false
SWEP.animBolt = "gesture_reload_ar2"
SWEP.boltTime = 1.25
SWEP.boltTweenDelay = 0.6
SWEP.boltTweenEnabled = true
SWEP.boltTweenTime = 0.5

SWEP.StatusEffects = {
	{id = "electricity", chance = 100},
	{id = "bleeding", chance = 30}
}
SWEP.scope = true
SWEP.scopeFOV = 22
SWEP.scopeType = "ballistic"
SWEP.scopeSway = 0.7
SWEP.scopeSwaySteady = 0.1
SWEP.scopeHoldDrain = 30
SWEP.scopeBreathRecover = 2
SWEP.projectile = "piercer"
SWEP.projectileSpeed = 4200
SWEP.boltColor = Vector(255, 70, 40)
