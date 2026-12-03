local GC = ix.gratua
local PC = ix.dialogues.ParleyColor

local function Up(s) return tostring(s or ""):utf8upper() end

local SND_SUCCESS = "gratua/bank/elysium/roll_success.wav"
local SND_FAIL    = "gratua/bank/elysium/roll_fail.wav"

local FACE = {
	[1] = {4},
	[2] = {0, 8},
	[3] = {0, 4, 8},
	[4] = {0, 2, 6, 8},
	[5] = {0, 2, 4, 6, 8},
	[6] = {0, 2, 3, 5, 6, 8}
}

local ASSIST = {}

function ASSIST:Init()
	self.on = false
	self.hoverFrac = 0
	self.onFrac = 0
	self:SetCursor("hand")
end

function ASSIST:SetAssist(a)
	self.assist = a or {}
end

function ASSIST:OnMousePressed()
	self.on = !self.on
	GC.PlayPress()
	local card = self:GetParent()
	if (IsValid(card) and isfunction(card.OnAssistToggled)) then
		card:OnAssistToggled()
	end
end

function ASSIST:Think()
	self.hoverFrac = GC.Approach(self.hoverFrac, self:IsHovered() and 1 or 0)
	self.onFrac = GC.Approach(self.onFrac, self.on and 1 or 0)
end

function ASSIST:Paint(w, h)
	local a = self.assist
	local accent = ix.dialogues.RosterAttrColor(a.attr)
	local on = self.onFrac

	local fill = GC.LerpColor(on, GC.WithAlpha(GC.colors.red, 8), GC.WithAlpha(GC.colors.green, 18))
	local border = GC.LerpColor(math.max(on, self.hoverFrac * 0.6), GC.colors.redLine, GC.colors.greenDim)
	local n = GC.Notch(GC.Scale(9), "tr")
	GC.DrawGlow(
		0,
		0,
		w,
		h,
		GC.WithAlpha(GC.LerpColor(on, accent, GC.colors.green), Lerp(math.max(on, self.hoverFrac), 8, 20)),
		GC.Scale(6),
		n
	)
	GC.DrawNotchedPanel(0, 0, w, h, fill, border, GC.Scale(1), n)

	local s = GC.Scale(32)
	local sy = (h - s) * 0.5
	GC.DrawNotchedBorder(
		GC.Scale(10),
		sy,
		s,
		s,
		GC.WithAlpha(accent, 200),
		GC.Scale(1),
		GC.Notch(GC.Scale(7), "all")
	)
	GC.DrawText(
		a.sig or "?",
		GC.GetFont("disp", 15),
		GC.Scale(10) + s * 0.5,
		h * 0.5,
		accent,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	local tx = GC.Scale(10) + s + GC.Scale(13)
	GC.DrawText(
		Up(a.name or ""),
		GC.GetFont("cond", 16),
		tx,
		h * 0.5 - GC.Scale(9),
		GC.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		L("dlgpAssists"),
		GC.GetFont("cond", 12),
		tx,
		h * 0.5 + GC.Scale(4),
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local amt = "+"..(a.bonus or 1)
	local amtCol = GC.LerpColor(on, GC.colors.txFaint, GC.colors.green)
	GC.DrawText(
		L(self.on and "dlgpAssistOn" or "dlgpAssist"),
		GC.GetFont("cond", 11),
		w - GC.Scale(12),
		h * 0.5,
		amtCol,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		amt,
		GC.GetFont("disp", 20),
		w - GC.Scale(96),
		h * 0.5,
		amtCol,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixParleyAssist", ASSIST, "EditablePanel")

local PANEL = {}

local CARD_PAD = 28

function PANEL:Init()
	self.assists = {}
	self.faceA, self.faceB = 6, 1
	self.rolling = false
	self.rolled = false
	self.result = nil
	self:SetMouseInputEnabled(true)

	self.assistScroll = vgui.Create("ixGratuaScroll", self)

	self.btnRow = vgui.Create("Panel", self)

	self.rollBtn = vgui.Create("ixGratuaButton", self.btnRow)
	self.rollBtn:SetActiveText(L("dlgpRoll2d6"))
	self.rollBtn:SetButtonStyle("solid")
	self.rollBtn:SetTextSizeRef(22)
	self.rollBtn:Dock(LEFT)
	GC.DockMargin(self.rollBtn, 0, 0, 10, 0)
	self.rollBtn.DoClick = function() self:CommitRoll() end

	self.cancelBtn = vgui.Create("ixGratuaButton", self.btnRow)
	self.cancelBtn:SetActiveText(L("dlgpCancel"))
	self.cancelBtn:SetButtonStyle("outline")
	self.cancelBtn:SetTextSizeRef(22)
	self.cancelBtn:SetAccent(GC.colors.redMid)
	self.cancelBtn:SetAccentHot(GC.colors.red)
	self.cancelBtn:Dock(LEFT)
	self.cancelBtn.DoClick = function() self:CancelRoll() end
end

function PANEL:SetCheck(dialogue)
	local check = dialogue and dialogue.check
	if (!istable(check)) then return end

	self.uid = dialogue.uid
	self.check = check
	self.color = PC(check.color, GC.colors.red)
	self.rolled = check.rolled == true
	self.rolling = false
	self.result = nil

	util.PrecacheSound(SND_SUCCESS)
	util.PrecacheSound(SND_FAIL)

	local sid = LocalPlayer():SteamID64()
	self.isRoller = check.roller and check.roller.steamID == sid

	self.faceA, self.faceB = 6, 1

	for _, row in ipairs(self.assists) do
		if (IsValid(row)) then
			row:Remove()
		end
	end

	self.assists = {}

	if (self.isRoller and check.allowAssists) then
		for _, a in ipairs(check.assists or {}) do
			local row = self.assistScroll:Add("ixParleyAssist")
			row:Dock(TOP)
			row:DockMargin(0, 0, 0, GC.Scale(7))
			row:SetTall(GC.Scale(40))
			row:SetAssist(a)
			self.assists[#self.assists + 1] = row
		end
	end

	self.rollBtn:SetVisible(self.isRoller and !self.rolled)
	self.rollBtn:SetAccent(self.color)
	self.rollBtn:SetAccentHot(GC.colors.redHot)
	self.cancelBtn:SetVisible(self.isRoller and !self.rolled)

	self:InvalidateLayout(true)
end

function PANEL:CurMod()
	local m = (self.check and self.check.base) or 0

	for _, row in ipairs(self.assists) do
		if (row.on) then
			m = m + (row.assist.bonus or 0)
		end
	end

	return m
end

function PANEL:OnAssistToggled() end

function PANEL:CommitRoll()
	if (self.rolled or self.rolling or !self.isRoller) then return end

	local enabled = {}

	for _, row in ipairs(self.assists) do
		if (row.on) then
			enabled[#enabled + 1] = row.assist.steamID
		end
	end

	self.rolling = true
	self.rollBtn:SetVisible(false)
	self.cancelBtn:SetVisible(false)
	netstream.Start("ixDialogueRoll", self.uid, enabled)
end

function PANEL:CancelRoll()
	if (self.rolled or self.rolling or !self.isRoller) then return end
	GC.PlayPress()
	self.cancelBtn:SetVisible(false)
	self.rollBtn:SetVisible(false)
	netstream.Start("ixDialogueCancelCheck", self.uid)
end

function PANEL:PlayResult(data)
	if (!istable(data)) then return end

	self.rolled = true
	self.rolling = true
	self.rollBtn:SetVisible(false)
	self.cancelBtn:SetVisible(false)

	local success = (data.ok or data.crit) and true or false
	local path = success and SND_SUCCESS or SND_FAIL
	surface.PlaySound(path)

	local dur = 0.9

	self.spinStart = CurTime()
	self.spinUntil = CurTime() + dur
	self.pending = data
	self.pendingSuccess = success
	self.lastFaceSwap = 0
end

function PANEL:Think()
	if (!self.rolling) then return end

	local now = CurTime()
	if (self.spinUntil and now < self.spinUntil) then
		if (now - (self.lastFaceSwap or 0) >= 0.06) then
			self.faceA = math.random(1, 6)
			self.faceB = math.random(1, 6)
			self.lastFaceSwap = now
		end
	elseif (self.pending) then
		self.faceA = self.pending.d1 or 1
		self.faceB = self.pending.d2 or 1
		self.result = self.pending
		self.pending = nil
		self.rolling = false
		self.settleTime = now
		self.flashUntil = now + 0.55
		self.flashColor = self.pendingSuccess and GC.colors.green or GC.colors.red
		self.flashMax = self.pendingSuccess and 90 or 125
	end
end

function PANEL:PerformLayout(w, h)
	local pad = GC.Scale(CARD_PAD)
	local cardW = w - GC.Scale(48)

	local rowH = GC.Scale(40) + GC.Scale(7)
	local assistAreaH = math.min(#self.assists, 4) * rowH

	local cardH = pad + GC.Scale(54) + GC.Scale(120) + GC.Scale(30) + GC.Scale(46) + assistAreaH + GC.Scale(66) + pad
	self.card = {x = GC.Scale(24), y = h - GC.Scale(24) - cardH, w = cardW, h = cardH}

	local rx = self.card.x + pad
	local ry = self.card.y + pad + GC.Scale(54) + GC.Scale(120) + GC.Scale(30) + GC.Scale(46)

	if (IsValid(self.assistScroll)) then
		self.assistScroll:SetVisible(#self.assists > 0)
		self.assistScroll:SetPos(rx, ry)
		self.assistScroll:SetSize(cardW - pad * 2, assistAreaH)
		self.assistScroll:InvalidateLayout(true)
	end

	local btnY = ry + assistAreaH + GC.Scale(8)
	self.rollBtn:SizeToContents()
	self.cancelBtn:SizeToContents()

	if (IsValid(self.btnRow)) then
		self.btnRow:SetPos(rx, btnY)
		self.btnRow:SetSize(cardW - pad * 2, math.max(self.rollBtn:GetTall(), self.cancelBtn:GetTall()))
	end
end

local function DrawDie(x, y, s, face, color)
	local n = GC.Notch(s * 0.14, "all")
	GC.DrawGlow(x, y, s, s, GC.WithAlpha(color, 22), GC.Scale(9), n)
	GC.DrawSurfacePanel(x, y, s, s, {notch = n, alpha = 250, border = color, borderT = GC.Scale(2)})
	local lit = {}

	for _, c in ipairs(FACE[face] or {}) do
		lit[c] = true
	end

	local margin = s * 0.17
	local inner = s - margin * 2
	local cell = inner / 3
	local r = inner * 0.11

	for c = 0, 8 do
		if (lit[c]) then
			local gx = c % 3
			local gy = math.floor(c / 3)
			GC.DrawFilledCircle(x + margin + (gx + 0.5) * cell, y + margin + (gy + 0.5) * cell, r, color, 16)
		end
	end
end

function PANEL:Paint(w, h)
	GC.DrawNotchedRect(
		0,
		0,
		w,
		h,
		GC.WithAlpha(GC.colors.ink, 190),
		{tl = 0, tr = GC.Scale(26), br = 0, bl = GC.Scale(46)}
	)

	local c = self.card
	if (!c) then return end
	local accent = self.color or GC.colors.red
	local check = self.check or {}

	local cardN = GC.Notch(GC.Scale(22), "trbl")
	GC.DrawGlow(c.x, c.y, c.w, c.h, GC.WithAlpha(accent, 22), GC.Scale(16), cardN)
	GC.DrawSurfacePanel(c.x, c.y, c.w, c.h, {
		notch = cardN,
		alpha = 250,
		ghost = GC.WithAlpha(accent, 10),
		border = accent,
		borderT = GC.Scale(2)
	})
	GC.DrawGlow(c.x, c.y, GC.Scale(6), c.h - GC.Scale(22), GC.WithAlpha(accent, 110), GC.Scale(9))
	surface.SetDrawColor(accent.r, accent.g, accent.b, 255)
	surface.DrawRect(c.x, c.y, GC.Scale(6), c.h - GC.Scale(22))

	local pad = GC.Scale(CARD_PAD)
	local x = c.x + pad
	local y = c.y + pad

	GC.DrawText(Up(check.sk or ""), GC.GetFont("disp", 34), x, y, accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(GC.GetFont("disp", 34))
	local sw = surface.GetTextSize(Up(check.sk or ""))
	GC.DrawText(
		(check.aur or "").." · "..ix.dialogues.AttrRu(check.attr),
		GC.GetFont("cond", 14),
		x + sw + GC.Scale(14),
		y + GC.Scale(14),
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	local dlab = (check.diff or "").." · "..(check.target or 0)
	surface.SetFont(GC.GetFont("cond", 14))
	local dw = math.max(GC.Scale(120), surface.GetTextSize(dlab) + GC.Scale(24))
	local dx = c.x + c.w - pad - dw
	GC.DrawNotchedBorder(dx, y, dw, GC.Scale(26), accent, GC.Scale(1))
	GC.DrawText(
		dlab,
		GC.GetFont("cond", 14),
		dx + dw * 0.5,
		y + GC.Scale(13),
		accent,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	local sy = y + GC.Scale(58)
	local ds = GC.Scale(88)
	local gap = GC.Scale(20)
	local dieCol = self.result and self.result.crit and GC.colors.amber or accent

	local now = CurTime()
	local spinning = self.rolling and self.spinUntil and now < self.spinUntil

	local shake = 0
	if (spinning) then
		local span = math.max(0.01, self.spinUntil - (self.spinStart or now))
		shake = GC.Scale(7) * (1 - ((now - (self.spinStart or now)) / span) * 0.7)
	end

	local bounce = 0
	if (self.settleTime) then
		local st = now - self.settleTime
		if (st < 0.45) then
			bounce = math.sin(st / 0.45 * math.pi) * (1 - st / 0.45)
		end
	end

	local pop = GC.Scale(10) * bounce

	local function DieAt(bx, seed)
		local ox = spinning and math.sin(now * 47 + seed) * shake or 0
		local oy = spinning and math.cos(now * 41 + seed * 1.7) * shake or 0

		return bx + ox - pop * 0.5, sy + oy - pop * 0.5
	end

	local d1x, d1y = DieAt(x, 0)
	local d2x, d2y = DieAt(x + ds + gap, 11)
	DrawDie(d1x, d1y, ds + pop, self.faceA, dieCol)
	DrawDie(d2x, d2y, ds + pop, self.faceB, dieCol)

	local mx = x + ds * 2 + gap + GC.Scale(28)
	local mod = self.result and self.result.mod or self:CurMod()
	local eq
	if (self.result) then
		eq = self.result.sum.." + "..mod.." = "..self.result.total
			.."  "..L("dlgpVersus").."  "..check.target
	else
		eq = "2D6 + "..mod.."  "..L("dlgpVersus").."  "..check.target
	end

	GC.DrawText(
		eq,
		GC.GetFont("disp", 26),
		mx,
		sy + GC.Scale(6),
		GC.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local odds = ix.dialogues.Odds(check.target, mod).."%"
	GC.DrawText(odds, GC.GetFont("disp", 40), mx, sy + GC.Scale(42), accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(GC.GetFont("disp", 40))
	local ow = surface.GetTextSize(odds)
	GC.DrawText(
		L("dlgpOdds"),
		GC.GetFont("cond", 13),
		mx + ow + GC.Scale(12),
		sy + GC.Scale(58),
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local my = sy + GC.Scale(120)
	local rollerName = (check.roller and check.roller.name) or L("dlgpYou")
	GC.DrawText(
		L("dlgpModifierBy", Up(rollerName)),
		GC.GetFont("cond", 12),
		x,
		my,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		"+"..mod,
		GC.GetFont("disp", 16),
		c.x + c.w - pad,
		my - GC.Scale(2),
		GC.colors.green,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	local by = my + GC.Scale(22)
	GC.DrawNotchedPanel(
		x,
		by,
		c.w - pad * 2,
		GC.Scale(40),
		GC.WithAlpha(accent, 8),
		accent,
		GC.Scale(1),
		GC.Notch(GC.Scale(9), "tr")
	)
	local bs = GC.Scale(30)
	GC.DrawText(
		rollerName != "" and utf8.sub(rollerName, 1, 2) or "·",
		GC.GetFont("disp", 14),
		x + GC.Scale(10) + bs * 0.5,
		by + GC.Scale(20),
		accent,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		Up(rollerName).."  ·  "..Up(check.sk or "").." · "..L("dlgpSpeaker"),
		GC.GetFont("cond", 15),
		x + bs + GC.Scale(20),
		by + GC.Scale(20),
		GC.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		"+"..(check.base or 0),
		GC.GetFont("disp", 20),
		c.x + c.w - pad - GC.Scale(10),
		by + GC.Scale(20),
		accent,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)

	if (self.result) then
		self:PaintBanner(c, pad)
	elseif (!self.isRoller) then
		GC.DrawText(
			L("dlgpRollingBy", rollerName),
			GC.GetFont("cond", 16),
			c.x + c.w * 0.5,
			c.y + c.h - pad - GC.Scale(16),
			GC.colors.txDim,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)
	end

	if (self.flashUntil and now < self.flashUntil) then
		local frac = (self.flashUntil - now) / 0.55
		local fc = self.flashColor or GC.colors.green
		local sx, syabs = self:LocalToScreen(0, 0)
		local prevClip = DisableClipping(true)
		surface.SetDrawColor(fc.r, fc.g, fc.b, math.floor(frac * (self.flashMax or 100)))
		surface.DrawRect(-sx, -syabs, ScrW(), ScrH())
		DisableClipping(prevClip)
	end
end

function PANEL:PaintBanner(c, pad)
	local r = self.result
	local big, sub, col
	if (r.crit) then
		big, sub, col = L("dlgpCrit"), L("dlgpCritSub"), GC.colors.amber
	elseif (r.botch) then
		big, sub, col = L("dlgpBotch"), L("dlgpBotchSub"), GC.colors.redHot
	elseif (r.ok) then
		big, sub, col = L("dlgpSuccess"), r.total.." ≥ "..r.target.." · "..L("dlgpSuccess"), GC.colors.green
	else
		big, sub, col = L("dlgpFailure"), r.total.." < "..r.target.." · "..L("dlgpFailure"), GC.colors.red
	end

	local by = c.y + c.h - pad - GC.Scale(60)
	GC.DrawNotchedPanel(
		c.x + pad,
		by,
		c.w - pad * 2,
		GC.Scale(58),
		GC.WithAlpha(col, 18),
		col,
		GC.Scale(2),
		GC.Notch(GC.Scale(14), "tr")
	)
	GC.DrawText(
		big,
		GC.GetFont("disp", 34),
		c.x + pad + GC.Scale(18),
		by + GC.Scale(29),
		col,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		sub,
		GC.GetFont("cond", 14),
		c.x + c.w - pad - GC.Scale(18),
		by + GC.Scale(29),
		GC.colors.txDim,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixParleyRoll", PANEL, "EditablePanel")
