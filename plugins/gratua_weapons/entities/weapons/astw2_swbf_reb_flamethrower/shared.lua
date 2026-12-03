SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Base = "astw2_swbf_base"

SWEP.PrintName = "Incinerator"
SWEP.Category = "ASTW2 - Star Wars Battlefront DLC"
SWEP.Slot = 3
SWEP.Author = "Dopey"
SWEP.Contact = "/id/ArcticWinterZzZ/"
SWEP.Purpose = "Unlike traditional blaster rifles, the CR-1 fired multiple bursts per shot, adding to the weapon's destructive power but limiting its accuracy at range."
SWEP.Instructions = "ATTACK2 to aim, ATTACK1 to fire."
SWEP.ViewModel = nil
SWEP.WorldModel = "models/weapons/star_wars_battlefront/REB_Shotgun.mdl"

if CLIENT then
SWEP.WepSelectIcon = surface.GetTextureID( "vgui/swbf/primary_rifle" )
SWEP.DrawWeaponInfoBox	= false
SWEP.BounceWeaponIcon = false
killicon.Add( "astw2_swbf_reb_flamethrower", "vgui/swbf/primary_rifle", Color( 255, 255, 255, 255 ) )
end

SWEP.Primary.Damage = 23
SWEP.Primary.Delay = 0.7
SWEP.Primary.Acc = 0.01
SWEP.Primary.Num = 5
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "SMG1"
SWEP.Primary.ClipSize =  100
SWEP.Tracer = "effect_astw2_swbf_laser_yellow"
SWEP.TracerOverride = 1

SWEP.Projectile = nil
SWEP.ProjectileForce = 25000
SWEP.ProjectileAngle = Angle(0, 0, 0)

SWEP.Sound = "weapons/star_wars_battlefront/gcw/wpn_all_bowcaster_fire.wav"
SWEP.Sound_Vol = 100
SWEP.Sound_Pitch = 100
SWEP.Sound_Magout = "weapons/star_wars_battlefront/gcw/wpn_rebel_med_clipout.wav"
SWEP.Sound_Magin = "weapons/star_wars_battlefront/gcw/wpn_rebel_med_clipin.wav"
SWEP.Sound_Boltpull = "weapons/star_wars_battlefront/common/silence.wav"
SWEP.Secondary.Ammo = nil
SWEP.Sound_Draw = "weapons/star_wars_battlefront/gcw/wpn_rebel_medEquip.wav"

SWEP.Secondary.Ammo = nil

SWEP.MagDrop = ""

SWEP.ReloadTime = 2
SWEP.CannotChamber = true

SWEP.Effect_MuzzleFlash = "astw2_swbf_muzzle_reb_shotgun"

SWEP.Magnification = 1

SWEP.TrueScope = false
SWEP.CrosshairOverride = "crosshairs/swbf/shotgun.png"

SWEP.HoldType_Lowered = "passive"
SWEP.HoldType_Aim = "rpg"
SWEP.HoldType_Hipfire = "crossbow"
SWEP.Anim_Reload = ACT_GESTURE_RELOAD_SMG1
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_SHOTGUN

function SWEP:PrimaryAttack()

  self.FlameThrowerLoopSound = self.FlameThrowerLoopSound or CreateSound(self, "weapons/star_wars_battlefront/bh/wpn_flamethrower_loop.wav")
  self.FlameThrowerStopSound = self.FlameThrowerStopSound or CreateSound(self, "weapons/star_wars_battlefront/bh/wpn_flamethrower_stop.wav")
  self.FlameThrowerStartSound = self.FlameThrowerStartSound or CreateSound(self, "weapons/star_wars_battlefront/bh/wpn_flamethrower_start.wav")

  if ( !self:CanPrimaryAttack() ) then return end

  self:SetNextPrimaryFire(CurTime()+0.1)

  self:TakePrimaryAmmo( 1 )

  if self.FirstPrimaryAttack and !self.SecondPrimaryAttack and !timer.Exists( tostring(self)..".LoopingSoundDelay" ) then
	self.SecondPrimaryAttack = true
    	self.FlameThrowerLoopSound:Stop()
    	self.FlameThrowerLoopSound:Play()
  end
  if !self.FirstPrimaryAttack then
  	  self.FirstPrimaryAttack = true
    	self.FlameThrowerStartSound:Stop()
    	self.FlameThrowerStartSound:Play()
    	timer.Create( tostring(self)..".LoopingSoundDelay", 0.2, 1, function() end )
  end

	local id = self:LookupAttachment("1")
	local pos = self:GetAttachment(1).Pos
	ParticleEffectAttach( "astw2_swbf_flamethrower_fx", PATTACH_POINT_FOLLOW, self, 1 )

		if SERVER then

		  local targets = ents.FindInCone(self:GetPos(), VectorRand(), 256, 0.5 )
				for _, k in pairs(targets) do
					if (k==self:GetOwner()) then continue end
					if k:IsPlayer() or k:IsNPC() or scripted_ents.IsBasedOn( k:GetClass(), "base_nextbot" ) then
						local dmginfo = DamageInfo()
						dmginfo:SetDamage(self.Primary.Damage)
						dmginfo:SetDamageType(DMG_BURN)
						dmginfo:SetAttacker(self:GetOwner())
						dmginfo:SetInflictor(self)
						k:Ignite(5)
						k:TakeDamageInfo(dmginfo)
					end
				end
		end

		timer.Create(tostring(self) .. "FlameReset", 0.15, 1, function()
			if !IsValid(self) then return end
			self:StopParticles()
      self.FirstPrimaryAttack = false
      self.SecondPrimaryAttack = false
			self.FlameThrowerStartSound:Stop()
			self.FlameThrowerLoopSound:Stop()
			self.FlameThrowerStopSound:Stop()
			self.FlameThrowerStopSound:Play()
		end )
	if self.Owner:KeyDown(IN_USE) then

self.Weapon:SetNextPrimaryFire(CurTime() + 1.1)

local trace = self.Owner:GetEyeTrace()

if trace.HitPos:Distance(self.Owner:GetShootPos()) <= 9000000 then
        bullet = {}
        bullet.Num    = 1
        bullet.Src    = self.Owner:GetShootPos()
        bullet.Dir    = self.Owner:GetAimVector()
        bullet.Spread = Vector(0, 0, 0)
        bullet.Tracer = 1
	bullet.TracerName = self.Tracer
        bullet.Force  = 1000
        bullet.Damage = 25
        self:ThrowGrenade()
        self.Owner:DoAnimationEvent(ACT_GMOD_GESTURE_ITEM_THROW);
		self:EmitSound("weapons/star_wars_battlefront/common/wpn_throw0"..math.random(1,3)..".wav")

else
        self:EmitSound("weapons/star_wars_battlefront/common/wpn_throw0"..math.random(1,3)..".wav")
self.Owner:DoAnimationEvent(ACT_GMOD_GESTURE_ITEM_THROW)
self:TakeSecondaryAmmo( 1 )
end
end

end
