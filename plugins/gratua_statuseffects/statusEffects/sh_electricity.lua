STATUS.name = "sfxElectricity"
STATUS.icon = "gratua/statuseffects/Electricity_w.png"
STATUS.maxStacks = 10
STATUS.defaultDuration = 8
STATUS.coroutineResumeStep = 0.05

function STATUS:Effect(victim, inflictor)
	self:Damage(victim, 2 * self.currentStack, DMG_SHOCK, inflictor)

	coroutine.wait(1)
end

function STATUS:EffectClient(victim, inflictor)
	local snd = "hfg/effects/force_beam.wav"

	if (self.nextZapSound <= CurTime()) then
		victim:EmitSound(snd, 100, math.random(150, 180), 0.1)
		self.nextZapSound = CurTime() + 2.2
	end

	coroutine.yield()
end

function STATUS:OnStart(victim, inflictor)
	if (CLIENT) then
		self.nextZapSound = 0
		victim:EmitSound("hfg/effects/green_lightning"..math.random(1, 3)..".mp3")

		self.electricutionParticle = CreateParticleSystem(victim, "reborn_status_electric", PATTACH_POINT_FOLLOW, 1)
	end

	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("electrified_status", victim, true)
	end
end

function STATUS:OnEnd(victim, inflictor)
	if (CLIENT) then
		victim:StopSound("hfg/effects/force_beam.wav")
		victim:EmitSound("hfg/effects/cairn_beam_stop.mp3")

		if (IsValid(self.electricutionParticle)) then
			self.electricutionParticle:StopEmission(true, true, false)
		end
	end

	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("electrified_status", victim, false)
	end
end
