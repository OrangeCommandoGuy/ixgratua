STATUS.name = "sfxFire"
STATUS.icon = "gratua/statuseffects/Heat_w.png"
STATUS.maxStacks = 10
STATUS.defaultDuration = 15
STATUS.coroutineResumeStep = 0.1

function STATUS:Effect(victim, inflictor)
	self:Damage(victim, math.min(1, 0.25 * self.currentStack), DMG_BURN, inflictor)

	coroutine.wait(1 - (0.1 * self.currentStack))
end

function STATUS:EffectClient(victim, inflictor)

end

function STATUS:OnStart(victim, inflictor)
	if (CLIENT) then
		victim:EmitSound("ambient/fire/ignite.wav")
		victim:EmitSound("ambient/fire/fire_small_loop2.wav", 100, 100, 0.1)
		self.fireParticle = CreateParticleSystem(victim, "reborn_status_fire", PATTACH_POINT_FOLLOW, 1)
	end

	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("onfire_status", victim, true)
	end
end

function STATUS:OnEnd(victim, inflictor)
	if (CLIENT) then
		victim:StopSound("ambient/fire/fire_small_loop2.wav")
		victim:EmitSound("ambient/fire/gascan_ignite1.wav")

		if (IsValid(self.fireParticle)) then
			self.fireParticle:StopEmission(true, false, false)
		end
	end

	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("onfire_status", victim, false)
	end
end
