ix.minigame = ix.minigame or {}
ix.minigame.list = ix.minigame.list or {}

ix.minigame.score = ix.minigame.score or {}

function ix.minigame.score.Clamp01(v)
	return math.Clamp(tonumber(v) or 0, 0, 1)
end

function ix.minigame.score.RewardScale(quality, floor)
	floor = math.Clamp(tonumber(floor) or 0, 0, 1)

	return floor + (1 - floor) * ix.minigame.score.Clamp01(quality)
end

function ix.minigame.score.Haul(quality, richness, mult, floor)
	richness = tonumber(richness) or 0
	mult = tonumber(mult) or 1

	return math.max(0, math.floor(
		richness * mult * ix.minigame.score.RewardScale(quality, floor == nil and 0.35 or floor) + 0.5
	))
end

function ix.minigame.score.Accuracy(coverage, avgDev, tol, weight)
	weight = tonumber(weight) or 0.55
	local drift = ix.minigame.score.Clamp01((tonumber(avgDev) or 0) / (tol != 0 and tol or 1))

	return ix.minigame.score.Clamp01((tonumber(coverage) or 0) * (1 - drift * weight))
end

function ix.minigame:Register(id, data)
	if (isnumber(data)) then
		data = {timeRestriction = data}
	end

	data = data or {}
	data.id = id

	local mg = setmetatable(data, ix.meta.minigame)
	ix.minigame.list[id] = mg

	return mg
end

function ix.minigame:Get(id)
	return ix.minigame.list[id]
end

function ix.minigame:Validate(mg)
	if (!istable(mg)) then return false, "not a table" end
	if (!isstring(mg.id) or mg.id == "") then return false, "missing id" end
	if (!isnumber(mg.timeRestriction) or mg.timeRestriction <= 0) then return false, "timeRestriction must be > 0" end
	if (!isstring(mg.accent)) then return false, "accent must be a string" end

	local w, h = mg:GetDeviceSize()
	if (!isnumber(w) or !isnumber(h) or w <= 0 or h <= 0) then return false, "device size must be > 0" end

	return true
end

function ix.minigame:ToolAllows(allowed, id)
	if (!allowed) then
		return true
	end

	if (!istable(allowed)) then
		return allowed == id
	end

	for i = 1, #allowed do
		if (allowed[i] == id) then
			return true
		end
	end

	return false
end

function ix.minigame:TimerID(client, id)
	return "ixMgame"..tostring(id)..tostring(client:SteamID64())
end

function ix.minigame:SanitizeResult(result)
	if (!istable(result)) then
		return nil
	end

	return {quality = ix.minigame.score.Clamp01(result.quality == nil and 1 or result.quality)}
end

if (CLIENT) then
	function ix.minigame:Open(id, context)
		if (!ix.minigame:Get(id)) then
			return
		end

		local device = vgui.Create("ixGCMGDevice")
		if (!IsValid(device)) then
			return
		end

		device:PresentFullscreen()
		device:LoadGame(id, context)

		return device
	end

	function ix.minigame.ReportStep(step, total)
		netstream.Start("ixGCMG_Step", tonumber(step) or 0, tonumber(total) or 0)
	end

	return
end

ix.minigame.sessions = ix.minigame.sessions or {}

function ix.minigame:Start(client, id, successC, failC, context)
	local mg = ix.minigame:Get(id)
	if (!mg) then
		return false
	end

	if (client:HasMiniGame()) then
		return false
	end

	ix.minigame.sessions[client:SteamID64()] = {
		id = id,
		mg = mg,
		startedAt = CurTime(),
		success = successC,
		fail = failC,
		context = context
	}
	client:SetNetVar("ixMinigame", id)

	timer.Create(ix.minigame:TimerID(client, id), mg:ResolveTimeRestriction(context), 1, function()
		if (IsValid(client)) then
			ix.minigame:Resolve(client, false)
		end
	end)

	hook.Run("OnMinigameStarted", client, id, context)

	return true
end

function ix.minigame:Resolve(client, won, result)
	local sid = client:SteamID64()
	local s = ix.minigame.sessions[sid]
	if (!s) then
		return
	end

	if (won and (CurTime() - s.startedAt) < s.mg:GetMinDuration()) then
		won = false
	end

	ix.minigame.sessions[sid] = nil
	client:SetNetVar("ixMinigame", nil)

	local timerID = ix.minigame:TimerID(client, s.id)
	if (timer.Exists(timerID)) then
		timer.Remove(timerID)
	end

	if (won) then
		if (s.success) then
			s.success(client, result)
		end

		hook.Run("OnMinigameReward", client, s.id, result, s.context)
		hook.Run("OnMinigameWon", client, s.id, result, s.context)
	else
		netstream.Start(client, "ixGC_MG_Fail")
		if (s.fail) then
			s.fail()
		end

		hook.Run("OnMinigameFailed", client, s.id, s.context)
	end
end

netstream.Hook("ixGCMG_Step", function(client, step, total)
	local s = ix.minigame.sessions[client:SteamID64()]
	if (!s) then return end

	hook.Run("OnMinigameStep", client, s.id, tonumber(step) or 0, tonumber(total) or 0, s.context)
end)
