local LOCATION = ix.meta.location or {}
LOCATION.uniqueID = ""
LOCATION.displayName = ""
LOCATION.subtitle = ""
LOCATION.type = "surface"
LOCATION.planetID = ""
LOCATION.map = ""
LOCATION.savedEnts = {}
LOCATION.landingZone = nil
LOCATION.render = nil
LOCATION.isHub = false
LOCATION.__index = LOCATION

function LOCATION:__tostring()
	return "location["..self.uniqueID.."]"
end

function LOCATION:__eq(other)
	return self:GetID() == other:GetID()
end

function LOCATION:GetID()
	return self.uniqueID
end

function LOCATION:GetName()
	return L(self.displayName)
end

function LOCATION:SetName(name)
	self.displayName = name
	return self
end

function LOCATION:SetType(locationType)
	self.type = locationType
	return self
end

function LOCATION:GetType()
	return self.type
end

function LOCATION:SetSubtitle(subtitle)
	self.subtitle = subtitle
	return self
end

function LOCATION:GetSubtitle()
	return self.subtitle or ""
end

function LOCATION:SetRender(image, opts)
	opts = opts or {}
	self.render = {
		image = tostring(image or ""),
		scale = opts.scale or 1,
		offX = opts.offX or 0,
		offY = opts.offY or 0
	}
	return self
end

function LOCATION:GetRender()
	return self.render
end

function LOCATION:IsHub()
	return self.isHub == true
end

function LOCATION:SetMain(bMain)
	self.main = bMain != false
	return self
end

function LOCATION:IsMain()
	return self.main == true
end

function LOCATION:SetGMOnly(bGMOnly)
	self.gmOnly = bGMOnly != false
	return self
end

function LOCATION:IsGMOnly()
	return self.gmOnly == true
end

function LOCATION:SetMultiDimensional(bMulti)
	self.multiDimensional = bMulti != false
	return self
end

function LOCATION:IsMultiDimensional()
	return self.multiDimensional == true
end

function LOCATION:SetMap(map)
	self.map = map
	ix.spaceFlights.locationsByMap = nil
	return self
end

function LOCATION:GetMap()
	if (self.isHub and self.map == "") then
		return ix.spaceFlights.GetHubMap()
	end

	return self.map
end

function LOCATION:SetLandingZone(pos, radius)
	self.landingZone = {pos = pos, radius = radius or 512}
	return self
end

function LOCATION:GetLandingZone()
	return self.landingZone
end

function LOCATION:GetPlanet()
	return ix.spaceFlights.GetPlanet(self.planetID)
end

function LOCATION:IsActive()
	local map = self:GetMap()
	return map != "" and string.lower(map) == string.lower(game.GetMap())
end

if (SERVER) then
	function LOCATION:Travel(opts)
		return ix.spaceFlights:TravelToLocation(self, opts)
	end
end

ix.meta.location = LOCATION
