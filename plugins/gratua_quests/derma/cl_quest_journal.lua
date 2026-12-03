local function GC() return ix.gratua end

local function ED() return ix.gratua.editor end

local PLUGIN = PLUGIN

local CARD_H = 128

local function CachedView(self)
	local now = RealTime()
	if (!self.view or now > (self.viewAt or 0)) then
		local character = LocalPlayer():GetCharacter()
		self.view = character and ix.quest:BuildQuestView(character, self.questID, self.bDone) or nil
		self.viewAt = now + 0.2
	end

	return self.view
end

local CARD = {}

function CARD:Init()
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
end

function CARD:Setup(page, id, bDone)
	self.page = page
	self.questID = id
	self.bDone = bDone
end

function CARD:OnMousePressed()
	if (IsValid(self.page)) then
		self.page:SelectQuest(self.questID, self.bDone)
	end
end

function CARD:Paint(w, h)
	local gc = GC()
	local c = gc.colors
	local view = CachedView(self)
	if (!view) then return end

	local info = view.info
	local sel = IsValid(self.page) and self.page.selected == self.questID and self.page.selectedDone == self.bDone
	local hovered = self:IsHovered()
	local notch = gc.Notch(gc.Scale(16), "tr")

	gc.DrawNotchedRect(0, 0, w, h, gc.WithAlpha(gc.colors.surface, 210), notch)
	gc.DrawNotchedBorder(
		0,
		0,
		w,
		h,
		sel and info.color or (hovered and gc.WithAlpha(info.color, 200) or gc.WithAlpha(info.color, 87)),
		gc.Scale(2),
		notch
	)
	if (sel) then
		gc.DrawNotchedBorder(
			gc.Scale(4),
			gc.Scale(4),
			w - gc.Scale(8),
			h - gc.Scale(8),
			gc.WithAlpha(info.color, 120),
			math.max(1, gc.Scale(1)),
			gc.Notch(gc.Scale(12), "tr")
		)
		surface.SetDrawColor(info.color)
		surface.DrawRect(0, 0, gc.Scale(5), h)
	end

	local spineW = gc.Scale(54)
	surface.SetDrawColor(0, 0, 0, 45)
	surface.DrawRect(0, 0, spineW, h)
	surface.SetDrawColor(gc.WithAlpha(info.color, 26))
	surface.DrawRect(
		spineW - math.max(1, gc.Scale(1)),
		gc.Scale(8),
		math.max(1, gc.Scale(1)),
		h - gc.Scale(16)
	)
	if (view.done) then
		ix.quest.DrawCheck(spineW * 0.5 - gc.Scale(11), gc.Scale(14), gc.Scale(22), info.color)
	else
		ix.quest.DrawTypeGlyph(info.key, spineW * 0.5, gc.Scale(26), gc.Scale(11), info.color)
	end

	local vy = gc.Scale(44)

	for _, cp in utf8.codes(L(view.info.vlabel)) do
		gc.DrawText(
			utf8.char(cp),
			gc.GetFont("cond", 10),
			spineW * 0.5,
			vy,
			gc.WithAlpha(info.color, 180),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)
		vy = vy + gc.Scale(11)
	end

	local bx = spineW + gc.Scale(15)
	local bw = w - bx - gc.Scale(15)
	local y = gc.Scale(13)

	surface.SetFont(gc.GetFont("cond", 11))
	local tagW = surface.GetTextSize(L(info.tag)) + gc.Scale(14)
	gc.DrawNotchedBorder(bx, y, tagW, gc.Scale(18), info.dim, math.max(1, gc.Scale(1)))
	gc.DrawText(
		info.tag,
		gc.GetFont("cond", 11),
		bx + tagW * 0.5,
		y + gc.Scale(9),
		info.color,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	if (view.tracked) then
		ix.quest.DrawDiamond(bx + bw - gc.Scale(76), y + gc.Scale(9), gc.Scale(3.5), gc.Scale(3.5), c.green)
		gc.DrawText(
			L("storyAdminPinned"),
			gc.GetFont("cond", 10),
			bx + bw,
			y + gc.Scale(9),
			c.green,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	else
		local code = gc.AurText(view.code, view.authoredCode)
		gc.DrawAurText(
			code,
			gc.GetFont("aur", 11),
			bx + bw,
			y + gc.Scale(9),
			gc.WithAlpha(info.color, 150),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER,
			true
		)
		if (view.isNew) then
			local codeW = ED().TextWidth(gc.GetFont("aur", 11), code)
			gc.DrawText(
				L("questNew"),
				gc.GetFont("cond", 11),
				bx + bw - codeW - gc.Scale(8),
				y + gc.Scale(9),
				c.amber,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end
	end

	y = y + gc.Scale(24)

	gc.DrawText(
		ED().Ellipsize(view.name, gc.GetFont("disp", 25), bw),
		gc.GetFont("disp", 25),
		bx,
		y,
		(sel and info.color or (view.done and c.txDim or c.tx)),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	y = y + gc.Scale(26)

	gc.DrawText(
		ED().Ellipsize(tostring(view.sub or ""):utf8upper(), gc.GetFont("cond", 14), bw),
		gc.GetFont("cond", 14),
		bx,
		y,
		c.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	y = y + gc.Scale(20)

	local stepTxt = view.done and L("questDone") or (L("questStageSS", (view.currentIdx or 1), math.max(1, #view.stages)))
	surface.SetFont(gc.GetFont("cond", 12))
	local stepW = surface.GetTextSize(stepTxt) + gc.Scale(6)
	gc.DrawMeter(
		bx,
		y + gc.Scale(2),
		bw - stepW - gc.Scale(11),
		gc.Scale(7),
		16,
		math.Round(16 * view.pct / 100),
		info.color,
		gc.WithAlpha(info.dim, 100)
	)
	gc.DrawText(stepTxt, gc.GetFont("cond", 12), bx + bw, y, c.txFaint, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
end

vgui.Register("ixQuestCard", CARD, "EditablePanel")

local DETAIL_CHAMFER = 30
local DETAIL = {}

function DETAIL:Init()
	local gc = GC()

	self.footer = self:Add("EditablePanel")
	self.footer:Dock(BOTTOM)
	self.footer:SetTall(gc.Scale(74))
	self.footer.Paint = function(_, w, h)
		gc.DrawNotchedRect(0, 0, w, h, Color(0, 0, 0, 72), {bl = gc.Scale(DETAIL_CHAMFER)})
		surface.SetDrawColor(gc.colors.redLine)
		surface.DrawRect(0, 0, w, gc.Scale(2))
	end

	self.trackBtn = self.footer:Add("ixGratuaButton")
	self.trackBtn:SetButtonStyle("solid")
	self.trackBtn:SetAccent(gc.colors.green)
	self.trackBtn.DoClick = function()
		if (self.questID) then
			ix.quest:RequestPin(self.questID)
		end
	end

	self.abandonBtn = self.footer:Add("ixGratuaButton")
	self.abandonBtn:SetAccent(gc.colors.red)
	self.abandonBtn:SetActiveText(L("questAbandon"))
	self.abandonBtn.DoClick = function()
		if (!self.questID or !IsValid(self.page)) then
			return
		end

		local questID = self.questID
		local page = self.page
		local def = ix.quest.clientDefs[questID]

		Derma_Query(
			L("questAbandonConfirm", def and def.name or questID),
			L("questAbandonConfirmTitle"),
			L("questAbandon"),
			function()
				ix.quest:RequestAbandon(questID)
				timer.Simple(0.1, function()
					if (IsValid(page)) then
						page:Refresh()
					end
				end)
			end,
			L("gcCancel")
		)
	end
end

function DETAIL:Setup(page, id, bDone)
	self.page = page
	self.questID = id
	self.bDone = bDone
	self.view = nil
	self:InvalidateLayout()
end

function DETAIL:PerformLayout(w, h)
	local gc = GC()
	local btnW, btnH = gc.Scale(190), gc.Scale(46)
	local view = CachedView(self)
	local active = view and !view.done

	self.trackBtn:SetVisible(active or false)
	self.abandonBtn:SetVisible(active or false)
	self.trackBtn:SetSize(btnW, btnH)
	self.abandonBtn:SetSize(btnW, btnH)
	self.trackBtn:SetPos(gc.Scale(30), (self.footer:GetTall() - btnH) * 0.5)
	self.abandonBtn:SetPos(self.footer:GetWide() - btnW - gc.Scale(30), (self.footer:GetTall() - btnH) * 0.5)

	if (view) then
		self.trackBtn:SetActiveText(view.tracked and L("storyAdminPinned") or L("questTrack"))
		self.trackBtn:SetButtonStyle(view.tracked and "outline" or "solid")
	end
end

local function Wrap(self, key, text, font, w)
	self._wrap = self._wrap or {}
	local cached = self._wrap[key]
	if (cached and cached.text == text and cached.w == w) then return cached.lines end
	local lines = GC().WrapText(text, font, w)
	self._wrap[key] = {text = text, w = w, lines = lines}

	return lines
end

function DETAIL:Paint(w, h)
	local gc = GC()
	local c = gc.colors
	local view = CachedView(self)

	gc.DrawNotchedRect(
		0,
		0,
		w,
		h,
		gc.WithAlpha(gc.colors.surfaceBot, 235),
		{tr = gc.Scale(DETAIL_CHAMFER), bl = gc.Scale(DETAIL_CHAMFER)}
	)

	if (!view) then
		local cy = h * 0.5 - gc.Scale(20)
		local d = gc.Scale(26)
		gc.StrokeClosed({
			{x = w * 0.5, y = cy - d},
			{x = w * 0.5 + d, y = cy},
			{x = w * 0.5, y = cy + d},
			{x = w * 0.5 - d, y = cy}
		}, c.redDim, gc.Scale(2))
		gc.DrawText(
			L("questSelectAQuestOnThe"),
			gc.GetFont("sub", 16),
			w * 0.5,
			h * 0.5 + gc.Scale(24),
			c.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		return
	end

	local info = view.info

	local headH = gc.Scale(96)
	gc.DrawNotchedGradient(0, 0, w, headH, gc.WithAlpha(info.color, 26), {tr = gc.Scale(DETAIL_CHAMFER)})
	surface.SetDrawColor(info.color)
	surface.DrawRect(0, headH, w, gc.Scale(2))

	local hx = gc.Scale(32)
	surface.SetFont(gc.GetFont("cond", 13))
	local tagTxt = view.done and L("questComplete2") or L(info.tag)
	local tagW = surface.GetTextSize(tagTxt) + gc.Scale(22)
	gc.DrawNotchedRect(hx, gc.Scale(16), tagW, gc.Scale(22), info.color, gc.Notch(gc.Scale(9), "bl"))
	gc.DrawText(
		tagTxt,
		gc.GetFont("cond", 13),
		hx + tagW * 0.5,
		gc.Scale(27),
		c.ink,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
	gc.DrawAurText(
		gc.AurText(view.code, view.authoredCode).." · "..gc.AurText(info.ax),
		gc.GetFont("aur", 12),
		hx + tagW + gc.Scale(12),
		gc.Scale(27),
		gc.WithAlpha(info.color, 180),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER,
		true
	)
	gc.DrawText(
		ED().Ellipsize(view.name, gc.GetFont("disp", 40), w - hx - gc.Scale(200)),
		gc.GetFont("disp", 40),
		hx,
		gc.Scale(52),
		info.color,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	if (view.giver or view.region) then
		local gr = (view.giver or "")..(view.region and (" · "..view.region) or "")
		gc.DrawText(
			tostring(gr):utf8upper(),
			gc.GetFont("cond", 14),
			hx,
			gc.Scale(78),
			gc.WithAlpha(info.color, 170),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	self:PaintTrkPill(w - gc.Scale(24), headH * 0.5, view)

	local pad = gc.Scale(32)
	local iw = w - pad * 2
	local y = headH + gc.Scale(18)

	y = self:PaintMeta(pad, y, iw, view)

	if (view.description and view.description != "") then
		surface.SetDrawColor(info.dim)
		surface.DrawRect(pad, y, gc.Scale(2), gc.Scale(2))
		local descY = y

		for _, line in ipairs(Wrap(
			self,
			"desc",
			view.description,
			gc.GetFont("body", 18),
			iw - gc.Scale(16)
		)) do
			gc.DrawText(
				line,
				gc.GetFont("body", 18),
				pad + gc.Scale(16),
				y,
				c.txDim,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
			y = y + gc.Scale(24)
		end

		surface.SetDrawColor(info.dim)
		surface.DrawRect(pad, descY, gc.Scale(2), y - descY)
		y = y + gc.Scale(10)
	end

	if (#view.stages > 1) then
		y = self:PaintStages(pad, y, iw, view) + gc.Scale(12)
	end

	y = self:PaintObjectives(pad, y, iw, view)

	if (#view.rewards > 0) then
		self:PaintRewards(pad, y, iw, view)
	end
end

function DETAIL:PaintOver(w, h)
	local gc = GC()
	local view = CachedView(self)
	local col = view and view.info.color or gc.colors.redLine
	if (view) then
		surface.SetDrawColor(col)
		surface.DrawRect(0, 0, gc.Scale(5), h - gc.Scale(DETAIL_CHAMFER))
	end

	gc.DrawNotchedBorder(
		0,
		0,
		w,
		h,
		col,
		gc.Scale(2),
		{tr = gc.Scale(DETAIL_CHAMFER), bl = gc.Scale(DETAIL_CHAMFER)}
	)
end

function DETAIL:PaintTrkPill(rx, cy, view)
	local gc = GC()
	local c = gc.colors
	local txt, col, dim
	if (view.done) then
		txt, col, dim = L("questDone"), c.green, c.greenDim
	elseif (view.tracked) then
		txt, col, dim = L("storyAdminPinned"), c.green, c.greenDim
	else
		txt, col, dim = L("questNotTracked"), c.txDim, gc.WithAlpha(view.info.color, 87)
	end

	surface.SetFont(gc.GetFont("cond", 13))
	local pw = surface.GetTextSize(txt) + gc.Scale(40)
	local ph = gc.Scale(34)
	local px = rx - pw
	gc.DrawNotchedRect(
		px,
		cy - ph * 0.5,
		pw,
		ph,
		gc.WithAlpha(col, view.tracked and 20 or 0),
		gc.Notch(gc.Scale(9), "trbl")
	)
	gc.DrawNotchedBorder(px, cy - ph * 0.5, pw, ph, dim, gc.Scale(2), gc.Notch(gc.Scale(9), "trbl"))
	ix.quest.DrawDiamond(px + gc.Scale(15), cy, gc.Scale(4.5), gc.Scale(4.5), col)
	gc.DrawText(txt, gc.GetFont("cond", 13), px + gc.Scale(26), cy, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

function DETAIL:PaintMeta(x, y, w, view)
	local gc = GC()
	local c = gc.colors
	local info = view.info
	local hCell = gc.Scale(50)

	gc.DrawNotchedRect(x, y, w, hCell, Color(0, 0, 0, 56))
	gc.DrawNotchedBorder(x, y, w, hCell, gc.WithAlpha(info.color, 87), gc.Scale(2))

	local cells = {
		{L("questClient"), view.giver or "—", c.tx},
		{L("questRegion"), view.region or "—", c.cyan},
		{L("questDifficulty"), "diff", c.tx},
		{L("questReward"), view.rewardSum or "—", c.amber}
	}
	local cw = w / #cells

	for i, cell in ipairs(cells) do
		local cx = x + (i - 1) * cw
		if (i > 1) then
			surface.SetDrawColor(gc.WithAlpha(info.color, 26))
			surface.DrawRect(cx, y + gc.Scale(8), math.max(1, gc.Scale(1)), hCell - gc.Scale(16))
		end

		gc.DrawText(
			cell[1],
			gc.GetFont("cond", 11),
			cx + gc.Scale(14),
			y + gc.Scale(13),
			c.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		if (cell[2] == "diff") then
			if (view.difficulty and view.difficulty > 0) then
				ix.quest.DrawDiffPips(
					cx + gc.Scale(14),
					y + gc.Scale(26),
					gc.Scale(13),
					gc.Scale(15),
					gc.Scale(4),
					view.difficulty,
					info.color,
					gc.WithAlpha(info.dim, 100)
				)
			else
				gc.DrawText(
					"—",
					gc.GetFont("cond", 19),
					cx + gc.Scale(14),
					y + gc.Scale(32),
					c.txFaint,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)
			end
		else
			gc.DrawText(
				ED().Ellipsize(tostring(cell[2]):utf8upper(), gc.GetFont("cond", 18), cw - gc.Scale(24)),
				gc.GetFont("cond", 18),
				cx + gc.Scale(14),
				y + gc.Scale(33),
				cell[3],
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end
	end

	return y + hCell + gc.Scale(12)
end

function DETAIL:PaintStages(x, y, w, view)
	local gc = GC()
	local c = gc.colors
	local info = view.info
	local n = #view.stages
	local cw = w / n
	local hCell = gc.Scale(46)

	for i, s in ipairs(view.stages) do
		local cx = x + (i - 1) * cw
		local now = s.state == "now"
		gc.DrawNotchedRect(cx, y, cw, hCell, Color(0, 0, 0, 50))
		gc.DrawNotchedBorder(
			cx,
			y,
			cw,
			hCell,
			now and info.color or gc.WithAlpha(info.color, 26),
			now and gc.Scale(2) or math.max(1, gc.Scale(1))
		)
		if (now) then
			surface.SetDrawColor(info.color)
			surface.DrawRect(cx, y + hCell - gc.Scale(2), cw, gc.Scale(2))
		end

		local noCol = s.state == "done" and c.green or (now and info.color or info.dim)
		gc.DrawText(
			s.no,
			gc.GetFont("disp", 22),
			cx + gc.Scale(13),
			y + hCell * 0.5,
			noCol,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		local nmCol = now and c.tx or (s.state == "done" and c.txDim or c.txFaint)
		gc.DrawText(
			ED().Ellipsize(s.title, gc.GetFont("cond", 14), cw - gc.Scale(48)),
			gc.GetFont("cond", 14),
			cx + gc.Scale(40),
			y + hCell * 0.5,
			nmCol,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	return y + hCell
end

function DETAIL:PaintObjectives(x, y, w, view)
	local gc = GC()
	local c = gc.colors
	local info = view.info

	local done, tot = 0, 0

	for _, o in ipairs(view.objectives) do
		if (!o.optional) then
			tot = tot + 1
			if (o.cur >= o.max) then
				done = done + 1
			end
		end
	end

	gc.DrawText(
		view.done and L("storyAdminPhaseResolve") or L("questStageTasks"),
		gc.GetFont("disp", 26),
		x,
		y,
		info.color,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	surface.SetFont(gc.GetFont("disp", 26))
	local hw = surface.GetTextSize(view.done and L("storyAdminPhaseResolve") or L("questStageTasks"))
	gc.DrawAurText(
		"OBJECTIVES",
		gc.GetFont("aur", 12),
		x + hw + gc.Scale(12),
		y + gc.Scale(13),
		gc.WithAlpha(info.color, 150),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	gc.DrawText(
		view.done and L("questAllTasksComplete") or (L("questCompleteSS", done, tot)),
		gc.GetFont("cond", 13),
		x + w,
		y + gc.Scale(13),
		c.txDim,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
	y = y + gc.Scale(28)
	surface.SetDrawColor(info.color)
	surface.DrawRect(x, y, w, gc.Scale(2))
	y = y + gc.Scale(10)

	for _, o in ipairs(view.objectives) do
		local rowH = gc.Scale(34)
		if (o.state == "now") then
			surface.SetDrawColor(info.color)
			surface.DrawRect(x - gc.Scale(8), y, gc.Scale(3), rowH)
		end

		local box = math.Round(gc.Scale(22))
		local boxX = math.Round(x)
		local boxY = math.Round(y + (rowH - box) * 0.5)
		local boxStroke = math.max(1, math.Round(gc.Scale(2)))
		if (o.state == "failed") then
			gc.DrawNotchedBorder(boxX, boxY, box, box, c.red, boxStroke)
			ix.quest.DrawCross(boxX, boxY, box, c.red)
		elseif (o.state == "done" and !o.timed) then
			surface.SetDrawColor(gc.WithAlpha(c.green, 30))
			surface.DrawRect(boxX, boxY, box, box)
			gc.DrawNotchedBorder(boxX, boxY, box, box, c.green, boxStroke)
			ix.quest.DrawCheck(boxX, boxY, box, c.green)
		else
			local bcol = o.optional and c.txFaint or (o.state == "now" and info.color or gc.WithAlpha(info.color, 87))
			gc.DrawNotchedBorder(boxX, boxY, box, box, bcol, boxStroke)
			if (o.state == "now") then
				ix.quest.DrawStateDiamond(boxX, boxY, box, info.color)
			end
		end

		local rx = x + w
		local textRight
		if (o.timed) then
			local secs = o.timerEnd and (o.timerEnd - CurTime()) or o.duration
			local dur = ix.quest.FormatDuration(secs)
			local dcol = o.tfail and c.red or c.amber
			surface.SetFont(gc.GetFont("disp", 20))
			local dw = surface.GetTextSize(dur)
			gc.DrawText(
				dur,
				gc.GetFont("disp", 20),
				rx,
				y + rowH * 0.5,
				dcol,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
			local clockR = gc.Scale(8)
			local clockX = rx - dw - gc.Scale(12) - clockR
			ix.quest.DrawClock(clockX, y + rowH * 0.5, clockR, dcol)
			textRight = clockX - clockR - gc.Scale(12)
		else
			surface.SetFont(gc.GetFont("cond", 14))
			local maxW = surface.GetTextSize("/"..o.max)
			gc.DrawText(
				"/"..o.max,
				gc.GetFont("cond", 14),
				rx,
				y + rowH * 0.5 + gc.Scale(4),
				c.txFaint,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
			gc.DrawText(
				tostring(o.cur),
				gc.GetFont("disp", 22),
				rx - maxW,
				y + rowH * 0.5,
				o.state == "done" and c.green or c.tx,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
			textRight = rx - gc.Scale(62)
			if (o.max > 1) then
				gc.DrawMeter(
					textRight - gc.Scale(130),
					y + rowH * 0.5 - gc.Scale(4.5),
					gc.Scale(130),
					gc.Scale(9),
					math.min(o.max, 20),
					math.min(o.cur, 20),
					o.state == "done" and c.green or info.color,
					gc.WithAlpha(info.dim, 90)
				)
				textRight = textRight - gc.Scale(130) - gc.Scale(14)
			end
		end

		local tcol = o.state == "failed" and gc.WithAlpha(c.red, 210)
			or (o.state == "done" and c.txFaint or (o.state == "now" and c.tx or c.txDim))
		local label = o.desc..(o.state == "failed" and ("  · "..L("questObjFailedTag"))
			or (o.optional and ("  · "..L("questObjOptionalTag")) or ""))
		gc.DrawText(
			ED().Ellipsize(label, gc.GetFont("cond", 18), textRight - x - box - gc.Scale(16)),
			gc.GetFont("cond", 18),
			x + box + gc.Scale(16),
			y + rowH * 0.5,
			tcol,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		surface.SetDrawColor(gc.WithAlpha(info.color, 26))
		surface.DrawRect(x, y + rowH, w, math.max(1, gc.Scale(1)))
		y = y + rowH
	end

	return y + gc.Scale(16)
end

function DETAIL:PaintRewards(x, y, w, view)
	local gc = GC()
	local c = gc.colors
	local info = view.info

	gc.DrawText(L("questReward"), gc.GetFont("label", 15), x, y, info.color, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(gc.GetFont("label", 15))
	local hw = surface.GetTextSize(L("questReward"))
	gc.DrawAurText(
		"REWARDS",
		gc.GetFont("aur", 11),
		x + hw + gc.Scale(10),
		y + gc.Scale(8),
		gc.WithAlpha(info.color, 178),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	y = y + gc.Scale(24)

	local n = math.min(#view.rewards, 4)
	local gap = gc.Scale(12)
	local cw = (w - gap * (n - 1)) / n
	local chipH = gc.Scale(58)
	local kindCol = {cred = c.amber, item = c.cyan, xp = c.green}

	for i = 1, n do
		local r = view.rewards[i]
		local cx = x + (i - 1) * (cw + gap)
		local col = kindCol[r.kind] or info.color
		gc.DrawNotchedRect(cx, y, cw, chipH, Color(0, 0, 0, 50), gc.Notch(gc.Scale(12), "tr"))
		gc.DrawNotchedBorder(
			cx,
			y,
			cw,
			chipH,
			gc.WithAlpha(info.color, 87),
			gc.Scale(2),
			gc.Notch(gc.Scale(12), "tr")
		)
		local ic = gc.Scale(36)
		local iy = y + (chipH - ic) * 0.5
		gc.DrawNotchedBorder(cx + gc.Scale(11), iy, ic, ic, gc.WithAlpha(col, 120), math.max(1, gc.Scale(1)))
		ix.quest.DrawTypeGlyph(
			r.kind == "xp" and "sidestory" or (r.kind == "item" and "side" or "main"),
			cx + gc.Scale(11) + ic * 0.5,
			iy + ic * 0.5,
			gc.Scale(9),
			col
		)
		local tx = cx + gc.Scale(11) + ic + gc.Scale(12)
		gc.DrawText(
			ED().Ellipsize(r.label, gc.GetFont("cond", 11), cw - (tx - cx) - gc.Scale(10)),
			gc.GetFont("cond", 11),
			tx,
			y + gc.Scale(16),
			c.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		gc.DrawText(
			ED().Ellipsize(r.value, gc.GetFont("disp", 22), cw - (tx - cx) - gc.Scale(10)),
			gc.GetFont("disp", 22),
			tx,
			y + gc.Scale(30),
			col,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end
end

vgui.Register("ixQuestDetail", DETAIL, "EditablePanel")

local PANEL = {}

function PANEL:Init()
	local gc = GC()

	self.head = self:Add("EditablePanel")
	self.head:Dock(TOP)
	self.head:SetTall(gc.Scale(56))
	self.head:DockMargin(0, 0, 0, gc.Scale(18))
	self.head.Paint = function(_, w, h) self:PaintHead(w, h) end

	self.body = self:Add("EditablePanel")
	self.body:Dock(FILL)

	self.listCol = self.body:Add("EditablePanel")
	self.listCol:Dock(LEFT)
	self.listCol:SetWide(gc.Scale(474))

	self.tabs = self.listCol:Add("EditablePanel")
	self.tabs:Dock(TOP)
	self.tabs:SetTall(gc.Scale(46))
	self.tabs:DockMargin(0, 0, 0, gc.Scale(16))
	self.tabs.Paint = function(_, w, h) self:PaintTabs(w, h) end
	self.tabs.OnMousePressed = function() self:ClickTabs() end
	self.tabs:SetCursor("hand")

	self.list = self.listCol:Add("ixGratuaScroll")
	self.list:Dock(FILL)

	self.detailWrap = self.body:Add("EditablePanel")
	self.detailWrap:Dock(FILL)
	self.detailWrap:DockMargin(gc.Scale(30), 0, 0, 0)

	self.detail = self.detailWrap:Add("ixQuestDetail")
	self.detail:Dock(FILL)
	self.detail.page = self

	self.tab = "active"

	hook.Add("ixQuestDefinitionReceived", self, function()
		if (IsValid(self)) then
			self:Refresh()
		end
	end)
	self:Refresh()
end

function PANEL:OnRemove()
	hook.Remove("ixQuestDefinitionReceived", self)
end

function PANEL:Think()
	local now = RealTime()
	if (now < (self.nextPoll or 0)) then return end
	self.nextPoll = now + 0.3

	local character = LocalPlayer():GetCharacter()
	if (!character) then return end

	local sortedKeys = ix.quest.editorUI.SortedKeys
	local key = table.concat(sortedKeys(character:GetActiveQuests()), ",").."|"
		..table.concat(sortedKeys(character:GetFinishedQuests()), ",").."|"
		..tostring(character:GetPinnedQuestID())

	if (key != self.stateKey) then
		self.stateKey = key
		self:Refresh()
	end
end

function PANEL:Counts()
	local character = LocalPlayer():GetCharacter()
	if (!character) then return 0, 0 end
	local a, f = 0, 0

	for _ in pairs(character:GetActiveQuests()) do
		a = a + 1
	end

	for _ in pairs(character:GetFinishedQuests()) do
		f = f + 1
	end

	return a, f
end

function PANEL:PaintHead(w, h)
	local gc = GC()
	local c = gc.colors
	local a, f = self:Counts()

	gc.DrawText(
		L("gcCrewTabQuests"),
		gc.GetFont("disp", 42),
		0,
		h - gc.Scale(14),
		c.red,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_BOTTOM
	)
	surface.SetFont(gc.GetFont("disp", 42))
	local hw = surface.GetTextSize(L("gcCrewTabQuests"))
	gc.DrawAurText(
		"QUEST LOG · ACTIVE CONTRACTS",
		gc.GetFont("aur", 12),
		hw + gc.Scale(18),
		h - gc.Scale(16),
		c.redMid,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_BOTTOM
	)
	gc.DrawText(
		L("questActiveSCompletedS", a, f),
		gc.GetFont("sub", 14),
		w,
		h - gc.Scale(16),
		c.txDim,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_BOTTOM
	)
	surface.SetDrawColor(c.red)
	surface.DrawRect(0, h - math.max(1, gc.Scale(2)), w, math.max(1, gc.Scale(2)))
end

function PANEL:TabRects()
	local gc = GC()
	local a, f = self:Counts()
	surface.SetFont(gc.GetFont("cond", 18))
	local w1 = surface.GetTextSize(L("questActiveS", a)) + gc.Scale(56)
	local w2 = surface.GetTextSize(L("questCompletedS", f)) + gc.Scale(56)

	return w1, w2
end

function PANEL:PaintTabs(w, h)
	local gc = GC()
	local c = gc.colors
	local a, f = self:Counts()
	local w1 = self:TabRects()

	surface.SetDrawColor(c.redLine)
	surface.DrawRect(0, h - gc.Scale(2), w, gc.Scale(2))

	local function Tab(x, tw, label, count, key)
		local on = self.tab == key
		if (on) then
			surface.SetDrawColor(c.red)
			surface.DrawRect(x, h - gc.Scale(3), tw, gc.Scale(3))
		end

		local col = on and c.redHot or c.txDim
		gc.DrawText(
			label,
			gc.GetFont("cond", 18),
			x + gc.Scale(22),
			h * 0.5,
			col,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		surface.SetFont(gc.GetFont("cond", 18))
		local lw = surface.GetTextSize(label)
		gc.DrawNotchedBorder(
			x + gc.Scale(22) + lw + gc.Scale(8),
			h * 0.5 - gc.Scale(11),
			gc.Scale(26),
			gc.Scale(22),
			on and c.red or c.redLine,
			math.max(1, gc.Scale(1))
		)
		gc.DrawText(
			tostring(count),
			gc.GetFont("disp", 16),
			x + gc.Scale(22) + lw + gc.Scale(8) + gc.Scale(13),
			h * 0.5,
			on and c.red or c.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	Tab(0, w1, L("questActive"), a, "active")
	Tab(w1, 0, L("questCompleted2"), f, "done")
end

function PANEL:ClickTabs()
	local mx = self.tabs:ScreenToLocal(gui.MousePos())
	local w1 = self:TabRects()
	local newTab = (mx < w1) and "active" or "done"
	if (newTab != self.tab) then
		self.tab = newTab
		surface.PlaySound("buttons/button14.wav")
		self:Refresh()
	end
end

function PANEL:SelectQuest(id, bDone)
	self.selected = id
	self.selectedDone = bDone
	self.detail:Setup(self, id, bDone)
end

function PANEL:Refresh()
	local gc = GC()
	local character = LocalPlayer():GetCharacter()
	self.list:Clear()
	if (!character) then return end

	local sortedKeys = ix.quest.editorUI.SortedKeys
	local ids = self.tab == "done" and sortedKeys(character:GetFinishedQuests()) or sortedKeys(character:GetActiveQuests())
	local bDone = self.tab == "done"

	local function ChapterOf(id)
		local d = ix.quest.clientDefs[id]

		return (d and isstring(d.chapter) and d.chapter != "") and d.chapter or nil
	end

	local hasChapters = false

	for _, id in ipairs(ids) do
		if (ChapterOf(id)) then
			hasChapters = true
			break
		end
	end

	local pinned = (!bDone) and character:GetPinnedQuestID() or nil
	table.sort(ids, function(a, b)
		local ca, cb = ChapterOf(a) or "\255", ChapterOf(b) or "\255"
		if (ca != cb) then return ca < cb end
		if (a == pinned) then return true end
		if (b == pinned) then return false end

		return a < b
	end)

	local lastChapter

	for _, id in ipairs(ids) do
		local ch = ChapterOf(id)
		if (hasChapters and ch != lastChapter) then
			lastChapter = ch
			local label = string.upper(tostring(ch or "—"))
			local head = self.list:Add("EditablePanel")
			head:Dock(TOP)
			head:DockMargin(gc.Scale(2), gc.Scale(6), gc.Scale(6), gc.Scale(4))
			head:SetTall(gc.Scale(22))
			head.Paint = function(_, w, h)
				gc.DrawText(
					label,
					gc.GetFont("sub", 13),
					0,
					h * 0.5,
					gc.colors.amber,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)
				surface.SetDrawColor(gc.WithAlpha(gc.colors.amber, 60))
				surface.DrawRect(0, h - math.max(1, gc.Scale(1)), w, math.max(1, gc.Scale(1)))
			end
		end

		local card = self.list:Add("ixQuestCard")
		card:Setup(self, id, bDone)
		card:Dock(TOP)
		card:DockMargin(gc.Scale(2), 0, gc.Scale(6), gc.Scale(13))
		card:SetTall(gc.Scale(CARD_H))
	end

	if (!self.selected or self.selectedDone != bDone or !table.HasValue(ids, self.selected)) then
		self:SelectQuest(ids[1], bDone)
	else
		self.detail:Setup(self, self.selected, bDone)
	end
end

vgui.Register("ixQuestJournalPage", PANEL, "EditablePanel")

local function ContentRect()
	local menu = ix.gui.menu
	if (IsValid(menu) and isfunction(menu.GetContentRect)) then
		return menu:GetContentRect()
	end

	return ScrW() * 0.08, ScrH() * 0.12, ScrW() * 0.84, ScrH() * 0.76
end

function PLUGIN:CreateMenuButtons(tabs)
	if (!ix.gratua) then
		return
	end

	tabs["КВЕСТЫ"] = {
		gratuaCuun = true,
		code = "QSTS",
		RowNumber = 2,
		Create = function(info, container)
			local x, y, w, h = ContentRect()
			local page = container:Add("ixQuestJournalPage")
			page:SetPos(x, y)
			page:SetSize(w, h)
			ix.quest:RequestJournal()

			return page
		end
	}
end
