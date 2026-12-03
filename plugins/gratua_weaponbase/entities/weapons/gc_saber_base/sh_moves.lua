function SWEP:GetSaberGraph()
	if (!self.saberGraph or self.saberGraphOwner != self
		or self.saberGraph.styleID != self.saberStyle) then
		self.saberGraph = ix.meta.saberGraph:New(self.saberStyle)
		self.saberGraphOwner = self
	end

	return self.saberGraph
end

function SWEP:GetSaberStyle()
	return self:GetSaberGraph():GetStyle()
end

function SWEP:GetSaberMove(moveID)
	return self:GetSaberGraph():GetMove(moveID)
end

function SWEP:GetSaberDuration(moveID)
	return self:GetSaberGraph():GetDuration(moveID)
end

function SWEP:GetSaberCycle(moveID, elapsed, duration)
	local _, binding = self:GetSaberMove(moveID)
	if (!binding) then return end

	return self:GetSaberGraph():GetCycle(moveID, elapsed, duration, binding)
end

function SWEP:GetSaberNextMove(currentID, requestedID, chainDone)
	return self:GetSaberGraph():GetNextMove(currentID, requestedID, chainDone)
end

function SWEP:SelectSaberDirection(forward, side)
	return self:GetSaberGraph():SelectDirection(forward, side)
end
