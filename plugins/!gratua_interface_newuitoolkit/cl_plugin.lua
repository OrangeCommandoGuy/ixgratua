local PLUGIN = PLUGIN

function PLUGIN:BuildBusinessMenu()
	return false
end

local GC = ix.gratua

local function Sw(px) return GC.ScaleW(px) end
local function Sh(px) return GC.ScaleH(px) end
local function Ss(px) return GC.Scale(px) end

function PLUGIN:HUDPaint()
	local w, h = ScrW(), ScrH()
	local yOffset = h - Sh(100)
	local xOffset = Sw(64)
	local logoScaleW, logoScaleH, logoScale = Sw(64), Sh(64), Ss(64)
	local a = 75

	GC.DrawTally(xOffset, yOffset, Sw(64), Sh(64), GC.WithAlpha(GC.colors.red, a))

	local textX = 2.15
	local textY = 0.75
	GC.DrawText(
		"GRA'TUA CUUN",
		GC.GetFont("label", 20),
		xOffset * textX - GC.Scale(4),
		yOffset + logoScaleH * 0.5 * textY + GC.Scale(2),
		GC.WithAlpha(GC.colors.ink, 255),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		"GRA'TUA CUUN",
		GC.GetFont("label", 20),
		xOffset * textX,
		yOffset + logoScaleH * 0.5 * textY,
		GC.WithAlpha(GC.colors.redHot, a),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	GC.DrawText(
		Schema.state:utf8upper().." "..Schema.ver:utf8upper(),
		GC.GetFont("label", 16),
		xOffset * textX + GC.Scale(6),
		yOffset + logoScaleH * 0.5 * textY + GC.Scale(16),
		GC.WithAlpha(GC.colors.txFaint, 255),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

function DFrameFixer(parent, bShouldNotPopup, bNoBackgroundBlur, bOverridePaint)
	if (!bShouldNotPopup) then
		parent:MakePopup()
	end

	if (!bNoBackgroundBlur) then
		parent:SetBackgroundBlur(true)
	end

	parent:SetDeleteOnClose(true)

	parent.PerformLayoutWindow = function(this)
		local titlePush = 0

		if (IsValid(this.imgIcon)) then
			this.imgIcon:SetPos(SScaleMin(5 / 3), SScaleMin(5 / 3))
			this.imgIcon:SetSize(SScaleMin(16 / 3), SScaleMin(16 / 3))
			titlePush = SScaleMin(16 / 3)
		end

		this.btnClose:SetPos(this:GetWide() - SScaleMin(31 / 3) - (0 - SScaleMin(4 / 3)), 0)
		this.btnClose:SetSize(SScaleMin(31 / 3), SScaleMin(24 / 3))

		this.btnMaxim:SetPos(this:GetWide() - SScaleMin(31 / 3) * 2 - (0 - SScaleMin(4 / 3)), 0)
		this.btnMaxim:SetSize(SScaleMin(31 / 3), SScaleMin(24 / 3))

		this.btnMinim:SetPos(this:GetWide() - SScaleMin(31 / 3) * 3 - (0 - SScaleMin(4 / 3)), 0)
		this.btnMinim:SetSize(SScaleMin(31 / 3), SScaleMin(24 / 3))

		this.lblTitle:SetPos(SScaleMin(8 / 3) + titlePush, SScaleMin(2 / 3))
		this.lblTitle:SetSize(this:GetWide() - SScaleMin(25 / 3) - titlePush, SScaleMin(20 / 3))
	end

	if (!bOverridePaint) then
		parent.Paint = function(this, w, h)
			if (this.m_bBackgroundBlur) then
				Derma_DrawBackgroundBlur(this, this.m_fCreateTime)
			end

			surface.SetDrawColor(Color(40, 40, 40, 100))
			surface.DrawRect(0, 0, w, h)

			surface.SetDrawColor(Color(111, 111, 136, 255 / 100 * 30))
			surface.DrawOutlinedRect(0, 0, w, h)

			surface.DrawRect(0, 0, w, this.lblTitle:GetTall() + SScaleMin(5 / 3))

			return true
		end
	end

	parent.lblTitle:SetFont("MenuFontNoClamp")
	parent.lblTitle:SizeToContents()
end
