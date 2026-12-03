AddCSLuaFile()

ENT.Type = "anim"

ENT.PrintName = "Точка торговца"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Vendors"

ENT.Spawnable = true
ENT.AdminOnly = true

ENT.bRespawn = true
ENT.respawnDelay = 60
ENT.radius = 512
ENT.bSpawned = false

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "VendorType")
end

function ENT:Initialize()
	if (SERVER) then
		self:SetModel("models/hunter/blocks/cube025x025x025.mdl")
		self:SetMoveType(MOVETYPE_NONE)
		self:SetSolid(SOLID_BBOX)
		self:SetCollisionBounds(Vector(-8, -8, 0), Vector(8, 8, 16))
		self:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
		self:DrawShadow(false)
	end
end

if (SERVER) then
	function ENT:Configure(data)
		data = istable(data) and data or {}

		self:SetVendorType(tostring(data.typeID or self:GetVendorType() or ""))
		self.bRespawn = data.bRespawn != false
		self.respawnDelay = math.max(0, tonumber(data.respawnDelay) or 60)
		self.radius = math.Clamp(tonumber(data.radius) or 512, 64, 4096)
		self.bSpawned = data.bSpawned == true
	end

	function ENT:FindRevivalCandidates()
		local typeID = self:GetVendorType()
		local candidates = {}

		for _, entity in ipairs(ents.FindInSphere(self:GetPos(), self.radius)) do
			local vendor = entity.ixVendor
			local owner = entity.ixVendorSpawn

			if (!vendor or (owner != self and vendor:GetTypeID() != typeID)) then continue end

			if (!entity.NeedsSpawnPointRevival or !entity:NeedsSpawnPointRevival()) then return nil end

			candidates[#candidates + 1] = entity
		end

		return candidates
	end

	function ENT:CanReviveVendor(entity)
		if (!self.bRespawn or !ix.vendor.GetType(self:GetVendorType())) then return false end

		local candidates = self:FindRevivalCandidates()
		if (!candidates) then return false end

		for _, candidate in ipairs(candidates) do
			if (candidate == entity) then return true end
		end

		return false
	end

	function ENT:SelectRevivalCandidate(candidates)
		local available

		for _, entity in ipairs(candidates) do
			local owner = entity.ixVendorSpawn
			if (owner == self) then return entity end

			if (!available and (!IsValid(owner) or !owner:CanReviveVendor(entity))) then
				available = entity
			end
		end

		return available
	end

	function ENT:CheckSpawn()
		local typeID = self:GetVendorType()
		if (typeID == "" or !ix.vendor.GetType(typeID)) then return end

		local candidates = self:FindRevivalCandidates()
		if (!candidates or (!self.bRespawn and (self.bSpawned or #candidates > 0))) then
			self.ixNextSpawn = nil

			return
		end

		local deadVendor = self:SelectRevivalCandidate(candidates)
		if (#candidates > 0 and !IsValid(deadVendor)) then
			self.ixNextSpawn = nil

			return
		end

		if (!self.ixNextSpawn) then
			local bRespawning = self.bSpawned or IsValid(deadVendor)
			self.ixNextSpawn = CurTime() + (bRespawning and self.respawnDelay or 0)
		end

		if (CurTime() < self.ixNextSpawn) then return end

		if (IsValid(deadVendor)) then
			self.ixNextSpawn = nil
			deadVendor.ixVendorSpawn = self
			deadVendor:ReviveActor()

			return
		end

		local vendor = ix.vendor.SpawnFromType(typeID, self:GetPos(), self:GetAngles(), self)

		if (IsValid(vendor)) then
			self.ixNextSpawn = nil
			self.bSpawned = true
			ix.vendor.SaveEntity(self)
		end
	end

	function ENT:OnTakeDamage()
		return 0
	end

	function ENT:UpdateTransmitState()
		return TRANSMIT_ALWAYS
	end
end

if (CLIENT) then
	function ENT:Draw()
		if (self:IsDormant() or !ix.esp.DefaultFilter(LocalPlayer())) then return end

		self:DrawModel()
	end

	ix.esp.Register("gc_vendor_spawn", {
		accent = "amber",
		offset = Vector(0, 0, 24),
		range = 4096,
		label = function(entity)
			local typeID = entity:GetVendorType()

			return typeID != "" and typeID:utf8upper() or "—"
		end,
		sub = function()
			return L("vendorSpawnPoint"):utf8upper()
		end
	})
end
