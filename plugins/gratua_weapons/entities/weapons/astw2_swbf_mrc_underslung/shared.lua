SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "Underslung Rotary Blaster Carbine"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "The underslung rotary blaster carbine was an unusually-designed blaster carbine with a handle mounted on top of its rotating barrel. It used multiple galven coils to prevent overheating at high rates of fire. It was fired from the hip and was not very accurate, but it did provide a steady stream of fire."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire."
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/cis_carbine.mdl"

if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/primary_rifle" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_mrc_underslung", "vgui/swbf/primary_rifle", Color( 255, 255, 255, 255 ) )
end

SWEP.Primary.Damage = 11
SWEP.Primary.Delay = 60 / 800
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "AR2"
SWEP.Primary.ClipSize =  90
SWEP.Tracer = "effect_astw2_swbf_laser_purple"
SWEP.TracerOverride = 1

SWEP.Projectile = nil
SWEP.ProjectileForce = 25000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = "weapons/star_wars_battlefront/bh/b3_load_00055.wav"
SWEP.Reload_Sound = "weapons/dc17/dc17_reload.ogg"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 110
SWEP.Sound_Magout = "weapons/star_wars_battlefront/jd_oc/hvy_rpter_reload.mp3"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/cw/wpn_republic_lg_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/cw/wpn_republic_lg_bolt.wav"
SWEP.Secondary.Ammo = nil
SWEP.Sound_Draw = "weapons/star_wars_battlefront/cw/wpn_republic_lgEquip.wav"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true

SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_cis_bulldog"

SWEP.Magnification = 1.5

SWEP.TrueScope = false
SWEP.CrosshairOverride = "crosshairs/swbf/rifle.png"

SWEP.HoldType_Lowered = "passive"
SWEP.HoldType_Aim = "rpg"
SWEP.HoldType_Hipfire = "ar2"
SWEP.Anim_Reload = ACT_GESTURE_RELOAD_SMG1
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2

SWEP.HorizontalRecoil = 1

