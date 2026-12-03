SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "MiniMag PTL Rocket Launcher"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "The MiniMag PTL was a newer version of the PLX-1 missile launcher that is used by the Imperial heavy weapons specialists and Imperial Marines; and the clones before them. Like the PLX-1, its firing chamber was specifically designed for proton torpedoes (hence the acronym), though it was capable of firing other ordnance."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire. Uses Rocket ammo."
if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/primary_rifle" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_imp_rocket", "vgui/swbf/mine", Color( 255, 255, 255, 255 ) )
killicon.Add( "astw2_swbf_landmine_placed", "vgui/swbf/mine", Color( 255, 255, 255, 255 ) )
end
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/IMP_Rocket_Launcher.mdl"

SWEP.Primary.Damage = 450
SWEP.Primary.Delay = 60 / 80
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "RPG_Round"
SWEP.Primary.ClipSize = 1
SWEP.CrosshairOverride = "crosshairs/swbf/launcher.png"

SWEP.Projectile = "astw2_swbf_imp_rocket"
SWEP.ProjectileForce = 1000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = "weapons/star_wars_battlefront/gcw/wpn_all_torplauncher_fire.wav"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/gcw/wpn_empire_lg_clipout.wav"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/gcw/wpn_empire_lg_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/gcw/wpn_empire_lg_bolt.wav"
SWEP.Sound_Draw = "weapons/star_wars_battlefront/gcw/wpn_empire_lgEquip.wav"

SWEP.UniqueFiremode = "SACT"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 4
SWEP.CannotChamber = true
SWEP.Maginification = 2.5

SWEP.TrueScope = false

SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_reb_bowcaster"
SWEP.HoldType_Lowered = "slam"
SWEP.HoldType_Aim = "rpg"
SWEP.HoldType_Hipfire = "rpg"
SWEP.Anim_Reload = ACT_HL2MP_GESTURE_RELOAD_RPG
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_RPG
