AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Ambient Emitter"
ENT.Author = "Gra'tua Cuun"
ENT.Category = "[Gra'tua Cuun] World FX"
ENT.Spawnable = false
ENT.AdminOnly = true

ENT.ixAmbientKind = "sound"
ENT.ixDefaultName = "ambient"

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "Active")
	self:NetworkVar("Int", 0, "AmbientMountID")
end

if (SERVER) then
	local MAX_NAME_ATTEMPTS = 999

	function ENT:Initialize()
		self:SetModel("models/hunter/blocks/cube025x025x025.mdl")
		if (self.ixAmbientMountID) then
			self:SetAmbientMountID(self.ixAmbientMountID)
			self:SetSolid(SOLID_NONE)
			self:SetMoveType(MOVETYPE_NONE)
			self:DrawShadow(false)

			return
		end

		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetCollisionGroup(ix.ambient.bSolidMarkers and ix.ambient.GROUP_SOLID or ix.ambient.GROUP_GHOST)
		self:DrawShadow(false)

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
			physics:Sleep()
		end

		timer.Simple(0, function()
			if (!IsValid(self) or self.ixConfig) then return end

			self:ApplyAmbient({})
			self:SaveAmbient()
		end)
	end

	function ENT:SpawnFunction(client, trace, class)
		if (!ix.ambient.CanManage(client)) then return end

		local pos = trace.Hit and (trace.HitPos + trace.HitNormal * 8) or trace.StartPos
		local entity = ix.ambient.Spawn(self.ixAmbientKind, pos, angle_zero, {name = self.ixDefaultName})

		if (IsValid(entity)) then
			ix.ambient.OpenEditor(client, entity)
		end

		return entity
	end

	function ENT:OnTakeDamage()
		return 0
	end

	function ENT:UpdateTransmitState()
		return TRANSMIT_ALWAYS
	end

	function ENT:GetAmbientKind()
		return self.ixAmbientKind
	end

	function ENT:GetAmbientConfig()
		return self.ixConfig
	end

	function ENT:GetAmbientName()
		local cfg = self.ixConfig

		return cfg and cfg:GetName() or "?"
	end

	function ENT:UniqueAmbientName(name)
		name = ix.ambient.SanitiseName(name)
		if (name == "") then
			name = "ambient"
		end

		local candidate = name

		for index = 2, MAX_NAME_ATTEMPTS do
			local other = ix.ambient.Get(candidate)

			if (!IsValid(other) or other == self) then return candidate end

			candidate = name.."_"..index
		end

		return name.."_"..self:EntIndex()
	end

	function ENT:ApplyAmbientSolidity()
		self:SetCollisionGroup(ix.ambient.bSolidMarkers and ix.ambient.GROUP_SOLID
			or ix.ambient.GROUP_GHOST)
	end

	function ENT:SyncAmbient(recipients)
		if (!self.ixConfig) then return end

		netstream.Start(recipients, "ixAmbientSync", self:EntIndex(),
			self.ixAmbientKind, self.ixConfig, self:GetActive(), self.ixAmbientMountID)
	end

	function ENT:SaveAmbient()
		if (self.ixAmbientMountID or !istable(ix.saveEnts)) then return end

		ix.saveEnts:SaveEntity(self)
	end

	function ENT:ApplyAmbient(cfg)
		local previous = self.ixConfig
		local clean = ix.ambient.Resolve(self.ixAmbientKind, cfg)

		clean.name = self:UniqueAmbientName(clean.name)
		self.ixConfig = clean

		self:SetName(clean.name)

		if (clean.angles) then
			self:SetAngles(clean.angles)
		end

		self:ApplyAmbientSolidity()

		if (!previous or previous.enabled != clean.enabled) then
			self:SetActive(clean.enabled)
		end

		self:SyncAmbient()

		return clean
	end

	function ENT:InitializeMountedAmbient(cfg)
		local index, mountID = self:EntIndex(), self.ixAmbientMountID
		self:CallOnRemove("ixAmbientMounted", function()
			netstream.Start(nil, "ixAmbientRemove", index, mountID)
		end)

		self.ixConfig = setmetatable(cfg, ix.meta.ambient)
		self:SetActive(cfg.enabled)
		self:SyncAmbient()
	end

	function ENT:SetAmbientActive(bState, fade)
		fade = math.Clamp(tonumber(fade) or 0, 0, ix.ambient.MAX_FADE)

		if (fade > 0) then
			netstream.Start(nil, "ixAmbientFade", self:EntIndex(), fade)
		end

		self:SetActive(bState == true)

		return true
	end

	function ENT:ToggleAmbient(fade)
		return self:SetAmbientActive(!self:GetActive(), fade)
	end

	function ENT:RemoveAmbient()
		if (istable(ix.saveEnts)) then
			ix.saveEnts:DeleteEntity(self)
		end

		self:Remove()

		return true
	end

	function ENT:BuildAmbientPayload()
		return {
			kind = self.ixAmbientKind,
			cfg = self.ixConfig or {},
			active = self:GetActive(),
			presets = ix.ambient.BuildPresetPayload()
		}
	end
else
	function ENT:Initialize()
		self:SetCollisionBounds(Vector(-8, -8, -8), Vector(8, 8, 8))
		self:DrawShadow(false)
		self:ApplyMarkerSolid(true)
	end

	function ENT:ApplyMarkerSolid(bForce)
		local mounted = self.GetAmbientMountID and self:GetAmbientMountID() > 0
		local bSolid = !mounted and self:GetCollisionGroup() == ix.ambient.GROUP_SOLID

		if (!bForce and bSolid == self.ixLastSolid) then return end

		self.ixLastSolid = bSolid

		self:SetSolid(bSolid and SOLID_BBOX or SOLID_NONE)
		self:SetCollisionGroup(bSolid and ix.ambient.GROUP_SOLID or ix.ambient.GROUP_GHOST)
	end

	function ENT:Think()
		self:ApplyMarkerSolid(false)
	end

	function ENT:Draw()
		if (self:IsDormant() or !ix.ambient.IsEmitter(self) or !ix.esp.DefaultFilter(LocalPlayer())) then return end

		self:DrawModel()
	end
end
