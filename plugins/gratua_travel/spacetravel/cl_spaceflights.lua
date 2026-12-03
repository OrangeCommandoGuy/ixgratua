ix.spaceFlights = ix.spaceFlights or {}

function ix.spaceFlights.RequestTravel(planetID)
	netstream.Start("ixSpaceFlightsRequestTravel", planetID)
end

function ix.spaceFlights.RequestLocation(locationID)
	netstream.Start("ixSpaceFlightsRequestLocation", locationID)
end

netstream.Hook("ixSpaceFlightsCurrentPlanet", function(planetID)
	ix.spaceFlights.currentPlanetID = planetID or ""

	if (ix.gui.galaxyMapChart and IsValid(ix.gui.galaxyMapChart) and ix.gui.galaxyMapChart.Refresh) then
		ix.gui.galaxyMapChart:Refresh()
	end
end)

netstream.Hook("ixSpaceFlightsFuel", function(amount)
	ix.spaceFlights.fuel = amount or 0
end)

netstream.Hook("ixSpaceFlightsArrived", function(planetID)
	if (ix.gui.galaxyMapChart and IsValid(ix.gui.galaxyMapChart) and ix.gui.galaxyMapChart.Refresh) then
		ix.gui.galaxyMapChart:Refresh()
	end
end)

local function SpacePropVisuals(ent)
	local visuals = {ent}

	if (IsValid(ent.AttachedEntity)) then
		visuals[#visuals + 1] = ent.AttachedEntity
	end

	for _, child in ipairs(ent:GetChildren()) do
		if (IsValid(child)) then
			visuals[#visuals + 1] = child
		end
	end

	return visuals
end

function ix.spaceFlights.ApplyPropVisual(ent)
	local scale = ent:GetModelScale() or 1
	if (scale <= 0) then
		scale = 1
	end

	local skin = ent:GetSkin() or 0
	local rb = ent:GetModelRadius() * scale

	for _, vis in ipairs(SpacePropVisuals(ent)) do
		vis:SetModelScale(scale, 0)
		vis:SetSkin(skin)
		vis:SetRenderBounds(Vector(-rb, -rb, -rb), Vector(rb, rb, rb))
	end
end
