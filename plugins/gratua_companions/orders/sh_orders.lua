ix.companion.RegisterOrder("follow", {
	nameKey = "cmpOrderFollow",
	sub = "HEEL",
	sort = 1,

	OnStart = function(droid)
		droid.ixOrderPos, droid.ixOrderTarget = nil, nil
		droid:ClearSustain()
	end
})

ix.companion.RegisterOrder("move", {
	nameKey = "cmpOrderMove",
	sub = "MOVE",
	sort = 2,
	bWantsAim = true,

	GetDesired = function(droid)
		return droid.ixOrderPos
	end,

	OnStart = function(droid)
		droid.ixOrderExpires = CurTime() + ix.companion.MOVE_TIMEOUT
		droid.ixOrderArrived = false
	end,

	OnCheckComplete = function(droid)
		if (!droid.ixOrderPos) then
			return true
		end

		if (droid:GetPos():DistToSqr(droid.ixOrderPos) < droid.arriveRange * droid.arriveRange) then
			if (!droid.ixOrderArrived) then
				droid.ixOrderArrived = true
				droid:Chirp("arrive")
			end

			return false
		end

		if (!droid.ixOrderArrived and CurTime() > (droid.ixOrderExpires or 0)) then
			droid:Chirp("deny")

			return true
		end

		return false
	end
})

ix.companion.RegisterOrder("guard", {
	nameKey = "cmpOrderGuard",
	sub = "HOLD",
	sort = 3,
	bHoldsStation = true,
	radius = 420,

	OnStart = function(droid)
		droid.ixOrderPos = droid:GetPos()
		droid.ixOrderTarget = nil
	end,

	GetDesired = function(droid)
		return droid.ixOrderPos
	end,

	OnTick = function(droid)
		local origin = droid.ixOrderPos or droid:GetPos()

		if (droid:TryAutoRoutine(origin, droid:GetOrderRadius())) then
			return
		end

		if (droid:HasSustain()) then
			return
		end

		droid:TryAutoDefend(origin, droid:GetOrderRadius())
	end
})

ix.companion.RegisterOrder("assist", {
	nameKey = "cmpOrderAssist",
	sub = "ASSIST",
	sort = 4,
	bWantsAim = true,
	bHoldsStation = true,
	radius = 340,

	GetDesired = function(droid)
		local target = droid.ixOrderTarget

		if (!IsValid(target)) then
			return nil
		end

		return droid:StandoffFrom(target)
	end,

	OnTick = function(droid)
		local target = droid.ixOrderTarget
		local origin = IsValid(target) and target:WorldSpaceCenter() or droid:GetPos()

		if (droid:TryAutoRoutine(origin, droid:GetOrderRadius())) then
			return
		end

		if (droid:HasSustain()) then
			return
		end

		droid:TryAutoDefend(origin, droid:GetOrderRadius())
	end,

	OnCheckComplete = function(droid)
		return !IsValid(droid.ixOrderTarget)
	end
})
