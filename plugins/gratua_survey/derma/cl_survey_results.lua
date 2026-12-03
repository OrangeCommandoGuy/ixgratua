local GC = ix.gratua
local HOVER_SPEED = ix.gratua.HOVER_SPEED or 12

local function EllipsizeText(text, font, maxW)
	if (GC.editor and GC.editor.Ellipsize) then return GC.editor.Ellipsize(text, font, maxW) end

	return text
end

local CHART = {}

function CHART:Init()
	self.afrac = {}
	self.appear = 0
	self.staff = false
	self:SetMouseInputEnabled(true)
	self:SetCursor("arrow")
end

function CHART:SetResults(results)
	if (results and self.results and #(results.bars or {}) != #(self.results.bars or {})) then
		self.afrac = {}
	end
	self.results = results
end

function CHART:BarRects(w, h)
	local results = self.results
	if (!results or !results.bars or #results.bars == 0) then return {} end

	local bars = results.bars
	local n = #bars
	local rects = {}

	if (results.orientation == "horizontal") then
		local gap = GC.Scale(8)
		local rowH = (h - gap * (n - 1)) / n
		for i, bar in ipairs(bars) do
			rects[i] = {x = 0, y = (i - 1) * (rowH + gap), w = w, h = rowH, bar = bar}
		end
	else
		local gap = GC.Scale(6)
		local bw = (w - gap * (n - 1)) / n
		for i, bar in ipairs(bars) do
			rects[i] = {x = (i - 1) * (bw + gap), y = 0, w = bw, h = h, bar = bar}
		end
	end
	return rects
end

function CHART:Think()
	if (!self.staff or !self:IsHovered()) then return end

	local mx, my = self:CursorPos()
	for _, r in ipairs(self:BarRects(self:GetWide(), self:GetTall())) do
		if (mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h) then
			ix.survey.SetBarTip(r.bar)
			return
		end
	end
end

function CHART:PaintVertical(w, h, bars)
	local n = #bars
	local gap = GC.Scale(6)
	local countH = GC.Scale(22)
	local labelH = GC.Scale(24)
	local chartH = h - countH - labelH
	local bw = (w - gap * (n - 1)) / n

	for i, bar in ipairs(bars) do
		local x = (i - 1) * (bw + gap)
		local bh = math.max(GC.Scale(2), (self.afrac[i] or 0) * chartH)
		local y = countH + (chartH - bh)
		local accent = GC.Accent(bar.accent or "red").main

		surface.SetDrawColor(GC.WithAlpha(accent, 26))
		surface.DrawRect(x, countH, bw, chartH)
		surface.SetDrawColor(accent)
		surface.DrawRect(x, y, bw, bh)

		if (bar.count > 0) then
			GC.DrawText(
				tostring(bar.count),
				GC.GetFont("disp", 18),
				x + bw * 0.5,
				y - GC.Scale(3),
				GC.WithAlpha(GC.colors.tx, 255 * self.appear),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_BOTTOM
			)
		end
		GC.DrawText(
			bar.label,
			GC.GetFont("cond", 15),
			x + bw * 0.5,
			h - GC.Scale(2),
			GC.colors.txDim,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_BOTTOM
		)
	end
end

function CHART:PaintHorizontal(w, h, bars)
	local n = #bars
	local gap = GC.Scale(8)
	local rowH = (h - gap * (n - 1)) / n
	local labelW = w * 0.3
	local countW = GC.Scale(96)
	local trackX = labelW + GC.Scale(10)
	local trackW = w - trackX - countW

	local labelFont = GC.GetFont("cond", 17)
	for i, bar in ipairs(bars) do
		local y = (i - 1) * (rowH + gap)
		local accent = GC.Accent(bar.accent or "red").main
		GC.DrawText(
			EllipsizeText(bar.label, labelFont, labelW),
			labelFont,
			0,
			y + rowH * 0.5,
			GC.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		surface.SetDrawColor(GC.WithAlpha(accent, 26))
		surface.DrawRect(trackX, y, trackW, rowH)
		surface.SetDrawColor(accent)
		surface.DrawRect(trackX, y, math.max(GC.Scale(2), (self.afrac[i] or 0) * trackW), rowH)

		GC.DrawText(
			bar.count.." · "..bar.pct.."%",
			GC.GetFont("cond", 16),
			w,
			y + rowH * 0.5,
			GC.WithAlpha(GC.colors.txDim, 255 * self.appear),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end
end

function CHART:Paint(w, h)
	local results = self.results
	if (!results or !results.bars or #results.bars == 0) then
		GC.DrawText(
			L("surveyNoData"),
			GC.GetFont("cond", 18),
			w * 0.5,
			h * 0.5,
			GC.colors.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		return
	end

	local ft = FrameTime()
	self.appear = Lerp(ft * 6, self.appear, 1)
	for i, bar in ipairs(results.bars) do
		self.afrac[i] = Lerp(ft * 9, self.afrac[i] or 0, bar.frac)
	end

	if (results.total == 0) then
		GC.DrawText(
			L("surveyWaitingForAnswers"),
			GC.GetFont("cond", 18),
			w * 0.5,
			h * 0.5,
			GC.colors.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		return
	end

	if (results.orientation == "horizontal") then
		self:PaintHorizontal(w, h, results.bars)
	else
		self:PaintVertical(w, h, results.bars)
	end
end

vgui.Register("ixSurveyChart", CHART, "EditablePanel")

local STACK = {}

local function CardSpecs(q)
	return {
		{L("questReceived"), tostring(q.total), "cyan"},
		q.headline and {
			q.headline.label or L("storyAdminPhaseResolve"),
			tostring(q.headline.value),
			"green"
		} or {
			L("surveyOptions"),
			tostring(#q.bars),
			"amber"
		},
		{L("surveyTop"), q.top or "—", "red"}
	}
end

function STACK:Init()
	self.scroll = self:Add("ixGratuaScroll")
	self.scroll:Dock(FILL)
	self.entries = {}
	self.commentCount = 0
	self.staff = false
end

function STACK:SetStaff(state) self.staff = state and true or false end

function STACK:AddQuestionBlock(index, q)
	local headerH = GC.Scale(52)
	local statH = GC.Scale(82)
	local chartH = GC.Scale(210)
	local notesH = (q.notes and #q.notes > 0) and GC.Scale(30) or 0

	local entry = {index = index, q = q}

	local block = self.scroll:Add("EditablePanel")
	entry.block = block
	block:Dock(TOP)
	block:DockMargin(0, 0, 0, GC.Scale(14))
	block:SetTall(headerH + statH + GC.Scale(10) + chartH + GC.Scale(6) + notesH + GC.Scale(8))

	block.Paint = function(_, w, h)
		local cur = entry.q
		GC.DrawNotchedRect(0, 0, w, h, Color(15, 11, 10, 180))
		GC.DrawNotchedBorder(0, 0, w, h, GC.colors.redLine, GC.Scale(2))

		local pad = GC.Scale(16)
		GC.DrawText(
			string.format("%02d", index),
			GC.GetFont("disp", 22),
			pad,
			GC.Scale(12),
			GC.colors.redDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		GC.DrawText(
			EllipsizeText(cur.text != "" and cur.text or "—", GC.GetFont("cond", 18), w - pad * 2 - GC.Scale(50)),
			GC.GetFont("cond", 18),
			pad + GC.Scale(44),
			GC.Scale(15),
			GC.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		GC.DrawText(
			cur.typeCode or "",
			GC.GetFont("aur", 11),
			w - pad,
			GC.Scale(16),
			GC.colors.redMid,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)

		if (cur.notes and #cur.notes > 0) then
			local x = pad
			local ny = headerH + statH + GC.Scale(10) + chartH + GC.Scale(8)
			local font = GC.GetFont("cond", 15)
			for _, note in ipairs(cur.notes) do
				local text = note.k.." · "
				GC.DrawText(text, font, x, ny, GC.colors.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
				surface.SetFont(font)
				x = x + surface.GetTextSize(text)
				GC.DrawText(tostring(note.v), font, x, ny, GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
				x = x + surface.GetTextSize(tostring(note.v)) + GC.Scale(22)
			end
		end
	end

	entry.cards = {}
	local specs = CardSpecs(q)
	for i = 1, 3 do
		local card = block:Add("ixGratuaStatCard")
		card:SetData(specs[i][1], specs[i][2], specs[i][3])
		entry.cards[i] = card
	end

	entry.chart = block:Add("ixSurveyChart")
	entry.chart.staff = self.staff
	entry.chart:SetResults(q)

	block.PerformLayout = function(_, w, h)
		local gap = GC.Scale(10)
		local cardW = (w - gap * 2) / 3
		for i = 1, 3 do
			entry.cards[i]:SetPos((i - 1) * (cardW + gap), headerH)
			entry.cards[i]:SetSize(cardW, statH)
		end
		entry.chart:SetPos(GC.Scale(8), headerH + statH + GC.Scale(10))
		entry.chart:SetSize(w - GC.Scale(16), chartH)
	end

	return entry
end

function STACK:UpdateBlock(entry, q)
	entry.q = q
	entry.chart:SetResults(q)
	local specs = CardSpecs(q)
	for i = 1, 3 do
		entry.cards[i]:SetData(specs[i][1], specs[i][2], specs[i][3])
	end
end

function STACK:AddCommentsBlock(comments)
	local head = self.scroll:Add("EditablePanel")
	head:Dock(TOP)
	head:DockMargin(0, GC.Scale(6), 0, GC.Scale(8))
	head:SetTall(GC.Scale(28))
	head.Paint = function(_, w, h)
		GC.DrawText(
			L("surveyCommentsS", #comments),
			GC.GetFont("cond", 15),
			0,
			h - GC.Scale(6),
			GC.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_BOTTOM
		)
		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, h - GC.Scale(2), w, GC.Scale(2))
	end

	for _, comment in ipairs(comments) do
		local font = GC.GetFont("body", 17)
		local row = self.scroll:Add("EditablePanel")
		row:Dock(TOP)
		row:DockMargin(0, 0, 0, GC.Scale(8))

		row.PerformLayout = function(p, w)
			local lines = GC.WrapText(comment.text, font, w - GC.Scale(28))
			surface.SetFont(font)
			local _, lineH = surface.GetTextSize("Wg")
			p.lines = lines
			p.lineH = lineH
			p:SetTall(GC.Scale(28) + #lines * lineH + GC.Scale(10))
		end
		row.Paint = function(p, w, h)
			GC.DrawNotchedRect(0, 0, w, h, Color(15, 11, 10, 150))
			surface.SetDrawColor(GC.colors.redLine)
			surface.DrawRect(0, 0, GC.Scale(3), h)
			GC.DrawText(
				comment.name,
				GC.GetFont("cond", 14),
				GC.Scale(14),
				GC.Scale(8),
				GC.colors.red,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)

			for i, line in ipairs(p.lines or {}) do
				GC.DrawText(
					line,
					font,
					GC.Scale(14),
					GC.Scale(28) + (i - 1) * (p.lineH or 0),
					GC.colors.txDim,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_TOP
				)
			end
		end
	end
end

function STACK:ParticipantLines(results, w)
	local font = GC.GetFont("cond", 16)
	surface.SetFont(font)
	local _, lineH = surface.GetTextSize("Wg")

	local text
	if (results.anonymous) then
		text = L("surveyTheSurveyIsAnonymousThe")
	elseif (results.participants and #results.participants > 0) then
		text = table.concat(results.participants, "   ·   ")
	else
		text = L("surveyNobodyHasAnsweredYet")
	end
	return GC.WrapText(text, font, w - GC.Scale(32)), lineH
end

function STACK:AddParticipantsBlock(results)
	local block = self.scroll:Add("EditablePanel")
	block:Dock(TOP)
	block:DockMargin(0, GC.Scale(6), 0, GC.Scale(8))

	local entry = {block = block, results = results}
	self.partEntry = entry

	block.PerformLayout = function(p, w)
		entry.lines, entry.lineH = self:ParticipantLines(entry.results, w)
		p:SetTall(GC.Scale(38) + math.max(1, #entry.lines) * entry.lineH + GC.Scale(12))
	end
	block.Paint = function(p, w, h)
		GC.DrawNotchedRect(0, 0, w, h, Color(15, 11, 10, 180))
		GC.DrawNotchedBorder(0, 0, w, h, GC.colors.redLine, GC.Scale(2))

		local cur = entry.results
		local n = cur.participants and #cur.participants or 0
		GC.DrawText(
			L("surveyParticipantsS", n),
			GC.GetFont("cond", 15),
			GC.Scale(16),
			GC.Scale(13),
			GC.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		GC.DrawText(
			L("surveySSAnswered", cur.total, cur.recipients),
			GC.GetFont("cond", 13),
			w - GC.Scale(16),
			GC.Scale(15),
			GC.colors.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)

		local font = GC.GetFont("cond", 16)
		for i, line in ipairs(entry.lines or {}) do
			GC.DrawText(
				line,
				font,
				GC.Scale(16),
				GC.Scale(40) + (i - 1) * (entry.lineH or 0),
				GC.colors.txDim,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
		end
	end

	block:InvalidateLayout(true)
end

function STACK:UpdateParticipants(results)
	if (!self.partEntry or !IsValid(self.partEntry.block)) then return end
	self.partEntry.results = results
	self.partEntry.block:InvalidateLayout(true)
end

function STACK:SetResults(results)
	local qs = results.questions or {}
	local comments = results.comments or {}

	local same = #self.entries == #qs and self.commentCount == #comments
	if (same) then
		for i, q in ipairs(qs) do
			if (self.entries[i].q.id != q.id) then
				same = false
				break
			end
		end
	end

	if (same) then
		for i, q in ipairs(qs) do self:UpdateBlock(self.entries[i], q) end
		if (self.partEntry) then
			self:UpdateParticipants(results)
		end
		return
	end

	self.scroll:Clear()
	self.entries = {}
	self.partEntry = nil
	self.commentCount = #comments

	for i, q in ipairs(qs) do
		local entry = self:AddQuestionBlock(i, q)
		self.entries[i] = entry
		ix.survey.FadeIn(entry.block, math.min((i - 1) * 0.05, 0.4), 0.26)
	end

	if (self.staff) then
		self:AddParticipantsBlock(results)
	end

	if (#comments > 0) then
		self:AddCommentsBlock(comments)
	end
end

vgui.Register("ixSurveyResultStack", STACK, "EditablePanel")

local PANEL = {}

function PANEL:Init()
	self.list = {}
	self.rows = {}

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:MakePopup()

	self.header = self:Add("EditablePanel")
	self.header:Dock(TOP)
	self.header:SetTall(GC.Scale(120))
	self.header:DockMargin(GC.ScaleW(96), GC.Scale(64), GC.ScaleW(96), 0)
	self.header.Paint = function(_, w, h)
		GC.DrawText(L("surveyHqAnalytics"), GC.GetFont("cond", 14), 0, GC.Scale(6), GC.colors.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		GC.DrawGlowText(
			L("surveySurveyResults"),
			GC.GetFont("disp", 44),
			GC.GetFont("disp", 44, 22),
			0,
			GC.Scale(26),
			GC.colors.red,
			GC.colors.redGlow,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		GC.DrawText(
			"SURVEY RESULTS · LIVE TALLY",
			GC.GetFont("aur", 12),
			0,
			GC.Scale(86),
			GC.colors.redMid,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, h - GC.Scale(2), w, GC.Scale(2))
	end

	self.close = self:Add("ixGratuaButton")
	self.close:SetActiveText(L("codexClose"))
	self.close:SetButtonStyle("outline")
	self.close:SetAccent(GC.colors.red)
	self.close:SizeToContents()
	self.close.DoClick = function() self:Close() end

	local body = self:Add("EditablePanel")
	body:Dock(FILL)
	body:DockMargin(GC.ScaleW(96), GC.Scale(14), GC.ScaleW(96), GC.Scale(50))

	self.listScroll = body:Add("ixGratuaScroll")
	self.listScroll:Dock(LEFT)
	self.listScroll:SetWide(GC.Scale(520))
	self.listScroll:DockMargin(0, 0, GC.ScaleW(36), 0)

	self.detail = body:Add("EditablePanel")
	self.detail:Dock(FILL)
	self.detail.Paint = function(_, w, h) self:PaintDetail(w, h) end

	self:BuildDetail()

	self:SetAlpha(0)
	self:AlphaTo(255, 0.28, 0)
end

function PANEL:SetList(list)
	self.list = list or {}
	self:BuildList()

	if (self.list[1]) then
		self:Select(self.list[1].id)
	end
end

function PANEL:BuildList()
	self.listScroll:Clear()
	self.rows = {}

	for _, summary in ipairs(self.list) do
		local id = summary.id
		local row = self.listScroll:Add("EditablePanel")
		row:Dock(TOP)
		row:DockMargin(0, 0, 0, GC.Scale(8))
		row:SetTall(GC.Scale(72))
		row:SetCursor("hand")
		row.summary = summary
		row.hoverFrac = 0
		row.OnMousePressed = function() self:Select(id) end
		row.Paint = function(p, w, h)
			local selected = self.selected == id
			p.hoverFrac = Lerp(FrameTime() * HOVER_SPEED, p.hoverFrac, p:IsHovered() and 1 or 0)
			local lit = math.max(selected and 1 or 0, p.hoverFrac)

			GC.DrawNotchedRect(0, 0, w, h, selected and GC.colors.redGhost or Color(15, 11, 10, 170))
			if (!selected and p.hoverFrac > 0.01) then
				GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.redGhost, 200 * p.hoverFrac))
			end
			GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(GC.colors.red, Lerp(lit, 80, 255)), GC.Scale(2))

			local pad = GC.Scale(16)
			draw.NoTexture()
			surface.SetDrawColor(summary.active and GC.colors.red or GC.colors.txFaint)
			surface.DrawTexturedRectRotated(pad + GC.Scale(4), GC.Scale(20), GC.Scale(9), GC.Scale(9), 45)

			GC.DrawText(
				EllipsizeText(summary.title, GC.GetFont("cond", 19), w - pad * 2 - GC.Scale(140)),
				GC.GetFont("cond", 19),
				pad + GC.Scale(20),
				GC.Scale(14),
				GC.colors.tx,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
			GC.DrawText(
				(summary.questions or 1).." QUESTIONS · "..(summary.active and "ACTIVE" or "CLOSED"),
				GC.GetFont("aur", 11),
				pad + GC.Scale(20),
				GC.Scale(40),
				summary.active and GC.colors.red or GC.colors.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
			GC.DrawText(
				summary.responses.." / "..summary.recipients,
				GC.GetFont("disp", 24),
				w - pad,
				GC.Scale(22),
				GC.colors.tx,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end
		self.rows[id] = row
	end

	if (#self.list == 0) then
		local note = self.listScroll:Add("EditablePanel")
		note:Dock(TOP)
		note:SetTall(GC.Scale(60))
		note.Paint = function(_, w, h)
			GC.DrawText(
				L("surveyNoSurveysYet"),
				GC.GetFont("cond", 18),
				0,
				h * 0.5,
				GC.colors.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end
	end

	ix.survey.StaggerChildren(self.listScroll, 0.03, 0.45)
end

function PANEL:Select(id)
	if (self.selected and self.selected != id) then
		netstream.Start("ixSurveyUnwatch", self.selected)
	end

	self.selected = id
	self.curResults = nil
	netstream.Start("ixSurveyWatch", id)
end

function PANEL:OnResults(id, results)
	if (id != self.selected) then return end

	if (self._shownDetailId != id) then
		self._shownDetailId = id
		ix.survey.FadeIn(self.statRow, 0, 0.22)
	end

	self.curResults = results
	self:UpdateDetail(results)

	local row = self.rows[id]
	if (IsValid(row)) then
		row.summary.responses = results.total
		row.summary.active = results.active
	end
end

function PANEL:BuildDetail()
	self.statRow = self.detail:Add("EditablePanel")
	self.statRow:Dock(TOP)
	self.statRow:SetTall(GC.Scale(92))
	self.statRow:DockMargin(0, GC.Scale(96), 0, GC.Scale(12))

	self.cards = {}
	for i = 1, 3 do
		local card = self.statRow:Add("ixGratuaStatCard")
		card:Dock(LEFT)
		card:DockMargin(i == 1 and 0 or GC.Scale(12), 0, 0, 0)
		self.cards[i] = card
	end
	self.statRow.PerformLayout = function(p, w)
		local gap = GC.Scale(12)
		local cardW = (w - gap * 2) / 3
		for i = 1, 3 do self.cards[i]:SetWide(cardW) end
	end

	local controls = self.detail:Add("EditablePanel")
	controls:Dock(BOTTOM)
	controls:SetTall(GC.Scale(50))

	self.endBtn = controls:Add("ixGratuaButton")
	self.endBtn:Dock(LEFT)
	self.endBtn:SetWide(GC.Scale(200))
	self.endBtn:DockMargin(0, 0, GC.Scale(12), 0)
	self.endBtn:SetActiveText(L("surveyEndSurvey"))
	self.endBtn:SetButtonStyle("solid")
	self.endBtn:SetAccent(GC.colors.amber)
	self.endBtn.DoClick = function()
		if (self.selected) then
			netstream.Start("ixSurveyEnd", self.selected)
		end
	end

	self.delBtn = controls:Add("ixGratuaButton")
	self.delBtn:Dock(LEFT)
	self.delBtn:SetWide(GC.Scale(170))
	self.delBtn:SetActiveText(L("gcDelete"))
	self.delBtn:SetButtonStyle("outline")
	self.delBtn:SetAccent(GC.colors.red)
	self.delBtn.DoClick = function() self:DeleteSelected() end

	self.cloneBtn = controls:Add("ixGratuaButton")
	self.cloneBtn:Dock(LEFT)
	self.cloneBtn:SetWide(GC.Scale(240))
	self.cloneBtn:DockMargin(GC.Scale(12), 0, 0, 0)
	self.cloneBtn:SetActiveText(L("surveyUseAsABase"))
	self.cloneBtn:SetButtonStyle("outline")
	self.cloneBtn:SetAccent(GC.colors.cyan)
	self.cloneBtn.DoClick = function()
		if (!self.selected) then return end
		netstream.Start("ixSurveyClone", self.selected)
		self:Close()
	end

	self.stack = self.detail:Add("ixSurveyResultStack")
	self.stack:SetStaff(true)
	self.stack:Dock(FILL)
	self.stack:DockMargin(0, 0, 0, GC.Scale(12))
end

function PANEL:UpdateDetail(results)
	self.cards[1]:SetData(L("surveyAnswers"), results.total.." / "..results.recipients, "cyan")

	local reach = results.recipients > 0 and (math.Round(results.total / results.recipients * 100).."%") or "—"
	self.cards[2]:SetData(L("surveyReach"), reach, "amber")
	self.cards[3]:SetData(L("surveyQuestions"), tostring(#(results.questions or {})), "green")

	self.endBtn:SetVisible(results.active)
	self.stack:SetResults(results)
end

function PANEL:PaintDetail(w, h)
	local results = self.curResults
	if (!results) then
		GC.DrawText(
			self.selected and L("surveyLoading") or L("surveySelectASurveyOnThe"),
			GC.GetFont("cond", 20),
			w * 0.5,
			GC.Scale(40),
			GC.colors.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)
		return
	end

	GC.DrawText(
		EllipsizeText(results.title or "", GC.GetFont("disp", 30), w),
		GC.GetFont("disp", 30),
		0,
		0,
		GC.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		L(
			"surveySSQuestions",
			(results.active and L("surveyActive") or L("storyAdminPhaseClosed")),
			#(results.questions or {})
		),
		GC.GetFont("cond", 16),
		0,
		GC.Scale(42),
		GC.colors.redMid,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:DeleteSelected()
	local id = self.selected
	if (!id) then return end

	netstream.Start("ixSurveyDelete", id)
	if (IsValid(self.rows[id])) then
		ix.survey.FadeOutRemove(self.rows[id], 0.18)
		self.rows[id] = nil
	end

	for i = #self.list, 1, -1 do
		if (self.list[i].id == id) then
			table.remove(self.list, i)
		end
	end

	self.selected = nil
	self._shownDetailId = nil
	self.curResults = nil
	if (self.list[1]) then
		self:Select(self.list[1].id)
	end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(10, 8, 7, 244)
	surface.DrawRect(0, 0, w, h)
	GC.DrawScanlines(0, 0, w, h, 8)
end

function PANEL:PaintOver(w, h)
	local tip = ix.survey.hoverTip
	if (!tip or CurTime() - tip.t > 0.12) then return end

	local pad = GC.Scale(12)
	local titleFont = GC.GetFont("cond", 15)
	local lineFont = GC.GetFont("cond", 16)

	surface.SetFont(titleFont)
	local boxW = surface.GetTextSize(tip.title)
	surface.SetFont(lineFont)
	local _, lineH = surface.GetTextSize("Wg")
	for _, line in ipairs(tip.lines) do
		boxW = math.max(boxW, surface.GetTextSize(line))
	end
	boxW = boxW + pad * 2
	local boxH = pad + lineH + GC.Scale(6) + #tip.lines * lineH + pad

	local mx, my = gui.MousePos()
	local x = mx + GC.Scale(18)
	local y = my + GC.Scale(18)
	if (x + boxW > w) then
		x = mx - boxW - GC.Scale(18)
	end

	if (y + boxH > h) then
		y = h - boxH - GC.Scale(8)
	end
	x = math.max(GC.Scale(8), x)
	y = math.max(GC.Scale(8), y)

	GC.DrawNotchedRect(x, y, boxW, boxH, Color(12, 9, 8, 252))
	GC.DrawNotchedBorder(x, y, boxW, boxH, GC.colors.red, GC.Scale(2))
	GC.DrawText(tip.title, titleFont, x + pad, y + pad, GC.colors.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	for i, line in ipairs(tip.lines) do
		GC.DrawText(
			line,
			lineFont,
			x + pad,
			y + pad + lineH + GC.Scale(6) + (i - 1) * lineH,
			GC.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end
end

function PANEL:PerformLayout(w, h)
	if (IsValid(self.close)) then
		self.close:SetPos(w - GC.ScaleW(96) - self.close:GetWide(), GC.Scale(74))
	end
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:Close()
	end
end

function PANEL:OnRemove()
	if (self.selected) then
		netstream.Start("ixSurveyUnwatch", self.selected)
	end

	if (ix.gui.surveyResults == self) then
		ix.gui.surveyResults = nil
	end
end

function PANEL:Close()
	if (self.closing) then return end
	self.closing = true
	ix.survey.FadeOutRemove(self, 0.2)
end

vgui.Register("ixSurveyResults", PANEL, "EditablePanel")
