local PLUGIN = PLUGIN

local IsValid = IsValid
local ix = ix
local math = math

ix.log.AddType("medicalBleedoutKO", function(client)
	return string.format("%s was knocked unconscious and is bleeding out.", client:GetName())
end, FLAG_DANGER)

ix.log.AddType("medicalBleedoutKilled", function(client)
	return string.format("%s was killed while bleeding out.", client:GetName())
end, FLAG_DANGER)

ix.log.AddType("medicalBleedoutStop", function(client)
	return string.format("%s is no longer unconscious from critical wounds.", client:GetName())
end)

ix.log.AddType("medicalBleedout", function(client)
	return string.format("%s bled out.", client:GetName())
end, FLAG_DANGER)

ix.log.AddType("medicalFullyHealed", function(client)
	return string.format("%s is fully healed.", client:GetName())
end)

ix.log.AddType("medicalPainkillersNoHP", function(client)
	return string.format("%s ran out of health.", client:GetName())
end, FLAG_DANGER)

ix.log.AddType("medicalPainkillersTooMany", function(client)
	return string.format("%s took too many painkillers.", client:GetName())
end, FLAG_DANGER)

ix.log.AddType("medicalBleedoutStoppedBy", function(client, givenBy)
	return string.format("%s's bleeding was stopped by %s.", client:GetName(), givenBy:GetName())
end)

ix.log.AddType("medicalBandagedBy", function(client, givenBy, amount)
	return string.format("%s was bandaged by %s for %d HP.", client:GetName(), givenBy:GetName(), amount)
end)

ix.log.AddType("medicalDisinfectedBy", function(client, givenBy, amount)
	if (amount) then
		return string.format("%s was disinfected by %s for %d seconds.", client:GetName(), givenBy:GetName(), amount)
	end

	return string.format("%s tried to disinfect %s but the wound was already clean.",
		givenBy:GetName(), client:GetName())
end)

function ix.medical.SyncHealing(character)
	local client = character:GetPlayer()

	if (!IsValid(client)) then
		return
	end

	netstream.Start(client, "ixMedicalHealing", character:GetID(), character.vars.healing or false)
end

function PLUGIN:MedicalPlayerTick(client, ticks)
	local character = client:GetCharacter()

	if (!character or !client:Alive()) then
		return
	end

	local health = client:Health()
	local maxHealth = client:GetMaxHealth()
	local cfg = ix.medical.GetConfig()

	if (health < maxHealth or character:GetHealing("fakeHealth") > 0) then
		local passive = ix.medical.GetPassiveHealing(ticks, maxHealth,
			character:GetHealing("disinfectant") > 0, cfg)

		if (passive > 0) then
			character:SetHealing("passive", passive)
		end
	end

	if (IsValid(client.ixRagdoll) and client.ixRagdoll.bleedoutGetup
		and health >= ix.medical.GetWakeupHealth(maxHealth)) then
		ix.log.Add(client, "medicalBleedoutStop")
		ix.medical.Revive(client)
	end

	local bleedout = character:GetBleedout()

	if (bleedout > 0) then
		bleedout = bleedout - ticks

		if (bleedout <= 0) then
			if (IsValid(client.ixRagdoll)) then
				client.ixRagdoll.ixNoReset = true
			end

			character:SetBleedout(ix.medical.NO_BLEEDOUT)
			client:SetNetVar("deathTime", nil)
			client:Kill()
			ix.log.Add(client, "medicalBleedout")

			return
		end

		self:BleedoutPainSound(client)
		character:SetBleedout(bleedout)
	end

	local healing = character:GetHealing()

	if (!ix.medical.IsHealingActive(healing)) then
		return
	end

	local delta, events = ix.medical.AdvanceHealing(healing, {
		ticks = ticks,
		health = health,
		maxHealth = maxHealth,
		cfg = cfg
	})

	for _, event in ipairs(events) do
		if (event == "fullyHealed") then
			character:SetHealing("table", nil)
			ix.log.Add(client, "medicalFullyHealed")

			return
		elseif (event == "noHealth") then
			character:SetHealing("table", nil)
			client:Kill()
			ix.log.Add(client, "medicalPainkillersNoHP")

			return
		elseif (event == "overdose") then
			character:SetHealing("table", nil)
			client:Kill()
			ix.log.Add(client, "medicalPainkillersTooMany")

			return
		end
	end

	if (delta != 0) then
		local healed = math.Clamp(health + delta, 1, maxHealth)

		client:SetHealth(healed)

		if (healed > health) then
			hook.Run("OnMedicalHealed", client, healed - health)
		end
	end

	character:SetHealing("table", healing)
end

local function GetHealScale(givenBy, healType)
	return (hook.Run("GetMedicalHealScale", givenBy, healType) or 1) * ix.balance.Mult("combatHealing")
end

function PLUGIN.OnSetHealing(character, healType, value, givenBy)
	if (!healType) then
		ErrorNoHalt("Attempted to set healing but no type was provided!\n")
		return
	end

	if (healType == "table") then
		character.vars.healing = value
		ix.medical.SyncHealing(character)

		return
	end

	if (!value or value <= 0) then
		ErrorNoHalt("Attempted to give '"..healType.."' healing with invalid value ("..tostring(value)..")!\n")
		return
	end

	local healing = character:GetHealing()

	if (!healing or !healing.bandage) then
		healing = ix.medical.NewHealingData()
	end

	if (healType == "bandage") then
		value = value * GetHealScale(givenBy, healType)
		healing.bandage = healing.bandage + value

		if (character:GetBleedout() > 0) then
			ix.medical.StopBleedout(character:GetPlayer())

			if (givenBy) then
				ix.log.Add(character:GetPlayer(), "medicalBleedoutStoppedBy", givenBy)
			end
		end

		if (givenBy) then
			ix.log.Add(character:GetPlayer(), "medicalBandagedBy", givenBy, value)
		end
	elseif (healType == "bandage_damage") then
		healing.bandage = math.max(healing.bandage - value, 0)
		healing.painkillers = 0
	elseif (healType == "disinfectant") then
		local cfg = ix.medical.GetConfig()

		value = value * GetHealScale(givenBy, healType) * 60 / (cfg.regenRate * cfg.boostFactor)

		local bWasClean = healing.disinfectant >= value
		healing.disinfectant = math.max(healing.disinfectant, value)

		if (givenBy) then
			ix.log.Add(character:GetPlayer(), "medicalDisinfectedBy", givenBy, !bWasClean and value)
		end
	elseif (healType == "painkillers") then
		healing.painkillers = healing.painkillers + value
		healing.painkillersDuration = ix.config.Get("HealingPainkillerDuration", 15) * 60
	elseif (healType == "passive") then
		healing.healingAmount = math.Round(healing.healingAmount + value, ix.medical.HEALING_PRECISION)
	end

	character.vars.healing = healing

	if (healType != "passive") then
		ix.medical.SyncHealing(character)
	end
end

local painSounds = {
	Sound("vo/npc/male01/pain01.wav"),
	Sound("vo/npc/male01/pain02.wav"),
	Sound("vo/npc/male01/pain03.wav"),
	Sound("vo/npc/male01/pain04.wav"),
	Sound("vo/npc/male01/pain05.wav"),
	Sound("vo/npc/male01/pain06.wav")
}

function PLUGIN:BleedoutPainSound(client)
	if ((client.ixNextPain or 0) >= CurTime() or math.random() >= 0.1) then
		return
	end

	local painSound = hook.Run("GetPlayerPainSound", client) or painSounds[math.random(1, #painSounds)]

	if (client:IsFemale() and !painSound:find("female")) then
		painSound = painSound:gsub("male", "female")
	end

	client:EmitSound(painSound)
	client.ixNextPain = CurTime() + 5
end
