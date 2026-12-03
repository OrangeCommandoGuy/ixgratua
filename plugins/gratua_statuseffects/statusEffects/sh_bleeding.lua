STATUS.name = "sfxBleeding"
STATUS.icon = "gratua/statuseffects/Slash_w.png"
STATUS.maxStacks = 10
STATUS.defaultDuration = 5
STATUS.coroutineResumeStep = 0.1

function STATUS:Effect(victim, inflictor)
	self:Damage(victim, 2 * self.currentStack, DMG_SLASH, inflictor)

	coroutine.wait(1)
end

function STATUS:EffectClient(victim, inflictor)
	self.bloodParticles = self.bloodParticles or {}

	CreateParticleSystem(
		victim,
		"blood_impact_red_01",
		PATTACH_POINT_FOLLOW,
		victim:LookupAttachment("chest"),
		VectorRand(-15, 15)
	)

	local snd = "weapons/star_wars_battlefront/bh/f3_load_002"..math.random(18, 21)..".wav"
	victim:EmitSound(snd, 100, math.random(100, 120), 0.25)

	coroutine.wait(1.5)
end

function STATUS:OnStart(victim, inflictor)
	if (CLIENT) then
		victim:EmitSound("hfg/effects/body_slam"..math.random(1, 2)..".mp3")
	end

	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("bleeding_status", victim, true)
	end
end

function STATUS:OnEnd(victim, inflictor)
	if (self.bloodParticles and CLIENT) then
		for _, v in ipairs(self.bloodParticles) do
			if (!IsValid(v)) then continue end

			v:StopEmission(false, true, false)
		end
	end

	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("bleeding_status", victim, false)
	end
end
