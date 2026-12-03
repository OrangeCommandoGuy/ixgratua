local PANEL = {}

AccessorFunc(PANEL, "QTEButton", "QTEButton")
AccessorFunc(PANEL, "time", "Time")

function PANEL:Init()
	ix.gui.qte = self
	self.bClosing = false
	self.timerID = "ixRemoveQTE "..LocalPlayer():SteamID()
	self:ParentToHUD()
	self:SetSize(ScrW(), ScrH())

	self.buttonIndicator = self:Add("DLabel")
	self.buttonIndicator:CenterVertical(0.6)
	self.buttonIndicator:CenterHorizontal(0.45)
	self.buttonIndicator:SetFont("gratuaThree")
	self.buttonIndicator:SetText("")
	self.buttonIndicator.Paint = function(_, w, h)
		surface.SetDrawColor(255, 255, 255)
		surface.SetMaterial(ix.util.GetMaterial("swtor/frames/ambience_panel2.png"))
		surface.DrawTexturedRect(0, 0, w, h)
	end

	self.loadLine = self:Add("Panel")
	self.loadLine:SetSize(ScreenScale(16 / 3), ScrH())
	self.loadLine:AlignRight()
	self.loadLine.Paint = function(_, w, h)
		surface.SetDrawColor(255, 255, 255, 255)
		surface.DrawRect(0, 0, w, h)
	end
end

function PANEL:UpdateLabels()
	self.buttonIndicator:SetText(L("takedownPressS", string.utf8upper(input.GetKeyName(self:GetQTEButton()))) or "")
	local w, h = self.buttonIndicator:GetContentSize()
	self.buttonIndicator:SizeTo(w, h, 0.2, 0, -1)

	self.loadLine:SizeTo(-1, 0, self:GetTime(), 0)

	timer.Create(self.timerID, self:GetTime(), 1, function()
		if (!IsValid(self)) then return end
		if (self.bClosing) then return end

		surface.PlaySound("hfg/interface/shieldcon_empty.mp3")
		self.buttonIndicator:SizeTo(0, 0, 0.2, 0, -1, function()
			self:Remove()
		end)
	end)
end

function PANEL:Think()
	if (self:GetQTEButton() and input.IsKeyDown(self:GetQTEButton()) and !self.bClosing and !ix.gratua.IsInputBlocked()) then
		surface.PlaySound("hfg/interface/choose_torso.mp3")
		self.bClosing = true
	elseif (self.bClosing) then
		self.buttonIndicator:SizeTo(0, 0, 0.2, 0, -1, function()
			self:Remove()
		end)
	end
end

vgui.Register("ixQTEPanel", PANEL, "Panel")
