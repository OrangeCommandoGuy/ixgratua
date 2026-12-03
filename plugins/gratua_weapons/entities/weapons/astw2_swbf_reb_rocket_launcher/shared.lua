SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "HH-15 Missile Launcher"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "The HH-15 was used heavily as a support weapon for ground forces, notably the Rebel Vanguards. It was unique as it could fire two high-explosive missiles at a time instead of one, doubling the damage."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire. Uses Rocket ammo."
if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/primary_rifle" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_reb_rocket", "vgui/swbf/mine", Color( 255, 255, 255, 255 ) )
killicon.Add( "astw2_swbf_landmine_placed", "vgui/swbf/mine", Color( 255, 255, 255, 255 ) )
end
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/REB_Rocket_Launcher.mdl"

SWEP.Primary.Damage = 450
SWEP.Primary.Delay = 60 / 350
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 2
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "RPG_Round"
SWEP.Primary.ClipSize = 2
SWEP.CrosshairOverride = "crosshairs/swbf/launcher.png"

SWEP.Projectile = "astw2_swbf_reb_rocket"
SWEP.ProjectileForce = 1000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = "weapons/star_wars_battlefront/gcw/wpn_all_torplauncher_fire.wav"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/gcw/wpn_rebel_lg_clipout.wav"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/gcw/wpn_rebel_lg_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/gcw/wpn_rebel_lg_bolt.wav"
SWEP.Sound_Draw = "weapons/star_wars_battlefront/gcw/wpn_rebel_lgEquip.wav"

SWEP.UniqueFiremode = "SACT"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 4
SWEP.CannotChamber = true
SWEP.Maginification = 2.5

SWEP.TrueScope = false

SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_reb_shotgun"

SWEP.HoldType_Lowered = "passive"
SWEP.HoldType_Aim = "rpg"
SWEP.HoldType_Hipfire = "rpg"
SWEP.Anim_Reload = ACT_HL2MP_GESTURE_RELOAD_RPG
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_RPG
