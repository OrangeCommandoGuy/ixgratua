local GC = ix.gratua

local PANEL = {}

function PANEL:Init()
	self.queue = {}
	self.current = nil

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:SetMouseInputEnabled(true)
	self:MakePopup()

	self:SetAlpha(0)
	self:AlphaTo(255, 0.25, 0)
end

function PANEL:StageWidth()
	return math.min(GC.ScaleW(640), ScrW() * 0.54)
end

function PANEL:Enqueue(payload)
	for _, item in ipairs(self.queue) do
		if (item.id == payload.id) then return end
	end

	if (self.current and self.current.id == payload.id) then return end

	self.queue[#self.queue + 1] = payload
	if (!self.current) then
		self:ShowNext()
	end
end

function PANEL:ShowNext()
	local payload = table.remove(self.queue, 1)
	if (!payload) then
		self:Finish()
		return
	end

	local survey = ix.survey.New(payload)
	self.current = {
		id = payload.id,
		survey = survey,
		state = "active",
		endTime = survey:GetTimer() > 0 and (CurTime() + survey:GetTimer()) or nil
	}

	self:SetKeyboardInputEnabled(survey:AllowsComment())
	self:BuildStage()
end

function PANEL:Finish()
	self.current = nil
	if (ix.gui.surveyPoll == self) then
		ix.gui.surveyPoll = nil
	end
	self:SetMouseInputEnabled(false)
	self:AlphaTo(0, 0.2, 0, function()
		if (IsValid(self)) then
			self:Remove()
		end
	end)
end

function PANEL:Advance()
	if (self._advancing) then return end
	self._advancing = true

	local function Go()
		self._advancing = false
		if (IsValid(self.stage)) then
			self.stage:Remove()
			self.stage = nil
		end

		if (IsValid(self.outcome)) then
			self.outcome:Remove()
			self.outcome = nil
		end
		self.current = nil
		self:ShowNext()
	end

	local vis
	if (IsValid(self.outcome) and self.outcome:IsVisible()) then
		vis = self.outcome
	elseif (IsValid(self.stage) and self.stage:IsVisible()) then
		vis = self.stage
	end

	if (vis) then
		vis:AlphaTo(0, 0.16, 0, Go)
	else
		Go()
	end
end

function PANEL:BuildStage()
	if (IsValid(self.stage)) then
		self.stage:Remove()
	end

	local cur = self.current
	local sw = self:StageWidth()

	self.stage = self:Add("EditablePanel")
	self.stage:SetWide(sw)

	self.scroll = self.stage:Add("ixGratuaScroll")
	self.scroll:SetWide(sw)
	self.scroll:SetPos(0, 0)

	self.card = self.scroll:Add("ixSurveyCard")
	self.card:Dock(TOP)
	self.card.OnHeightChanged = function() self:LayoutStage() end
	self.card:SetSurvey(cur.survey, true)

	self.btnRow = self.stage:Add("EditablePanel")
	self.btnRow:SetWide(sw)
	self.btnRow:SetTall(GC.Scale(56))

	if (!cur.survey:IsRequired()) then
		local later = self.btnRow:Add("ixGratuaButton")
		later:Dock(LEFT)
		later:SetWide(GC.Scale(170))
		later:DockMargin(0, 0, GC.Scale(12), 0)
		later:SetActiveText(L("surveyLater"))
		later:SetButtonStyle("outline")
		later:SetAccent(GC.colors.red)
		later.DoClick = function() self:Advance() end
	end

	local submit = self.btnRow:Add("ixGratuaButton")
	submit:Dock(FILL)
	submit:SetActiveText(L("surveyAnswer"))
	submit:SetButtonStyle("solid")
	submit:SetAccent(GC.colors.green)
	submit.DoClick = function() self:Submit() end

	self:LayoutStage()

	self.stage:SetAlpha(0)
	self.stage:AlphaTo(255, 0.24, 0)
	self.card:PlayIntro()
end

function PANEL:LayoutStage()
	if (!IsValid(self.stage)) then return end

	local sw = self.stage:GetWide()
	local cardH = IsValid(self.card) and self.card:GetTall() or GC.Scale(120)
	local scrollH = math.Clamp(cardH, GC.Scale(120), ScrH() * 0.64)

	self.scroll:SetSize(sw, scrollH)
	self.btnRow:SetPos(0, scrollH + GC.Scale(14))

	local total = scrollH + GC.Scale(14) + self.btnRow:GetTall()
	self.stage:SetTall(total)
	self.stage:SetPos((ScrW() - sw) * 0.5, math.max(GC.ScaleH(64), (ScrH() - total) * 0.5))
end

function PANEL:Submit()
	local cur = self.current
	if (!cur or cur.state != "active") then return end

	if (cur.survey:IsRequired() and !self.card:AllAnswered()) then
		self.warnUntil = CurTime() + 1.6
		return
	end

	local answers = self.card:GetAnswers()
	if (next(answers) == nil) then
		self.warnUntil = CurTime() + 1.6
		return
	end

	cur.state = "sent"
	netstream.Start("ixSurveyRespond", cur.id, answers, self.card:GetComment())
	self:ShowAccepted()
end

function PANEL:ShowAccepted()
	local cur = self.current
	if (IsValid(self.stage)) then
		self.stage:SetVisible(false)
	end
	cur.state = "accepted"
	self.acceptedAt = CurTime()

	local delay = cur.survey:ShowsResults() and 8 or 1.4
	timer.Simple(delay, function()
		if (IsValid(self) and self.current == cur and cur.state == "accepted") then
			self:Advance()
		end
	end)
end

function PANEL:OnAck(id, ok, reason)
	local cur = self.current
	if (!cur or cur.id != id) then return end

	if (!ok) then
		cur.state = "active"
		self.warnUntil = CurTime() + 1.6
		if (reason == "closed" or reason == "duplicate") then
			self:Advance()
		end
	end
end

function PANEL:OnSurveyClosed(id)
	for i = #self.queue, 1, -1 do
		if (self.queue[i].id == id) then
			table.remove(self.queue, i)
		end
	end

	local cur = self.current
	if (cur and cur.id == id and cur.state != "accepted") then
		self:Advance()
	end
end

function PANEL:ShowOutcome(id, results)
	local cur = self.current
	if (!cur or cur.id != id) then return end

	cur.state = "outcome"
	if (IsValid(self.stage)) then
		self.stage:SetVisible(false)
	end

	if (IsValid(self.outcome)) then
		self.outcome:Remove()
	end

	local sw = self:StageWidth()
	local panel = self:Add("EditablePanel")
	self.outcome = panel
	panel:SetWide(sw)
	panel:SetTall(math.min(ScrH() * 0.62, GC.Scale(620)))
	panel:SetPos((ScrW() - sw) * 0.5, math.max(GC.ScaleH(64), (ScrH() - panel:GetTall()) * 0.5))
	panel.Paint = function(_, w, h)
		GC.DrawNotchedRect(0, 0, w, h, Color(15, 11, 10, 244))
		GC.DrawNotchedBorder(0, 0, w, h, GC.colors.red, GC.Scale(2))
		GC.DrawText(
			L("surveySurveyResult"),
			GC.GetFont("cond", 15),
			GC.Scale(22),
			GC.Scale(18),
			GC.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		GC.DrawText(
			L("surveyVotesS", (results.total or 0)),
			GC.GetFont("cond", 15),
			w - GC.Scale(22),
			GC.Scale(18),
			GC.colors.txDim,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)
		GC.DrawText(
			"ESC · CLOSE",
			GC.GetFont("aur", 11),
			w * 0.5,
			h - GC.Scale(14),
			GC.colors.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_BOTTOM
		)
	end

	local stack = panel:Add("ixSurveyResultStack")
	stack:Dock(FILL)
	stack:DockMargin(GC.Scale(16), GC.Scale(44), GC.Scale(16), GC.Scale(28))
	stack:SetResults(results)

	ix.survey.FadeIn(panel, 0, 0.3)

	timer.Simple(9, function()
		if (IsValid(self) and self.current == cur and cur.state == "outcome") then
			self:Advance()
		end
	end)
end

function PANEL:Think()
	local cur = self.current
	if (!cur) then return end

	if (cur.endTime and cur.state == "active") then
		local left = math.max(0, math.ceil(cur.endTime - CurTime()))
		if (IsValid(self.card)) then
			self.card:SetTimerText(L("mgSs", left))
		end

		if (left <= 0) then
			self:Advance()
		end
	end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(6, 5, 5, 150)
	surface.DrawRect(0, 0, w, h)

	local cur = self.current
	if (cur and cur.state == "accepted") then
		local t = math.Clamp((CurTime() - (self.acceptedAt or 0)) / 0.4, 0, 1)
		local e = 1 - (1 - t) * (1 - t) * (1 - t)
		local y = h * 0.42 + (1 - e) * GC.Scale(26)
		GC.DrawGlowText(
			L("surveyAnswerAccepted"),
			GC.GetFont("disp", 52),
			GC.GetFont("disp", 52, 26),
			w * 0.5,
			y,
			GC.WithAlpha(GC.colors.green, 255 * e),
			GC.WithAlpha(GC.colors.green, 120 * e),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		GC.DrawText(
			"RESPONSE RECORDED",
			GC.GetFont("aur", 13),
			w * 0.5,
			y + GC.Scale(46),
			GC.WithAlpha(GC.colors.greenDim, 255 * e),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	if (self.warnUntil and self.warnUntil > CurTime()) then
		local cur2 = self.current
		local msg = (cur2 and cur2.survey:IsRequired()) and L("surveyAnswerAllTheQuestions") or L("surveySelectAnAnswer")
		GC.DrawText(msg, GC.GetFont("cond", 18), w * 0.5, GC.Scale(48), GC.colors.amber, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end

function PANEL:OnKeyCodePressed(key)
	if (key != KEY_ESCAPE) then return end

	local cur = self.current
	if (!cur) then return end

	if (cur.state == "outcome" or (cur.state == "active" and !cur.survey:IsRequired())) then
		self:Advance()
	end
end

vgui.Register("ixSurveyPoll", PANEL, "EditablePanel")
