local ORDER = ix.meta.companionOrder or {}
ORDER.__index = ORDER

ORDER.radius = 420
ORDER.bHoldsStation = false
ORDER.bWantsAim = false

function ORDER:GetName(client)
	if (self.nameKey) then
		return SERVER and L(self.nameKey, client) or L(self.nameKey)
	end

	return self.name or self.id
end

function ORDER:ResolveDesired(droid)
	if (self.GetDesired) then
		return self.GetDesired(droid)
	end
end

function ORDER:Tick(droid)
	if (self.OnTick) then
		self.OnTick(droid)
	end
end

function ORDER:IsComplete(droid)
	if (self.OnCheckComplete) then
		return self.OnCheckComplete(droid) == true
	end

	return false
end

function ORDER:Start(droid, target, pos)
	droid.ixOrderTarget = IsValid(target) and target or nil
	droid.ixOrderPos = pos

	if (self.OnStart) then
		self.OnStart(droid, target, pos)
	end
end

ix.meta.companionOrder = ORDER
