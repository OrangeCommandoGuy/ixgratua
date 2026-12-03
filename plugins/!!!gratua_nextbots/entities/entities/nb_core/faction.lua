ENT.faction = "nb_faction"
ENT.isFriendlyToPlayers = false
ENT.npcDisposition = D_NB_NEUTRAL

function ENT:GetDisposition(entity)
	if (!IsValid(entity) or entity == self) then return D_NB_ALLY end

	if (self.entityRelations and self.entityRelations[entity] != nil) then
		return self.entityRelations[entity]
	end

	if (self.classRelations and self.classRelations[entity:GetClass()] != nil) then
		return self.classRelations[entity:GetClass()]
	end

	if (entity:IsPlayer()) then
		return self.isFriendlyToPlayers and D_NB_ALLY or D_NB_ENEMY
	end

	if (entity:IsNextBot() and entity.isGratuaNextbot) then
		local theirFaction = entity:GetFaction()

		if (self.factionRelations and self.factionRelations[theirFaction] != nil) then
			return self.factionRelations[theirFaction]
		end

		return ix.nbFactions.GetRelation(self.faction, theirFaction)
	end

	if (entity:IsNPC()) then
		return self.npcDisposition
	end

	return D_NB_NEUTRAL
end

function ENT:IsAlliesWith(entity)
	return self:GetDisposition(entity) == D_NB_ALLY
end

function ENT:IsEnemyOf(entity)
	return self:GetDisposition(entity) == D_NB_ENEMY
end

function ENT:SetEntityRelation(entity, disposition)
	self.entityRelations = self.entityRelations or {}
	self.entityRelations[entity] = disposition
end

function ENT:SetClassRelation(class, disposition)
	self.classRelations = self.classRelations or {}
	self.classRelations[class] = disposition
end

function ENT:SetFactionRelation(faction, disposition)
	self.factionRelations = self.factionRelations or {}
	self.factionRelations[faction] = disposition
end

function ENT:SetFaction(faction)
	self.faction = faction
end

function ENT:GetFaction()
	return self.faction
end
