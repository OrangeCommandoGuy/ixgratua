STATUS.name = "sfxToxin"
STATUS.icon = "gratua/statuseffects/Toxin_w.png"
STATUS.maxStacks = 3
STATUS.defaultDuration = 5
STATUS.coroutineResumeStep = 0.1

function STATUS:Effect(victim, inflictor)
	self:Damage(victim, 8 * self.currentStack, DMG_ACID, inflictor)

	victim:EmitSound("vj_base/ambience/acid_burn.wav", 100, 100, 0.4)

	coroutine.wait(1)
end

function STATUS:EffectClient(victim, inflictor)

end

function STATUS:OnStart(victim, inflictor)
	if (CLIENT) then
		victim:EmitSound("vj_base/ambience/acid_splat.wav")

		self.toxinParticle = CreateParticleSystem(victim, "reborn_status_toxic", PATTACH_POINT_FOLLOW, 1)
	end

	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("toxified_status", victim, true)
	end
end

function STATUS:OnEnd(victim, inflictor)
	if (CLIENT) then
		if (IsValid(self.toxinParticle)) then
			self.toxinParticle:StopEmission(true, false, false)
		end
	end

	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("toxified_status", victim, false)
	end
end
