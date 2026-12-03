ix.suppress = ix.suppress or {}

ix.suppress.MAX = 1.6
ix.suppress.DECAY = 1.3
ix.suppress.WHIZ_DIST = 340
ix.suppress.WHIZ_CLOSE = 90
ix.suppress.NEAR_MIN = 0.25
ix.suppress.NEAR_SCALE = 0.55
ix.suppress.SPREAD_MAX = 2.2
ix.suppress.VAR = "ixSuppress"

function ix.suppress.Get(client)
	if (!IsValid(client) or !client.GetNetVar) then return 0 end

	return client:GetNetVar(ix.suppress.VAR, 0) or 0
end

function ix.suppress.Factor(client)
	return math.Clamp(ix.suppress.Get(client), 0, 1)
end

function ix.suppress.SpreadMul(client)
	return 1 + (ix.suppress.SPREAD_MAX - 1) * ix.suppress.Factor(client)
end

if (!SERVER) then return end

ix.suppress.tracked = ix.suppress.tracked or {}

function ix.suppress.Add(client, amount)
	if (!IsValid(client) or !client:IsPlayer() or (amount or 0) <= 0) then return end

	local level = math.min(ix.suppress.MAX, ix.suppress.Get(client) + amount)

	client:SetNetVar(ix.suppress.VAR, level)
	ix.suppress.tracked[client] = true
end

function ix.suppress.ProjectilePass(projectile, from, to, attacker)
	local seen = projectile.ixSuppressSeen

	if (!seen) then
		seen = {}
		projectile.ixSuppressSeen = seen
	end

	for _, client in player.Iterator() do
		if (seen[client] or client == attacker) then continue end
		if (!client:Alive() or client:GetMoveType() == MOVETYPE_NOCLIP) then continue end
		if (IsValid(attacker) and attacker.IsAlliesWith and attacker:IsAlliesWith(client)) then continue end

		local distance = util.DistanceToLine(from, to, client:WorldSpaceCenter())
		if (distance > ix.suppress.WHIZ_DIST) then continue end

		seen[client] = true

		local close = 1 - distance / ix.suppress.WHIZ_DIST

		ix.suppress.Add(client, ix.suppress.NEAR_MIN + close * ix.suppress.NEAR_SCALE)
	end
end

function ix.suppress.Think()
	if (table.IsEmpty(ix.suppress.tracked)) then return end

	local drop = FrameTime() * ix.suppress.DECAY

	for client in pairs(ix.suppress.tracked) do
		if (!IsValid(client)) then
			ix.suppress.tracked[client] = nil
			continue
		end

		local level = ix.suppress.Get(client) - drop

		if (level <= 0) then
			client:SetNetVar(ix.suppress.VAR, nil)
			ix.suppress.tracked[client] = nil
			continue
		end

		client:SetNetVar(ix.suppress.VAR, level)
	end
end
