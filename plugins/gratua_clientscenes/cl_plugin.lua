local PLUGIN = PLUGIN
PLUGIN.activeCS = PLUGIN.activeCS or false

function PLUGIN:CSceneStart(id)
	if (PLUGIN.activeCS) then
		PLUGIN.activeCS:Destroy()
		PLUGIN.activeCS = false
	end

	local cscene = ix.clientScene.list[id]
	if (!cscene) then
		return
	end

	cscene:OnActive()

	PLUGIN.activeCS = cscene
end

function PLUGIN:CSceneEnd(id, bCausedByCS)
	if (id and PLUGIN.activeCS and PLUGIN.activeCS:GetID() == id or PLUGIN.activeCS and !id) then
		if (!bCausedByCS) then
			PLUGIN.activeCS:Destroy()
		end

		PLUGIN.activeCS = false
	end
end
