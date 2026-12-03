ix.companion.orders = ix.companion.orders or {}
ix.companion.orderList = ix.companion.orderList or {}

ix.companion.MOVE_TIMEOUT = 12

ix.companion.PRIORITY_DOWNED = 400
ix.companion.PRIORITY_BLEEDING = 300
ix.companion.PRIORITY_HURT = 100
ix.companion.PRIORITY_SHIELD = 100
ix.companion.PRIORITY_HOSTILE = 200

function ix.companion.RegisterOrder(id, def)
	if (!isstring(id) or id == "") then
		ErrorNoHalt("[companions] attempted to register an order without an id\n")

		return false
	end

	if (!istable(def)) then
		ErrorNoHalt("[companions] order '"..id.."' rejected: definition is not a table\n")

		return false
	end

	local stored = table.Copy(def)
	stored.id = id

	setmetatable(stored, ix.meta.companionOrder)

	ix.companion.orders[id] = stored

	local list = {}

	for _, order in pairs(ix.companion.orders) do
		list[#list + 1] = order
	end

	table.sort(list, function(a, b)
		if ((a.sort or 0) == (b.sort or 0)) then
			return a.id < b.id
		end

		return (a.sort or 0) < (b.sort or 0)
	end)

	ix.companion.orderList = list

	return stored
end

function ix.companion.GetOrder(id)
	return ix.companion.orders[id]
end

function ix.companion.Classify(mode, subject)
	if (!istable(subject)) then
		return nil
	end

	if (mode == "medical") then
		if (subject.downed) then
			return ix.companion.PRIORITY_DOWNED
		end

		if (subject.bleeding) then
			return ix.companion.PRIORITY_BLEEDING
		end

		local maxHealth = subject.maxHealth or 0

		if (maxHealth > 0 and (subject.health or 0) < maxHealth) then
			return ix.companion.PRIORITY_HURT * (1 - subject.health / maxHealth)
		end

		return nil
	end

	if (mode == "tech") then
		local maxShield = subject.maxShield or 0

		if (maxShield > 0 and (subject.shield or 0) < maxShield) then
			return ix.companion.PRIORITY_SHIELD * (1 - subject.shield / maxShield)
		end

		return nil
	end

	if (mode == "hostile") then
		return subject.hostile and ix.companion.PRIORITY_HOSTILE or nil
	end

	return nil
end

function ix.companion.PickSubject(subjects, mode)
	local best, bestPriority, bestDistance

	for i = 1, #subjects do
		local subject = subjects[i]
		local priority = ix.companion.Classify(mode, subject)

		if (priority) then
			local distance = subject.distance or 0

			if (!best or priority > bestPriority
				or (priority == bestPriority and distance < bestDistance)) then
				best, bestPriority, bestDistance = subject, priority, distance
			end
		end
	end

	return best, bestPriority
end

function ix.companion.RoutineFor(chassis, mode, subject)
	local routines = chassis and chassis.routines and chassis.routines[mode]

	if (!routines) then
		return nil
	end

	for i = 1, #routines do
		local entry = routines[i]

		if (!entry.when or entry.when(subject)) then
			return entry.ability
		end
	end
end
