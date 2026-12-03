SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "Dual Westar-34"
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
killicon.Add( "astw2_swbf_cis_dual_westar34", "vgui/swbf/primary_rifle", Color( 255, 255, 255, 255 ) )
killicon.Add( "astw2_swbf_cis_dual_westar34", "vgui/swbf/primary_rifle", Color( 255, 255, 255, 255 ) )
end
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/cis_blaster_westar_dual.mdl"
SWEP.ShowWorldModel = true
SWEP.Primary.Damage = 20
SWEP.Primary.Delay = 54 / 500
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "Pistol"
SWEP.Primary.ClipSize = 60
SWEP.Tracer = "effect_astw2_swbf_laser_red"
SWEP.TracerOverride = 1
SWEP.Projectile = nil
SWEP.ProjectileForce = 2500
SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_cis_blaster"

SWEP.Sound = "weapons/star_wars_battlefront/bh/a3_load_00077.wav"
SWEP.Sound_Vol = 110
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "swbf/common/drd_droideka_fold.wav"
SWEP.Sound_Magin = "swbf/common/drd_droideka_unfold.wav"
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
SWEP.HoldType_Aim = "duel"
SWEP.HoldType_Hipfire = "duel"
SWEP.Anim_Reload = ACT_HL2MP_GESTURE_RELOAD_DUAL
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_DUAL
