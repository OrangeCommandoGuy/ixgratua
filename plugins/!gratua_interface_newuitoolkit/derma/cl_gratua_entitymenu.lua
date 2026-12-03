local GC = ix.gratua

ix.menu = ix.menu or {}

DEFINE_BASECLASS("ixGratuaNavItem")

local PANEL = {}

AccessorFunc(PANEL, "callback", "Callback")

function PANEL:Init()
	self:SetTextSizeRef(30)
	self:SetTall(GC.Scale(52))
end

function PANEL:DoClick()
	local parent = ix.menu.panel
	if (!IsValid(parent) or parent:GetIsClosing()) then
		return
	end

	local bStatus = true

	if (isfunction(self.callback)) then
		bStatus = self.callback()
	end

	if (bStatus != false) then
		ix.menu.NetworkChoice(parent:GetEntity(), self:GetActiveText(), bStatus)
	end

	parent:Remove()
end

vgui.Register("ixEntityMenuButton", PANEL, "ixGratuaNavItem")

PANEL = {}

function PANEL:Init()
	self.list = {}
	self:DockPadding(GC.Scale(24), GC.Scale(58), GC.Scale(24), GC.Scale(18))

	self.Paint = function(s, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			notch = GC.Notch(GC.Scale(14), "trbl"),
			alpha = 250,
			border = GC.colors.red,
			shadow = "overlay"
		})

		local oldClip = DisableClipping(true)
		GC.DrawBrackets(0, 0, w, h, GC.Scale(24), GC.Scale(3), GC.colors.red, "tlbr", GC.Scale(-2))
		DisableClipping(oldClip)

		GC.DrawText(L("gcInteractions"), GC.GetFont("disp", 22), GC.Scale(24), GC.Scale(16), GC.colors.red)
	end
end

function PANEL:AddOption(text, callback)
	local button = self:Add("ixEntityMenuButton")
	button:SetActiveText(text)
	button:SetCallback(callback)
	button:Dock(TOP)
	button:DockMargin(0, 0, 0, GC.Scale(4))

	self.list[#self.list + 1] = button
end

function PANEL:SizeToContents()
	local height = GC.Scale(58) + GC.Scale(18)

	for i = 1, #self.list do
		height = height + self.list[i]:GetTall() + GC.Scale(4)
	end

	self:SetSize(GC.Scale(460), height)
end

vgui.Register("ixEntityMenuList", PANEL, "EditablePanel")

DEFINE_BASECLASS("EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "entity", "Entity")
AccessorFunc(PANEL, "bClosing", "IsClosing", FORCE_BOOL)

function PANEL:Init()
	if (IsValid(ix.menu.panel)) then
		self:Remove()
		return
	end

	if (IsValid(ix.gui.entityInfo)) then
		ix.gui.entityInfo:Remove()
	end

	ix.menu.panel = self

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)

	self.list = self:Add("ixEntityMenuList")

	self.blur = 0
	self.alpha = 1
	self.bClosing = false
	self.lastPosition = vector_origin

	self:CreateAnimation(1, {
		target = {blur = 1},
		easing = "outQuint"
	})

	self:MakePopup()
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(8, 6, 6, 170 * self.blur)
	surface.DrawRect(0, 0, w, h)
end

function PANEL:SetOptions(options)
	for text, callback in SortedPairs(options) do
		self.list:AddOption(text, callback)
	end

	self.list:SizeToContents()
	self.list:Center()
end

function PANEL:Think()
	local entity = self.entity
	if (IsValid(entity)) then
		local position = entity:GetPos()

		if (LocalPlayer():GetShootPos():DistToSqr(position) > 65536) then
			self:Remove()
			return
		end

		self.lastPosition = position
	end
end

function PANEL:GetOverviewInfo(origin, angles)
	local entity = self.entity
	if (IsValid(entity)) then
		local radius = entity:BoundingRadius() * (entity:IsPlayer() and 0.5 or 1)
		local center = entity:LocalToWorld(entity:OBBCenter()) + LocalPlayer():GetRight() * radius

		return LerpAngle(self.bClosing and self.alpha or self.blur, angles, (center - origin):Angle())
	end

	return angles
end

function PANEL:OnMousePressed(code)
	if (code == MOUSE_LEFT) then
		self:Remove()
	end
end

function PANEL:Remove()
	if (self.bClosing) then
		return
	end

	self.bClosing = true

	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	gui.EnableScreenClicker(false)

	self:CreateAnimation(0.5, {
		target = {alpha = 0},
		index = 2,
		easing = "outQuint",

		Think = function(animation, panel)
			panel:SetAlpha(panel.alpha * 255)
		end,

		OnComplete = function(animation, panel)
			ix.menu.panel = nil
			BaseClass.Remove(panel)
		end
	})
end

vgui.Register("ixEntityMenu", PANEL, "EditablePanel")
