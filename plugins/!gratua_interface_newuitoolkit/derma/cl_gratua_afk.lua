local PANEL = {}

local WIDTH = 820
local SCREEN_PAD = 48
local BOTTOM_PAD = 80
local CONTENT_PAD = 16
local CONTENT_GAP = 12
local CLOCK_GAP = 20
local WARNING_GAP = 8
local RESUME_GAP = 24
local RETURN_TIME = 0.22
local SECONDS_PER_MINUTE = 60

function PANEL:Init()
	self:SetClosable(false)
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	self:SetAccent("red")
	self:SetFooter(L("gcAFKResume"))
	self:UpdateState(0)
end

function PANEL:UpdateState(time)
	local GC = ix.gratua
	local networkSeconds = math.max(0, math.floor(tonumber(time) or 0))
	local now = CurTime()

	if (self.networkIdleSeconds != networkSeconds or now < self.idleObservedAt) then
		self.networkIdleSeconds = networkSeconds
		self.idleObservedAt = now
	end

	local seconds = networkSeconds + math.max(0, math.floor(now - self.idleObservedAt))
	local title = L("gcAFKTitle")
	local clockLabel = L("gcAFKTime", "")
	local headline = L("gcAFKHeadline"):utf8upper()
	local paused = L("gcAFKPaused")
	local warning = L("gcAFKWarning")
	local footer = L("gcAFKResume")

	if (self.idleSeconds != seconds or self.title != title or self.clockLabel != clockLabel) then
		self.idleSeconds = seconds
		self.clockLabel = clockLabel

		local minutes = math.floor(seconds / SECONDS_PER_MINUTE)
		local clock = string.format("%d:%02d", minutes, seconds % SECONDS_PER_MINUTE)
		self:SetTitle(title, "", L("gcAFKTime", clock))
	end

	if (self.footer != footer) then
		self:SetFooter(footer)
	end

	if (self.screenW != ScrW() or self.screenH != ScrH() or self.screenScale != GC.Scale(1)
		or self.headlineText != headline or self.pausedText != paused or self.warningText != warning
		or self.resumeText != footer) then
		self.headlineText = headline
		self.pausedText = paused
		self.warningText = warning
		self.resumeText = footer
		self:RefreshLayout()
	end
end

function PANEL:RefreshLayout()
	local GC = ix.gratua

	self.screenW = ScrW()
	self.screenH = ScrH()
	self.screenScale = GC.Scale(1)

	local width = math.min(GC.Scale(WIDTH), self.screenW - GC.Scale(SCREEN_PAD))
	local pad = GC.Scale(CONTENT_PAD)
	local textWidth = math.max(1, width - pad * 2)

	self.headlineFont = GC.GetFont("disp", 44)
	self.clockFont = GC.GetFont("val", 24)
	self.pausedFont = GC.GetFont("cond", 22)
	self.warningFont = GC.GetFont("cond", 20)
	self.resumeFont = GC.GetFont("cond", 20)
	self.headline = GC.editor.Ellipsize(self.headlineText, self.headlineFont, textWidth)

	surface.SetFont(self.headlineFont)
	local _, headlineH = surface.GetTextSize(self.headline)
	self.headlineH = headlineH

	surface.SetFont(self.clockFont)
	local _, clockH = surface.GetTextSize(self.right)
	self.clockH = clockH

	self.pausedLines, _, self.pausedLineH = GC.WrapText(self.pausedText, self.pausedFont, textWidth)
	self.warningLines, _, self.warningLineH = GC.WrapText(self.warningText, self.warningFont, textWidth)
	self.resumeLines, _, self.resumeLineH = GC.WrapText(self.resumeText, self.resumeFont, textWidth)

	local contentH = headlineH + GC.Scale(CONTENT_GAP) + clockH + GC.Scale(CLOCK_GAP)
		+ #self.pausedLines * self.pausedLineH + GC.Scale(WARNING_GAP)
		+ #self.warningLines * self.warningLineH + GC.Scale(RESUME_GAP)
		+ #self.resumeLines * self.resumeLineH
	local height = pad * 2 + contentH

	self:SetSize(width, height)
	self:SetPos((self.screenW - width) * 0.5, self.screenH - GC.Scale(BOTTOM_PAD) - height)
end

function PANEL:Activate()
	if (!self.closing) then return end

	self:Stop()
	self.closing = false
	self:AlphaTo(255, RETURN_TIME, 0)
end

function PANEL:Paint(w, _)
	local GC = ix.gratua
	local x = w * 0.5
	local y = GC.Scale(CONTENT_PAD)

	GC.DrawText(self.headline, self.headlineFont, x, y, GC.colors.tx, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	y = y + self.headlineH + GC.Scale(CONTENT_GAP)

	GC.DrawText(self.right, self.clockFont, x, y, GC.colors.red, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	y = y + self.clockH + GC.Scale(CLOCK_GAP)

	for _, text in ipairs(self.pausedLines) do
		GC.DrawText(text, self.pausedFont, x, y, GC.colors.txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
		y = y + self.pausedLineH
	end

	y = y + GC.Scale(WARNING_GAP)

	for _, text in ipairs(self.warningLines) do
		GC.DrawText(text, self.warningFont, x, y, GC.colors.redHot, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
		y = y + self.warningLineH
	end

	y = y + GC.Scale(RESUME_GAP)

	for _, text in ipairs(self.resumeLines) do
		GC.DrawText(text, self.resumeFont, x, y, GC.colors.tx, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
		y = y + self.resumeLineH
	end
end

function PANEL:OnRemove()
	if (ix.gui.afk == self) then
		ix.gui.afk = nil
	end
end

vgui.Register("ixGratuaAFK", PANEL, "ixGratuaFrame")
