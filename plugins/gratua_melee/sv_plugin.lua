local PLUGIN = PLUGIN

function PLUGIN:PlayerButtonDown(client, btn)
	if (btn != PLUGIN.meleeKey) then return end
	if (ix.melee and ix.melee.IsArmed and ix.melee.IsArmed(client)) then return end

	client:DoMelee()
end
