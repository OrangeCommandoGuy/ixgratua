AddCSLuaFile()

ENT.Type = "anim"

ENT.PrintName = "Сигнальный маячок"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Supplies"

ENT.Spawnable		= true
ENT.AdminOnly		= true

local LifeTime = 1.4

local StartSizeOuter = 4
local StartSizeInner = 2

local EndSizeOuter = 3
local EndSizeInner = 1
local DissipateExponentScale = 16
local DissipateExponentAlpha = 16
local mainColor = Color(223, 62, 50, 255)

ENT.rollTime = 3
ENT.callTime = 5

function ENT:Initialize()
	self:SetModel("models/weapons/star_wars_battlefront/thermaldetonator_thrown.mdl")

	self.LifeTime = LifeTime
	self.DieTime = CurTime() + self.LifeTime

	if (CLIENT) then
		self.model = ClientsideModel(self:GetModel(), RENDERMODE_TRANSCOLOR)
		self.model:SetMaterial("models/alyx/emptool_glow")
		self.model:SetColor(mainColor)
		self.model:SetParent(self, 0)
		self.model:SetMoveType(MOVETYPE_NONE)
		self.model:SetLocalPos(Vector(0, 0, 0))
		self.model:SetLocalAngles(Angle(0, 0, 0))
		self.model:AddEffects(EF_BONEMERGE)
	end

	if (!SERVER) then return end

	self:EmitSound("weapons/star_wars_battlefront/common/wpn_thermaldetonator_throw.wav")
	self:PhysicsInit(SOLID_VPHYSICS)
	self:SetSolid(SOLID_VPHYSICS)

	local physObj = self:GetPhysicsObject()
	if (IsValid(physObj)) then
		physObj:Wake()
	end

	self.armTime = CurTime() + self.rollTime
end

function ENT:OnArmed()
	self:EmitSound("lvs/vehicles/laat/ballturret_fire.mp3")
	self:EmitSound("lvs/vehicles/laat/ballturret_loop.wav")
end

function ENT:PhysicsCollide(data, phys)
	if (data.Speed > 50) then
		self:EmitSound("weapons/star_wars_battlefront/common/imp_grenade_dirt_0"..math.random(1, 3)..".wav")
	end
end

function ENT:PhysicsUpdate(physObj)
	if (CurTime() > self.armTime and !self.armed) then
		local pos = physObj:GetPos() or self:GetPos()
		local down = pos - Vector(0, 0, 1)
		local tr = util.TraceLine({
			start = pos,
			endpos = down,
			filter = self,
			mask = MASK_SOLID
		})

		if (tr.Hit and tr.HitNormal and tr.HitNormal.z > 0.6 and !self.failed) then
			if (self.wrappedVerify) then
				local bSuccess = self.wrappedVerify(self)

				if (!bSuccess) then
					self.failed = true
					self:EmitSound("weapons/star_wars_battlefront/common/imp_laser_metal_08.wav")
					self:Dissolve(3, 0)
				end
			end

			self:SetNetVar("bArmed", true)
			self.armed = true
			self:OnArmed()

			physObj:EnableMotion(false)
			physObj:Sleep()

			timer.Simple(self.callTime, function()
				if (!IsValid(self)) then
					return
				end

				if (self.wrappedFunction) then
					self.wrappedFunction(self)
				end

				self:EmitSound("weapons/star_wars_battlefront/common/wpn_powerdispenser.wav")

				self:StopSound("lvs/vehicles/laat/ballturret_loop.wav")
				self:Dissolve(3, 0)
			end)
		end
	end
end

if (CLIENT) then
	function ENT:OnRemove()
		if (self.model) then
			self.model:Remove()
		end
	end

	function ENT:Draw()
		self:DrawModel()
	end

	local matBeam = Material("effects/lvs/ballturret_projectorbeam")

	function ENT:EmitBeam()
		if (!self:GetNetVar("bArmed", false)) then return end

		if (!self.stopBeam) then
			self.stopBeam = CurTime() + self.callTime
		end

		if (CurTime() > self.stopBeam) then
			return
		end

		local start = self:LocalToWorld(self:OBBCenter()) + Vector(0, 0, -1)
		local finish = start + Vector(0, 0, 8192)

		local S = (self.DieTime - CurTime()) / self.LifeTime
		local invS = 1 - S

		local Alpha = 255 * (S ^ DissipateExponentAlpha)
		local Scale = S ^ DissipateExponentScale
		local invScale = invS ^ DissipateExponentScale

		render.SetMaterial(matBeam)
		render.DrawBeam(
			start,
			finish,
			StartSizeOuter * Scale + EndSizeOuter * invScale,
			1,
			0,
			Color(223, 62, 50, Alpha)
		)
		render.DrawBeam(
			start,
			finish,
			StartSizeInner * Scale + EndSizeInner * invScale,
			1,
			0,
			Color(255, 255, 255, Alpha)
		)

		if (invS >= 0.05 and !self.destroyBeam) then
			self.DieTime = CurTime() + LifeTime
		end
	end

	hook.Add("PostDrawOpaqueRenderables", "ixSignalNadeBeam", function()
		for _, v in ipairs(ents.FindByClass("ix_signalnade")) do
			v:EmitBeam()
		end
	end)
end
