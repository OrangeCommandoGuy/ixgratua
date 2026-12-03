local GC = ix.gratua

local ACCEPT_DECAY = 0.25
local ACCEPT_FLOOR = 0.25

local PANEL = {}

function PANEL:Init()
	self.startTime = CurTime()
	self.deathTime = self.startTime
	self.pulse = 0

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:SetZPos(-9998)
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
end

function PANEL:SetTime(time)
	self.startTime = CurTime()
	self.deathTime = self.startTime + time
end

function PANEL:GetTimeLeft()
	return math.max(self.deathTime - CurTime(), 0)
end

local function IsAcceptHeld()
	return input.IsKeyDown(KEY_E) and !IsValid(vgui.GetKeyboardFocus())
end

function PANEL:Think()
	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()

	if (!character) then
		return self:Remove()
	end

	if (character:GetBleedout() > 0) then
		self.confirmed = true
	elseif (self.confirmed) then
		return self:Remove()
	end

	local ft = FrameTime()

	self.pulse = (self.pulse + ft) % 2

	if (IsAcceptHeld()) then
		local span = self.deathTime - CurTime()

		self.deathTime = CurTime() + span * math.exp(-ACCEPT_DECAY * ft)
	end

	if (self:GetTimeLeft() <= ACCEPT_FLOOR) then
		netstream.Start("ixMedicalAcceptDeath")

		self:Remove()
	end
end

function PANEL:Paint(w, h)
	local client = LocalPlayer()

	if (!IsValid(client)) then
		return
	end

	local span = math.max(self.deathTime - self.startTime, 0.01)
	local frac = math.Clamp(self:GetTimeLeft() / span, 0, 1)
	local urgency = 1 - frac
	local glow = 0.55 + 0.45 * math.sin(self.pulse * math.pi)

	local depth = 0.15 + 0.11 * urgency

	ix.medical.DrawVitalsVignette(w, h, color_black, depth, 82 + 46 * urgency)
	ix.medical.DrawVitalsVignette(w, h, GC.colors.red, depth * 0.6,
		(10 + 14 * urgency) * (0.7 + 0.3 * glow))

	local barW = math.min(GC.Scale(620), w * 0.62)
	local stripH = GC.Scale(104)
	local px = (w - barW) * 0.5
	local py = h - stripH - GC.Scale(96)
	local notch = GC.Notch(GC.Scale(12))

	GC.DrawNotchedPanel(px, py, barW, stripH, GC.WithAlpha(GC.colors.surface, 190),
		GC.colors.redLine, GC.Scale(2), notch)
	GC.DrawBrackets(px, py, barW, stripH, GC.Scale(16), GC.Scale(2), GC.colors.red, "all", GC.Scale(5))
	GC.DrawScanlines(px, py, barW, stripH, 10)

	local left = self:GetTimeLeft()
	local timeText = left > 120 and L("bleedoutMinutes", math.Round(left / 60)) or L("bleedoutSeconds", left)
	local pad = GC.Scale(20)
	local y = py + GC.Scale(12)

	GC.DrawText(L("bleedoutTitle"), GC.GetFont("disp", 24), px + pad, y,
		GC.WithAlpha(GC.colors.redHot, 180 + 75 * glow), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	GC.DrawText(timeText, GC.GetFont("disp", 24), px + barW - pad, y,
		GC.colors.redHot, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	y = y + GC.Scale(34)

	local trackW, trackH = barW - pad * 2, GC.Scale(14)

	GC.DrawNotchedRect(px + pad, y, trackW, trackH, GC.colors.well, GC.Notch(GC.Scale(3)))

	if (frac > 0) then
		GC.DrawNotchedRect(px + pad + GC.Scale(2), y + GC.Scale(2),
			math.max((trackW - GC.Scale(4)) * frac, 1), trackH - GC.Scale(4),
			GC.colors.red, GC.Notch(GC.Scale(2)))
	end

	GC.DrawNotchedBorder(px + pad, y, trackW, trackH, GC.colors.redLine, GC.Scale(1), GC.Notch(GC.Scale(3)))

	y = y + trackH + GC.Scale(10)

	GC.DrawText(L("currentHP", client:Health()), GC.GetFont("val", 15), px + pad, y,
		GC.colors.redHot, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	GC.DrawText(L("requiredHealth", ix.medical.GetWakeupHealth(client:GetMaxHealth())),
		GC.GetFont("body", 14), px + barW * 0.5, y, GC.colors.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

	GC.DrawText(L("bleedoutAccept"), GC.GetFont("body", 14), px + barW - pad, y,
		GC.colors.txFaint, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	GC.DrawText(L("bleedoutSubtitle"), GC.GetFont("body", 14), px + barW * 0.5, py + stripH + GC.Scale(8),
		GC.WithAlpha(GC.colors.txDim, 200), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
end

vgui.Register("ixMedicalBleedoutScreen", PANEL, "EditablePanel")
