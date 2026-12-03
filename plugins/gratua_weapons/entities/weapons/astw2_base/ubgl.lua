function SWEP:UBGLTakeAmmo()
    if !GetConVar("astw2_infammo"):GetBool() then
        self.Owner:SetAmmo( self:UBGLAmmo() - 1, self.UBGL_Ammo )
    end
end

function SWEP:UBGLAmmo()
    return self.Owner:GetAmmoCount( self.UBGL_Ammo )
end

function SWEP:Attack_UBGL()
    if self:UBGLAmmo() < 1 and !(GetConVar("astw2_infammo"):GetBool() or self.InfAmmo) then return end
	if self.Owner:IsPlayer() then
	if GetConVar("astw2_hipfire"):GetBool() and !self.NeverHipfire then
	if self.Owner:KeyDown(IN_USE) then
	ParticleEffectAttach( self.UBGLMuzzleFlash, PATTACH_POINT_FOLLOW, self, 1 )
	if self.Projectile2 then
	self:FireProjectile2()
	else
    self:FireProjectile()
	end
    self:EmitSound( self.UBGL_Sound, self.Sound_Vol, self.Sound_Pitch, CHAN_WEAPON )
    self:SetNextPrimaryFire( CurTime() + self.UBGL_Delay )
    self.Owner:DoAnimationEvent( self.UBGL_Anim )
    self:UBGLTakeAmmo()

    if SERVER then
        timer.Create( "astw2_reloadsound_1" .. self.EID, 0.5, 1, function() if !self:IsValid() then return end self:EmitSound(self.Sound_UBGL_1,85,math.random(90,110),CHAN_WEAPON) end)
        timer.Create( "astw2_reloadsound_2" .. self.EID, 1.0, 1, function() if !self:IsValid() then return end self:EmitSound(self.Sound_UBGL_2,85,math.random(90,110),CHAN_WEAPON) end)
        timer.Create( "astw2_reloadsound_3" .. self.EID, 1.5, 1, function() if !self:IsValid() then return end self:EmitSound(self.Sound_UBGL_3,85,math.random(90,110),CHAN_WEAPON) end)
    end
	end

	else
	if self:GetNWBool( "insights" ) then
	if !GetConVar("astw2_hipfire"):GetBool() and !self.NeverHipfire then
	if self.Owner:KeyDown(IN_USE) then
	ParticleEffectAttach( self.UBGLMuzzleFlash, PATTACH_POINT_FOLLOW, self, 1 )
	if self.Projectile2 then
	self:FireProjectile2()
	else
    self:FireProjectile()
	end
    self:EmitSound( self.UBGL_Sound, self.Sound_Vol, self.Sound_Pitch, CHAN_WEAPON )
    self:SetNextPrimaryFire( CurTime() + self.UBGL_Delay )
    self.Owner:DoAnimationEvent( self.UBGL_Anim )
    self:UBGLTakeAmmo()

    if SERVER then
        timer.Create( "astw2_reloadsound_1" .. self.EID, 0.5, 1, function() if !self:IsValid() then return end self:EmitSound(self.Sound_UBGL_1,85,math.random(90,110),CHAN_WEAPON) end)
        timer.Create( "astw2_reloadsound_2" .. self.EID, 1.0, 1, function() if !self:IsValid() then return end self:EmitSound(self.Sound_UBGL_2,85,math.random(90,110),CHAN_WEAPON) end)
        timer.Create( "astw2_reloadsound_3" .. self.EID, 1.5, 1, function() if !self:IsValid() then return end self:EmitSound(self.Sound_UBGL_3,85,math.random(90,110),CHAN_WEAPON) end)
    end
	end
	end
	end
	end
	else return
	end
end
