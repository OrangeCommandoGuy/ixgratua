DEFINE_BASECLASS("DModelPanel")

local PANEL = {}
local MODEL_ANGLE = Angle(0, 45, 0)

function PANEL:Init()
	self.brightness = 1
	self:SetCursor("none")
end

function PANEL:SetModel(model, skin, bodygroups)
	if (IsValid(self.Entity)) then
		self.Entity:Remove()
		self.Entity = nil
	end

	if (!ClientsideModel) then
		return
	end

	local entity = ClientsideModel(model, RENDERGROUP_OPAQUE)
	if (!IsValid(entity)) then
		return
	end

	entity:SetNoDraw(true)
	entity:SetIK(false)

	if (skin) then
		entity:SetSkin(skin)
	end

	if (bodygroups == true) then
		for _, v in ipairs(LocalPlayer():GetBodyGroups() or {}) do
			entity:SetBodygroup(v.id, LocalPlayer():GetBodygroup(v.id))
		end
	end

	local sequence = entity:LookupSequence("idle_unarmed")
	if (sequence <= 0) then
		sequence = entity:SelectWeightedSequence(ACT_IDLE)
	end

	if (sequence > 0) then
		entity:ResetSequence(sequence)
	else
		local found = false

		for _, v in ipairs(entity:GetSequenceList()) do
			if ((v:utf8lower():find("idle") or v:utf8lower():find("fly")) and v != "idlenoise") then
				entity:ResetSequence(v)
				found = true

				break
			end
		end

		if (!found) then
			entity:ResetSequence(4)
		end
	end

	self.Entity = entity
end

local BONE_SYNC_RATE = 0.25

function PANEL:MirrorPlayer(client)
	client = client or LocalPlayer()
	if (!IsValid(client)) then return end

	local entity = self.Entity
	if (!IsValid(entity) or entity:GetModel() != client:GetModel()) then
		self:SetModel(client:GetModel(), client:GetSkin(), true)
		entity = self.Entity
		self.boneSyncAt = nil
	end

	if (!IsValid(entity)) then return end

	if (entity:GetSkin() != client:GetSkin()) then
		entity:SetSkin(client:GetSkin())
	end

	for i = 0, (entity:GetNumBodyGroups() or 1) - 1 do
		local want = client:GetBodygroup(i)

		if (entity:GetBodygroup(i) != want) then
			entity:SetBodygroup(i, want)
		end
	end

	local mats = entity:GetMaterials()
	if (mats) then
		for i = 1, #mats do
			local want = client:GetSubMaterial(i - 1) or ""
			if (entity:GetSubMaterial(i - 1) != want) then
				entity:SetSubMaterial(i - 1, want != "" and want or nil)
			end
		end
	end

	if (CurTime() >= (self.boneSyncAt or 0)) then
		self.boneSyncAt = CurTime() + BONE_SYNC_RATE

		if (entity:GetMaterial() != client:GetMaterial()) then
			entity:SetMaterial(client:GetMaterial())
		end

		if (entity:GetModelScale() != client:GetModelScale()) then
			entity:SetModelScale(client:GetModelScale())
		end

		for i = 0, math.min(entity:GetBoneCount(), client:GetBoneCount()) - 1 do
			local scale = client:GetManipulateBoneScale(i)
			local angles = client:GetManipulateBoneAngles(i)
			local pos = client:GetManipulateBonePosition(i)

			if (entity:GetManipulateBoneScale(i) != scale) then
				entity:ManipulateBoneScale(i, scale)
			end

			if (entity:GetManipulateBoneAngles(i) != angles) then
				entity:ManipulateBoneAngles(i, angles)
			end

			if (entity:GetManipulateBonePosition(i) != pos) then
				entity:ManipulateBonePosition(i, pos)
			end
		end
	end
end

function PANEL:LayoutEntity()
	local scrW, scrH = ScrW(), ScrH()
	local xRatio = gui.MouseX() / scrW
	local yRatio = gui.MouseY() / scrH
	local x, _ = self:LocalToScreen(self:GetWide() / 2)
	local xRatio2 = x / scrW

	if (self.mirrorPlayer) then
		self:MirrorPlayer()
	end

	local entity = self.Entity
	entity:SetPoseParameter("head_pitch", yRatio * 90 - 30)
	entity:SetPoseParameter("head_yaw", (xRatio - xRatio2) * 90 - 5)
	entity:SetAngles(MODEL_ANGLE)
	entity:SetIK(false)

	if (self.copyLocalSequence) then
		entity:SetSequence(LocalPlayer():GetSequence())
		entity:SetPoseParameter("move_yaw", 360 * LocalPlayer():GetPoseParameter("move_yaw") - 180)
	end

	self:RunAnimation()

	for i = 2, 7 do
		entity:SetFlexWeight(i, 0)
	end

	for i = 0, 1 do
		entity:SetFlexWeight(i, 1)
	end
end

function PANEL:DrawModel()
	local brightness = self.brightness * 0.4
	local brightness2 = self.brightness * 1.5

	render.SetStencilEnable(false)
	render.SetColorMaterial()
	render.SetColorModulation(1, 1, 1)
	render.SetModelLighting(0, brightness2, brightness2, brightness2)

	for i = 1, 4 do
		render.SetModelLighting(i, brightness, brightness, brightness)
	end

	local fraction = (brightness / 1) * 0.1
	render.SetModelLighting(5, fraction, fraction, fraction)

	if (self.enableHook) then
		hook.Run("DrawHelixModelView", self, self.Entity)
	end

	self.Entity:DrawModel()
end

function PANEL:OnMousePressed()
end

vgui.Register("ixModelPanel", PANEL, "DModelPanel")
