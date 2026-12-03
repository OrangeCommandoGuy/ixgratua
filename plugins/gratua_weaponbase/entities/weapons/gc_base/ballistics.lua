SWEP.bulletSize = 1

SWEP.projectile = "blaster"

SWEP.beam = false

function SWEP:MuzzleFlashFX(pos, dir)
	if (CLIENT and !IsFirstTimePredicted()) then return end

	local attachment = ((self.activeGunIndex or 1) > 1) and 0 or (self.muzzleAttachment or 1)

	local ef = EffectData()
	ef:SetEntity(self)
	ef:SetAttachment(attachment)
	ef:SetOrigin(pos)
	ef:SetNormal(dir)
	ef:SetStart(self:GetBoltColor())
	ef:SetScale(self:GetMuzzleScale())
	util.Effect(self.muzzleEffect or "gc_mf_red", ef)
end

function SWEP:GetShotDamage()
	local gun = self.activeGun
	local damage = self.Primary.Damage * self:GetMods().damageMul * ((gun and gun.damageMul) or 1)

	if (SERVER and self.ixPoppedKind) then
		damage = damage * ix.gcammo.Get(self.ixPoppedKind).damageMul
	end

	local owner = self:GetOwner()

	if (SERVER and IsValid(owner) and owner.GetCharStat) then
		damage = damage * owner:GetCharStat("damageScale", 1)
	end

	return damage
end

function SWEP:ConvergedDir(muzzle, target, aim)
	if (!target) then return aim end

	local dir = (target - muzzle):GetNormalized()

	if (dir:Dot(aim) < 0) then return aim end

	return dir
end

function SWEP:ShootBullets()
	local owner = self:GetOwner()
	if (!IsValid(owner)) then return end

	local aim = self:GetAimDir()
	local muzzle = self:GetMuzzlePos()
	local look = self:GetAimTrace()

	self:MuzzleFlashFX(muzzle, self:ConvergedDir(muzzle, look and look.HitPos, aim))

	local damage = self:GetShotDamage()
	local kind = SERVER and self.ixPoppedKind or nil

	self:FireBullets({
		Attacker = owner,
		Damage = damage,
		Force = damage / 3,
		Num = self.Primary.Num,
		Dir = aim,
		Src = self:GetShootPos(),
		HullSize = self.bulletSize,
		tracer = 1,
		TracerName = self.tracer,
		spread = self:GetSpread(),
		Callback = kind and function(_, tr)
			if (ix.gcammo) then
				ix.gcammo.Mark(tr.Entity, kind)
			end
		end or nil
	})
end

local TRACER_COLORS = {
	crimson = Vector(255, 40, 40),
	red = Vector(255, 70, 40),
	blue = Vector(70, 150, 255),
	green = Vector(120, 255, 160),
	orange = Vector(255, 160, 60),
	purple = Vector(200, 120, 255),
	yellow = Vector(255, 230, 90),
	teal = Vector(80, 230, 210),
	white = Vector(240, 240, 255)
}

function SWEP:GetBoltColor()
	if (SERVER and self.ixPoppedKind) then
		local override = ix.gcammo.Get(self.ixPoppedKind).boltColor

		if (override) then return override end
	end

	if (self.boltColor) then return self.boltColor end

	local tracer = self.tracer or ""
	for name, col in pairs(TRACER_COLORS) do
		if (string.find(tracer, name, 1, true)) then return col end
	end

	return Vector(255, 70, 40)
end

function SWEP:GetProjectileDef()
	local proj = self.projectile
	local overrides = {
		damage = self:GetShotDamage(),
		color = self:GetBoltColor(),
		weapon = self
	}

	if (SERVER and self.ixPoppedKind) then
		overrides.ammoKind = self.ixPoppedKind
	end

	if (self.projectileSpeed) then
		overrides.speed = self.projectileSpeed
	end

	if (self.projectileOverrides) then
		table.Merge(overrides, self.projectileOverrides)
	end

	local frac = self.chargeFrac
	if (frac and self.charge) then
		overrides.damage = overrides.damage * Lerp(frac, 1, self.charge.damageMul or 2.5)
		overrides.scale = (overrides.scale or 1) * Lerp(frac, 1, self.charge.scaleMul or 1.8)

		if (self.charge.speedMul) then
			overrides.speed = (overrides.speed or 2400) * Lerp(frac, 1, self.charge.speedMul)
		end

		if (frac >= 1 and self.charge.chargedType) then
			proj = self.charge.chargedType
		end
	end

	return proj, overrides
end

function SWEP:GetLaunchRay()
	local muzzle = self:GetMuzzlePos()
	local aim = self:GetAimDir()
	local look = self:GetAimTrace()
	local target = look and look.HitPos or (self:GetShootPos() + aim * self.aimRange)

	return muzzle, self:ConvergedDir(muzzle, target, aim), target, aim
end

function SWEP:ShootProjectile()
	local owner = self:GetOwner()
	if (!IsValid(owner)) then return end

	local muzzle, launchDir = self:GetLaunchRay()

	self:MuzzleFlashFX(muzzle, launchDir)

	if (!SERVER or !ix.projectile) then return end

	local def, overrides = self:GetProjectileDef()
	local spread = self:GetSpread()
	local num = self.Primary.Num or 1

	for _ = 1, num do
		local dir = launchDir

		if (spread.x > 0 or spread.y > 0) then
			local ang = dir:Angle()
			ang:RotateAroundAxis(ang:Right(), math.Rand(-spread.x, spread.x) * 57)
			ang:RotateAroundAxis(ang:Up(), math.Rand(-spread.y, spread.y) * 57)
			dir = ang:Forward()
		end

		if (self.beam) then
			local bo = table.Copy(self.beam)
			bo.damage = bo.damage or self.Primary.Damage
			bo.color = self:GetBoltColor()
			bo.weapon = self
			bo.ammoKind = self.ixPoppedKind
			ix.projectile.Beam(owner, muzzle, dir, bo)
		else
			ix.projectile.Fire(owner, muzzle, dir, def, overrides)
		end
	end
end

local IMPACT_SOUNDS = {}
for _, name in ipairs({
	"imp_laser_metal_02", "imp_laser_metal_03", "imp_laser_metal_05", "imp_laser_metal_06",
	"imp_laser_metal_07", "imp_laser_metal_08", "imp_laser_metal_09", "imp_laser_metal_16",
	"imp_laser_metal_18", "imp_laser_metal_21",
	"imp_laser_stone_03", "imp_laser_stone_04", "imp_laser_stone_05",
	"imp_ricco_02", "imp_ricco_03", "imp_ricco_04", "imp_ricco_06", "imp_ricco_08", "imp_ricco_12"
}) do
	IMPACT_SOUNDS[#IMPACT_SOUNDS + 1] = "weapons/star_wars_battlefront/common/"..name..".wav"
end

function SWEP:DoImpactEffect(tr, dmgtype)
	if (tr.HitSky) then return true end

	util.Decal("fadingscorch", tr.HitPos + tr.HitNormal, tr.HitPos - tr.HitNormal)

	if (game.SinglePlayer() or SERVER or !self:IsCarriedByLocalPlayer() or IsFirstTimePredicted()) then
		ParticleEffect("astw2_swbf_blaster_bolt_impact", tr.HitPos, self:GetAngles())
		sound.Play(IMPACT_SOUNDS[math.random(#IMPACT_SOUNDS)], tr.HitPos, 75, 100, 1)

		local effect = EffectData()
		effect:SetOrigin(tr.HitPos)
		effect:SetStart(tr.StartPos)
		effect:SetDamageType(dmgtype)
		util.Effect("RagdollImpact", effect)
	end

	return true
end
