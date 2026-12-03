ix.crew = ix.crew or {}

hook.Add("OnCrewStructurePlaced", "ixCrewBuilderImpact", function(_, entity)
	if (IsValid(entity) and isfunction(entity.BroadcastBuilderImpact)) then
		entity:BroadcastBuilderImpact(false)
	end
end)

hook.Add("PreCleanupMap", "ixCrewBuilderImpact", function()
	ix.crew.bBuilderImpactCleanup = true
end)

hook.Add("PostCleanupMap", "ixCrewBuilderImpact", function()
	ix.crew.bBuilderImpactCleanup = nil
end)
