local GC = ix.gratua

local PANEL = {}

local function Ellipsize(text, font, maxW)
	if (GC.editor and GC.editor.Ellipsize) then return GC.editor.Ellipsize(text, font, maxW) end

	return text
end

function PANEL:Init()
	self.tag = L("surveyGameMasterSurvey")
	self.titleText = L("surveySurvey")
	self.questionControls = {}
	self.blocks = {}
	self.timerText = nil
end

function PANEL:GetComment()
	return IsValid(self.comment) and self.comment:GetValue() or ""
end

function PANEL:SetTimerText(text)
	self.timerText = text
end

function PANEL:GetQuestionCount() return #self.questionControls end

function PANEL:GetAnswers()
	local out = {}
	for _, qc in ipairs(self.questionControls) do
		local answer = qc.control:GetAnswer()
		if (answer != nil) then
			out[qc.question:GetID()] = answer
		end
	end

	return out
end

function PANEL:AllAnswered()
	for _, qc in ipairs(self.questionControls) do
		if (qc.control:GetAnswer() == nil) then return false end
	end
	return true
end

function PANEL:SetSurvey(survey, bInteractive)
	self.survey = survey
	self.interactive = bInteractive and true or false
	self.tag = survey.tag or self.tag
	self.titleText = survey:GetTitle()
	self.authorName = survey:GetAuthorName()

	for _, qc in ipairs(self.questionControls) do
		if (IsValid(qc.control)) then
			qc.control:Remove()
		end
	end

	self.questionControls = {}

	for _, question in ipairs(survey:GetQuestions()) do
		local control = self:Add("ixSurveyControl")
		control:SetQuestion(question)
		control:SetInteractive(self.interactive)
		if (self.OnAnswerChanged) then
			control.OnAnswered = function() self:OnAnswerChanged() end
		end

		self.questionControls[#self.questionControls + 1] = {question = question, control = control}
	end

	if (IsValid(self.comment)) then
		self.comment:Remove()
		self.comment = nil
	end

	if (survey:AllowsComment()) then
		self.comment = self:Add("ixGratuaField")
		self.comment:SetLabel(L("surveyCommentOptional"))
		self.comment:GetEntry():SetEditable(self.interactive)
	end

	self.anon = survey:IsAnonymous()
	self:InvalidateLayout(true)
end

function PANEL:PlayIntro()
	self.introStart = CurTime()
	for i, qc in ipairs(self.questionControls) do
		if (IsValid(qc.control)) then
			qc.control:SetAlpha(0)
			qc.control:AlphaTo(255, 0.3, 0.05 + (i - 1) * 0.07)
		end
	end

	if (IsValid(self.comment)) then
		self.comment:SetAlpha(0)
		self.comment:AlphaTo(255, 0.3, 0.05 + #self.questionControls * 0.07)
	end
end

function PANEL:PerformLayout(w, h)
	if (!self.survey or w < GC.Scale(50)) then return end

	local pad = GC.Scale(26)
	local hdr = GC.Scale(54)
	local innerW = w - pad * 2

	local titleFont = GC.GetFont("disp", 30)
	surface.SetFont(titleFont)
	local _, titleH = surface.GetTextSize("Wg")

	local qFont = GC.GetFont("cond", 21)
	surface.SetFont(qFont)
	local _, lineH = surface.GetTextSize("Wg")

	self.blocks = {}
	local y = hdr + GC.Scale(20)
	self.titleY = y
	y = y + titleH + GC.Scale(16)

	for i, qc in ipairs(self.questionControls) do
		local block = {
			index = i,
			lines = GC.WrapText(qc.question:GetText(), qFont, innerW - GC.Scale(44)),
			lineH = lineH
		}
		block.headY = y
		block.textY = y + GC.Scale(4)
		local textH = math.max(1, #block.lines) * lineH
		local controlY = block.textY + textH + GC.Scale(14)

		qc.control:SetPos(pad, controlY)
		qc.control:SetWide(innerW)
		qc.control:SetTall(qc.control:GetDesiredHeight())

		block.bottom = controlY + qc.control:GetTall()
		self.blocks[i] = block
		y = block.bottom + GC.Scale(26)
	end

	if (IsValid(self.comment)) then
		self.comment:SetPos(pad, y)
		self.comment:SetWide(innerW)
		self.comment:SetTall(GC.Scale(94))
		y = y + GC.Scale(94) + GC.Scale(8)
	end

	if (self.anon) then
		self.anonY = y
		y = y + GC.Scale(26)
	else
		self.anonY = nil
	end

	y = y + GC.Scale(20)

	if (math.abs(self:GetTall() - y) > 1) then
		self:SetTall(y)
		if (self.OnHeightChanged) then
			self:OnHeightChanged(y)
		end
	end
end

function PANEL:Paint(w, h)
	local c = GC.colors

	GC.DrawNotchedRect(0, 0, w, h, Color(15, 11, 10, 240))
	GC.DrawNotchedBorder(0, 0, w, h, c.red, GC.Scale(2))

	surface.SetDrawColor(c.red)
	surface.DrawRect(0, 0, GC.Scale(6), h)

	local hdr = GC.Scale(54)
	surface.SetDrawColor(c.red)
	surface.DrawRect(0, hdr, w, GC.Scale(2))

	local pad = GC.Scale(26)
	local tagFont = GC.GetFont("cond", 13)
	GC.DrawText(self.tag, tagFont, pad, hdr * 0.5, c.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	surface.SetFont(tagFont)
	local tagW = surface.GetTextSize(self.tag)
	local authorX = pad + tagW + GC.Scale(16)
	local authorRight = self.timerText and (w - pad - GC.Scale(80)) or (w - pad)
	local authorFont = GC.GetFont("cond", 14)
	GC.DrawText(
		ix.gratua.editor.Ellipsize(
			L("surveyFromS", (self.authorName or "GM")),
			authorFont,
			math.max(GC.Scale(40), authorRight - authorX)
		),
		authorFont,
		authorX,
		hdr * 0.5,
		c.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	if (self.timerText) then
		local tx = w - pad
		GC.DrawText(self.timerText, GC.GetFont("disp", 24), tx, hdr * 0.5, c.red, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		draw.NoTexture()
		surface.SetDrawColor(c.red)
		surface.DrawTexturedRectRotated(tx - GC.Scale(64), hdr * 0.5, GC.Scale(8), GC.Scale(8), 45)
	end

	local function Fade(col, a) return GC.WithAlpha(col, (col.a or 255) * a) end

	local titleA, titleOff = ix.survey.Intro(self.introStart, 0, 0.3)
	GC.DrawText(
		Ellipsize(self.titleText, GC.GetFont("disp", 30), w - pad * 2),
		GC.GetFont("disp", 30),
		pad,
		(self.titleY or hdr) + titleOff,
		Fade(c.tx, titleA),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local qFont = GC.GetFont("cond", 21)
	local numFont = GC.GetFont("disp", 20)
	for _, block in ipairs(self.blocks) do
		local ba, boff = ix.survey.Intro(self.introStart, 0.05 + (block.index - 1) * 0.07, 0.32)

		if (block.index > 1) then
			surface.SetDrawColor(Fade(c.redLine, ba))
			surface.DrawRect(pad, block.headY - GC.Scale(13) + boff, w - pad * 2, math.max(1, GC.Scale(1)))
		end

		GC.DrawText(
			string.format("%02d", block.index),
			numFont,
			pad,
			block.textY + boff,
			Fade(c.redDim, ba),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		for i, line in ipairs(block.lines) do
			GC.DrawText(
				line,
				qFont,
				pad + GC.Scale(44),
				block.textY + (i - 1) * block.lineH + boff,
				Fade(c.txDim, ba),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
		end
	end

	if (self.anonY) then
		local aa = ix.survey.Intro(self.introStart, 0.05 + #self.blocks * 0.07, 0.3)
		draw.NoTexture()
		surface.SetDrawColor(Fade(c.red, aa))
		surface.DrawTexturedRectRotated(pad + GC.Scale(6), self.anonY + GC.Scale(8), GC.Scale(11), GC.Scale(11), 45)
		GC.DrawText(
			L("surveyAnonymousAnswer"),
			GC.GetFont("cond", 16),
			pad + GC.Scale(20),
			self.anonY,
			Fade(c.txFaint, aa),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end
end

vgui.Register("ixSurveyCard", PANEL, "EditablePanel")
