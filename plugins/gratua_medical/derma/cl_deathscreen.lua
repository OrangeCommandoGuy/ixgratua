local GC = ix.gratua

local PANEL = {}

function PANEL:Init()
	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:MakePopup()

	self.blurStart = CurTime()

	local panelW, panelH = GC.Scale(560), GC.Scale(230)

	self.body = self:Add("Panel")
	self.body:SetSize(panelW, panelH)
	self.body:SetPos((ScrW() - panelW) * 0.5, (ScrH() - panelH) * 0.5 - GC.Scale(40))
	self.body.Paint = function(_, w, h)
		local notch = GC.Notch(GC.Scale(14))

		GC.DrawNotchedPanel(0, 0, w, h, GC.colors.surface, GC.colors.redLine, GC.Scale(2), notch)
		GC.DrawBrackets(0, 0, w, h, GC.Scale(20), GC.Scale(2), GC.colors.redMid, "all", GC.Scale(6))

		GC.DrawText(L("deathTitle"), GC.GetFont("disp", 34), w * 0.5, GC.Scale(34),
			GC.colors.red, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

		GC.DrawText(L("deathSubtitle"), GC.GetFont("body", 17), w * 0.5, GC.Scale(84),
			GC.colors.txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	end

	self.accept = self.body:Add("ixGratuaButton")
	self.accept:SetSize(GC.Scale(200), GC.Scale(44))
	self.accept:SetPos((panelW - GC.Scale(200)) * 0.5, panelH - GC.Scale(74))
	self.accept:SetActiveText(L("deathAccept"))
	self.accept:SetNotchRef(6)
	self.accept.DoClick = function()
		netstream.Start("ixMedicalRespawn")

		self:Remove()
	end
end

function PANEL:Paint(w, h)
	Derma_DrawBackgroundBlur(self, self.blurStart or CurTime())

	surface.SetDrawColor(0, 0, 0, 210)
	surface.DrawRect(0, 0, w, h)

	GC.DrawScanlines(0, 0, w, h, 14)
end

vgui.Register("ixMedicalDeathScreen", PANEL, "EditablePanel")
