local PLANET = ix.meta.planet

PLANET.OnArrive = PLANET.OnArrive or nil
PLANET.OnDepart = PLANET.OnDepart or nil

local PROP_DEFAULTS = {
	class = "prop_dynamic",
	pos = Vector(0, 0, 0),
	ang = Angle(0, 0, 0),
	scale = 1,
	skin = 0,
	color = nil,
	material = nil,
	bodygroups = nil,
	solid = false
}

function PLANET:AddSpaceProp(data)
	self.spaceProps = self.spaceProps or {}

	local prop = table.Copy(PROP_DEFAULTS)
	for k, v in pairs(data or {}) do
		prop[k] = v
	end

	prop.id = prop.id or ix.spaceFlights.store.GenerateID()

	self.spaceProps[#self.spaceProps + 1] = prop
	return prop
end

function PLANET:SetSpaceProps(list)
	self.spaceProps = list or {}

	for _, prop in ipairs(self.spaceProps) do
		prop.id = prop.id or ix.spaceFlights.store.GenerateID()
	end
end

function PLANET:GetSpacePropByID(id)
	for index, prop in ipairs(self:GetSpaceProps()) do
		if (prop.id == id) then
			return prop, index
		end
	end
end

function PLANET:RemoveSpacePropByID(id)
	local _, index = self:GetSpacePropByID(id)
	if (!index) then return false end

	table.remove(self.spaceProps, index)
	return true
end

function PLANET:GetSpaceProps()
	return self.spaceProps or {}
end

function PLANET:IsSpawned()
	return self.spawnedProps != nil and #self.spawnedProps > 0
end

function PLANET:SpawnSpaceProp(prop, bEditable)
	if (!prop.model or prop.model == "") then return end

	local class = bEditable and "prop_physics" or (prop.class or "prop_dynamic")
	local ent = ents.Create(class)
	if (!IsValid(ent)) then return end

	ent:SetModel(prop.model)
	ent:SetPos(prop.pos or vector_origin)
	ent:SetAngles(prop.ang or angle_zero)
	ent:Spawn()
	ent:Activate()

	if (prop.scale and prop.scale != 1) then
		ent:SetModelScale(prop.scale, 0)
	end

	if (prop.skin) then
		ent:SetSkin(prop.skin)
	end

	if (prop.color) then
		ent:SetColor(prop.color)
	end

	if (prop.material) then
		ent:SetMaterial(prop.material)
	end

	if (istable(prop.bodygroups)) then
		for index, value in pairs(prop.bodygroups) do
			ent:SetBodygroup(index, value)
		end
	end

	ent.ixSpaceProp = self:GetID()
	ent.ixSpacePropEditable = bEditable or false

	ent.ixSpacePropID = prop.id
	ent:SetCustomCollisionCheck(true)
	ent:SetNetVar("ixSpaceProp", true)

	if (bEditable) then
		ent:SetMoveType(MOVETYPE_VPHYSICS)
		local phys = ent:GetPhysicsObject()
		if (IsValid(phys)) then
			phys:EnableMotion(false)
			phys:EnableGravity(false)
		end
	else
		ent:SetMoveType(MOVETYPE_NONE)
		if (!prop.solid) then
			ent:SetSolid(SOLID_NONE)
			ent:SetCollisionGroup(COLLISION_GROUP_WORLD)
		end
	end

	self.spawnedProps = self.spawnedProps or {}
	self.spawnedProps[#self.spawnedProps + 1] = ent
	return ent
end

function PLANET:SpawnSpaceProps(bEditable)
	self:DespawnSpaceProps()
	self.spawnedProps = {}

	for _, prop in ipairs(self:GetSpaceProps()) do
		self:SpawnSpaceProp(prop, bEditable)
	end

	return self.spawnedProps
end

function PLANET:DespawnSpaceProps()
	ix.spaceFlights.bSystemDespawn = true

	if (self.spawnedProps) then
		for _, ent in ipairs(self.spawnedProps) do
			if (IsValid(ent)) then
				ent:Remove()
			end
		end
	end

	ix.spaceFlights.bSystemDespawn = nil
	self.spawnedProps = {}
end

function PLANET:GetSpawnedProps()
	local out = {}

	for _, ent in ipairs(self.spawnedProps or {}) do
		if (IsValid(ent)) then
			out[#out + 1] = ent
		end
	end

	return out
end

function PLANET:Arrive()
	self:SpawnSpaceProps(false)

	if (isfunction(self.OnArrive)) then
		self:OnArrive()
	end

	hook.Run("OnPlanetArrived", self)
end

function PLANET:Depart()
	if (isfunction(self.OnDepart)) then
		self:OnDepart()
	end

	self:DespawnSpaceProps()

	hook.Run("OnPlanetDeparted", self)
end
