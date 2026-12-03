ENT.unitClassBase = false

local PROFICIENCY_DERIVED = {
	"reactionTime",
	"aimErrorMul",
	"tacticScoreJitter",
	"guardChance",
	"parryChance"
}

ENT.chatNamePrefix = "Unit"

function ENT:GetUCData()
	return self.unitClasses and self.unitClasses[self:GetUnitClass()]
end

function ENT:SelectClass(class)
	self:CancelAction("classChanged")
	self.nbClassSelectionSerial = (self.nbClassSelectionSerial or 0) + 1
	local selection = self.nbClassSelectionSerial
	self:SetUnitClass(class)

	local ucData = self:GetUCData()
	if (!ucData) then
		ErrorNoHalt("[gratua_nextbots] SelectClass: no unit-class data for '"..tostring(class).."' on "..tostring(self).." - using defaults\n")
		ucData = {}
	end

	for k, saved in pairs(self.classOverrides or {}) do
		self[k] = saved.value
	end

	self.baseProficiency = self.baseProficiency or ix.config.Get("nbProficiency", 2)
	self:SetProficiency(self.baseProficiency)
	self:TimerRemove("nbDrone")

	local overrides = {}

	for i = 1, #PROFICIENCY_DERIVED do
		local key = PROFICIENCY_DERIVED[i]
		overrides[key] = {value = self[key]}
	end

	for k, v in pairs(ucData) do
		if (k != "tacticWeights") then
			overrides[k] = {value = self[k]}
			self[k] = k == "spacePreferences" and table.Copy(v) or v
		end
	end

	self.classOverrides = overrides

	if (ucData.proficiency) then
		self:SetProficiency(ucData.proficiency)
	end

	for i = 1, #PROFICIENCY_DERIVED do
		local key = PROFICIENCY_DERIVED[i]

		if (ucData[key] != nil) then
			self[key] = ucData[key]
		end
	end

	self:ComposeTacticWeights(ucData.tacticWeights)

	if (self.droneClass and self.SpawnDrone) then
		self:TimerCreate("nbDrone", self.droneSpawnDelay, 1, function(bot)
			if (bot.nbClassSelectionSerial != selection or bot.nbLabFrozen) then return end
			bot:SpawnDrone()
		end)
	end

	self:SetMaxHealth(math.max(1, math.Round((self.startHealth or 100) * ix.balance.Mult("combatBotHealth"))))
	self:SetHealth(self:GetMaxHealth())
	self:InitDefenceLayers()

	if (self.nextbotModels and self.nextbotModels[1]) then
		self:SetModel(self.nextbotModels[math.random(1, #self.nextbotModels)])
		self:ApplyHull()
	end

	local randNumber = tostring(math.random(1, 999))
	local name = (self.chatNamePrefix or "Unit")..randNumber

	self:SetNetVar("ixNextbotName", name)

	if (!ucData.noEquipOnSpawn) then
		self:EquipWeapon("primary")
	end

	if (self.OnSelectClass) then
		self:OnSelectClass()
	end
end
