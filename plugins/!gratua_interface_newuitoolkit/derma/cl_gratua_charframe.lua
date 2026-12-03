local PANEL = {}

local backgroundColor = Color(22, 22, 22)
local mainColor = Color(223, 62, 50)
local backMainColor = Color(201, 50, 35)

local PORTRAIT_FOV = 34
local PORTRAIT_DIST = 34
local PORTRAIT_YAW = 24
local PORTRAIT_DROP = 5

local PORTRAIT_AMBIENT = Color(245, 95, 90)
local PORTRAIT_KEY = Color(247, 131, 102)
local PORTRAIT_FILL = Color(70, 74, 88)

local HEAD_BONES = {"ValveBiped.Bip01_Head1", "ValveBiped.Bip01_Neck1"}

local function HeadOrigin(entity)
	for i = 1, #HEAD_BONES do
		local bone = entity:LookupBone(HEAD_BONES[i])
		if (bone) then
			local pos = entity:GetBonePosition(bone)
			if (pos and pos != entity:GetPos()) then return pos end
		end
	end

	local mins, maxs = entity:GetModelBounds()

	return entity:GetPos() + Vector(0, 0, maxs.z - (maxs.z - mins.z) * 0.12)
end

function PANEL:Init()
	local parent = self:GetParent()
	if (IsValid(parent)) then
		self:SetSize(parent:GetWide() * 0.45, parent:GetTall() * 0.9)
	end

	if (!ClientsideModel) then return end

	local imgBackground = self:Add("Panel")
	imgBackground:Dock(FILL)
	imgBackground:SetWide(self:GetWide())

	self.model = imgBackground:Add("ixModelPanel")
	self.model:Dock(FILL)
	self.model:SetFOV(PORTRAIT_FOV)
	self.model:SetModel(LocalPlayer():GetModel(), LocalPlayer():GetSkin(), true)
	self.model:SetAmbientLight(PORTRAIT_AMBIENT)
	self.model:SetDirectionalLight(BOX_FRONT, PORTRAIT_KEY)
	self.model:SetDirectionalLight(BOX_TOP, PORTRAIT_FILL)
	self.model.mirrorPlayer = true

	self.model.DrawModel = function(this)
		this.Entity:DrawModel()
	end

	self.model.LayoutEntity = function(this)
		this:MirrorPlayer()

		local entity = this.Entity
		if (!IsValid(entity)) then return end

		local scrW, scrH = ScrW(), ScrH()
		local xRatio = gui.MouseX() / scrW
		local yRatio = gui.MouseY() / scrH
		local x, _ = this:LocalToScreen(this:GetWide() / 2)
		local xRatio2 = x / scrW

		entity:SetPoseParameter("head_pitch", yRatio * 90 - 30)
		entity:SetPoseParameter("head_yaw", (xRatio - xRatio2) * 90 - 5)

		if (this.copyLocalSequence) then
			entity:SetSequence(LocalPlayer():GetSequence())
			entity:SetPoseParameter("move_yaw", 360 * LocalPlayer():GetPoseParameter("move_yaw") - 180)
		end

		this:RunAnimation()

		entity:SetAngles(Angle(0, PORTRAIT_YAW, 0))
		entity:SetPos(vector_origin)

		local focus = HeadOrigin(entity) - Vector(0, 0, PORTRAIT_DROP)
		this:SetLookAt(focus)
		this:SetCamPos(focus + Vector(PORTRAIT_DIST, 0, 0))
	end

	ix.gui.inventoryModel = self.model
end

function PANEL:DropModel()
	if (IsValid(self.model)) then
		self.model:Remove()
	end

	self.model = nil

	if (!IsValid(ix.gui.inventoryModel)) then
		ix.gui.inventoryModel = nil
	end
end

function PANEL:Think()
	local menu = ix.gui.menu
	if (!IsValid(menu) or menu.bClosing) then
		self:DropModel()
		return
	end

	if (!IsValid(ix.gui.inventoryModel)) then
		ix.gui.inventoryModel = self.model
	end
end

function PANEL:OnRemove()
	self:DropModel()
end

vgui.Register("CharFrame", PANEL, "Panel")
