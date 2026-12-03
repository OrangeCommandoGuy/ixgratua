include( "ai.lua" )
include( "homing.lua" )
include( "shield.lua" )
include( "melee.lua" )
include( "reload.lua" )
include( "attacks.lua" )
include( "sights.lua" )
include( "ubgl.lua" )
include( "deploy.lua" )
include( "position.lua" )
include( "think.lua" )

AddCSLuaFile( "ai.lua" )
AddCSLuaFile( "homing.lua" )
AddCSLuaFile( "shield.lua" )
AddCSLuaFile( "melee.lua" )
AddCSLuaFile( "reload.lua" )
AddCSLuaFile( "attacks.lua" )
AddCSLuaFile( "sights.lua" )
AddCSLuaFile( "ubgl.lua" )
AddCSLuaFile( "deploy.lua" )
AddCSLuaFile( "position.lua" )
AddCSLuaFile( "think.lua" )

SWEP.Spawnable = false
SWEP.AdminOnly = false
SWEP.AutoSwitchFrom = true
SWEP.AutoSwitchTo = true
SWEP.ThirdPersonWeapon = true
SWEP.DrawCrosshair = false

SWEP.PrintName = ""
SWEP.Category = "ASTW2"
SWEP.Slot = 2
SWEP.Author = "Arctic"
SWEP.Contact = "https:--steamcommunity.com/id/ArcticWinterZzZ/"
SWEP.Purpose = ""
SWEP.Instructions = ""
SWEP.ASTWTWO = true
SWEP.ViewModel = nil
SWEP.WorldModel = ""

SWEP.Primary.Damage = 33
SWEP.Primary.DamageVariance = 1
SWEP.Primary.Delay = 60 / 700
SWEP.Primary.Acc = 1 / 100
SWEP.Primary.Recoil = 500
SWEP.Primary.RecoilAcc = 250
SWEP.Primary.MaxRecoilAcc = 2500
SWEP.Primary.RecoilRecovery = 2750
SWEP.Primary.Num = 1
SWEP.BulletsPerShot = 1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "smg1"
SWEP.Primary.ClipSize = 30
SWEP.Primary.DefaultClip = 0
SWEP.BulletSize = 0
SWEP.Primary.DamageType = DMG_BULLET
SWEP.Fire_AngleOffset = Angle(0, 0, 0)
SWEP.Primary.IgniteTimer = 1
SWEP.UniqueFiremode = ""

SWEP.Disposable = false

SWEP.Special = ""

SWEP.Projectile = nil
SWEP.ProjectileForce = 2500
SWEP.ProjectileTumble = false
SWEP.ProjectileIsGrenade = false
SWEP.ProjectileAngle = Angle(0, 0, 0)
SWEP.UBGL_Delay = 0.25
SWEP.UBGL_Sound = ""
SWEP.UBGL_Anim = ACT_HL2MP_GESTURE_RELOAD_AR2
SWEP.UBGL_Ammo = "astw2_rg"
SWEP.Projectile2 = nil
SWEP.BurstLength = 0
SWEP.Effect_MuzzleAttachment = 1
SWEP.Effect_MuzzleFlash = "astw2_muzzleflash"
SWEP.UBGLMuzzleFlash = "astw2_muzzleflash"
SWEP.Effect_ShellAttachment = 2
SWEP.Effect_ShellDelay = 0
SWEP.Effect_ShellEject = ""
SWEP.Tracer = "astw2_trailtracer"
SWEP.Suppressed = false
SWEP.TracerOverride = nil
SWEP.TracerCol = nil

SWEP.ExplosiveDamage = 0
SWEP.ExplosiveRadius = 8

SWEP.Melee = false
SWEP.Melee_Damage = nil
SWEP.Melee_Sound = "weapons/knife/knife_slash1.wav"
SWEP.Melee_Swing = false
SWEP.Melee_SwingTime = 0.25
SWEP.Melee_Range = 4
SWEP.Melee_Range_Forward = 0
SWEP.Melee_HitSound = "physics/metal/chain_impact_hard2.wav"
SWEP.Melee_HitHumanSound = "weapons/knife/knife_hit1.wav"
SWEP.Melee_DamageType = DMG_SLASH
SWEP.Melee_Trace_Offset = Angle(0, 0, 0)
SWEP.Melee_Decal = ""

SWEP.Sound = ""
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_PitchMax = 110
SWEP.Sound_PitchMin = 90
SWEP.Sound_Magout = "weapons/ak47/ak47_clipout.wav"
SWEP.Sound_Magin = "weapons/ak47/ak47_clipin.wav"
SWEP.Sound_Boltpull = "weapons/ak47/ak47_boltpull.wav"
SWEP.Sound_BoltActionDelay = 0
SWEP.Sound_BoltAction = nil
SWEP.Sound_BoltActionPitch = 100
SWEP.Sound_Draw = nil
SWEP.Sound_Holster = nil
SWEP.Sound_Equip = nil

SWEP.Secondary.Ammo = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true
SWEP.RevolverReload = false
SWEP.InfAmmo = false

SWEP.WeaponIsShield = false
SWEP.ShieldPosOverride = Vector( 0, 0, 0 )
SWEP.ShieldAngOverride = Angle( 180, 180, 0 )

SWEP.NoCrosshair = false
SWEP.CrosshairOverride = nil
SWEP.CrosshairSizeOverride = 1

SWEP.Tracking = false
SWEP.TrackMode = "SACLOS"

SWEP.HasVisibleLaser = false
SWEP.LaserTexture = Material( "effects/redflare" )
SWEP.TrackingRange = 30000

SWEP.SpeedMult = 1
SWEP.IgnoreSpeedMult = false

SWEP.HoldType_Lowered = "none"
SWEP.HoldType_Aim = "rpg"
SWEP.HoldType_Hipfire = nil
SWEP.Anim_Reload = ACT_HL2MP_GESTURE_RELOAD_AR2
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2
SWEP.Anim_Melee = nil
SWEP.HoldType_Throw = "grenade"

SWEP.NightScope = false
SWEP.Magnification = 1.0
SWEP.TrueScope = false
SWEP.TrueScopeImage = Material("scopes/simple.png")
SWEP.TrueScopeStab = 128

SWEP.CanRest = true
SWEP.Bipod = false
SWEP.NeverHipfire = false

SWEP.DeployTime = 0.25
SWEP.NPCUnusable = false

SWEP.MuzzlePosOverride = nil
SWEP.EjectPosOverride = nil
SWEP.EjectAngOverride = nil

SWEP.IsFromNPC = false

SWEP.InfoboxOffset = Vector(16, -2, -2)

SWEP.LastFireTime = 0
SWEP.TimeTilRest = 0
SWEP.RestPassiveDelay = 3

if CLIENT then
    SWEP.Recoil = 0
    SWEP.RecoilDir = 0
    SWEP.LastRaiseTime = 0
    SWEP.NextRest = 0
end

function SWEP:DrawWorldModel()
    if self.WorldModel then
        self:DrawModel()
    end
end

function SWEP:GetAmmoDisplay()
end

function SWEP:SecondaryAttack()
    return false
end
