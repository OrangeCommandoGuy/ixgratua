function SWEP:AI_PrimaryAttack()
if self:GetOwner():Health() < 1 then return end
if self.Owner.IV04NextBot and self.Owner:Health() <= 0 then return end
if self.Owner.IsDown or self.Owner.Saving or self.Owner.BeingExecuted then return end
    if self.Melee then
        return
    end

    if self:Clip1() <= 0 and self.Primary.ClipSize != -1 then
        self:AI_Reload()
        return
    end

    if self.NextPrimaryFire > CurTime() then return end

    if IsValid(self.Owner:GetEnemy()) then

        local burstcount = 1

        if self.Primary.Automatic then
            burstcount = math.random( 1, math.floor(self.Primary.ClipSize / 3) )
        end

        if self.Primary.ClipSize == -1 then
            burstcount = math.random( 1, math.floor(1/self.Primary.Delay/30) )
        end

        if self.BurstLength > 0 then
            burstcount = self.BurstLength
        end

        self.NextPrimaryFire = CurTime() + math.Rand( burstcount * self.Primary.Delay * 1.25, burstcount * self.Primary.Delay * 2.5 )
        self:SetNextPrimaryFire( self.NextPrimaryFire )

        for i = 1, burstcount do

        timer.Simple(i * self.Primary.Delay, function()
            if !IsValid(self) or !IsValid(self.Owner) or !IsValid(self.Owner:GetEnemy()) then
                return
            end
			if self.Owner.IsDown or self.Owner.Saving or self.Owner.BeingExecuted then return end
            if (self:Clip1() <= 0 and self.Primary.ClipSize != -1) then
                return
            end

            local owner = self.Owner
            local enemy = owner:GetEnemy()
            local targetPos = nil
            targetPos = enemy:WorldSpaceCenter()

            if self.TrueScope then
                if enemy:LookupBone("ValveBiped.Bip01_Head1") == nil then

                    targetPos = enemy:EyePos()

                else

                    targetPos = enemy:GetBonePosition(enemy:LookupBone("ValveBiped.Bip01_Head1"))

                end
            end

            targetPos = targetPos + (enemy:GetVelocity() * 0.25 * math.Rand(0, owner:GetCurrentWeaponProficiency()))

            local muzzlePos = self:GetActualHandPos()
            local direction = (targetPos - muzzlePos):GetNormalized()
            direction = direction
            local acc = self.Primary.Acc

            if !self.Bipod then
                acc = acc + math.Clamp(i * (self.Primary.RecoilAcc / 10000), 0, 0.5)
            end

            if !self.Primary.Automatic then
                if (math.random(1, 8) > owner:GetCurrentWeaponProficiency()) then
                    acc = acc * 10
                end
            else
                acc = acc * 1.5
            end

            local dmg = self.Primary.Damage
            dmg = dmg * GetConVar("astw2_damagemult"):GetFloat()
            dmg = dmg * math.floor(math.Rand(1 - (self.Primary.DamageVariance * GetConVar("astw2_variance"):GetFloat()), 1 + (self.Primary.DamageVariance * GetConVar("astw2_variance"):GetFloat())))

            if !GetConVar("astw2_npc_equalstanding"):GetBool() then
                if enemy:IsPlayer() then
                    dmg = dmg * 0.5
                    acc = acc * 2
                end
            end

            if self.Projectile and (self.Special != "ubgl" or math.random( 0, 4 ) == 0) then

                local spread = 5

                local inaccuracyX = math.random(-spread, spread)
                local inaccuracyY = math.random(-spread, spread)
                local inaccuracyZ = math.random(-spread, spread)
				local muzzlePos2 = self:GetHandPos()
				if self.Owner:IsPlayer() then muzzlePos2 = self:GetMuzzlePos() end
                local shootAngle = Vector(targetPos.x - muzzlePos.x + inaccuracyX, targetPos.y - muzzlePos.y + inaccuracyY, targetPos.z - muzzlePos.z + inaccuracyZ):GetNormalized()

				for i=1, self.Primary.Num do
                local rocket = ents.Create(self.Projectile)
                rocket:SetPos(muzzlePos2+VectorRand(-2,2)*i)
                rocket:SetAngles(shootAngle:Angle() + self.ProjectileAngle)
                rocket:SetOwner(owner)
                rocket.Owner = owner
                rocket:Spawn()
                local phys = rocket:GetPhysicsObject()
                phys:ApplyForceCenter( shootAngle * self.ProjectileForce * 2 )
				end
				if self.Owner.OnFiring then
                    self.Owner:OnFiring()
                end
            else

                local nt = 1

                if self.TracerOverride then
                    nt = self.TracerOverride
                end

                local bulletInfo = {}
                bulletInfo.Attacker = owner
                bulletInfo.Attacker = owner
                bulletInfo.Damage = dmg
                bulletInfo.Force  = self.Primary.Damage / 3
                bulletInfo.Num = self.Primary.Num
                bulletInfo.Tracer = nt
                bulletInfo.TracerName = self.Tracer
                bulletInfo.Dir = direction
                bulletInfo.HullSize = self.BulletSize or 1
                bulletInfo.Spread = Vector(acc, acc, acc)
                bulletInfo.Src = muzzlePos
                bulletInfo.Callback = function( a, b, c )
                    if (self.IsEnergyWeapon == true) then c:SetDamageType(DMG_ENERGYBEAM)
					else c:SetDamageType(self.Primary.DamageType)
					c:SetAttacker( self.Owner )
					c:SetInflictor( self )
					end

                    if self.ExplosiveDamage > 0 then
						local ent = self.Owner
						if !IsValid(ent) then ent = self end
						self.Primary.DamageType = self.Primary.DamageType or DMG_BLAST
						local t = DamageInfo()
						t:SetDamage(self.ExplosiveDamage)
						t:SetDamageType(self.Primary.DamageType)
						t:SetAttacker(ent)
						t:SetInflictor(self)
						util.BlastDamageInfo(t, b.HitPos, self.ExplosiveRadius)
                    end
			if self.DecalTexture then
				if b.HitWorld then
				util.Decal( self.DecalTexture, b.HitPos + b.HitNormal, b.HitPos - b.HitNormal );
				end
				local ImpactFX = {"halo/halo_reach/weapons/plas_impact_reach1test.ogg", "halo/halo_reach/weapons/plas_impact_reach2test.ogg", "halo/halo_reach/weapons/plas_impact_reach3test.ogg", "halo/halo_reach/weapons/plas_impact_reach4test.ogg", "halo/halo_reach/weapons/plas_impact_reach5test.ogg"}
				self.ImpactSounds = self.ImpactSounds or table.Random(ImpactFX)
				ParticleEffect( self.Effect_MuzzleFlash, b.HitPos, self:GetAngles() )
			end
                end

				if self.Owner.OnFiring then
					self.Owner:OnFiring()
				end

				self:FiringEffects()

                owner:FireBullets(bulletInfo)

            end
			if self.Sound_PitchMax and self.Sound_PitchMin then
            self:EmitSound( self.Sound, self.Sound_Vol, math.random(self.Sound_PitchMax,self.Sound_PitchMin), 1, CHAN_WEAPON )
			else
            self:EmitSound( self.Sound, self.Sound_Vol, self.Sound_Pitch, 1, CHAN_WEAPON )
			end
			if !self:IsValid() or !self.Owner:IsValid() then return end
            if self.Sound_BoltAction then
				if self:GetOwner():IsValid() and self:IsValid() and self.Sound_BoltActionDelay then
                timer.Simple( self.Sound_BoltActionDelay, function()
				if !IsValid(self) or !IsValid(self:GetOwner())  then return end
				self:EmitSound(self.Sound_BoltAction, 100, self.Sound_BoltActionPitch, 1, CHAN_AUTO)
				end)
				end
            end

            local fx = EffectData()

            fx:SetEntity( self )
            fx:SetNormal( self.Owner:GetAimVector() )
            fx:SetAttachment( self:LookupAttachment( self.Effect_MuzzleAttachment ) )
            util.Effect( self.Effect_MuzzleFlash, fx )

            local delay = self.Effect_ShellDelay

            if delay == 0 and self.Sound_BoltAction then
                delay = self.Primary.Delay * 0.75
            end

            timer.Create( "astw2_shelleject" .. self.EID, delay, 1, function()
				if !IsValid(self.Owner) or !IsValid(self) then return end
                if self.Owner:IsValid() then
                    local effectdata = EffectData()
                    effectdata:SetEntity(self)
                    effectdata:SetNormal(self.Owner:GetAimVector())
                    effectdata:SetAttachment(self.Effect_ShellAttachment)
                    util.Effect(self.Effect_ShellEject, effectdata)
                end
            end)

            self:TakePrimaryAmmo(self.BulletsPerShot)

        end)

        end

    end

end

function SWEP:PrimaryAttack()

    if !self:IsValid() then return end
    if self.Owner:IsNPC() then
        self:AI_PrimaryAttack()
        return
    end
	if self.Owner.IsDown or self.Owner.Saving or self.Owner.BeingExecuted then return end
    if self:GetNextPrimaryFire() > CurTime() then return end
    if self:GetNWBool( "inreload", false ) then return end
    if self:GetNWBool( "primed", false ) then return end
    if self:IsSprintingRobust() then return end
    if !self:GetNWBool( "insights" ) then
        if self.Special == "detonator" then
            self:Detonator()
            return
        elseif self.Special == "unique" or self.Special == "uniquemixed" then
            self:SpecialAttack()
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
    elseif self.Projectile then
        self:FireProjectile()
	elseif self.Special == "ubgl" then
	self:Attack_UBGL()
    else
        self:ShootBullets()
    end

    if !avoid_recoil then

        local recoil_amount = self.Primary.Recoil / 100
        recoil_amount = recoil_amount * GetConVar("astw2_recoilmult"):GetFloat()
        local heat_amount = self.Primary.RecoilAcc * GetConVar("astw2_heatmult"):GetFloat()
        local recoil_angle = math.Rand( -1.0, 1.0 )

        if self:ASTWIsRested() then
            if self.Bipod then
                recoil_amount = recoil_amount * 0.1
                heat_amount = heat_amount * 0.1
            else
                recoil_amount = recoil_amount * 0.75
                heat_amount = heat_amount * 0.75
            end
        end

        self:SetNWFloat( "Heat", math.Clamp(self:GetNWFloat("Heat") + heat_amount, 0, self.Primary.MaxRecoilAcc) )
		if self.Sound_PitchMax and self.Sound_PitchMin then
           self:EmitSound( self.Sound, self.Sound_Vol, math.random(self.Sound_PitchMax,self.Sound_PitchMin), 1, CHAN_WEAPON )
		else
           self:EmitSound( self.Sound, self.Sound_Vol, self.Sound_Pitch, 1, CHAN_WEAPON )
		end
        if SERVER then
            self:TakePrimaryAmmo(self.BulletsPerShot)
            if self.Sound_BoltAction then
                timer.Simple( self.Sound_BoltActionDelay, function() if !self:IsValid() then return end sound.Play(self.Sound_BoltAction, self:GetBorePos(), 100, self.Sound_BoltActionPitch, 1, CHAN_WEAPON) end)
            end
        end
        self.Owner:DoAnimationEvent( self.Anim_Shoot )

		if IsFirstTimePredicted() then
            self:FiringEffects()
            self.Recoil = recoil_amount
            self.RecoilDir = recoil_angle
            local rand1 = util.SharedRandom( self:GetClass(), -recoil_angle, recoil_angle, 0 )
            local rand2 = util.SharedRandom( self:GetClass(), -recoil_angle, recoil_angle, 0 )
            self.Owner:SetViewPunchAngles( Angle( rand1, 1, rand2) * ((recoil_amount / 3) + (self:GetNWFloat("Heat") / 4000)) )
        end
        if self.BurstLength > 1 then
            self:SetNWInt( "burst", self:GetNWInt("burst", 0) + 1 )
        end

        if self:Clip1() == 0 then
            self:SetNextPrimaryFire( CurTime() + 0.25 )
        else
            self:SetNextPrimaryFire( CurTime() + self.Primary.Delay )
        end

        if self:Ammo1() <= 0 and self.Disposable then
            self:Holster()
            self:Remove()
        end

    end

end

function SWEP:FireProjectile()
    if SERVER then
		for i=1, 1 do
			local proj = ents.Create( self.Projectile )
			if ( !IsValid( proj ) ) then print("!!!FAILED TO CREATE PROJECTILE") return end
			local muzzlePos2 = self:GetMuzzlePos()
			proj:SetPos(muzzlePos2+VectorRand(-2,2)*i)
			proj:SetAngles( self.Owner:EyeAngles() + self.ProjectileAngle )
			proj:SetOwner( self.Owner )
			proj:SetNWEntity( "Owner", self.Owner )
			proj:Spawn()
			local phys = proj:GetPhysicsObject()
			local inacc =  Angle(math.Rand( -self.Primary.Acc, self.Primary.Acc ) * 360, math.Rand( -self.Primary.Acc, self.Primary.Acc ) * 360, math.Rand( -self.Primary.Acc, self.Primary.Acc ) * 360 )
			phys:ApplyForceCenter((( self.Owner:EyeAngles() + inacc ):Forward() * self.ProjectileForce) + self.Owner:GetAbsVelocity() )
			if self.ProjectileIsGrenade then
				phys:AddAngleVelocity( VectorRand() * 1000 )
			end
		end
	end
end

function SWEP:FireProjectile2()
    if SERVER then
        local proj = ents.Create( self.Projectile2 )
        if ( !IsValid( proj ) ) then print("!!!FAILED TO CREATE PROJECTILE") return end
		local muzzlePos2 = self:GetMuzzlePos()
        proj:SetPos( muzzlePos2 )
        proj:SetAngles( self.Owner:EyeAngles() + self.ProjectileAngle )
        proj:SetOwner( self.Owner )
        proj:SetNWEntity( "Owner", self.Owner )
        proj:Spawn()
        local phys = proj:GetPhysicsObject()
        local inacc =  Angle(math.Rand( -self.Primary.Acc, self.Primary.Acc ) * 360, math.Rand( -self.Primary.Acc, self.Primary.Acc ) * 360, math.Rand( -self.Primary.Acc, self.Primary.Acc ) * 360 )
        phys:ApplyForceCenter((( self.Owner:EyeAngles() + inacc ):Forward() * self.ProjectileForce) + self.Owner:GetAbsVelocity() )
        if self.ProjectileIsGrenade then
            phys:AddAngleVelocity( VectorRand() * 1000 )
        end
    end
end

function SWEP:Throw()
    if !self:IsValid() then return end
    self:SetNWBool( "primed", false )
    self:SetNextPrimaryFire( CurTime() + self.Primary.Delay )
    self:EmitSound( self.Sound, self.Sound_Vol, self.Sound_Pitch, 1, CHAN_WEAPON )
    self.Owner:DoAnimationEvent( self.Anim_Shoot )
    self:SetShouldHoldType()
    if !GetConVar("astw2_infammo"):GetBool() then
        self:TakePrimaryAmmo(self.BulletsPerShot)
    end
    self:FireProjectile()
    if self:Ammo1() <= 0 then
		if !IsValid(self) then return end
        self:Holster()
    end
end

function SWEP:ShootBullets()
	if self.Owner.IsDown or self.Owner.Saving or self.Owner.BeingExecuted then return end
    local nt = 1

    if self.TracerOverride != nil then
        nt = self.TracerOverride
    end

    local RestPassiveDelay = GetConVar("astw2_auto_restgun"):GetInt()
    local RestPassiveClientDelay = GetConVar("astw2_auto_restgundelay"):GetFloat()

    if RestPassiveClientDelay == nil then
        RestPassiveClientDelay = 3
    end

    local shouldinstantrest = GetConVar("astw2_auto_restguncrouchinstant"):GetInt()

    if RestPassiveDelay == 1 then
        RestPassiveDelay = RestPassiveClientDelay
    elseif shouldinstantrest != 1 then
        RestPassiveDelay = -1
    end

    if shouldinstantrest == 1 and self.Owner:Crouching() then
        RestPassiveDelay = 0.2
    end

    self.LastFireTime = CurTime()
    if RestPassiveDelay != -1 or shouldinstantrest == 1 then
        self.TimeTilRest = CurTime() + RestPassiveDelay
    else
        self.TimeTilRest = nil
    end

    self:SetShouldHoldType()

    local acc = self.Primary.Acc
    acc = acc + (self:GetNWFloat("Heat", 0) / 15000)

    if self.Primary.Num > 1 then
        acc = acc * GetConVar("astw2_accuracymult_shotgun"):GetFloat()
    else
        acc = acc * GetConVar("astw2_accuracymult"):GetFloat()
        if self:GetNWFloat("Heat", 0) <= 10E-5 and (self.Owner:IsPlayer() and self.Owner:Crouching()) then
            acc = acc * 0.5
        end
        if GetConVar("astw2_hipfire"):GetBool() and !self.NeverHipfire then
            acc = acc * 2
        end
    end

    local dmg = self.Primary.Damage
    dmg = dmg * GetConVar("astw2_damagemult"):GetFloat()
    dmg = dmg * math.floor(math.Rand(1 - (self.Primary.DamageVariance * GetConVar("astw2_variance"):GetFloat()), 1 + (self.Primary.DamageVariance * GetConVar("astw2_variance"):GetFloat())))

    local shootpos = self:GetShootPosASTW()

    self:FireBullets({
    Attacker = self.Owner,
    Damage = dmg,
    Force = self.Primary.Damage / 3,
    Num = self.Primary.Num,
    Dir = (self.Owner:GetAimVector()),
    Src = shootpos,
	HullSize = self.BulletSize,
    Tracer = nt,
    TracerName = self.Tracer,
    Spread 	= Vector( acc, acc, 0 ),
    Callback = function( a, b, c )
            self.LastHitPos = b.HitPos
				c:SetDamageType(self.Primary.DamageType)
				if !CLIENT and c:IsDamageType(DMG_BURN) then
					b.Entity:Ignite(self.Primary.IgniteTimer)
				end
            if self.ExplosiveDamage > 0 then
                local effectdata = EffectData()
                effectdata:SetOrigin( b.HitPos )
				self.LastHitPos = b.HitPos
				if self.CreatesDecal then
				end
                util.BlastDamageInfo( c, b.HitPos, self.ExplosiveRadius )
            end
        end
    })
end

function SWEP:Detonator()
    if self:GetNextPrimaryFire() > CurTime() then return end

    self:EmitSound( "weapons/slam/mine_mode.wav" )
    self.Owner:DoAnimationEvent( ACT_HL2MP_GESTURE_RANGE_ATTACK_PISTOL )
    self.Owner:ConCommand("detonator_trigger")

    self:SetNextPrimaryFire( CurTime() + 0.25 )
end

function SWEP:FiringEffects()
    local fx = EffectData()

    fx:SetEntity( self )
    fx:SetNormal( self.Owner:GetAimVector() )
    fx:SetAttachment( self:LookupAttachment( self.Effect_MuzzleAttachment ) )
	if !self.HasNoMuzzle then
    util.Effect( self.Effect_MuzzleFlash, fx )
	end
    local delay = self.Effect_ShellDelay

    if delay == 0 and self.Sound_BoltAction then
        delay = self.Primary.Delay * 0.75
    end

    if delay > 0 then
        if SERVER then
            timer.Create( "astw2_shelleject" .. self.EID, delay, 1, function()
				if !IsValid(self.Owner) or !IsValid(self) then return end
                if self.Owner:IsValid() then
                    local effectdata = EffectData()
                    effectdata:SetEntity(self)
                    effectdata:SetNormal(self.Owner:GetAimVector())
                    effectdata:SetAttachment(self.Effect_ShellAttachment)
                    util.Effect(self.Effect_ShellEject, effectdata)
                end
            end)
        end
    else
		if !IsValid(self.Owner) or !IsValid(self) then return end
        local effectdata = EffectData()
        effectdata:SetEntity(self)
        effectdata:SetNormal(self.Owner:GetAimVector())
        effectdata:SetAttachment(self.Effect_ShellAttachment)
        util.Effect(self.Effect_ShellEject, effectdata)
    end

end

function SWEP:SpecialAttack()
end
