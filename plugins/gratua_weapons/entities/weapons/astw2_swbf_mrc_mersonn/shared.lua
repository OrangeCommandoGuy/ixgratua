SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "Merr-Sonn Portable Missile System"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = ""
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire. Uses Rocket ammo."
if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/mine" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_mrc_mersonn", "vgui/swbf/mine", Color( 255, 255, 255, 255 ) )
killicon.Add( "astw2_swbf_micro_rocket", "vgui/swbf/mine", Color( 255, 255, 255, 255 ) )
end
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/mrc_mersonn.mdl"

SWEP.Primary.Damage = 450
SWEP.Primary.Delay = 1
SWEP.Primary.Acc = 0.01
SWEP.Primary.RecoilAcc = 100
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "RPG_Round"
SWEP.Primary.ClipSize = 4
SWEP.CrosshairOverride = "crosshairs/swbf/launcher.png"
SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_imp_shotgun"

SWEP.Projectile = "astw2_swbf_micro_rocket"
SWEP.ProjectileForce = 1000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = "weapons/star_wars_battlefront/jd_oc/mersonn_fire.mp3"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/jd_oc/mersonn_reload.mp3"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/cw/wpn_republic_med_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/common/silence.wav"
SWEP.Sound_Draw = "weapons/star_wars_battlefront/cw/wpn_republic_medEquip.wav"

SWEP.UniqueFiremode = "SACT"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true
SWEP.Maginification = 2.5

SWEP.TrueScope = false

SWEP.HoldType_Lowered = "passive"
SWEP.HoldType_Aim = "rpg"
SWEP.HoldType_Hipfire = "crossbow"
SWEP.Anim_Reload = ACT_GESTURE_RELOAD_SMG1
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_CROSSBOW

