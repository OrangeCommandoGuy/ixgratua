local PLUGIN = PLUGIN

local function IsLabEvent(target, attacker, inflictor)
	return (IsValid(target) and target.nbLabRunID != nil)
		or (IsValid(attacker) and attacker.nbLabRunID != nil)
		or (IsValid(inflictor) and inflictor.nbLabRunID != nil)
end

function PLUGIN:CharacterVarChanged(character, key, oldVar, value)
	if (key != "money") then
		return
	end

	local delta = (tonumber(value) or 0) - (tonumber(oldVar) or 0)

	if (delta == 0) then
		return
	end

	local started = self:BeginHook()

	self:RecordMoney(ix.balance.state, self:SourceFromStack(debug.getinfo, 3), delta)
	self:EndHook(started)
end

function PLUGIN:OnCharacterTradedVendor(client, entity, uniqueID, bSelling)
	local started = self:BeginHook()
	local state = ix.balance.state
	local vendor = IsValid(entity) and entity.ixVendor
	local price = vendor and vendor:GetPrice(uniqueID, bSelling) or 0

	self:AddCount(state, bSelling and "vendorSells" or "vendorBuys", 1)

	local entry = self:BumpKey(state.vendorItems, uniqueID, ix.balance.MAX_VENDOR_ITEM_KEYS, bSelling and "sells" or "buys", 1)
	entry.n = (entry.n or 0) + 1

	if (!bSelling and price > 0) then
		self:PushSample(state.res.vendorPrices, price)
	end

	self:EndHook(started)
end

function PLUGIN:OnQuestRewardGranted(character, rewards)
	self:AddCount(ix.balance.state, "questRewards", 1)
end

function PLUGIN:OnQuestCompleted(character, questID, def)
	self:AddCount(ix.balance.state, "questsCompleted", 1)

	if (def and def.bCrewQuest) then
		self:PushSample(ix.balance.state.res.partySize, #ix.quest:GetParty(character, questID))
	end
end

function PLUGIN:OnCrewLevelUp(crew, oldLevel, newLevel)
	self:AddCount(ix.balance.state, "crewLevelUps", 1)
end

function PLUGIN:OnCrewXPGained(crew, amount)
	self:AddCount(ix.balance.state, "crewXPGained", tonumber(amount) or 0)
end

function PLUGIN:OnCrewRecipeCrafted(crew, def, characterID)
	self:AddCount(ix.balance.state, "recipesCrafted", 1)
end

function PLUGIN:OnCrewDepotDecay(depot, lost)
	self:AddCount(ix.balance.state, "depotDecayLost", tonumber(lost) or 0)
end

function PLUGIN:OnMinigameReward(client, id, result, context)
	self:AddCount(ix.balance.state, "minigameWins", 1)
end

function PLUGIN:OnMedicalHealed(client, delta)
	self:AddCount(ix.balance.state, "healingHP", math.max(0, tonumber(delta) or 0))
end

function PLUGIN:CalculatePlayerDamage(victim, dmginfo, hitgroup)
	if (IsLabEvent(victim, dmginfo:GetAttacker(), dmginfo:GetInflictor())) then return end

	local started = self:BeginHook()
	local state = ix.balance.state
	local attacker = dmginfo:GetAttacker()
	local bBot = IsValid(attacker) and attacker.isGratuaNextbot == true
	local scale = ix.balance.Mult("combatPlayerDamageTaken")

	if (bBot) then
		scale = scale * ix.balance.Mult("combatBotDamage")
	end

	if (scale != 1) then
		dmginfo:ScaleDamage(scale)
	end

	local amount = dmginfo:GetDamage()

	self:AddCount(state, "dmgInPlayers", amount)
	self:AddCount(state, "hitsOnPlayers", 1)

	if (hitgroup == HITGROUP_HEAD) then
		self:AddCount(state, "headHitsPlayers", 1)
	end

	self:PushSample(state.res.hitDamagePlayers, amount)
	self:Pending("preHP")[victim] = victim:Health()
	self:StampFirstHit(victim, dmginfo, attacker)

	local by = "other"
	local byKey

	if (bBot) then
		by = "bot"
		byKey = self:BotKey(attacker)
		self:BumpKey(state.bots, byKey, ix.balance.MAX_BOT_KEYS, "dmgDealt", amount)
	elseif (IsValid(attacker) and attacker:IsPlayer()) then
		by = "player"
	end

	self:Pending("downedBy")[victim] = by
	self:Pending("downedByKey")[victim] = byKey
	self:EndHook(started)
end

function PLUGIN:PlayerHurt(victim, attacker, health, damage)
	if (IsLabEvent(victim, attacker)) then return end

	self:AddCount(ix.balance.state, "fleshPlayers", math.max(0, tonumber(damage) or 0))
end

function PLUGIN:HandlePlayerDeath(victim, damage)
	if (IsLabEvent(victim, damage:GetAttacker(), damage:GetInflictor())) then return end

	local preHP = self:Pending("preHP")[victim] or 0

	if (preHP > 1) then
		self:AddCount(ix.balance.state, "lethalHits", 1)
		self:AddCount(ix.balance.state, "fleshPlayers", math.max(0, math.min(damage:GetDamage(), preHP - 1)))
	end
end

function PLUGIN:OnPlayerDowned(client)
	self:CreditVictimFall(client, "playerDowns", "botCausedDowns")
	self:Pending("downed")[client] = true
end

function PLUGIN:OnPlayerRevived(client, byClient)
	self:AddCount(ix.balance.state, "playerRevives", 1)
	self:Forget(client)
end

function PLUGIN:OnPlayerBleedout(client)
	self:AddCount(ix.balance.state, "playerBleedouts", 1)
end

function PLUGIN:PlayerDeath(victim, inflictor, attacker)
	if (IsLabEvent(victim, attacker, inflictor)) then return end

	local state = ix.balance.state
	local bWasDowned = self:Pending("downed")[victim] == true

	if (bWasDowned) then
		self:AddCount(state, "playerDeaths", 1)
		self:AddCount(state, "downDeaths", 1)

		if (self:Pending("downedBy")[victim] == "bot") then
			self:AddCount(state, "botCausedDeaths", 1)
		end
	else
		self:CreditVictimFall(victim, "playerDeaths", "botCausedDeaths")
	end

	self:Forget(victim)
end

function PLUGIN:PlayerSpawn(client)
	self:Forget(client)
end

function PLUGIN:EntityTakeDamage(target, dmginfo)
	if (IsLabEvent(target, dmginfo:GetAttacker(), dmginfo:GetInflictor())) then return end

	if (!target.isGratuaNextbot) then
		return
	end

	local attacker = dmginfo:GetAttacker()

	if (!IsValid(attacker) or !attacker:IsPlayer()) then
		return
	end

	local started = self:BeginHook()
	local state = ix.balance.state
	local scale = ix.balance.Mult("combatDamageToBots")

	if (scale != 1) then
		dmginfo:ScaleDamage(scale)
	end

	local amount = dmginfo:GetDamage()

	self:AddCount(state, "dmgInBots", amount)
	self:AddCount(state, "hitsOnBots", 1)

	local bHead = target.ixHmHitGroup == HITGROUP_HEAD
		and (CurTime() - (target.ixHmHitGroupTime or 0)) <= ix.balance.HITGROUP_FRESH_WINDOW

	if (bHead) then
		self:AddCount(state, "headHitsBots", 1)
	end

	self:PushSample(state.res.hitDamageBots, amount)

	local class = self:WeaponClass(dmginfo)
	local entry = self:BumpKey(state.weapons, class, ix.balance.MAX_WEAPON_KEYS, "dmg", amount)

	entry.n = (entry.n or 0) + 1

	if (bHead) then
		entry.head = (entry.head or 0) + 1
	end

	self:StampFirstHit(target, dmginfo, attacker)
	self:EndHook(started)
end

function PLUGIN:PostEntityTakeDamage(target, dmginfo, bTook)
	if (IsLabEvent(target, dmginfo:GetAttacker(), dmginfo:GetInflictor())) then return end

	if (!bTook or !target.isGratuaNextbot) then
		return
	end

	local attacker = dmginfo:GetAttacker()

	if (!IsValid(attacker) or !attacker:IsPlayer()) then
		return
	end

	self:AddCount(ix.balance.state, "fleshBots", math.max(0, dmginfo:GetDamage()))
end

function PLUGIN:GratuaNextbotArmorHit(entity, absorbed)
	if (IsLabEvent(entity)) then return end

	self:AddCount(ix.balance.state, "botArmourAbsorbed", math.max(0, tonumber(absorbed) or 0))
end

function PLUGIN:GratuaNextbotArmorBroken(entity)
	if (IsLabEvent(entity)) then return end

	self:AddCount(ix.balance.state, "botArmourBreaks", 1)
end

function PLUGIN:GratuaNextbotWeakpointHit(entity)
	if (IsLabEvent(entity)) then return end

	self:AddCount(ix.balance.state, "weakpointHits", 1)
end

function PLUGIN:OnNPCKilled(npc, attacker, inflictor)
	if (IsLabEvent(npc, attacker, inflictor)) then return end

	local state = ix.balance.state
	local bPlayer = IsValid(attacker) and attacker:IsPlayer()

	if (!npc.isGratuaNextbot) then
		if (bPlayer) then
			self:AddCount(state, "npcKills", 1)
		end

		return
	end

	if (bPlayer) then
		self:AddCount(state, "botKills", 1)

		local hit = self:Pending("firstHit")[npc]

		if (hit) then
			local seconds = CurTime() - hit.t
			local entry = self:BumpKey(state.weapons, hit.weapon, ix.balance.MAX_WEAPON_KEYS, "kills", 1)

			entry.ktSum = (entry.ktSum or 0) + seconds
			entry.ktN = (entry.ktN or 0) + 1
			self:PushSample(state.res.killTimeBots, seconds)
		end

		self:BumpKey(state.bots, self:BotKey(npc), ix.balance.MAX_BOT_KEYS, "killed", 1)
	end

	self:Forget(npc)
end

function PLUGIN:MeleeHit(owner, weapon, target, bCrit)
	if (IsLabEvent(target, owner, weapon)) then return end

	self:AddCount(ix.balance.state, "meleeHits", 1)
end

function PLUGIN:PlayerDisconnected(client)
	self:Forget(client)
end

function PLUGIN:EntityRemoved(entity)
	if (entity.isGratuaNextbot) then
		self:Forget(entity)
	end
end

function PLUGIN:DatabaseConnected()
	self:CreateHistoryTable()
end

function PLUGIN:SaveData()
	self:FlushOpenHour()
end

function PLUGIN:InitializedPlugins()
	self:RegisterAdoptedTuners()
	ix.balance.profiling = ix.config.Get("balanceProfile", false) == true
	self:SweepWeapons()
end

function PLUGIN:InitPostEntity()
	self:ResetPending()

	timer.Simple(ix.balance.FIRST_SWEEP_DELAY, function()
		self:RunSweep()
	end)
end
