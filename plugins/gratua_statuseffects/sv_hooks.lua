local PLUGIN = PLUGIN

local HITGROUP_FRESH_WINDOW = 0.15

local function ClearStatusEffects(client)
	if (!IsValid(client)) then
		return
	end

	if (ix.statusEffect:CleanupAll(client) < 1) then
		return
	end

	netstream.Start(nil, "ixStatusEffectClear", client)
end

function PLUGIN:OnPlayerDowned(client)
	ClearStatusEffects(client)
end

function PLUGIN:OnPlayerBleedout(client)
	ClearStatusEffects(client)
end

function PLUGIN:GetHookCallPriority(hook)
	if (hook == "EntityTakeDamage") then
		return 0
	end
end

function PLUGIN:EntityTakeDamage(victim, damage)
	if (!IsValid(victim)) then return end

	local weapon = damage:GetWeapon()
	if (weapon and weapon.StatusEffects and damage:GetDamage() < victim:Health()) then
		for _, status in ipairs(weapon.StatusEffects) do
			local gamblecore = math.random(1, 100)

			if (istable(status) and status.id and status.chance and gamblecore <= status.chance) then
				victim:ApplyStatusEffect(status.id, damage:GetAttacker())
				break
			end
		end
	end

	local bIsRagdoll = false
	if (victim:GetClass() == "prop_ragdoll" and IsValid(victim.ixPlayer)) then
		if (IsValid(victim.ixHeldOwner)) then
			damage:SetDamage(0)
			return true
		end

		if (damage:IsDamageType(DMG_CRUSH)) then
			if ((victim.ixFallGrace or 0) < CurTime()) then
				if (damage:GetDamage() <= 10) then
					damage:SetDamage(0)
				end

				victim.ixFallGrace = CurTime() + 0.5
			else
				return
			end
		end

		bIsRagdoll = victim
		victim = victim.ixPlayer
	end

	local hitgroup = HITGROUP_GENERIC
	if (bIsRagdoll) then
		hitgroup = self:CalculateRagdollHitGroup(bIsRagdoll, damage:GetDamagePosition())
	elseif (victim.ixHmHitGroup and (CurTime() - (victim.ixHmHitGroupTime or 0)) <= HITGROUP_FRESH_WINDOW) then
		hitgroup = victim.ixHmHitGroup
	elseif (victim.LastHitGroup) then
		hitgroup = victim:LastHitGroup()
	end

	if (!victim:IsPlayer()) then
		if (victim:IsNPC()) then
			return
		end

		return
	end

	if (!victim:Alive()) then return end

	local attacker = IsValid(damage:GetAttacker()) and damage:GetAttacker()
	local attackerIsPlayer = attacker and attacker:IsPlayer()
	local attackerWeapon = attackerIsPlayer and IsValid(attacker:GetActiveWeapon()) and attacker:GetActiveWeapon()

	if (Schema.EntityTakeDamage and Schema:EntityTakeDamage(victim, damage)) then
		return true
	end

	if (hook.ixCall("EntityTakeDamage", Schema.GM, victim, damage)) then
		return true
	end

	if (bIsRagdoll and attacker and !attackerIsPlayer
		and (attacker:GetClass() == "prop_ragdoll" or attacker:IsDoor() or damage:GetDamage() < 5)) then
		damage:SetDamage(0)
		return true
	end

	if (hook.Run("CalculatePlayerDamage", victim, damage, hitgroup)) then
		return true
	end

	local dmg = damage:GetDamage()
	victim:SetHealth(math.max(victim:Health() - dmg, 1))

	if (victim:Health() == 1) then
		if (hook.Run("HandlePlayerDeath", victim, damage) != false) then
			self:HandlePlayerDeathFallback(victim, damage)
		end
	else
		hook.Run("PlayerHurt",
			victim,
			attacker or victim,
			victim:Health(),
			damage:GetDamage()
		)
	end

	damage:SetDamage(0)

	return true
end

function PLUGIN:PlayerSpawn(client)
	client:SetLocalVar("ragdoll", nil)
end

function PLUGIN:ShouldRemoveRagdollOnDeath(client)
	return false
end

function PLUGIN:ShouldSpawnClientRagdoll(client)
	if (ix.config.Get("corpseMax", 8) > 0) then
		return false
	end
end

function PLUGIN:PlayerInitialSpawn(client)
	self:CleanupCorpses()
end

function PLUGIN:DoPlayerDeath(client)
	local maxCorpses = ix.config.Get("corpseMax", 8)
	if (maxCorpses > 0) then
		local entity = IsValid(client.ixRagdoll) and client.ixRagdoll or client:CreateServerRagdoll()
		local decayTime = ix.config.Get("corpseDecayTime", 60)
		local uniqueID = "ixCorpseDecay"..entity:EntIndex()

		entity:RemoveCallOnRemove("fixer")
		entity:CallOnRemove("ixPersistentCorpse", function(ragdoll)
			if (ragdoll.ixInventory) then
				ix.storage.Close(ragdoll.ixInventory)
			end

			if (IsValid(client) and !client:Alive()
				and client:GetLocalVar("ragdoll") == ragdoll:EntIndex()) then
				client:SetLocalVar("ragdoll", nil)
			end

			local index
			for k, v in ipairs(PLUGIN.corpses) do
				if (v == ragdoll) then
					index = k
					break
				end
			end

			if (index) then
				table.remove(PLUGIN.corpses, index)
			end

			if (timer.Exists(uniqueID)) then
				timer.Remove(uniqueID)
			end
		end)

		if (decayTime > 0) then
			timer.Create(uniqueID, decayTime, 1, function()
				if (IsValid(entity)) then
					entity:Remove()
				else
					timer.Remove(uniqueID)
				end
			end)
		end

		client.ixRagdoll = nil
		entity.ixPlayer = nil
		client:SetLocalVar("ragdoll", entity:EntIndex())
		self.corpses[#self.corpses + 1] = entity

		if (#self.corpses >= maxCorpses) then
			self:CleanupCorpses(maxCorpses)
		end

		hook.Run("OnPlayerCorpseCreated", client, entity)
	end
end
