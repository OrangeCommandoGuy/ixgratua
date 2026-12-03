SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "Imperial Heavy Repeater"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "Available only to the Clone Commander class of the Republic, or the Rail ARC Troopers of Kamino, the Chaingun is a large shoulder-worn weapon, which is particularly effective, and indeed intended for attacking infantry, especially droids."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire."
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/bth_rifle_carbine.mdl"
SWEP.ShowWorldModel = false
SWEP.WElements = {
	["tl50"] = { type = "Model", model = "models/sw_battlefront/weapons/tl50_repeater.mdl", bone = "ValveBiped.Bip01_R_Hand", rel = "", pos = Vector(2, 0.4, 0.5), angle = Angle(-12, 0, 172), size = Vector(1, 1, 1), color = Color(255, 255, 255, 255), surpresslightning = false, material = "", skin = 0, bodygroup = {[1] = 0, [2] = 1, [3] = 1} }
}
if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/primary_rifle" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_mrc_heavy_repeater", "vgui/swbf/primary_rifle", Color( 255, 255, 255, 255 ) )
end

SWEP.Primary.Damage = 11
SWEP.Primary.Delay = 60 / 800
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "AR2"
SWEP.Primary.ClipSize =  200
SWEP.Tracer = "effect_astw2_swbf_laser_yellow"
SWEP.TracerOverride = 1

SWEP.Projectile = nil
SWEP.ProjectileForce = 25000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = "w/tl50.wav"
SWEP.Reload_Sound = "weapons/dc17/dc17_reload.ogg"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 95
SWEP.Sound_Magout = "weapons/star_wars_battlefront/jd_oc/hvy_rpter_reload.mp3"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/cw/wpn_republic_lg_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/cw/wpn_republic_lg_bolt.wav"
SWEP.Secondary.Ammo = nil
SWEP.Sound_Draw = "weapons/star_wars_battlefront/cw/wpn_republic_lgEquip.wav"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true

SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_reb_shotgun"

SWEP.Magnification = 1.5

SWEP.TrueScope = false
SWEP.CrosshairOverride = "crosshairs/swbf/rifle.png"

SWEP.HoldType_Lowered = "passive"
SWEP.HoldType_Aim = "rpg"
SWEP.HoldType_Hipfire = "ar2"
SWEP.Anim_Reload = ACT_GESTURE_RELOAD_SMG1
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2

SWEP.HorizontalRecoil = 0.55

