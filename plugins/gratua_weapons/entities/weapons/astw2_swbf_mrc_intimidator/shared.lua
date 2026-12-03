SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "IR-5 'Intimidator'"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "The ST-1 Blaster Pistol is a Imperial weapon, that it is used by some of the Imperial Units. It is also a great weapon and asset to have."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire."
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/msm_blaster_intimidator.mdl"

if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/secondary" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_mrc_intimidator", "vgui/swbf/secondary", Color( 255, 255, 255, 255 ) )
end

SWEP.Primary.Damage = 42
SWEP.Primary.Delay = 60 / 330
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "Pistol"
SWEP.Primary.ClipSize =  10
SWEP.Tracer = "effect_astw2_swbf_laser_red"
SWEP.TracerOverride = 1

SWEP.Projectile = nil
SWEP.ProjectileForce = 25000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = "weapons/star_wars_battlefront/bh/a3_load_00077.wav"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/jd_oc/bryar_reload.mp3"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/common/wpn_energyRecharge.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/common/silence.wav"
SWEP.Secondary.Ammo = nil
SWEP.Sound_Draw = "weapons/star_wars_battlefront/gcw/wpn_empire_smlEquip.wav"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true

SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_imp_shotgun"

SWEP.Magnification = 1

SWEP.TrueScope = false
SWEP.CrosshairOverride = "crosshairs/swbf/blaster_pistol.png"

SWEP.HoldType_Lowered = "slam"
SWEP.HoldType_Aim = "revolver"
SWEP.HoldType_Hipfire = "pistol"
SWEP.Anim_Reload = ACT_GESTURE_RELOAD_SMG1
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_PISTOL

