AddCSLuaFile()

ENT.Type = "anim"

ENT.PrintName = "Обломки вторсырья"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Supplies"

ENT.Spawnable		= false
ENT.AdminOnly		= true

ENT.resourceType = "rawMaterials"
ENT.resourceMinRange = 10
ENT.resourceMaxRange = 50
ENT.minigameType = "ixGCMG_MiningCut"

function ENT:Initialize()
	if (!SERVER) then return end

	self:SetModel(table.Random(self.models))
	self:PhysicsInit(SOLID_VPHYSICS)
	self:SetSolid(SOLID_VPHYSICS)

	local physObj = self:GetPhysicsObject()

	if (IsValid(physObj)) then
		physObj:EnableMotion(false)
		physObj:Sleep()
	end

	self.bDeconstructing = false

	self:SetUseType(SIMPLE_USE)
	self:DropToFloor()
end

if (CLIENT) then
	ENT.PopulateEntityInfo = true

	function ENT:OnPopulateEntityInfo(container)
		local name = container:AddRow("name")
		name:SetImportant()
		name:SetText(self.PrintName)
		name:SizeToContents()

		local description = container:AddRow("description")
		description:SetText(L("crewUsePromptResource"))
		description:SizeToContents()
	end

	local GLOW = Material("models/alyx/emptool_glow")

	function ENT:GetCutClipHeight()
		local dissolve = self.dissolve or self:GetNWFloat("gcDeconstruct", 0)

		return Lerp(Lerp(dissolve, 1, 0), self:OBBMins().z - 0.1, self:OBBMaxs().z + 0.1)
	end

	function ENT:Draw()
		self.dissolve = Lerp(FrameTime() * 3, self.dissolve or 0, self:GetNWFloat("gcDeconstruct", 0))

		if (self.dissolve <= 0.001) then
			self:DrawModel()

			return
		end

		local height = self:GetCutClipHeight()
		local normal = -self:GetUp()
		local dist = normal:Dot(self:LocalToWorld(Vector(0, 0, height)))

		render.EnableClipping(true)
		render.PushCustomClipPlane(normal, dist)
			self:DrawModel()

			render.MaterialOverride(GLOW)
			render.SetColorModulation(1.6, 0.7, 0.25)
			render.SetBlend(0.35 + math.sin(CurTime() * 12) * 0.15)
				self:DrawModel()
			render.SetBlend(1)
			render.SetColorModulation(1, 1, 1)
			render.MaterialOverride(nil)
		render.PopCustomClipPlane()
		render.EnableClipping(false)
	end
end

if (SERVER) then
	function ENT:BuildSalvageGame()
		if (self.bDeconstructing) then return end

		local id = self.minigameType or "ixGCMG_MiningCut"
		if (!ix.minigame or !ix.minigame:Get(id)) then
			id = "ixGCMG_MiningCut"
		end

		self.bDeconstructing = true

		local richness = math.random(self.resourceMinRange, self.resourceMaxRange)
		local mult = ix.config.Get("crewResourceDropMult", 1) or 1

		return {
			id = id,
			context = {richness = richness, mult = mult, floor = 0.35},
			onSuccess = function(c, result)
				ix.crew:Deconstruct(c, self, result and result.quality, richness, mult)
			end,
			onFail = function()
				if (IsValid(self)) then
					self.bDeconstructing = false
					self:SetNWFloat("gcDeconstruct", 0)
				end
			end
		}
	end
end
