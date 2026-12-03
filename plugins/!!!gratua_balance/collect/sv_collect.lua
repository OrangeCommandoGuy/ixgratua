local PLUGIN = PLUGIN

ix.balance.state = PLUGIN:EnsureState(ix.balance.state)

function PLUGIN:Pending(kind)
	local store = ix.balance.pending[kind]

	if (!store) then
		store = {}
		ix.balance.pending[kind] = store
	end

	return store
end

function PLUGIN:ResetPending()
	ix.balance.pending = {}
end

function PLUGIN:Forget(entity)
	for _, kind in ipairs(ix.balance.PENDING_KINDS) do
		local store = ix.balance.pending[kind]

		if (store) then
			store[entity] = nil
		end
	end
end

function PLUGIN:BeginHook()
	if (ix.balance.profiling) then
		return SysTime()
	end
end

function PLUGIN:EndHook(started)
	local ops = ix.balance.state.ops

	ops.hookCalls = (ops.hookCalls or 0) + 1

	if (started) then
		ops.hookSeconds = (ops.hookSeconds or 0) + (SysTime() - started)
	end
end

function PLUGIN:WeaponClass(dmginfo)
	local weapon = dmginfo:GetWeapon()

	if (IsValid(weapon)) then
		return weapon:GetClass()
	end

	local inflictor = dmginfo:GetInflictor()

	if (IsValid(inflictor)) then
		return inflictor:GetClass()
	end

	return "unknown"
end

function PLUGIN:BotKey(bot)
	local unit = isfunction(bot.GetUnitClass) and bot:GetUnitClass() or ""

	return bot:GetClass()..":"..tostring(unit or "")
end

function PLUGIN:StampFirstHit(victim, dmginfo, attacker)
	local hits = self:Pending("firstHit")
	local entry = hits[victim]
	local now = CurTime()

	if (!entry or (now - (entry.last or entry.t)) > ix.balance.ENGAGEMENT_GAP) then
		entry = {t = now, weapon = self:WeaponClass(dmginfo)}
		hits[victim] = entry
	end

	entry.last = now
	entry.weapon = self:WeaponClass(dmginfo)
	entry.attacker = IsValid(attacker) and attacker or nil

	return entry
end

function PLUGIN:CreditVictimFall(victim, field, byField)
	local state = ix.balance.state
	local by = self:Pending("downedBy")[victim]
	local byKey = self:Pending("downedByKey")[victim]

	self:AddCount(state, field, 1)

	if (by == "bot") then
		self:AddCount(state, byField, 1)

		if (byKey) then
			self:BumpKey(state.bots, byKey, ix.balance.MAX_BOT_KEYS, (field == "playerDowns") and "downs" or "deaths", 1)
		end
	end

	local hit = self:Pending("firstHit")[victim]

	if (hit) then
		self:PushSample(state.res.killTimePlayers, CurTime() - hit.t)
		self:Pending("firstHit")[victim] = nil
	end
end
