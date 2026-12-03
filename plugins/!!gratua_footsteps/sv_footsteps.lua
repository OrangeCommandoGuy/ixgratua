local PLUGIN = PLUGIN

local RELAY_RANGE_SQR = 1400 * 1400
local POSITION_TOLERANCE_SQR = 96 * 96
local RATE_TOLERANCE = 0.9
local SWEEP_INTERVAL = 1

function ix.footstep.Refresh(client)
	if (!IsValid(client)) then
		return
	end

	local resolved = ix.footstep.Resolve(client)

	if (client:GetNetVar(ix.footstep.NETVAR) != resolved) then
		client:SetNetVar(ix.footstep.NETVAR, resolved)
	end
end

local function GetListeners(client, position)
	local receivers = {}

	for _, target in ipairs(player.GetAll()) do
		if (target != client and target:GetPos():DistToSqr(position) <= RELAY_RANGE_SQR) then
			receivers[#receivers + 1] = target
		end
	end

	return receivers
end

netstream.Hook("ixFootstep", function(client, side, surface, position)
	if (!IsValid(client) or !client:Alive() or client:InVehicle()) then
		return
	end

	if (side != ix.footstep.LEFT and side != ix.footstep.RIGHT) then
		return
	end

	if (!isnumber(surface) or !isvector(position)) then
		return
	end

	if (position:DistToSqr(client:GetPos()) > POSITION_TOLERANCE_SQR) then
		return
	end

	if (CurTime() < (client.ixNextFootstep or 0)) then
		return
	end

	client.ixNextFootstep = CurTime() + ix.footstep.GetTuning(client).minInterval * RATE_TOLERANCE

	local receivers = GetListeners(client, position)

	if (#receivers > 0) then
		netstream.Start(receivers, "ixFootstep", client, side, math.floor(surface), position)
	end

	hook.Run("PlayerFootstepEmitted", client, position, side, client:GetNetVar(ix.footstep.NETVAR))
end)

function PLUGIN:PlayerLoadedCharacter(client)
	ix.footstep.Refresh(client)
end

function PLUGIN:PlayerSpawn(client)
	client.ixNextFootstep = 0
	ix.footstep.Refresh(client)
end

function PLUGIN:PlayerModelChanged(client)
	ix.footstep.Refresh(client)
end

timer.Create("ixFootstepSweep", SWEEP_INTERVAL, 0, function()
	for _, client in ipairs(player.GetAll()) do
		if (client:GetCharacter()) then
			ix.footstep.Refresh(client)
		end
	end
end)
