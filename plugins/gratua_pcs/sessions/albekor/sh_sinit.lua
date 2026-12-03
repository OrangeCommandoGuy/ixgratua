SESSION.name = "Albekor Episode"
SESSION.gmwaitFaction = "albekor"

SESSION.bReusable = false

SESSION.hooks = {
	["sv"] = {
		["PlayerButtonDown"] = function(client, button)
		end
	},
	["cl"] = {
		["HUDPaint"] = function()
			surface.SetDrawColor(0, 0, 0, 128)
			surface.DrawRect(50, 50, 128, 128)
		end
	},
	["sh"] = {
		["OnPlayerHitGround"] = function(client, inWater, onFloater, speed)
		end
	}
}

function SESSION:OnStart(characters)

end

function SESSION:OnEnd(characters)

end
