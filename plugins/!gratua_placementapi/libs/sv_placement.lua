ix.placement = ix.placement or {}

local VISIBILITY_TOLERANCE = 64
local SURFACE_TRACE_PAD = 4

function ix.placement:Begin(client, id, context)
	if (!IsValid(client)) then
		return false, "placementDenied"
	end

	local def = ix.placement.Get(id)
	if (!def) then
		return false, "placementUnknown"
	end

	local bAllowed, reason = def:CanStartFor(client, context)

	if (!bAllowed) then
		return false, reason or "placementDenied"
	end

	client.ixPlacement = {id = id, context = context}

	netstream.Start(client, "ixPlacementBegin", id, context)

	return true
end

function ix.placement:Cancel(client)
	if (!IsValid(client)) then
		return
	end

	client.ixPlacement = nil

	netstream.Start(client, "ixPlacementCancel")
end

function ix.placement:GetSession(client)
	return IsValid(client) and client.ixPlacement or nil
end

function ix.placement:VerifyCommit(client, def, pos, ang, state, context)
	if (!util.IsInWorld(pos)) then
		return false, "placementOutOfWorld"
	end

	local shootPos = client:GetShootPos()
	if (!def:WithinRange(shootPos, pos)) then
		return false, "placementTooFar"
	end

	local traces = {
		util.TraceLine({
			start = shootPos,
			endpos = pos,
			filter = client,
			mask = MASK_SOLID_BRUSHONLY
		}),
		util.TraceLine({
			start = shootPos,
			endpos = pos + (pos - shootPos):GetNormalized() * SURFACE_TRACE_PAD,
			filter = client,
			mask = MASK_SOLID
		})
	}

	for _, trace in ipairs(traces) do
		if (trace.StartSolid or trace.AllSolid or trace.HitSky) then
			return false, "placementNoSurface"
		end

		if (trace.Hit) then
			if (trace.HitPos:DistToSqr(pos) > VISIBILITY_TOLERANCE * VISIBILITY_TOLERANCE) then
				return false, "placementBlocked"
			end

			local bAllowed, reason = def:ValidateSurface(trace)
			if (!bAllowed) then
				return false, reason
			end
		end
	end

	local bAllowed, reason = def:ValidateSurface(client:GetEyeTrace())
	if (!bAllowed) then
		return false, reason
	end

	return def:ValidateGround(pos, ang, state and state.scale, context, client)
end

netstream.Hook("ixPlacementCommit", function(client, pos, ang, state)
	local session = ix.placement:GetSession(client)
	if (!istable(session)) then
		return
	end

	local def = ix.placement.Get(session.id)
	if (!def) then
		client.ixPlacement = nil
		return
	end

	if (!isvector(pos) or !isangle(ang)) then
		return
	end

	local safeState = def:SanitizeState(state)
	local bOk, reason = ix.placement:VerifyCommit(client, def, pos, ang, safeState, session.context)
	if (!bOk) then
		return client:NotifyLocalized(reason)
	end

	local bAllowed, why = def:Validate(client, pos, ang, safeState, session.context)

	if (!bAllowed) then
		return client:NotifyLocalized(why or "placementDenied")
	end

	local entity, bHandled = def:Place(client, pos, ang, safeState, session.context)

	if (!bHandled and !IsValid(entity)) then
		return client:NotifyLocalized("placementFailed")
	end

	if (IsValid(entity)) then
		hook.Run("OnEntityPlaced", client, entity, session.id, session.context)
	end

	if (!def:IsCapable("continuous")) then
		client.ixPlacement = nil
		netstream.Start(client, "ixPlacementCancel")
	end
end)

netstream.Hook("ixPlacementAbort", function(client)
	client.ixPlacement = nil
end)

hook.Add("StartCommand", "ixPlacementLockInput", function(client, cmd)
	if (!IsValid(client) or !client.ixPlacement) then
		return
	end

	ix.placement.LockCommand(cmd)
end)

hook.Add("PlayerSwitchWeapon", "ixPlacementLockWeapon", function(client)
	if (IsValid(client) and client.ixPlacement) then
		return true
	end
end)

hook.Add("PlayerDeath", "ixPlacementClear", function(client)
	if (IsValid(client)) then
		client.ixPlacement = nil
	end
end)

hook.Add("PlayerLoadedCharacter", "ixPlacementClear", function(client)
	if (IsValid(client)) then
		ix.placement:Cancel(client)
	end
end)
