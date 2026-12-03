local GC = ix.gratua
local PC = ix.dialogues.ParleyColor

local function Up(s) return tostring(s or ""):utf8upper() end

local GRAD_L = surface.GetTextureID("vgui/gradient-l")

local CHOICE = {}

local NUMW = 30
local RIGHTW = 118

local function LabelFont() return GC.GetFont("cond", 22) end

function CHOICE:Init()
	self.num = 1
	self.voteId = 1
	self.choice = {}
	self.leans = {}
	self.lead = false
	self.mine = false
	self.spent = false
	self.hoverFrac = 0
	self.wrapW = -1
	self:SetCursor("hand")
end

function CHOICE:SetChoiceData(num, voteId, choice)
	self.num = num
	self.voteId = voteId
	self.choice = choice or {}
	self.wrapW = -1
	self:InvalidateLayout(true)
end

function CHOICE:SetLeans(list)
	list = list or {}
	if (#list != #self.leans) then
		self.wrapW = -1
	end

	self.leans = list
end

function CHOICE:SetLead(b) self.lead = b and true or false end

function CHOICE:SetMine(b) self.mine = b and true or false end

function CHOICE:SetSpent(b)
	self.spent = b and true or false
	self:SetMouseInputEnabled(!self.spent)
end

function CHOICE:Accent()
	local check = istable(self.choice.check) and self.choice.check

	return check and PC(check.color, GC.colors.red) or GC.colors.red
end

function CHOICE:PerformLayout(w)
	if (w <= 0 or self.wrapW == w) then return end
	self.wrapW = w

	local check = istable(self.choice.check)
	local hasPips = #self.leans > 0
	local rightW = (check or hasPips) and GC.Scale(RIGHTW) or GC.Scale(18)
	local innerW = w - GC.Scale(NUMW) - rightW - GC.Scale(28)

	self.lines = ix.dialogues.WrapMarkup(self.choice.text or "", LabelFont(), math.max(GC.Scale(40), innerW))

	surface.SetFont(LabelFont())
	local _, lh = surface.GetTextSize("Wg")
	self.lineH = lh
	local textH = #(self.lines or {1}) * lh + GC.Scale(26)

	local rightH = GC.Scale(11)
	if (check) then
		rightH = rightH + GC.Scale(22)
		if (hasPips) then
			rightH = rightH + GC.Scale(6)
		end
	end

	if (hasPips) then
		rightH = rightH + GC.Scale(17)
	end

	rightH = rightH + GC.Scale(10)

	self:SetTall(math.max(GC.Scale(46), textH, rightH))
end

function CHOICE:Think()
	self.hoverFrac = GC.Approach(self.hoverFrac, (self:IsHovered() and !self.spent) and 1 or 0)
end

function CHOICE:OnMousePressed()
	if (self.spent) then return end
	GC.PlayPress()

	local deck = self:GetParent()
	if (IsValid(deck) and isfunction(deck.onPick)) then
		deck.onPick(self.voteId)
	end
end

local function DrawDie(x, y, s, color)
	GC.DrawNotchedBorder(x, y, s, s, color, GC.Scale(1), GC.Notch(GC.Scale(3), "all"))
	local r = s * 0.11
	local pts = {{0.28, 0.28}, {0.72, 0.72}, {0.5, 0.5}}

	for _, p in ipairs(pts) do
		GC.DrawFilledCircle(x + s * p[1], y + s * p[2], r, color, 10)
	end
end

function CHOICE:Paint(w, h)
	local accent = self:Accent()
	local check = istable(self.choice.check) and self.choice.check
	local hf = self.hoverFrac

	GC.DrawSurfacePanel(0, 0, w, h, {alpha = 235, border = false})

	local glowA = math.max(Lerp(hf, check and 7 or 0, 22), self.lead and 15 or 0)
	if (glowA > 0) then
		GC.DrawGlow(0, 0, w, h, GC.WithAlpha(accent, glowA), GC.Scale(7))
	end

	surface.SetDrawColor(accent.r, accent.g, accent.b, Lerp(hf, check and 20 or 10, 40))
	surface.SetTexture(GRAD_L)
	surface.DrawTexturedRect(0, 0, w, h)

	local barW = (check and GC.Scale(3) or 0) + Lerp(hf, 0, GC.Scale(5))
	if (barW > 0) then
		surface.SetDrawColor(accent.r, accent.g, accent.b, 255)
		surface.DrawRect(0, 0, barW, h)
	end

	if (self.lead) then
		GC.DrawNotchedBorder(0, 0, w, h, GC.colors.redLine, GC.Scale(1))
	end

	if (self.mine) then
		GC.DrawNotchedBorder(0, 0, w, h, GC.colors.green, GC.Scale(1))
		surface.SetDrawColor(GC.colors.green.r, GC.colors.green.g, GC.colors.green.b, 255)
		surface.DrawRect(0, 0, GC.Scale(3), h)
	end

	local alpha = self.spent and 100 or 255
	local numCol = GC.WithAlpha(check and accent or GC.LerpColor(hf, GC.colors.redDim, GC.colors.red), alpha)
	GC.DrawText(
		tostring(self.num),
		GC.GetFont("disp", 24),
		GC.Scale(NUMW) * 0.5 + GC.Scale(4),
		GC.Scale(13),
		numCol,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)

	local x = GC.Scale(NUMW + 14)
	local y = GC.Scale(12)
	local lc = GC.WithAlpha(GC.LerpColor(hf, GC.colors.txDim, GC.colors.tx), alpha)

	for _, line in ipairs(self.lines or {}) do
		ix.dialogues.DrawMarkupLine(line, LabelFont(), x, y, lc)
		y = y + (self.lineH or GC.Scale(26))
	end

	local rx = w - GC.Scale(10)
	local ry = GC.Scale(11)
	if (check) then
		local diff = check.diff or ""
		local odds = ix.dialogues.Odds(check.target, check.base).."%"
		surface.SetFont(GC.GetFont("cond", 12))
		local dw = surface.GetTextSize(diff)
		surface.SetFont(GC.GetFont("disp", 14))
		local ow = surface.GetTextSize(odds)
		local ds = GC.Scale(12)
		local tagW = ds + GC.Scale(7) + dw + GC.Scale(7) + ow + GC.Scale(16)
		local tx = w - GC.Scale(8) - tagW

		GC.DrawNotchedBorder(tx, ry, tagW, GC.Scale(22), accent, GC.Scale(1))

		DrawDie(tx + GC.Scale(7), ry + GC.Scale(5), ds, accent)

		GC.DrawText(
			diff,
			GC.GetFont("cond", 12),
			tx + GC.Scale(7) + ds + GC.Scale(7),
			ry + GC.Scale(11),
			GC.WithAlpha(accent, 205),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		GC.DrawText(
			odds,
			GC.GetFont("disp", 14),
			tx + tagW - GC.Scale(8),
			ry + GC.Scale(11),
			accent,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
		ry = ry + GC.Scale(28)
	end

	if (#self.leans > 0) then
		local ps = GC.Scale(17)
		local px = rx

		for i = #self.leans, 1, -1 do
			local m = self.leans[i]
			local c = ix.dialogues.AttrColor(m.attr)
			px = px - ps
			GC.DrawPoly({
				{x = px + ps / 2, y = ry},
				{x = px + ps, y = ry + ps / 2},
				{x = px + ps / 2, y = ry + ps},
				{x = px, y = ry + ps / 2}
			}, GC.WithAlpha(c, 40))
			GC.DrawText(
				m.sig or "?",
				GC.GetFont("disp", 10),
				px + ps / 2,
				ry + ps / 2,
				c,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
			px = px - GC.Scale(5)
		end
	end
end

vgui.Register("ixParleyChoice", CHOICE, "EditablePanel")

local DECK = {}

local HEADER_H = 44
local FOOTER_H = 38

function DECK:Init()
	self.rows = {}
	self.onPick = nil
	self.contested = false
	self.floorName = ""
	GC.DockPadding(self, 0, HEADER_H, 0, FOOTER_H)
end

function DECK:Build(dialogue, onPick)
	self.onPick = onPick
	self.contested = false

	for _, row in ipairs(self.rows) do
		if (IsValid(row)) then
			row:Remove()
		end
	end

	self.rows = {}

	local floor = self:FloorMate(dialogue)
	self.floorName = floor and floor.name or L("dlgpYou")

	for i, opt in ipairs(dialogue.currentOptions or {}) do
		local row = vgui.Create("ixParleyChoice", self)
		row:Dock(TOP)
		GC.DockMargin(row, 0, 0, 0, 8)
		row:SetChoiceData(i, opt.id or i, opt)
		self.rows[#self.rows + 1] = row
	end

	self:Refresh(dialogue)
	self:InvalidateLayout(true)
end

function DECK:FloorMate(dialogue)
	for _, p in ipairs(dialogue.participants or {}) do
		if (p.floor or (dialogue.floorHolder and p.steamID == dialogue.floorHolder)) then return p end
	end
end

function DECK:Refresh(dialogue)
	self.dialogue = dialogue

	local localHoldsFloor = dialogue.floorHolder == nil or dialogue.floorHolder == LocalPlayer():SteamID64()
	self.localHoldsFloor = localHoldsFloor

	local leans = istable(dialogue.leans) and dialogue.leans or {}
	local leadIndex, leadCount = nil, 0

	for index, list in pairs(leans) do
		if (#list > leadCount) then
			leadCount = #list
			leadIndex = index
		end
	end

	local spent = dialogue.selfVoted == true

	for _, row in ipairs(self.rows) do
		row:SetLeans(leans[row.voteId])
		row:SetLead(leadCount > 0 and row.voteId == leadIndex)
		row:SetMine(!localHoldsFloor and dialogue.selfLean == row.voteId)
		row:SetSpent(spent)
		row:InvalidateLayout(true)
	end
end

function DECK:PerformLayout(w, h)
	local y = GC.Scale(HEADER_H)

	for _, row in ipairs(self.rows) do
		row:InvalidateLayout(true)
		y = y + row:GetTall() + GC.Scale(8)
	end

	self.contentH = y + GC.Scale(FOOTER_H)
end

function DECK:GetContentHeight()
	return self.contentH or GC.Scale(HEADER_H + FOOTER_H)
end

function DECK:Paint(w, h)
	local dialogue = self.dialogue
	local lab = self.contested and L("dlgpSplit") or L("dlgpFloorHeld", Up(self.floorName or L("dlgpYou")))
	local aur = self.contested and "PARTY SPLIT" or (self.localHoldsFloor and "YOU HOLD THE FLOOR" or "ADVISORY VOTE")

	GC.DrawText(lab, GC.GetFont("cond", 13), 0, GC.Scale(6), GC.colors.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(GC.GetFont("cond", 13))
	local lw = surface.GetTextSize(lab)
	GC.DrawText(
		aur,
		GC.GetFont("aur", 11),
		lw + GC.Scale(10),
		GC.Scale(7),
		GC.WithAlpha(GC.colors.redMid, 180),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	if (dialogue and dialogue.isGroup and (dialogue.voterCount or 0) > 1) then
		local remaining = dialogue:GetDecisionRemaining()
		local total = dialogue.decisionTotal or 0
		if (remaining and total > 0) then
			local frac = math.Clamp(remaining / total, 0, 1)
			local warn = remaining <= 8
			local col = warn and GC.colors.redHot or GC.colors.red
			local bw, bh = GC.Scale(150), GC.Scale(8)
			local bx = w - bw - GC.Scale(54)
			local by = GC.Scale(11)

			GC.DrawText(
				L("dlgpAutoPick"),
				GC.GetFont("cond", 12),
				bx - GC.Scale(10),
				by + bh * 0.5,
				GC.colors.txDim,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)

			surface.SetDrawColor(GC.colors.redGhost)
			surface.DrawRect(bx, by, bw, bh)
			local fw = bw * frac
			if (fw > 0) then
				GC.DrawGlow(bx, by, fw, bh, GC.WithAlpha(col, 90), GC.Scale(5))
				surface.SetDrawColor(col.r, col.g, col.b, 255)
				surface.DrawRect(bx, by, fw, bh)
			end

			GC.DrawNotchedBorder(bx, by, bw, bh, GC.colors.redLine, math.max(1, GC.Scale(1)))

			GC.DrawText(
				tostring(math.ceil(remaining)),
				GC.GetFont("disp", 24),
				w - GC.Scale(2),
				by - GC.Scale(8),
				col,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_TOP
			)
		end
	end

	local fy = h - GC.Scale(FOOTER_H) + GC.Scale(12)
	surface.SetDrawColor(GC.colors.redGhost.r, GC.colors.redGhost.g, GC.colors.redGhost.b, 60)
	surface.DrawRect(0, fy - GC.Scale(8), w, GC.Scale(1))
	if (self.localHoldsFloor) then
		GC.DrawText(
			L("dlgpPickHint", #self.rows),
			GC.GetFont("cond", 13),
			0,
			fy,
			GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		if (self.dialogue and self.dialogue.isGroup and #(self.dialogue.participants or {}) > 1) then
			GC.DrawText(
				L("dlgpHandHint"),
				GC.GetFont("cond", 13),
				w,
				fy,
				GC.colors.txFaint,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_TOP
			)
		end
	else
		GC.DrawText(
			L("dlgpLeanHint", #self.rows),
			GC.GetFont("cond", 13),
			0,
			fy,
			GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		GC.DrawText(
			L("dlgpDecidedBy", Up(self.floorName or L("dlgpSpeaker"))),
			GC.GetFont("cond", 13),
			w,
			fy,
			GC.colors.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)
	end
end

function DECK:OnKeyCodePressed(key)
	local n = key - KEY_0
	if (n >= 1 and n <= #self.rows) then
		local row = self.rows[n]
		if (IsValid(row) and !row.spent and isfunction(self.onPick)) then
			self.onPick(row.voteId)
		end
	end
end

vgui.Register("ixParleyDeck", DECK, "EditablePanel")
