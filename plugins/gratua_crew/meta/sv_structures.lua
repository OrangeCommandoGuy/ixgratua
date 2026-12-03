local CREW = ix.meta.crew

function CREW:GetMobileBase()
	return ix.crew:GetMobileBase(self)
end

function CREW:CanPlaceStructureAt(structureID, pos)
	return ix.crew:CanPlaceStructureAt(self, structureID, pos)
end

function CREW:SaveStructureProgress(uid, bForce)
	local entity = ix.crew.structureEntities[uid]
	local placed = self.structures and self.structures[uid]

	if (!placed or !IsValid(entity) or entity.ixCrewID != self:GetID()) then
		return false
	end

	placed.blueprint = entity:IsBlueprint()
	placed.constructionProgress = entity:GetConstructionProgress()
	placed.demolitionProgress = entity:GetDemolitionProgress()

	if (!entity.ixBuilderDirty
		or (!bForce and CurTime() < (entity.ixBuilderSavedAt or 0) + ix.crew.BUILDER_SAVE_INTERVAL)) then
		return false
	end

	if (!entity:SaveCrewStructure()) then return false end

	entity.ixBuilderDirty = nil
	entity.ixBuilderSavedAt = CurTime()
	ix.crew:SyncStructures(self)

	return true
end
