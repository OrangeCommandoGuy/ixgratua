ix.statusEffect = ix.statusEffect or {}
ix.statusEffect.list = ix.statusEffect.list or {}

function ix.statusEffect.MarkArmorBypass(ent, bBypass)
	if (!IsValid(ent)) then return end

	ent.ixStatusArmorBypass = bBypass == true
end

function ix.statusEffect.IgnoresArmor(ent)
	return IsValid(ent) and ent.ixStatusArmorBypass == true
end

function ix.statusEffect.MarkDamageSource(ent, bStatus)
	if (!IsValid(ent)) then return end

	ent.ixStatusDamageSource = bStatus == true
end

function ix.statusEffect.IsStatusDamage(ent)
	return IsValid(ent) and ent.ixStatusDamageSource == true
end

ix.statusEffect.scheduler = ix.statusEffect.scheduler or {
	tasks = {},
	queue = {},
	nextID = 0
}

function ix.statusEffect.Get(id)
	return ix.statusEffect.list[id]
end

function ix.statusEffect:ClearFromScheduler(taskID)
	ix.statusEffect.scheduler.tasks[taskID] = nil
end

function ix.statusEffect:Cleanup(statusEff)
	if (!statusEff) then
		return
	end

	local victim = statusEff:GetVictim()
	local uniqueID = statusEff:GetUniqueID()

	if (statusEff.OnEnd and IsValid(victim)) then
		statusEff:OnEnd(victim, statusEff.inflictor)
	end
	statusEff.OnEnd = false

	if (IsValid(victim) and victim.ixAppliedStatusEffects) then
		victim.ixAppliedStatusEffects[uniqueID] = nil
	end

	if (CLIENT and IsValid(victim) and victim == LocalPlayer() and ix.gui.sfBar and IsValid(ix.gui.sfBar)) then
		local effectIcons = ix.gui.sfBar.effectIcons
		local icon = effectIcons and effectIcons[uniqueID]

		if (IsValid(icon)) then
			icon:Close()
		end
	end

	ix.statusEffect:ClearFromScheduler(statusEff:GetID())
end

function ix.statusEffect:CleanupAll(entity)
	if (!IsValid(entity) or !entity.ixAppliedStatusEffects) then
		return 0
	end

	local applied = {}

	for _, statusEff in pairs(entity.ixAppliedStatusEffects) do
		applied[#applied + 1] = statusEff
	end

	local queue = ix.statusEffect.scheduler.queue

	for i = 1, #applied do
		local statusEff = applied[i]

		for index = #queue, 1, -1 do
			local task = queue[index]

			if (task and task.statusEffect == statusEff) then
				table.remove(queue, index)
			end
		end

		ix.statusEffect:Cleanup(statusEff)
	end

	entity.ixAppliedStatusEffects = {}

	return #applied
end

function ix.statusEffect:SchedulerQueue(taskID)
	local index = table.insert(ix.statusEffect.scheduler.queue, ix.statusEffect.scheduler.tasks[taskID])

	return index
end

function ix.statusEffect:AddToScheduler(statusEffect)
	ix.statusEffect.scheduler.nextID = ix.statusEffect.scheduler.nextID + 1
	local taskID = ix.statusEffect.scheduler.nextID
	local task = {
		statusEffect = statusEffect,
		finishTime = CurTime() + statusEffect.defaultDuration,
		nextResume = 0
	}

	task.statusEffect.taskObj = task
	ix.statusEffect.scheduler.tasks[taskID] = task
	return taskID
end

function ix.statusEffect:Register(uniqueID, path)
	if (!uniqueID or type(uniqueID) != "string") then
		ErrorNoHalt("Attempted to register statusEffect without valid uniqueID.")
		return
	end

	if (uniqueID) then
		STATUS = ix.statusEffect.list[uniqueID] or setmetatable({}, ix.meta.statusEffect)
		STATUS.uniqueID = uniqueID

		if (path) then
			ix.util.Include(path)
		end

		STATUS.name = STATUS.name or "unknown"
		STATUS.icon = STATUS.icon or ""
		STATUS.maxStacks = STATUS.maxStacks or 10
		STATUS.defaultDuration = STATUS.defaultDuration or 2
		STATUS.coroutineResumeStep = STATUS.coroutineResumeStep or 0.1

		STATUS.Effect = STATUS.Effect
		STATUS.EffectClient = STATUS.EffectClient
		STATUS.OnStart = STATUS.OnStart
		STATUS.OnEnd = STATUS.OnEnd

		ix.statusEffect.list[uniqueID] = STATUS

		STATUS = nil
	end
end

function ix.statusEffect.Load(path)
	local uniqueID = path:match("sh_([_%w]+)%.lua")

	if (uniqueID) then
		ix.statusEffect:Register(uniqueID, path)
	end
end

function ix.statusEffect.LoadFrom(directory)
	local files, _ = file.Find(directory.."/*", "LUA")

	for _, v in ipairs(files) do
		ix.statusEffect.Load(directory.."/"..v)
	end
end
