ENT.Type = "anim"
ENT.PrintName = "Companion Droid"
ENT.Author = "Naast"
ENT.Spawnable = false
ENT.AdminSpawnable = false

ENT.isCompanion = true

ENT.Model = "models/nada/dio.mdl"

ENT.hullRadius = 9
ENT.hullHeight = 20

ENT.maxHealth = 120
ENT.maxArmor = 25
ENT.maxPower = 100
ENT.powerRegen = 2

ENT.hoverHeight = 52
ENT.trailLength = 0.32
ENT.faceDistance = 640
ENT.moveSpeed = 300

ENT.moveStiffness = 8
ENT.moveDamping = 6

ENT.followBack = -65
ENT.followSide = 55

ENT.standoffRange = 76
ENT.chassisColor = Color(255, 255, 255)
ENT.glowColor = Color(120, 200, 255)

ENT.chirps = {
	order = {"buttons/button17.wav", "buttons/button19.wav"},
	ability = {"buttons/button24.wav"},
	arrive = {"buttons/button15.wav"},
	deny = {"buttons/button11.wav"}
}

ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "Power")
	self:NetworkVar("Int", 1, "Armor")
	self:NetworkVar("Entity", 0, "CompanionOwner")
	self:NetworkVar("Entity", 1, "Subject")
	self:NetworkVar("String", 0, "OrderType")
	self:NetworkVar("Bool", 0, "Holding")
	self:NetworkVar("String", 1, "Routine")
end

function ENT:GetName(client)
	if (self.nameKey) then
		return SERVER and L(self.nameKey, client) or L(self.nameKey)
	end

	return self.PrintName
end

function ENT:GetDescription(client)
	if (self.descriptionKey) then
		return SERVER and L(self.descriptionKey, client) or L(self.descriptionKey)
	end

	return self.description or ""
end

function ENT:AllowsClass(classID)
	if (!self.classes) then
		return true
	end

	for _, allowed in ipairs(self.classes) do
		if (allowed == classID) then
			return true
		end
	end

	return false
end

function ENT:CanEquipFor(character)
	if (!character) then
		return false, "cmpNoCharacter"
	end

	if (!self:AllowsClass(character:GetCharClass())) then
		return false, "cmpWrongClass"
	end

	return true
end

function ENT:GetInstalledModules(item)
	if (!item or !item.GetData) then
		return {}
	end

	local stored = item:GetData(ix.companion.DATA_MODULES)

	return istable(stored) and stored or {}
end

function ENT:HasModule(item, moduleID)
	return self:GetInstalledModules(item)[moduleID] == true
end

function ENT:GetStoredPower(item)
	if (!item or !item.GetData) then
		return 0
	end

	return ix.companion.ClampPower(item:GetData(ix.companion.DATA_POWER, self.maxPower), self.maxPower)
end

function ENT:GetReadyAt(item)
	if (!item or !item.GetData) then
		return nil
	end

	local readyAt = item:GetData(ix.companion.DATA_READY)

	return isnumber(readyAt) and readyAt or nil
end

function ENT:GetRebuildRemaining(item, now)
	return ix.companion.Remaining(self:GetReadyAt(item), now)
end

function ENT:GetItemState(item, now, bDeployed)
	return ix.companion.ResolveState(self:GetReadyAt(item), now, bDeployed)
end

function ENT:CanUnfold(item, now, bDeployed)
	if (bDeployed) then
		return false, "cmpAlreadyOut"
	end

	local remaining = self:GetRebuildRemaining(item, now)

	if (remaining > 0) then
		return false, "cmpRebuilding", ix.companion.FormatRemaining(remaining)
	end

	return true
end

function ENT:CanUseAbility(item, abilityID)
	local ability = self.abilities and self.abilities[abilityID]

	if (!ability) then
		return false, "cmpUnknownAbility"
	end

	if (ability.module and !self:HasModule(item, ability.module)) then
		return false, "cmpModuleMissing"
	end

	if (ability.power and self:GetStoredPower(item) < ability.power) then
		return false, "cmpNoPower"
	end

	return true
end

function ENT:GetAbility(abilityID)
	return self.abilities and self.abilities[abilityID]
end
