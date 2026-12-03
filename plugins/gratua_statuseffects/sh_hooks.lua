local PLUGIN = PLUGIN

if (CLIENT) then
	function PLUGIN:CharacterLoaded(character)
		ix.hudManager:AddObject("statusEffects", "ixStatusEffectBar", Vector(-8, 15, 21), Angle(0, -90, 85), true, true)
	end

	function PLUGIN:UpdateCharHUD()
		ix.hudManager:RemoveObject("statusEffects")
		ix.hudManager:AddObject("statusEffects", "ixStatusEffectBar", Vector(-8, 15, 21), Angle(0, -90, 85), true, true)
	end

	netstream.Hook("ixStatusEffectClear", function(victim)

		if (IsValid(victim)) then
			ix.statusEffect:CleanupAll(victim)
		end
	end)

	netstream.Hook("ixStatusEffectSync", function(victim, eff, nextID, inflictor)

		local function Apply(tries)
			if (IsValid(victim)) then
				ix.statusEffect.scheduler.nextID = nextID - 1
				victim:ApplyStatusEffect(eff, inflictor)
				return
			end

			if (tries > 0) then
				timer.Simple(0.1, function() Apply(tries - 1) end)
			end
		end

		Apply(20)
	end)
end

function PLUGIN:PlayerMovementRestricted(client)
	if (client:HasStatusEffect("stun")) then
		return true
	end
end

PLUGIN.PlayerActionsRestricted = PLUGIN.PlayerMovementRestricted

function PLUGIN:Think()
	local scheduler = ix.statusEffect.scheduler

	if (!scheduler.queue or #scheduler.queue <= 0) then
		return
	end

	local ct = CurTime()
	for i = #scheduler.queue, 1, -1 do
		local task = scheduler.queue[i]
		if (!task) then
			continue
		end

		local statusEff = task.statusEffect
		if (!statusEff) then
			table.remove(scheduler.queue, i)
			continue
		end

		local victim = statusEff:GetVictim()

		if (!IsValid(victim) or victim:Health() <= 1) then
			table.remove(scheduler.queue, i)
			ix.statusEffect:Cleanup(statusEff)
			continue
		end

		if (task.nextResume > ct) then
			continue
		end

		local co = statusEff.co

		if (!co) then
			table.remove(scheduler.queue, i)
			ix.statusEffect:Cleanup(statusEff)
			continue
		end

		local bSuccess, err = coroutine.resume(co)
		if (!bSuccess or coroutine.status(co) == "dead") then
			table.remove(scheduler.queue, i)
			ix.statusEffect:Cleanup(statusEff)
			ErrorNoHalt("coroutine on status scheduler is dead ", victim, task.nextResume, co, err or "...")

			continue
		end

		if (task.finishTime < CurTime()) then
			table.remove(scheduler.queue, i)
			ix.statusEffect:Cleanup(statusEff)
			continue
		end

		task.nextResume = ct + (statusEff.coroutineResumeStep or 1)
	end
end
