SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "Thermal Detonator"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 4
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "The 14-ounce M67 fragmentation grenade consists of a 2.5” steel sphere surrounding 6.5 ounces of high explosive. Upon detonation, the steel sphere shatters, emitting a burst of high-velocity shrapnel."
SWEP.Instructions = "ATTACK2 to aim. Hold ATTACK1 to bring explosive up, release to throw/place. Release ATTACK2 to cancel."
if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/grenade" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_thermal_detonator", "vgui/swbf/grenade", Color( 255, 255, 255, 255 ) )
end

SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/thermaldetonator.mdl"

SWEP.Primary.Damage = 12
SWEP.Primary.Delay = 1
SWEP.Primary.Acc = 0
SWEP.Primary.Recoil = 350
SWEP.Primary.RecoilAcc = 100
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "Grenade"
SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = 1

SWEP.Projectile = "astw2_swbf_thermal_detonator_thrown"
SWEP.ProjectileForce = 10000
SWEP.ProjectileIsGrenade = true

SWEP.Sound = "weapons/star_wars_battlefront/common/wpn_throw02.wav"
SWEP.Sound_Vol = 75
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/usp/usp_clipout.wav"
SWEP.Sound_Magin = "weapons/usp/usp_clipin.wav"
SWEP.Sound_Boltpull = "weapons/usp/usp_slideback.wav"
SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 0
SWEP.CannotChamber = true

SWEP.CanRest = false

SWEP.HoldType_Lowered = "grenade"
SWEP.HoldType_Aim = "grenade"
SWEP.HoldType_Throw = "grenade"
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_GRENADE
