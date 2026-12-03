SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "Wrist Blaster"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "The Wrist Blaster is a rapid-fire blaster, very similar to Blaster Rifles, but is built directly into the wrist of the Super Battle Droid. The Wrist Blaster has a slightly lower rate of fire than Blaster Rifles, but does more damage per shot to compensate."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire. Uses AR2 ammo."
if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/primary_rifle" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_cis_wrist_blaster", "vgui/swbf/primary_rifle", Color( 255, 255, 255, 255 ) )
killicon.Add( "astw2_swbf_wrist_rocket", "vgui/swbf/mine", Color( 255, 255, 255, 255 ) )
end
SWEP.ViewModel = nil
SWEP.WorldModel = "models/star_wars_battlefront/sides/cis/1st/c_arms_sbd.mdl"
SWEP.ShowWorldModel = false
SWEP.Primary.Damage = 20
SWEP.Primary.Delay = 54 / 285
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "AR2"
SWEP.Primary.ClipSize = 90
SWEP.Tracer = "effect_astw2_swbf_laser_red"
SWEP.TracerOverride = 1
SWEP.Projectile = nil
SWEP.ProjectileForce = 2500
SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_cis_blaster"

SWEP.Sound = "weapons/star_wars_battlefront/cw/wpn_cis_blaster_fire.wav"
SWEP.Sound_Vol = 110
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/cw/wpn_cis_med_clipout.wav"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/cw/wpn_cis_med_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/common/silence.wav"
SWEP.Sound_Draw = "weapons/star_wars_battlefront/cw/wpn_cis_medEquip.wav"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.Projectile = nil
SWEP.ProjectileForce = 2500
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.ReloadTime = 2
SWEP.CannotChamber = false
SWEP.Suppressed = false

SWEP.HasVisibleLaser = false

SWEP.Magnification = 1
SWEP.SpeedMultSights = 0.75
SWEP.CrosshairOverride = "crosshairs/swbf/rifle.png"

SWEP.HoldType_Lowered = "slam"
SWEP.HoldType_Aim = "rpg"
SWEP.HoldType_Hipfire = "slam"
SWEP.Anim_Reload = ACT_GESTURE_RELOAD_SMG1
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2
