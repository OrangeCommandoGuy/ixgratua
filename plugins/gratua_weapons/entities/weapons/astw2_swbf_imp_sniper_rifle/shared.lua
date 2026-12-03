SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "E-11s Sniper Rifle"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "The E-11s Sniper Rifle is used by the Galactic Empire Scout Troopers. This weapon is the successor of the acclaimed DC-15x Sniper Rifle used by the Clone Sharpshooters during the Clone Wars."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire."
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/IMP_Sniper_rifle.mdl"

if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/sniper" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_imp_sniper_rifle", "vgui/swbf/sniper", Color( 255, 255, 255, 255 ) )
end

SWEP.Primary.Damage = 100
SWEP.Primary.Delay = 0.45
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "SniperRound"
SWEP.Primary.ClipSize =  6
SWEP.Tracer = "effect_astw2_swbf_laser_green_sniper"
SWEP.TracerOverride = 1

SWEP.Projectile = nil
SWEP.ProjectileForce = 25000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = "weapons/star_wars_battlefront/gcw/wpn_imp_sniperrifle_fire.wav"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/gcw/wpn_empire_med_clipout.wav"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/gcw/wpn_empire_med_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/common/silence.wav"
SWEP.Secondary.Ammo = nil
SWEP.Sound_Draw = "weapons/star_wars_battlefront/gcw/wpn_empire_medEquip.wav"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true

SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_imp_sniper"

SWEP.Magnification = 4

SWEP.TrueScope = true
SWEP.TrueScopeImage = Material("scopes/swbf/scope_generic4.png")

SWEP.CrosshairOverride = "crosshairs/swbf/sniper.png"

SWEP.HoldType_Lowered = "passive"
SWEP.HoldType_Aim = "crossbow"
SWEP.HoldType_Hipfire = "ar2"
SWEP.Anim_Reload = ACT_HL2MP_GESTURE_RELOAD_CROSSBOW
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_CROSSBOW

