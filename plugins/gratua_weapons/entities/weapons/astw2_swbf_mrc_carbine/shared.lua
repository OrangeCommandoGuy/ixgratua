SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "Laser Carbine"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "Designed to fire solid projectiles, this crude but reliable rifle is excellent at hitting targets at extreme ranges and penetrating energy shields."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire."
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/mrc_rifle_carbine.mdl"

if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/primary_rifle" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_mrc_carbine", "vgui/swbf/primary_rifle", Color( 255, 255, 255, 255 ) )
end

SWEP.Primary.Damage = 30
SWEP.Primary.Delay = 40 / 120
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "AR2"
SWEP.Primary.ClipSize =  15
SWEP.Tracer = "effect_astw2_swbf_laser_green"
SWEP.TracerOverride = 1

SWEP.Projectile = nil
SWEP.ProjectileForce = 25000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = {"weapons/papanoidas_blaster/wpn_papanoidasblaster_shoot_1.ogg", "weapons/papanoidas_blaster/wpn_papanoidasblaster_shoot_2.ogg", "weapons/papanoidas_blaster/wpn_papanoidasblaster_shoot_3.ogg"}
SWEP.Reload_Sound = "weapons/dc17/dc17_reload.ogg"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/gcw/wpn_empire_med_clipout.wav"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/gcw/wpn_empire_med_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/common/silence.wav"
SWEP.Secondary.Ammo = nil
SWEP.Sound_Draw = "weapons/star_wars_battlefront/gcw/wpn_rebel_medEquip.wav"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true

SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_tus_rifle"

SWEP.Magnification = 2

SWEP.TrueScope = false
SWEP.CrosshairOverride = "crosshairs/swbf/rifle.png"

SWEP.HoldType_Lowered = "passive"
SWEP.HoldType_Aim = "rpg"
SWEP.HoldType_Hipfire = "ar2"
SWEP.Anim_Reload = ACT_GESTURE_RELOAD_SMG1
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2

SWEP.HorizontalRecoil = 1
