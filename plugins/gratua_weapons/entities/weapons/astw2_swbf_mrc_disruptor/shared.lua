SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "DXR-6 Disruptor Rifle"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "The E-5s sniper rifle was a specialised sniper rifle produced by Baktoid Armour Workshop and used by the Battle Droid Assassins of the Separatist Droid Army. It could be fired fully automatic with only minimal recoil."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire."
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/mrc_disruptor.mdl"

if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/sniper" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_mrc_disruptor", "vgui/swbf/sniper", Color( 255, 255, 255, 255 ) )
end

SWEP.Primary.Damage = 150
SWEP.Primary.Delay = 0.8
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "XBowBolt"
SWEP.Primary.ClipSize =  6
SWEP.Tracer = "effect_astw2_swbf_laser_red_sniper"
SWEP.TracerOverride = 1

SWEP.Projectile = nil
SWEP.ProjectileForce = 25000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = "weapons/star_wars_battlefront/jd_oc/disruptor_fire.mp3"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/jd_oc/disruptor_reload.mp3"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/cw/wpn_cis_med_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/common/silence.wav"
SWEP.Secondary.Ammo = nil
SWEP.Sound_Draw = "weapons/star_wars_battlefront/cw/wpn_cis_medEquip.wav"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true

SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_cis_sniper"

SWEP.Magnification = 2

SWEP.TrueScope = true
SWEP.TrueScopeImage = Material("scopes/swbf/scope_generic.png")

SWEP.CrosshairOverride = "crosshairs/swbf/sniper.png"

SWEP.HoldType_Lowered = "passive"
SWEP.HoldType_Aim = "crossbow"
SWEP.HoldType_Hipfire = "ar2"
SWEP.Anim_Reload = ACT_HL2MP_GESTURE_RELOAD_CROSSBOW
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_CROSSBOW

