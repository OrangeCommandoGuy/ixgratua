STATUS.name = "optLvsKeyCarThrottle"
STATUS.icon = "gratua/statuseffects/Gas_w.png"
STATUS.maxStacks = 10
STATUS.defaultDuration = 2
STATUS.coroutineResumeStep = 0.1

function STATUS:Effect(client, inflictor)
	self:Damage(client, 2 * self.currentStack, DMG_POISON, inflictor)

	coroutine.wait(1)
end

function STATUS:EffectClient(client, inflictor)

end

function STATUS:OnStart(client, inflictor)
	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("gas_status", client, true)
	end
end

function STATUS:OnEnd(client, inflictor)
	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("gas_status", client, false)
	end
end
