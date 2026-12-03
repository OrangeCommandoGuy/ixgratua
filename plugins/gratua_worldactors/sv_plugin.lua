local PLUGIN = PLUGIN

function PLUGIN:RegisterSaveEnts()
	ix.actor.SetupSaveEnts()
end

function PLUGIN:InitPostEntity()
	timer.Create("ixActorRespawn", 1, 0, function()
		ix.actor.RespawnThink()
	end)
end

function PLUGIN:PlayerUse(client, entity)
	if (!ix.actor.IsActor(entity)) then return end

	local cfg = entity.ixConfig
	if (!cfg or #cfg.speeches == 0) then return end

	local bSpeakOnUse = cfg.useMode == "speech" or (cfg.useMode == "none" and cfg.speechMode == "use")
	if (!bSpeakOnUse or entity.ixVendor or entity:GetNetVar("ixDialogue")) then return end
	if (!entity:GetActive() or entity:GetDead()) then return end
	if ((client.ixActorUseNext or 0) > CurTime()) then return end

	client.ixActorUseNext = CurTime() + 1

	ix.actor.Speak(entity)
end
