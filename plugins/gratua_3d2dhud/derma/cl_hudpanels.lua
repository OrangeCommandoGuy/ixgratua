local PANEL = {}

AccessorFunc(PANEL, "id", "ID")
AccessorFunc(PANEL, "localPos", "LocalPos")
AccessorFunc(PANEL, "localAngles", "LocalAngles")
AccessorFunc(PANEL, "allowLean", "AllowLean")

function PANEL:Baseclass_Init()
	self:SetPos(0, 0)
	self:SetZPos(32767)
	self:SetAlpha(0)
	self:SetPaintedManually(true)
	self:SetMouseInputEnabled(false)

	self:AlphaTo(255, 0.5, 0)
end

vgui.Register("ix3D2DObject", PANEL, "Panel")

surface.CreateFont("GCCoolTextFont", {
	font = "Sofia Sans",
	extended = true,
	size = SScaleMin(196 / 3),
	weight = 900,
	antialias = true
})
