SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "Old Republic Repeater"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "The E-60R Rocket Launcher (called a Missile Launcher in Battlefront 1), was issued to many of the B1 Battle Droids of the Confederacy of Independent Systems. The Battle Droids that were specialized with rocket launchers then became known as Assault Droids and Droid Marines."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire. Uses Rocket ammo."
if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/primary_rifle" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_tor_repeater", "vgui/swbf/mine", Color( 255, 255, 255, 255 ) )
killicon.Add( "astw2_swbf_magna_rocket", "vgui/swbf/mine", Color( 255, 255, 255, 255 ) )
end
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/rep_repeater_old.mdl"

SWEP.Primary.Damage = 2
SWEP.Primary.Delay = 5 / 100
SWEP.Primary.Acc = 0.01
SWEP.Primary.Recoil = 200
SWEP.Primary.RecoilAcc = 1
SWEP.Primary.Num = 2
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "AR2"
SWEP.Primary.ClipSize = 150
SWEP.Tracer = "effect_astw2_swbf_laser_teal"
SWEP.TracerOverride = 1

SWEP.CrosshairOverride = "crosshairs/swbf/launcher.png"

SWEP.Projectile = nil
SWEP.ProjectileForce = 25000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = "weapons/1misc_guns/fire1.ogg"
SWEP.Reload_Sound = "weapons/dc17/dc17_reload.ogg"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/cw/wpn_republic_lg_clipout.wav"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/cw/wpn_republic_lg_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/cw/wpn_republic_lg_bolt.wav"
SWEP.Sound_Draw = "weapons/star_wars_battlefront/cw/wpn_cis_lgEquip.wav"

SWEP.Secondary.Ammo = nil

SWEP.Magnification = 1.5

SWEP.MagDrop = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true
SWEP.Maginification = 1.5

SWEP.TrueScope = false

SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_reb_shotgun"

SWEP.HoldType_Lowered = "passive"
SWEP.HoldType_Aim = "physgun"
SWEP.HoldType_Hipfire = "physgun"
SWEP.Anim_Reload = ACT_GESTURE_RELOAD_SMG1
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2

SWEP.HorizontalRecoil = 0.75
