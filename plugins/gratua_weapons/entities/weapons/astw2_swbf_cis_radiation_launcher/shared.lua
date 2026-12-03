SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "RD-4 Radiation Launcher"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "The Radiation Launcher is a projectile weapon that fires small green radioactive grenades. It is exact the same physically as the Grenade Launcher(of which it is a type), with the exception that it uses radiation grenades and that it can only cause damage to non Droid infantry. It is used as a secondary weapon by the Magna Guard."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire. Uses Rocket ammo."
if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/primary_rifle" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_cis_radiation_launcher", "vgui/swbf/primary_rifle", Color( 255, 255, 255, 255 ) )
killicon.Add( "astw2_swbf_radiation_grenade", "vgui/swbf/primary_rifle", Color( 255, 255, 255, 255 ) )
end
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/CIS_Radiation_Launcher.mdl"

SWEP.Primary.Damage = 450
SWEP.Primary.Delay = 1.2
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 2
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "SMG1_Grenade"
SWEP.Primary.ClipSize = 5
SWEP.CrosshairOverride = "crosshairs/swbf/launcher.png"

SWEP.Projectile = "astw2_swbf_radiation_grenade"
SWEP.ProjectileForce = 9000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = "weapons/star_wars_battlefront/cw/wpn_rep_grenadelaunch_fire.wav"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/cw/wpn_cis_med_clipout.wav"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/cw/wpn_cis_med_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/common/silence.wav"
SWEP.Sound_Draw = "weapons/star_wars_battlefront/cw/wpn_cis_medEquip.wav"

SWEP.UniqueFiremode = "SACT"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true
SWEP.Maginification = 2.5

SWEP.TrueScope = false
SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_imp_sniper"

SWEP.HoldType_Lowered = "passive"
SWEP.HoldType_Aim = "rpg"
SWEP.HoldType_Hipfire = "ar2"
SWEP.Anim_Reload = ACT_GESTURE_RELOAD_SMG1
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_CROSSBOW

