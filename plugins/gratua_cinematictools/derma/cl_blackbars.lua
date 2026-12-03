local PANEL = {}

local blackClr = Color(8, 8, 8, 255)

local TARGET_ASPECT = 1920 / (1080 * 0.8)
local MIN_FRAC, MAX_FRAC = 0.04, 0.25

local function BarHeight()
	local w, h = ScrW(), ScrH()
	return math.Clamp((h - w / TARGET_ASPECT) * 0.5, h * MIN_FRAC, h * MAX_FRAC)
end

function PANEL:Init()
	if (ix.gui.blackbars) then
		ix.gui.blackbars:Remove()
	end

	ix.gui.blackbars = self

	self:ParentToHUD()
	self:SetSize(ScrW(), ScrH())

	self.upperBar = self:Add("Panel")
	self.upperBar:Dock(TOP)
	self.upperBar:SetTall(BarHeight())
	self.upperBar.Paint = function(s, w, h)
		surface.SetDrawColor(blackClr)
		surface.DrawRect(0, 0, w, h)
	end

	self.lowerBar = self:Add("Panel")
	self.lowerBar:Dock(BOTTOM)
	self.lowerBar:SetTall(BarHeight())
	self.lowerBar.Paint = function(s, w, h)
		surface.SetDrawColor(blackClr)
		surface.DrawRect(0, 0, w, h)
	end

	self:SetAlpha(0)
	self:AlphaTo(255, 1, 0)
end

function PANEL:PerformLayout(width, height)
	local bar = BarHeight()

	if (IsValid(self.upperBar)) then
		self.upperBar:SetTall(bar)
	end

	if (IsValid(self.lowerBar)) then
		self.lowerBar:SetTall(bar)
	end
end

function PANEL:Close()
	self:AlphaTo(0, 1, 0, function()
		if (!IsValid(self)) then return end

		self:Remove()
	end)
end

vgui.Register("ixGCBlackBars", PANEL, "Panel")
