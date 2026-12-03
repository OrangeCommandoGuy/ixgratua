local TRAIL = ix.meta.surfaceDamageTrail

function TRAIL:ExtendTrace(trace)
	if (self.ended) then return false end

	if (!ix.surfaceDamage.IsSuitableTrace(trace)) then
		self:End()

		return false
	end

	return self:Extend(trace.HitPos, trace.HitNormal, trace.Entity)
end
