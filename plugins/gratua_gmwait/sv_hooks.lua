local PLUGIN = PLUGIN

local SYNC_COOLDOWN = 2

function PLUGIN:LoadData()
	ix.gmwait.Restore()
end

function PLUGIN:SaveData()
	ix.gmwait.Save()
end

function PLUGIN:PlayerLoadedCharacter(client, character, lastCharacter)
	ix.gmwait.Sync(client)
end

netstream.Hook("ixGMWaitRequest", function(client)
	if (!IsValid(client)) then return end

	if (client.ixNextGMWaitSync and client.ixNextGMWaitSync > CurTime()) then return end

	client.ixNextGMWaitSync = CurTime() + SYNC_COOLDOWN

	ix.gmwait.Sync(client, true)
end)

netstream.Hook("ixGMWaitHide", function(client, bHidden)
	if (!client:IsAdmin()) then return end

	ix.gmwait.SetPlayerHidden(client, tobool(bHidden))
end)
