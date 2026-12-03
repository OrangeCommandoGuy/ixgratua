local PLUGIN = PLUGIN

local SYNC_COOLDOWN = 2

local function SendSnapshot(client, bForce)
	local payload = ix.vfx.GetSnapshot()

	if (#payload == 0 and !bForce) then
		return false
	end

	netstream.Start(client, "ixVFXSync", payload)

	return true
end

function PLUGIN:PlayerLoadedCharacter(client, character, lastCharacter)
	SendSnapshot(client)
end

function PLUGIN:EntityRemoved(ent)
	if (!ent or !ent.ixVFX) then
		return
	end

	local index = ent:EntIndex()

	ix.vfx.ClearEntity(ent)

	netstream.Start(nil, "ixVFXClear", index)
end

netstream.Hook("ixVFXRequestSync", function(client)
	if (!IsValid(client)) then
		return
	end

	if (client.ixNextVFXSync and client.ixNextVFXSync > CurTime()) then
		return
	end

	client.ixNextVFXSync = CurTime() + SYNC_COOLDOWN

	SendSnapshot(client, true)
end)
