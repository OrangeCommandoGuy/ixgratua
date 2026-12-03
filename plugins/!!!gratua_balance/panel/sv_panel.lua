local PLUGIN = PLUGIN
local BAL = ix.balance

function PLUGIN:CanViewBalance(client)
	if (!IsValid(client) or !client:IsAdmin()) then
		return false
	end

	return CAMI.PlayerHasAccess(client, BAL.VIEW_PRIVILEGE) == true
end

function PLUGIN:CanManageBalance(client)
	if (!self:CanViewBalance(client)) then
		return false
	end

	return CAMI.PlayerHasAccess(client, BAL.MANAGE_PRIVILEGE) == true
end

function PLUGIN:Cooled(client, key, cooldown)
	local stamp = client[key] or 0

	if (stamp > CurTime()) then
		return false
	end

	client[key] = CurTime() + cooldown

	return true
end

function PLUGIN:PanelRegistry()
	return {
		indicators = self:IndicatorRegistry(),
		tuners = self:TunerRegistry(),
		sources = BAL.SOURCES,
		headline = BAL.HEADLINE_INDICATORS,
		window = BAL.WINDOW,
		ring = BAL.MINUTE_RING
	}
end

function PLUGIN:PanelSnapshot(client, bFull)
	local state = BAL.state
	local results = self:Evaluate(state)
	local rollup = self:Rollup(results)
	local values = self:TunerValues()
	local advice = self:Advise(results, values)
	local tuners = {}

	for id, value in pairs(values) do
		tuners[id] = {value = value}
	end

	for _, item in ipairs(advice) do
		local entry = tuners[item.tuner]

		if (entry and entry.suggested == nil and !item.alternative) then
			entry.suggested = item.suggested
			entry.why = item.indicator
		end
	end

	local snapshot = self:BuildSnapshot(state, results, rollup, advice, tuners, {
		time = os.time(),
		full = bFull,
		since = client.ixBalanceClosed,
		profiling = BAL.profiling,
		missingKeys = self:MissingKeyCount()
	})

	snapshot.canManage = self:CanManageBalance(client)
	snapshot.hours = bFull and self:HourSeries(state, "supplyTotal") or nil
	client.ixBalanceClosed = state.closed

	if (BAL.profiling) then
		state.ops.snapshotBytes = #util.TableToJSON(snapshot)
	end

	snapshot.ops.snapshotBytes = state.ops.snapshotBytes or 0

	return snapshot
end

function PLUGIN:GrantBalance(client)
	if (!self:CanViewBalance(client)) then
		return
	end

	netstream.Start(client, "ixBalanceOpen", {
		registry = self:PanelRegistry(),
		snapshot = self:PanelSnapshot(client, true)
	})
end

function PLUGIN:ApplyTuner(client, id, value)
	if (!self:CanManageBalance(client) or !self:Cooled(client, "ixBalanceApplyAt", BAL.APPLY_COOLDOWN)) then
		return
	end

	local bOk, result = self:ValidateTuner(id, value)

	if (!bOk) then
		netstream.Start(client, "ixBalanceApplied", {tuner = id, ok = false, reason = result})

		return
	end

	local def = self:GetTuner(id)
	local from = self:TunerValue(id)

	ix.config.Set(def.config, result)
	ix.log.Add(client, "balanceTunerSet", id, from, result)
	self:PushEvent(BAL.state, "tuner", {at = os.time(), tuner = id, from = from, to = result, by = client:Name()})
	netstream.Start(client, "ixBalanceApplied", {tuner = id, ok = true, value = result})
end

netstream.Hook("ixBalanceRefresh", function(client)
	if (!PLUGIN:CanViewBalance(client) or !PLUGIN:Cooled(client, "ixBalanceRefreshAt", BAL.REFRESH_COOLDOWN)) then
		return
	end

	netstream.Start(client, "ixBalanceSnapshot", PLUGIN:PanelSnapshot(client, false))
end)

netstream.Hook("ixBalanceApply", function(client, id, value)
	PLUGIN:ApplyTuner(client, tostring(id), value)
end)

netstream.Hook("ixBalanceReset", function(client, id)
	local def = PLUGIN:GetTuner(tostring(id))

	if (def) then
		PLUGIN:ApplyTuner(client, def.id, def.default)
	end
end)

netstream.Hook("ixBalanceProject", function(client, id, value, hours)
	if (!PLUGIN:CanViewBalance(client) or !PLUGIN:Cooled(client, "ixBalanceProjectAt", BAL.PROJECT_COOLDOWN)) then
		return
	end

	local bOk, candidate = PLUGIN:ValidateTuner(tostring(id), value)

	if (!bOk) then
		return
	end

	local def = PLUGIN:GetTuner(tostring(id))
	local results, derived = PLUGIN:Evaluate(BAL.state)

	netstream.Start(client, "ixBalanceProjection", PLUGIN:ProjectSupply(derived, results, def,
		PLUGIN:TunerValue(def.id), candidate, hours, {
			supply = BAL.state.supply.online or 0,
			meanParty = PLUGIN:MeanParty()
		}))
end)
