STATUS.name = "sfxAntiforce"
STATUS.icon = "gratua/statuseffects/VoidTearIcon_w.png"
STATUS.maxStacks = 1
STATUS.defaultDuration = 30
STATUS.coroutineResumeStep = 0.1

function STATUS:Effect(victim, inflictor)
	coroutine.wait(1)
end

function STATUS:EffectClient(victim, inflictor)
	local endingSound = "antiforce/effects/slideshow.wav"
	if ((self.taskObj.finishTime - CurTime()) <= SoundDuration(endingSound)
		and !self.bPlayedEnding and LocalPlayer() == victim) then
		self.bPlayedEnding = true
		LocalPlayer():EmitSound(endingSound, 100, 100, 0.5)
	end
end

function STATUS:OnStart(victim, inflictor)
	if (SERVER) then
		if (victim:IsPlayer()) then
			victim:PlayGestureAnimationEx("layer_run_panicked2", false, GESTURE_SLOT_VCD, 1)
		end

		if (ix.vfx) then
			ix.vfx:ToggleVFX("antiforce_status", victim, true)
		end
	end
end

function STATUS:OnEnd(victim, inflictor)
	if (SERVER) then
		if (victim:IsPlayer()) then
			victim:PlayGestureAnimationEx("layer_run_panicked2", true, GESTURE_SLOT_VCD, 1)
			victim:AddGestureWeightTween(0, GESTURE_SLOT_VCD, 0.6, "inOutQuad")
		end

		if (ix.vfx) then
			ix.vfx:ToggleVFX("antiforce_status", victim, false)
		end
	end
end
