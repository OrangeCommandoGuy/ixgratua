local MODULE = ix.meta.companionModule or {}
MODULE.__index = MODULE

MODULE.cost = 1

function MODULE:GetName(client)
	if (self.nameKey) then
		return SERVER and L(self.nameKey, client) or L(self.nameKey)
	end

	return self.name or self.id
end

function MODULE:GetDescription(client)
	if (self.descriptionKey) then
		return SERVER and L(self.descriptionKey, client) or L(self.descriptionKey)
	end

	return self.description or ""
end

function MODULE:FitsChassis(class)
	if (!self.chassis) then
		return true
	end

	for _, allowed in ipairs(self.chassis) do
		if (allowed == class) then
			return true
		end
	end

	return false
end

function MODULE:CanInstall(chassis, item)
	if (!chassis or !self:FitsChassis(chassis.ClassName or "")) then
		return false, "cmpModuleWrongChassis"
	end

	if (chassis:HasModule(item, self.id)) then
		return false, "cmpModuleOwned"
	end

	for _, requiredID in ipairs(self.requires or {}) do
		if (!chassis:HasModule(item, requiredID)) then
			local required = ix.companion.GetModule(requiredID)

			return false, "cmpModuleNeeds", required and required:GetName() or requiredID
		end
	end

	return true
end

ix.meta.companionModule = MODULE
