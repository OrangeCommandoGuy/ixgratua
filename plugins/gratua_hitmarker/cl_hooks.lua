local PLUGIN = PLUGIN

local LAYER = {[1] = "armor", [2] = "shield"}

netstream.Hook("ixHmHit", function(dmg, head, pos, layerID, bBroke)
	local layer = LAYER[layerID]

	ix.hitmarker.Hit(dmg, head, pos, layer, bBroke)
end)

netstream.Hook("ixHmKill", function(dmg, head, vic, wpn, pos)
	ix.hitmarker.Kill(dmg, head, vic, wpn, pos)
end)

function PLUGIN:HUDPaint()
	if (ix.hitmarker) then
		ix.hitmarker.Paint()
	end
end
