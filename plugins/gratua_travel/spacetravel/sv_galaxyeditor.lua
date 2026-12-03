ix.spaceFlights = ix.spaceFlights or {}
ix.spaceFlights.editTarget = ix.spaceFlights.editTarget or nil

ix.spaceFlights.editAdopt = ix.spaceFlights.editAdopt or {}

function ix.spaceFlights.IsEditing(planetID)
	if (!ix.spaceFlights.editTarget) then return false end

	return planetID == nil or ix.spaceFlights.editTarget == planetID
end

local function WatchSpawn(client, ent)
	if (!ix.spaceFlights.editTarget or !IsValid(ent)) then return end
	if (ent.ixSpaceProp) then return end

	ix.spaceFlights.editAdopt[ent] = true
end

hook.Add("PlayerSpawnedProp", "ixSpaceFlightsAdopt", function(client, model, ent)
	WatchSpawn(client, ent)
end)

hook.Add("PlayerSpawnedEffect", "ixSpaceFlightsAdopt", function(client, model, ent)
	WatchSpawn(client, ent)
end)

local function DefFromEntity(ent, def)
	def = def or {}

	def.model = ent:GetModel()
	def.pos = ent:GetPos()
	def.ang = ent:GetAngles()

	local scale = ent:GetModelScale()
	def.scale = (scale and scale > 0) and scale or 1

	def.skin = ent:GetSkin() or 0

	local material = ent:GetMaterial()
	def.material = (material and material != "") and material or nil

	local color = ent:GetColor()
	if (color and (color.r != 255 or color.g != 255 or color.b != 255 or color.a != 255)) then
		def.color = Color(color.r, color.g, color.b, color.a)
	else
		def.color = nil
	end

	local bodygroups = {}
	local bCustom = false

	for index = 0, ent:GetNumBodyGroups() - 1 do
		local value = ent:GetBodygroup(index)

		if (value != 0) then
			bodygroups[index] = value
			bCustom = true
		end
	end

	def.bodygroups = bCustom and bodygroups or nil

	return def
end

local function AdoptLooseProps(planet)
	local adopted = 0

	for ent in pairs(ix.spaceFlights.editAdopt) do
		if (IsValid(ent) and !ent.ixSpaceProp and (ent:GetModel() or "") != "") then
			planet:AddSpaceProp(DefFromEntity(ent))
			adopted = adopted + 1

			ent:Remove()
		end
	end

	ix.spaceFlights.editAdopt = {}

	return adopted
end

local function SnapshotEditable(planet)
	for _, ent in ipairs(planet.spawnedProps or {}) do
		if (IsValid(ent) and ent.ixSpacePropID) then
			local def = planet:GetSpacePropByID(ent.ixSpacePropID)

			if (def) then
				DefFromEntity(ent, def)
			end
		end
	end
end

function ix.spaceFlights:BeginEdit(planetID)
	if (!self.IsHubMap()) then
		return false, "sfEditHubOnly"
	end

	if (self.editTarget) then
		return false, "sfEditBusy"
	end

	local planet = planetID and self.GetPlanet(planetID) or self.GetCurrentPlanet()
	if (!planet) then
		return false, "sfEditNoPlanet"
	end

	if (!planet:IsCurrent()) then
		local current = self.GetCurrentPlanet()
		if (current) then
			current:Depart()
		end

		self:SetCurrentPlanet(planet:GetID())
	end

	self.editTarget = planet:GetID()
	self.editAdopt = {}

	self.editSnapshot = table.Copy(planet:GetSpaceProps())

	planet:SpawnSpaceProps(true)

	return true, planet
end

function ix.spaceFlights:EndEdit(bSave)
	local planet = self.editTarget and self.GetPlanet(self.editTarget)
	if (!planet) then
		self.editTarget = nil
		return false, "sfEditNone"
	end

	local adopted = 0
	local snapshot = self.editSnapshot

	self.editTarget = nil
	self.editSnapshot = nil

	if (bSave) then
		SnapshotEditable(planet)
		adopted = AdoptLooseProps(planet)
		self.store.SaveScene(planet:GetID())

		planet:SpawnSpaceProps(false)
		return true, planet, adopted
	end

	for ent in pairs(self.editAdopt) do
		if (IsValid(ent)) then
			ent:Remove()
		end
	end

	self.editAdopt = {}

	if (snapshot) then
		planet:SetSpaceProps(snapshot)
	end

	planet:SpawnSpaceProps(false)

	return true, planet, 0
end

function ix.spaceFlights:AddProp(planetID, data)
	local planet = self.GetPlanet(planetID)
	if (!planet) then
		return false, "sfUnknownPlanet"
	end

	local prop = planet:AddSpaceProp(data)

	if (planet:IsCurrent() and self.IsHubMap()) then
		planet:SpawnSpaceProp(prop, self.IsEditing(planet:GetID()))
	end

	if (!self.IsEditing(planet:GetID())) then
		self.store.SaveProp(planet:GetID(), prop, #planet:GetSpaceProps())
		self.store.MarkScene(planet:GetID())
	end

	return true, prop
end

local function DetachPropEntity(planet, ent)
	local live = planet.spawnedProps or {}

	for i = #live, 1, -1 do
		if (live[i] == ent) then
			table.remove(live, i)
			break
		end
	end

	return planet:RemoveSpacePropByID(ent.ixSpacePropID)
end

function ix.spaceFlights:RemovePropEntity(ent)
	if (!IsValid(ent) or !ent.ixSpaceProp) then
		return false, "sfNotProp"
	end

	local planet = self.GetPlanet(ent.ixSpaceProp)
	if (!planet) then return false, "sfUnknownPlanet" end

	local propID = ent.ixSpacePropID
	local bDetached = DetachPropEntity(planet, ent)
	ent:Remove()

	if (bDetached and !self.IsEditing(planet:GetID())) then
		self.store.DeleteProp(propID)
		self.store.MarkScene(planet:GetID())
	end

	return true, planet
end

hook.Add("EntityRemoved", "ixSpaceFlightsPropDeleted", function(ent)
	if (ix.spaceFlights.bSystemDespawn or !ix.spaceFlights.editTarget) then return end
	if (!IsValid(ent)) then return end

	if (ix.spaceFlights.editAdopt[ent]) then
		ix.spaceFlights.editAdopt[ent] = nil
		return
	end

	if (ent.ixSpaceProp != ix.spaceFlights.editTarget) then return end

	local planet = ix.spaceFlights.GetPlanet(ent.ixSpaceProp)
	if (!planet) then return end

	DetachPropEntity(planet, ent)
end)
