SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "SE-14 Blaster Pistol"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 1
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "The SE-14 is the side arm of the Battle Droids of the CIS. This Blaster Pistol saw use in many battles of the Clone Wars. This pistol can take care of most Republic units with 5 shots, but enemies like the Clone Commander can take up to 8 shots to destroy."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire."
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/CIS_Blaster.mdl"

if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/secondary" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_cis_pistol", "vgui/swbf/secondary", Color( 255, 255, 255, 255 ) )
killicon.Add( "astw2_swbf_thermal_detonator_thrown", "vgui/swbf/grenade", Color( 255, 255, 255, 255 ) )
killicon.Add( "astw2_swbf_haywire_thrown", "vgui/swbf/grenade", Color( 255, 255, 255, 255 ) )
killicon.Add( "astw2_swbf_concussion_grenade_thrown", "vgui/swbf/grenade", Color( 255, 255, 255, 255 ) )

end

SWEP.Primary.Damage = 24
SWEP.Primary.Delay = 60 / 360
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

SWEP.Sound = "weapons/star_wars_battlefront/cw/wpn_cis_pistol_fire.wav"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/common/wpn_energyDepleted.wav"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/common/wpn_energyRecharge.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/common/silence.wav"
SWEP.Secondary.Ammo = nil
SWEP.Sound_Draw = "weapons/star_wars_battlefront/cw/wpn_cis_smlEquip.wav"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true

SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_cis_pistol"

SWEP.Magnification = 1

SWEP.TrueScope = false
SWEP.CrosshairOverride = "crosshairs/swbf/blaster_pistol.png"

SWEP.HoldType_Lowered = "slam"
SWEP.HoldType_Aim = "revolver"
SWEP.HoldType_Hipfire = "pistol"
SWEP.Anim_Reload = ACT_GESTURE_RELOAD_SMG1
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_PISTOL
