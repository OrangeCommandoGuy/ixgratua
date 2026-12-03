AddCSLuaFile()

ENT.Type = "anim"

ENT.PrintName = "Cuttable Barrier"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Obstacles"

ENT.Spawnable		= true
ENT.AdminOnly		= true
ENT.PhysgunDisable = true
ENT.PhysgunAllowAdmin = true

ENT.bCuttable = true
ENT.model = "models/props_wasteland/interior_fence002c.mdl"
ENT.minigameType = "ixGCMG_MiningCut"
ENT.cutDifficulty = 1
ENT.cutTime = nil
ENT.bRemoveOnCut = true

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "Cut")
end

function ENT:Initialize()
	if (SERVER) then
		self:SetModel(self.model)
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_NONE)
		self:SetUseType(SIMPLE_USE)

		local physObj = self:GetPhysicsObject()

		if (IsValid(physObj)) then
			physObj:EnableMotion(false)
			physObj:Sleep()
		end

		self.bCutting = false
	end
end

if (CLIENT) then
	ENT.PopulateEntityInfo = true

	function ENT:OnPopulateEntityInfo(container)
		local name = container:AddRow("name")
		name:SetImportant()
		name:SetText(self.PrintName)
		name:SizeToContents()

		local description = container:AddRow("description")
		description:SetText(L("cutBarrierPrompt"))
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
	function ENT:BuildCutGame()
		if (self.bCutting or self:GetCut()) then return end

		self.bCutting = true

		local id = self.minigameType or "ixGCMG_MiningCut"
		if (!ix.minigame or !ix.minigame:Get(id)) then
			id = "ixGCMG_MiningCut"
		end

		return {
			id = id,
			context = {
				difficulty = self.cutDifficulty or 1,
				timeRestriction = self.cutTime,
				resultStyle = "quiet"
			},
			onSuccess = function(client)
				if (!IsValid(self)) then return end

				self.bCutting = false
				self:SetCut(true)
				self:OnCut(client)
			end,
			onFail = function()
				if (!IsValid(self)) then return end

				self.bCutting = false
				self:SetNWFloat("gcDeconstruct", 0)
			end
		}
	end

	function ENT:OnCut(client)
		hook.Run("OnBarrierCut", self, client)

		if (isfunction(self.AfterCut)) then
			self:AfterCut(client)
		end

		if (self.bRemoveOnCut and IsValid(self)) then
			self:Remove()
		end
	end

	function ENT:Use(activator)
		if (IsValid(activator) and activator:IsPlayer()) then
			activator:NotifyLocalized("cutBarrierPrompt")
		end
	end
end
