SWEP.Spawnable = false
SWEP.AdminOnly = false
SWEP.Base = "astw2_base"

SWEP.PrintName = "ASTW2 SWBF Base"

SWEP.Anim_Reload = ACT_GESTURE_RELOAD_SMG1
SWEP.Anim_Shoot = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2
SWEP.Reload_Sound = "weapons/dc17/dc17_reload.ogg"
SWEP.HorizontalRecoil = 2
SWEP.Tracer = "effect_astw2_swbf_laser_orange"
SWEP.DeployTime = 1.25

function SWEP:OnInitialize()
	self.HoldType_Lowered = self.HoldType_Hipfire
end

function SWEP:DoImpactEffect( tr, dmgtype )

	if ( tr.HitSky ) then return true; end

	util.Decal( "fadingscorch", tr.HitPos + tr.HitNormal, tr.HitPos - tr.HitNormal );

	if ( game.SinglePlayer() or SERVER or !self:IsCarriedByLocalPlayer() or IsFirstTimePredicted() ) then
		local soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_metal_02.wav"
		local randomSound = math.random(1,19)
		if randomSound == 1 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_metal_02.wav"
		elseif randomSound == 2 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_metal_03.wav"
		elseif randomSound == 3 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_metal_05.wav"
		elseif randomSound == 4 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_metal_06.wav"
		elseif randomSound == 5 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_metal_07.wav"
		elseif randomSound == 6 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_metal_08.wav"
		elseif randomSound == 7 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_metal_09.wav"
		elseif randomSound == 8 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_metal_16.wav"
		elseif randomSound == 9 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_metal_18.wav"
		elseif randomSound == 10 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_metal_21.wav"
		elseif randomSound == 11 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_stone_03.wav"
		elseif randomSound == 12 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_stone_04.wav"
		elseif randomSound == 13 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_laser_stone_05.wav"
		elseif randomSound == 14 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_ricco_02.wav"
		elseif randomSound == 15 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_ricco_03.wav"
		elseif randomSound == 16 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_ricco_04.wav"
		elseif randomSound == 17 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_ricco_06.wav"
		elseif randomSound == 18 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_ricco_08.wav"
		elseif randomSound == 19 then
			soundToPlay = "weapons/star_wars_battlefront/common/imp_ricco_12.wav"
		end

		local effect = EffectData();
		effect:SetOrigin( tr.HitPos );
		effect:SetNormal( tr.HitNormal );

		ParticleEffect( "astw2_swbf_blaster_bolt_impact", tr.HitPos, self:GetAngles() )
		sound.Play( soundToPlay, tr.HitPos, 75, 100, 1 );

		effect = EffectData();
		effect:SetOrigin( tr.HitPos );
		effect:SetStart( tr.StartPos );
		effect:SetDamageType( dmgtype );

		util.Effect( "RagdollImpact", effect );
	end

	return true;
end

function SWEP:Reload()
	if !self:IsValid() then return end
	if self.Owner:IsNPC() then
		self:AI_Reload()
		return
	end
	if self:GetNWBool( "inreload", false ) then return end
	if self.Primary.ClipSize == -1 then return end
	if self:Clip1() >= self.Primary.ClipSize and self.CannotChamber then return end
	if self:Clip1() >= self.Primary.ClipSize + 1 and !self.CannotChamber then return end
	if self:Ammo1() <= 0 and !(GetConVar("astw2_infammo"):GetBool() or self.InfAmmo) then return end

	local class = self.Owner.ixAnimModelClass

	self.Owner:AnimRestartGesture( GESTURE_SLOT_ATTACK_AND_RELOAD, class == "player" and ACT_HL2MP_GESTURE_RELOAD_AR2 or self.Anim_Reload, true )

	self:SetNWBool( "inreload", true )
	self:SetNWFloat( "Heat", 0 )

	self:OnReload()

	self:EmitSound(self.Reload_Sound, 75, 100, 1, CHAN_WEAPON)

	if CLIENT then
		self.RestDeployed = false
	end

	self:SetNextPrimaryFire( CurTime() + self.ReloadTime )
	timer.Create( "astw2_reload" .. self.EID, self.ReloadTime + 0.1, 1, function()
		if !self:IsValid() then return end
		if !IsValid(self) then return end
		local cs = self.Primary.ClipSize

		if self:Clip1() > 0 and !self.CannotChamber then
			cs = self.Primary.ClipSize + 1
		end

		local setclipto = math.Clamp( cs, 0, self:Ammo1() + self:Clip1() )
		local difference = setclipto - self:Clip1()

		if (GetConVar("astw2_infammo"):GetBool() or self.InfAmmo) then
			setclipto = cs
			difference = 0
		end

		self:SetClip1( setclipto )
		self.Owner:SetAmmo( math.Clamp( self:Ammo1() - difference, 0, self:Ammo1() ), self.Primary.Ammo )
		self:SetNWBool( "inreload", false )
	end)
end

function SWEP:FiringEffects()
	local fx = EffectData()

	ParticleEffectAttach( self.Effect_MuzzleFlash, PATTACH_POINT_FOLLOW, self, 1 )

	fx:SetEntity( self )
	fx:SetNormal( self:GetOwner():GetAimVector() )
	fx:SetAttachment( self:LookupAttachment( self.Effect_MuzzleAttachment ) )
	util.Effect( self.Effect_MuzzleFlash, fx )

	local delay = self.Effect_ShellDelay

	if delay == 0 and self.Sound_BoltAction then
		delay = self.Primary.Delay * 0.75
	end

	if delay > 0 then
		if SERVER then
			timer.Create( "astw2_shelleject" .. self.EID, delay, 1, function()
				if self:GetOwner():IsValid() then
					local effectdata = EffectData()
					effectdata:SetEntity(self)
					effectdata:SetNormal(self:GetOwner():GetAimVector())
					effectdata:SetAttachment(self.Effect_ShellAttachment)
					util.Effect(self.Effect_ShellEject, effectdata)
				end
			end)
		end
	else
		local effectdata = EffectData()
		effectdata:SetEntity(self)
		effectdata:SetNormal(self:GetOwner():GetAimVector())
		effectdata:SetAttachment(self.Effect_ShellAttachment)
		util.Effect(self.Effect_ShellEject, effectdata)
	end

end

function SWEP:PrimaryAttack()

	if !self:IsValid() then return end

	if self:GetOwner():IsNPC() then
		self:AI_PrimaryAttack()
		return
	end
	if self:GetNextPrimaryFire() > CurTime() then return end
	if self:GetNWBool( "inreload", false ) then return end
	if self:GetNWBool( "primed", false ) then return end

	if !self:GetNWBool( "insights" ) then
		if self.Special == "detonator" then
			self:Detonator()
			return
		elseif self.Special == "unique" or self.Special == "uniquemixed" then
			self:SpecialAttack()
			return
		elseif self.Special == "ubgl" then
			self:Attack_UBGL()
			return
		elseif GetConVar("astw2_hipfire"):GetBool() and !self.NeverHipfire then
		elseif self.Special == "melee" and GetConVar("astw2_bashing"):GetBool() then
			self:MeleeAttack()
			return
		else
			self:Reload()
			return
		end
	end

	if !self.Melee then
	if self.Primary.ClipSize != -1 and self:Clip1() < self.BulletsPerShot then self:Reload() return end
	if self.Primary.ClipSize == -1 and self:Ammo1() < self.BulletsPerShot and !(GetConVar("astw2_infammo"):GetBool() or self.InfAmmo) then return end
	else
	if self.inSwing then return end
	end

	if self.BurstLength > 1 then
		if self:GetNWInt( "burst", 0 ) > (self.BurstLength - 1) then return end
	end

	local avoid_recoil = false

	if self.Special == "uniqueaimed" or self.Special == "uniquemixed" then
		self:SpecialAttack()
		return
	elseif self.ProjectileIsGrenade then
		self:SetHoldType( self.HoldType_Throw )
		avoid_recoil = true
		self:SetNWBool( "primed", true )
		self:SetNextPrimaryFire( CurTime() + 0.25 )
	elseif self.Melee then
		if self.Melee_Swing then
			self:SetHoldType( self.HoldType_Throw )
			avoid_recoil = true
			self:SetNWBool( "primed", true )
			self:SetNextPrimaryFire( CurTime() + 0.25 )
		else
			self:MeleeAttack()
			avoid_recoil = true
			self:SetNextPrimaryFire( CurTime() + self.Primary.Delay )
		end
	elseif self.Projectile and self.Special != "ubgl" then
		self:FireProjectile()
	else
		self:ShootBullets()
	end

	if !avoid_recoil then
		self:EmitSound( istable(self.Sound) and self.Sound[math.random(1, #self.Sound)] or self.Sound, self.Sound_Vol, self.Sound_Pitch, 1, CHAN_WEAPON )

		if SERVER then
			self:TakePrimaryAmmo(self.BulletsPerShot)
			if self.Sound_BoltAction then
				timer.Simple( self.Sound_BoltActionDelay, function() if !self:IsValid() then return end sound.Play(self.Sound_BoltAction, self:GetBorePos(), 100, self.Sound_BoltActionPitch, 1, CHAN_WEAPON) end)
			end
		end

		local class = self.Owner.ixAnimModelClass

		if class != "player" then
			self:GetOwner():AnimRestartGesture(GESTURE_SLOT_ATTACK_AND_RELOAD, self.Anim_Shoot, 0, true)
		end
		self:GetOwner():ViewPunch(Angle(-self.HorizontalRecoil, math.Rand(-2, 2), math.Rand(-2, 2)))

		if IsFirstTimePredicted() then
			self:FiringEffects()
		end

		if self.BurstLength > 1 then
			self:SetNWInt( "burst", self:GetNWInt("burst", 0) + 1 )
		end

		if self:Clip1() == 0 then
			self:SetNextPrimaryFire( CurTime() + 0.25 )
		else
			self:SetNextPrimaryFire( self:GetNWBool( "insights", false ) and CurTime() + self.Primary.Delay * 2 or CurTime() + self.Primary.Delay )
		end

		if self:Ammo1() <= 0 and self.Disposable then
			self:Holster()
			self:Remove()
		end

	end
end

function SWEP:ShootBullets()
	local nt = 1

	if self.TracerOverride != nil then
		nt = self.TracerOverride
	end

	local acc = self.Primary.Acc
	acc = self:GetNWBool( "insights", false ) and acc or acc * 5
	acc = self.Owner:Crouching() and acc * 0.9 or acc

	local dmg = self.Primary.Damage
	dmg = dmg * GetConVar("astw2_damagemult"):GetFloat()
	dmg = dmg * math.floor(math.Rand(1 - (self.Primary.DamageVariance * GetConVar("astw2_variance"):GetFloat()), 1 + (self.Primary.DamageVariance * GetConVar("astw2_variance"):GetFloat())))

	local shootpos = self:GetShootPosASTW()

	self:FireBullets({
	Attacker = self.Owner,
	Damage = dmg,
	Force = self.Primary.Damage / 3,
	Num = self.Primary.Num,
	Dir = (self.Owner:EyeAngles() + self.Fire_AngleOffset):Forward(),
	Src = shootpos,
	Tracer = nt,
	TracerName = self.Tracer,
	Spread 	= Vector( acc, acc, 0 ),
	Callback = function( a, b, c )
			if self.ExplosiveDamage > 0 then
				local effectdata = EffectData()
				effectdata:SetOrigin( b.HitPos )
				util.Effect( "HelicopterMegaBomb", effectdata )
				if self.CreatesDecal then
				util.Decal( "Scorch", b.StartPos, b.HitPos )
				end
				util.BlastDamage( self, self.Owner, b.HitPos, self.ExplosiveRadius, self.ExplosiveDamage )
			end
		end
	})
end
