include("shared.lua")

function ENT:OnInitialize()
	self:CreateOpenModel()
end

function ENT:CreateOpenModel()
	if (IsValid(self.openModel)) then
		return self.openModel
	end

	local model = ClientsideModel(self.OpenModel, RENDERGROUP_OPAQUE)
	if (!IsValid(model)) then
		return
	end

	model:SetNoDraw(true)
	self.openModel = model

	local closedMin, closedMax = self:GetModelBounds()
	local openMin, openMax = model:GetRenderBounds()
	self:SetRenderBounds(
		Vector(
			math.min(closedMin.x, openMin.x),
			math.min(closedMin.y, openMin.y),
			math.min(closedMin.z, openMin.z)
		),
		Vector(
			math.max(closedMax.x, openMax.x),
			math.max(closedMax.y, openMax.y),
			math.max(closedMax.z, openMax.z)
		)
	)

	return model
end

function ENT:Draw(flags)
	if (self:DrawBuilderState(flags)) then
		self:DrawShadow(false)

		return
	end

	local bOpen = self:GetOpen()
	self:DrawShadow(!bOpen)

	if (!bOpen) then
		self:DrawModel()
		self:DrawPanels()

		return
	end

	local model = self:CreateOpenModel()
	if (!IsValid(model)) then
		self:DrawModel()
		self:DrawPanels()

		return
	end

	model:SetPos(self:GetPos())
	model:SetAngles(self:GetAngles())
	model:SetSkin(self:GetSkin())
	model:SetColor(self:GetColor())
	model:SetMaterial(self:GetMaterial())
	model:SetModelScale(self:GetModelScale(), 0)
	model:SetupBones()
	model:DrawModel()
	self:DrawPanels()
end

function ENT:OnRemove(fullUpdate)
	scripted_ents.GetStored("ix_gc_3d2d_base").t.OnRemove(self, fullUpdate)

	if (IsValid(self.openModel)) then
		self.openModel:Remove()
	end

	self.openModel = nil
end
