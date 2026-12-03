local PLANET = ix.meta.planet or {}
PLANET.uniqueID = ""
PLANET.displayName = ""
PLANET.subtitle = ""
PLANET.mapPos = {x = 0, y = 0}
PLANET.mapState = "normal"
PLANET.renderImage = ""
PLANET.travelTimeOverride = nil
PLANET.locations = {}
PLANET.links = {}
PLANET.stats = {}
PLANET.__index = PLANET

function PLANET:__tostring()
	return "planet["..self.uniqueID.."]"
end

function PLANET:__eq(other)
	return self:GetID() == other:GetID()
end

function PLANET:GetID()
	return self.uniqueID
end

function PLANET:GetName()
	return L(self.displayName)
end

function PLANET:SetName(name)
	self.displayName = name
end

function PLANET:SetSubtitle(text)
	self.subtitle = text
end

function PLANET:GetSubtitle()
	return self.subtitle
end

function PLANET:SetMapPos(x, y)
	self.mapPos = {x = x, y = y}
end

function PLANET:GetMapPos()
	return self.mapPos
end

function PLANET:SetMapState(state)
	self.mapState = state
end

function PLANET:GetMapState()
	if (self:IsCurrent()) then
		return "here"
	end

	return self.mapState
end

function PLANET:IsCurrent()
	return ix.spaceFlights.GetCurrentPlanetID() == self.uniqueID
end

function PLANET:SetRenderImage(path)
	self.renderImage = path
end

function PLANET:GetRenderImage()
	return self.renderImage
end

function PLANET:SetTravelTime(seconds)
	self.travelTimeOverride = seconds
end

function PLANET:GetTravelTimeOverride()
	return self.travelTimeOverride
end

function PLANET:AddLink(toPlanetID, dashed)
	self.links[#self.links + 1] = {to = toPlanetID, dashed = dashed or false}
end

function PLANET:GetLinks()
	return self.links
end

function PLANET:AddStat(key, value, accent)
	self.stats[#self.stats + 1] = {key = key, value = value, accent = accent or "cyan"}
end

function PLANET:SetStats(stats)
	self.stats = {}

	for _, stat in ipairs(stats or {}) do
		self:AddStat(stat.key or stat[1], stat.value or stat[2], stat.accent or stat[3])
	end
end

function PLANET:GetStats()
	return self.stats
end

function PLANET:GetStat(key)
	for _, stat in ipairs(self.stats) do
		if (stat.key == key) then
			return stat.value, stat.accent
		end
	end
end

function PLANET:AddLocation(locationID)
	for _, id in ipairs(self.locations) do
		if (id == locationID) then return end
	end

	self.locations[#self.locations + 1] = locationID
end

function PLANET:GetLocations()
	local out = {}

	for _, id in ipairs(self.locations) do
		local location = ix.spaceFlights.GetLocation(id)
		if (location) then
			out[#out + 1] = location
		end
	end

	return out
end

function PLANET:GetMainLocation()
	local locations = self:GetLocations()

	for _, location in ipairs(locations) do
		if (location:IsMain()) then
			return location
		end
	end

	return locations[1]
end

function PLANET:GetActiveLocation()
	for _, location in ipairs(self:GetLocations()) do
		if (location:IsActive()) then
			return location
		end
	end
end

ix.meta.planet = PLANET
