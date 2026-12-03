local PLUGIN = PLUGIN

local IsValid = IsValid
local RealTime = RealTime
local ix = ix
local timer = timer

function PLUGIN:CanPlayerUseCharacter(client, character)
	if (ix.medical.IsDowned(client)) then
		return false, "@downCannotChangeChar"
	end

	if (IsValid(client.ixRagdoll) and client.ixRagdoll.bleedoutGetup == true) then
		return false, "@cannotChangeCharBleedout"
	end
end

function PLUGIN:CalculatePlayerDamage(victim, damage)
	if (victim.bleedoutDamageGrace and victim.bleedoutDamageGrace > RealTime()) then
		damage:SetDamage(0)

		return true
	end

	local character = victim:GetCharacter()

	if (!character) then
		return
	end

	if (ix.config.Get("bleedoutGodmode", false) and character:GetBleedout() != ix.medical.NO_BLEEDOUT
		and IsValid(victim.ixRagdoll) and victim.ixRagdoll.bleedoutGetup) then
		damage:SetDamage(0)

		return true
	end
end

function PLUGIN:PlayerHurt(client, attacker, healthRemaining, damageTaken)
	if (damageTaken <= 0) then
		return
	end

	local character = client:GetCharacter()

	if (!character) then
		return
	end

	ix.medical.SendShock(client, attacker, damageTaken)

	local bandage = character:GetHealing("bandage")

	if (bandage <= 0 and character:GetHealing("painkillers") <= 0) then
		return
	end

	local headroom = client:GetMaxHealth() - client:Health() - damageTaken

	character:SetHealing("bandage_damage", math.max(damageTaken, bandage - headroom))
end

function PLUGIN:HandlePlayerDeath(client, damage)
	if (!IsValid(client) or !client:IsPlayer()) then
		return
	end

	local character = client:GetCharacter()

	if (!character) then
		return
	end

	hook.Run("PrePlayerBleedout", client)

	local function LetDie()
		if (IsValid(client.ixRagdoll)) then
			client.ixRagdoll.ixNoReset = true
		end
	end

	if (character:GetBleedout() > 0) then
		LetDie()
		ix.log.Add(client, "medicalBleedoutKilled")

		return
	end

	local cfg = ix.medical.GetDownConfig()

	if (damage and ix.medical.IsLethalBlow(damage:GetDamage(), client:GetMaxHealth(), cfg)) then
		LetDie()

		return
	end

	if (ix.medical.IsDowned(client)) then
		if (ix.medical.EnterBleedout(client)) then
			return false
		end

		return
	end

	if (cfg.enabled and ix.medical.EnterDown(client)) then
		return false
	end

	if (ix.medical.EnterBleedout(client)) then
		return false
	end
end

function PLUGIN:PrePlayerLoadedCharacter(client)
	client.ixLoadingChar = true
end

function PLUGIN:PlayerSpawn(client)
	ix.medical.ReleaseReviver(client)
	ix.medical.downed[client] = nil
	client.ixDownWeapon = nil
	client:SetNetVar("ixDownAnim", nil)
	client:SetLocalVar("ixRevivedProgress", nil)
	client:SetLocalVar("ixSelfReviveProgress", nil)
	client:SetLocalVar("ixReviveProgress", nil)

	if (client.ixLoadingChar == true) then
		client.ixLoadingChar = nil

		return
	end

	local character = client:GetCharacter()

	if (character) then
		character:SetBleedout(ix.medical.NO_BLEEDOUT)
		character:SetDowned(ix.medical.DOWN_NONE)

		netstream.Start(client, "ixMedicalBleedout", 0)
		netstream.Start(client, "ixMedicalDown", 0)
	end
end

function PLUGIN:PlayerLoadedCharacter(client, character, lastChar)
	local uniqueID = "ixMedicalHealing"..client:SteamID64()
	local ticks = ix.medical.TIMER_DELAY

	timer.Create(uniqueID, ticks, 0, function()
		if (!IsValid(client)) then
			return timer.Remove(uniqueID)
		end

		PLUGIN:MedicalPlayerTick(client, ticks)
	end)

	if (character:GetHealing() and table.IsEmpty(character:GetHealing())) then
		character:SetHealing("table", nil)
	end
end

function PLUGIN:PlayerDeath(client, attacker, damageinfo)
	local character = client:GetCharacter()

	if (!character) then
		return
	end

	ix.medical.ReleaseReviver(client)
	ix.medical.downed[client] = nil

	character:SetHealing("table", nil)
	character:SetBleedout(ix.medical.NO_BLEEDOUT)
	character:SetDowned(ix.medical.DOWN_NONE)

	client:SetNetVar("ixDownAnim", nil)
	client:SetNetVar("canShoot", nil)
	client.ixDownWeapon = nil

	netstream.Start(client, "ixMedicalBleedout", 0)
	netstream.Start(client, "ixMedicalDown", 0)
	netstream.Start(client, "ixMedicalDeath")
end

function PLUGIN:PlayerDeathThink(client)
	if (client.confirmRespawn) then
		client.confirmRespawn = nil
		client:Spawn()

		return
	end

	return false
end

function PLUGIN:PlayerDisconnected(client)
	ix.medical.ReleaseReviver(client)
	ix.medical.downed[client] = nil
	timer.Remove("ixMedicalHealing"..client:SteamID64())
end

netstream.Hook("ixMedicalRespawn", function(client)
	client.confirmRespawn = true
end)

netstream.Hook("ixMedicalAcceptDeath", function(client)
	if (IsValid(client.ixRagdoll)) then
		client.ixRagdoll.ixNoReset = true
	end

	local character = client:GetCharacter()

	if (!character) then
		return
	end

	character:SetBleedout(ix.medical.NO_BLEEDOUT)
	character:SetDowned(ix.medical.DOWN_NONE)
	client:SetNetVar("deathTime", nil)
	client:Kill()
end)
