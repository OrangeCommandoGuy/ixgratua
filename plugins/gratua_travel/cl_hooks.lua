local PLUGIN = PLUGIN

function PLUGIN:InitPostEntity()
	netstream.Start("ixSpaceFlightsRequestSync")
end

function PLUGIN:NetworkEntityCreated(ent)
	for _, delay in ipairs({0, 0.1, 0.25, 0.5, 1}) do
		timer.Simple(delay, function()
			if (IsValid(ent) and ent:GetNetVar("ixSpaceProp")) then
				ix.spaceFlights.ApplyPropVisual(ent)
			end
		end)
	end
end
