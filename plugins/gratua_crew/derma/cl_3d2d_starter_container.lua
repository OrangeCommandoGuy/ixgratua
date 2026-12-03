DEFINE_BASECLASS("ixGCCrewTerminal")

local redMain = Color(223, 62, 50, 255)
local redSecondary = Color(201, 50, 35)
local whiteYellow = Color(158, 151, 134)
local backgroundColor = Color(22, 22, 22, 100)
local rustClr = Color(182, 138, 119)

local function SyncTheme()
	local kit = ix.gratua and ix.gratua.colors
	if (!kit or !kit.red) then return end

	redMain.r, redMain.g, redMain.b = kit.red.r, kit.red.g, kit.red.b
	redSecondary.r, redSecondary.g, redSecondary.b = kit.redMid.r, kit.redMid.g, kit.redMid.b
	whiteYellow.r, whiteYellow.g, whiteYellow.b = kit.txDim.r, kit.txDim.g, kit.txDim.b
end

SyncTheme()
hook.Add("GratuaThemeChanged", "ixGC3D2DEPContainerTheme", SyncTheme)

local gradUp = Material("vgui/gradient-u")
local gradDown = Material("vgui/gradient-d")
local gradR = Material("vgui/gradient-r")
local gradL = Material("vgui/gradient-l")

local function StartMask(bClean)
	if (bClean) then
		render.ClearStencil()
	end

	render.SetStencilTestMask(255)
	render.SetStencilWriteMask(255)

	render.SetStencilPassOperation(STENCILOPERATION_KEEP)
	render.SetStencilZFailOperation(STENCILOPERATION_KEEP)

	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_NEVER)

	render.SetStencilReferenceValue(9)
	render.SetStencilFailOperation(STENCILOPERATION_REPLACE)
end

local function EndMask()
	render.SetStencilFailOperation(STENCILOPERATION_KEEP)
end

local PANEL = {}

function PANEL:Init()
	self:SetSize(800, 1410)

	self.contents = self:Add("Panel")
	self.contents:Dock(FILL)
	self.contents:DockMargin(45, 45, 45, 45)
	self.contents:InvalidateParent(true)

end

function PANEL:Paint(w, h)
	surface.SetDrawColor(8, 8, 8, 255)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(223, 62, 50, 255)
	local gridSize = 100
	local offsetX = (w % gridSize) / 2
	local offsetY = (h % gridSize) / 2

	for x = offsetX, w, gridSize do
		surface.DrawRect(x, 0, 3, h)
	end

	for y = offsetY, h, gridSize do
		surface.DrawRect(0, y, w, 3)
	end

	local time = CurTime()
	local waveSpeed = 200
	local scanY = (time * waveSpeed) % h

	surface.SetDrawColor(141, 141, 141, 255)
	surface.DrawRect(0, scanY, w, 3)

	surface.SetMaterial(gradUp)
	surface.SetDrawColor(8, 8, 8, 255)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradDown)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradR)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradL)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetDrawColor(223, 62, 50, 150)
	surface.DrawOutlinedRect(0, 0, w, h, 3)
end

vgui.Register("ixGCEPContainerTerminal", PANEL, "ixGCCrewTerminal")