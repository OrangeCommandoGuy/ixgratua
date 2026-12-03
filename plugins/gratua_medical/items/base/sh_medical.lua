ITEM.name = "Medical Item"
ITEM.model = "models/Items/BoxSRounds.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.description = "A piece of medical equipment."
ITEM.category = "Medical"

ITEM.useSound = "items/medshot4.wav"

ITEM.base = "base_stackable"
ITEM.bInstanceMaxstack = true

ITEM.selfRevive = false

function ITEM:GetHealingAppend()
	if (!self.healing) then
		return ""
	end

	local lines = {"HEALING:"}

	if (self.healing.bandage) then
		lines[#lines + 1] = string.format("Bandage: %dHP", self.healing.bandage)
	end

	if (self.healing.disinfectant) then
		lines[#lines + 1] = string.format("Disinfectant: %dHP", self.healing.disinfectant)
	end

	if (self.healing.painkillers) then
		lines[#lines + 1] = string.format("Painkillers: %dHP", self.healing.painkillers)
	end

	return table.concat(lines, "\n")
end

function ITEM:SpawnJunk(character)
	if (!self.junk or !ix.item.list[self.junk]) then
		return
	end

	if (!character:GetInventory():Add(self.junk)) then
		ix.item.Spawn(self.junk, self.player)
	end
end

function ITEM:ApplyHealing(targetCharacter, givenBy)
	if (self.healing) then
		for healType, value in pairs(self.healing) do
			targetCharacter:SetHealing(healType, value, givenBy)
		end
	end

	if (self.boosts) then
		hook.Run("ApplyMedicalBoosts", targetCharacter, self.boosts, self)
	end
end

local function CanTreat(client, item)
	local character = client:GetCharacter()

	if (!character) then
		return false
	end

	if (client:Health() < client:GetMaxHealth()) then
		return true
	end

	if (character:GetHealing("fakeHealth") > 0) then
		return true
	end

	if (item.boosts) then
		return true
	end

	if (item.healing and item.healing.bandage) then
		return character:GetBleedout() > 0 or character:GetDowned() > ix.medical.DOWN_NONE
	end

	return false
end

ITEM.functions.use = {
	name = "Use on yourself",
	tip = "applyTip",
	icon = "icon16/user.png",
	OnCanRun = function(item)
		return !item.entity and CanTreat(item.player, item)
	end,
	OnRun = function(item)
		local character = item.player:GetCharacter()

		item:ApplyHealing(character, character)
		item.player:EmitSound(item.useSound, 110)

		if (item:IsSingleItem()) then
			item:SpawnJunk(character)
		end

		return true
	end
}

ITEM.functions.give = {
	name = "Use on character",
	tip = "giveTip",
	icon = "icon16/user_go.png",
	OnCanRun = function(item)
		if (item.entity) then
			return false
		end

		local target = item.player:GetEyeTraceNoCursor().Entity

		if (!IsValid(target)) then
			return false
		end

		if (CLIENT and target:GetClass() == "prop_ragdoll") then
			return true
		end

		if (IsValid(target.ixPlayer)) then
			target = target.ixPlayer
		end

		if (!target:IsPlayer() or !target:GetCharacter()) then
			return false
		end

		return CanTreat(target, item)
	end,
	OnRun = function(item)
		local target = item.player:GetEyeTraceNoCursor().Entity

		if (!IsValid(target)) then
			return false
		end

		if (IsValid(target.ixPlayer)) then
			target = target.ixPlayer
		end

		local targetCharacter = target:GetCharacter()
		local playerCharacter = item.player:GetCharacter()

		if (!targetCharacter) then
			return false
		end

		item:ApplyHealing(targetCharacter, playerCharacter)
		item.player:EmitSound(item.useSound, 110)

		if (item:IsSingleItem()) then
			item:SpawnJunk(playerCharacter)
		end

		return true
	end
}
