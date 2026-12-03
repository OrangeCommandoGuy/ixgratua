local GC = ix.gratua

local PANEL = {}

function PANEL:Init()
	self.def = {
		title = L("surveyFeedback"),
		questions = {
			{
				id = ix.survey.GenerateQuestionID(),
				text = L("surveyHowMuchDidYouEnjoy"),
				type = "scale",
				config = ix.survey.SeedConfig("scale")
			}
		},
		settings = {anon = true, results = true, comment = false, required = false},
		timer = 60,
		audience = "all"
	}

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:MakePopup()

	self.header = self:Add("EditablePanel")
	self.header:Dock(TOP)
	self.header:SetTall(GC.Scale(150))
	self.header:DockMargin(GC.ScaleW(96), GC.Scale(70), GC.ScaleW(96), 0)
	self.header.Paint = function(_, w, h) self:PaintHeader(w, h) end

	self.close = self:Add("ixGratuaButton")
	self.close:SetActiveText(L("codexClose"))
	self.close:SetButtonStyle("outline")
	self.close:SetAccent(GC.colors.red)
	self.close:SizeToContents()
	self.close.DoClick = function() self:Close() end

	local body = self:Add("EditablePanel")
	body:Dock(FILL)
	body:DockMargin(GC.ScaleW(96), GC.Scale(14), GC.ScaleW(96), GC.Scale(60))

	self.scroll = body:Add("ixGratuaScroll")
	self.scroll:Dock(LEFT)
	self.scroll:SetWide(GC.Scale(900))
	self.scroll:DockMargin(0, 0, GC.ScaleW(40), 0)

	self.right = body:Add("EditablePanel")
	self.right:Dock(FILL)
	self:BuildRight()

	self.sent = self:Add("EditablePanel")
	self.sent:SetSize(ScrW(), ScrH())
	self.sent:SetPos(0, 0)
	self.sent:SetVisible(false)
	self.sent.Paint = function(_, w, h) self:PaintSent(w, h) end

	self.sentBack = self.sent:Add("ixGratuaButton")
	self.sentBack:SetActiveText(L("surveyBackToTheBuilder"))
	self.sentBack:SetButtonStyle("solid")
	self.sentBack:SetAccent(GC.colors.red)
	self.sentBack:SizeToContents()
	self.sentBack.DoClick = function() self.sent:SetVisible(false) end

	self:SetAlpha(0)
	self:AlphaTo(255, 0.25, 0)
end

function PANEL:SetContext(context)
	self.context = context or {}

	if (istable(self.context.sample)) then
		self:LoadSample(self.context.sample)
	else
		self.def.timer = tonumber(self.context.defaultTimer) or 60
	end

	self.def.tag = self.context.tag
	self:BuildLeft()
	self:RefreshPreview()
end

function PANEL:LoadSample(sample)
	local questions = {}
	for _, raw in ipairs(istable(sample.questions) and sample.questions or {}) do
		if (istable(raw)) then
			local typeID = ix.survey.types[raw.type] and raw.type or "scale"
			local config = ix.survey.SeedConfig(typeID)
			if (istable(raw.config)) then
				for key, value in pairs(raw.config) do
					config[key] = istable(value) and table.Copy(value) or value
				end
			end

			questions[#questions + 1] = {
				id = ix.survey.GenerateQuestionID(),
				text = tostring(raw.text != nil and raw.text or ""),
				type = typeID,
				config = config
			}
		end
	end

	if (#questions == 0) then
		questions[1] = {
			id = ix.survey.GenerateQuestionID(),
			text = "",
			type = "scale",
			config = ix.survey.SeedConfig("scale")
		}
	end

	local settings = istable(sample.settings) and sample.settings or {}
	self.def = {
		title = tostring(sample.title != nil and sample.title or ""),
		questions = questions,
		settings = {
			anon = settings.anon and true or false,
			results = settings.results and true or false,
			comment = settings.comment and true or false,
			required = settings.required and true or false
		},
		timer = tonumber(sample.timer) or 60,
		audience = ix.survey.audiences[sample.audience] and sample.audience or "all"
	}
end

function PANEL:QueueRebuild()
	if (self._rebuildQueued) then return end
	self._rebuildQueued = true
	timer.Simple(0, function()
		if (!IsValid(self)) then return end
		self._rebuildQueued = false
		self:BuildLeft()
	end)
end

function PANEL:AddQuestion()
	self.def.questions[#self.def.questions + 1] = {
		id = ix.survey.GenerateQuestionID(),
		text = "",
		type = "scale",
		config = ix.survey.SeedConfig("scale")
	}
	self:RefreshPreview()
	self:QueueRebuild()
end

function PANEL:RemoveQuestion(index)
	if (#self.def.questions <= 1) then return end
	table.remove(self.def.questions, index)
	self:RefreshPreview()
	self:QueueRebuild()
end

function PANEL:ChangeType(index, typeID)
	local q = self.def.questions[index]
	if (!q or q.type == typeID) then return end
	q.type = typeID
	q.config = ix.survey.SeedConfig(typeID)
	self:RefreshPreview()
	self:QueueRebuild()
end

function PANEL:RefreshPreview()
	if (!IsValid(self.card)) then return end

	local questions = {}
	for _, q in ipairs(self.def.questions) do
		questions[#questions + 1] = {id = q.id, text = q.text, type = q.type, config = table.Copy(q.config)}
	end

	local survey = ix.survey.New({
		title = self.def.title,
		questions = questions,
		settings = table.Copy(self.def.settings),
		timer = self.def.timer,
		authorName = self.context and self.context.gmName or "GM",
		tag = self.context and self.context.tag or L("surveyGameMasterSurvey")
	})

	self.card:SetSurvey(survey, false)

	if (IsValid(self.recipNum)) then
		self.recipNum:SetText(tostring(self:RecipientCount()))
		self.recipNum:SizeToContents()
	end
end

function PANEL:RecipientCount()
	local counts = self.context and self.context.audiences
	return counts and counts[self.def.audience] or 0
end

function PANEL:AddHeader(ru, code, rightFn)
	local head = self.scroll:Add("EditablePanel")
	head:Dock(TOP)
	head:DockMargin(0, GC.Scale(20), 0, GC.Scale(8))
	head:SetTall(GC.Scale(30))
	head.Paint = function(_, w, h)
		local font = GC.GetFont("cond", 17)
		GC.DrawText(ru, font, 0, h - GC.Scale(7), GC.colors.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
		surface.SetFont(font)
		local tw = surface.GetTextSize(ru)
		GC.DrawText(
			code,
			GC.GetFont("aur", 12),
			tw + GC.Scale(10),
			h - GC.Scale(7),
			GC.colors.redMid,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_BOTTOM
		)
		if (rightFn) then
			GC.DrawText(rightFn(), GC.GetFont("cond", 13), w, h - GC.Scale(7), GC.colors.txFaint, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
		end

		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, h - GC.Scale(2), w, GC.Scale(2))
	end
	return head
end

function PANEL:AddTextField(label, value, onSet, bMulti)
	local field = self.scroll:Add("ixGratuaField")
	field:Dock(TOP)
	field:DockMargin(0, GC.Scale(4), 0, GC.Scale(6))
	field:SetLabel(label)
	if (bMulti) then
		field:SetMultiline(true, 104)
		field:SetTall(GC.Scale(152))
	else
		field:SetTall(GC.Scale(90))
	end

	local entry = field:GetEntry()
	entry:SetText(tostring(value != nil and value or ""))
	entry.OnChange = function(s) onSet(s:GetValue()) end
	entry.OnValueChange = function(s) onSet(s:GetValue()) end
	return field
end

function PANEL:AddNumberRow(label, sub, value, min, max, step, onSet)
	local row = self.scroll:Add("EditablePanel")
	row:Dock(TOP)
	row:DockMargin(0, GC.Scale(4), 0, GC.Scale(6))
	row:SetTall(GC.Scale(74))
	row.Paint = function(_, w)
		GC.DrawText(label, GC.GetFont("cond", 18), 0, GC.Scale(2), GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		if (sub and sub != "") then
			GC.DrawText(sub, GC.GetFont("aur", 11), 0, GC.Scale(22), GC.colors.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		end
	end

	local slider = row:Add("ixGratuaNumberSlider")
	slider:Dock(BOTTOM)
	slider:SetTall(GC.Scale(40))
	slider:SetRange(min, max, 0)
	slider:SetStep(step or 1)
	slider:SetValue(value, true)
	slider.OnValueChanged = function(_, v) onSet(v) end
	return slider
end

function PANEL:AddToggleRow(label, state, onSet)
	local row = self.scroll:Add("EditablePanel")
	row:Dock(TOP)
	row:DockMargin(0, GC.Scale(4), 0, GC.Scale(2))
	row:SetTall(GC.Scale(50))
	row.Paint = function(_, w, h)
		GC.DrawText(label, GC.GetFont("cond", 20), 0, h * 0.5, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	local tog = row:Add("ixGratuaToggle")
	tog:Dock(RIGHT)
	tog:SetWide(GC.Scale(80))
	tog:SetState(state and true or false)
	tog.OnChanged = function(_, st) onSet(st) end
	return row
end

function PANEL:BuildChoiceEditor(q)
	local choices = q.config.choices or {}
	local maxChoices = self.context and self.context.maxChoices or 8

	for i = 1, #choices do
		local index = i
		local row = self.scroll:Add("EditablePanel")
		row:Dock(TOP)
		row:DockMargin(0, GC.Scale(4), 0, GC.Scale(4))
		row:SetTall(GC.Scale(52))

		local rm = row:Add("ixGratuaButton")
		rm:Dock(RIGHT)
		rm:SetWide(GC.Scale(52))
		rm:SetActiveText("✕")
		rm:SetButtonStyle("outline")
		rm:SetAccent(GC.colors.red)
		rm.DoClick = function()
			if (#q.config.choices > 2) then
				table.remove(q.config.choices, index)
				self:RefreshPreview()
				self:QueueRebuild()
			end
		end

		local entry = row:Add("ixGratuaEntry")
		entry:Dock(FILL)
		entry:DockMargin(0, GC.Scale(4), GC.Scale(8), GC.Scale(4))
		entry:SetText(tostring(choices[i]))
		entry:SetPlaceholderText(L("surveyOptionS", i))
		entry.OnChange = function(s)
			q.config.choices[index] = s:GetValue()
			self:RefreshPreview()
		end
	end

	if (#choices < maxChoices) then
		local add = self.scroll:Add("ixGratuaButton")
		add:Dock(TOP)
		add:DockMargin(0, GC.Scale(6), 0, GC.Scale(4))
		add:SetTall(GC.Scale(42))
		add:SetActiveText(L("surveyOption"))
		add:SetButtonStyle("outline")
		add:SetAccent(GC.colors.green)
		add.DoClick = function()
			q.config.choices[#q.config.choices + 1] = L("dlgxNewAnswer")
			self:RefreshPreview()
			self:QueueRebuild()
		end
	end
end

function PANEL:BuildQuestionParams(q)
	local def = ix.survey.GetType(q.type)

	for _, field in ipairs(def.configFields) do
		local key = field.key
		if (field.kind == "number") then
			self:AddNumberRow(L(field.label), field.sub, q.config[key] or field.default, field.min, field.max, field.step, function(v)
				q.config[key] = v
				self:RefreshPreview()
			end)
		elseif (field.kind == "text") then
			self:AddTextField(L(field.label), q.config[key], function(v)
				q.config[key] = v
				self:RefreshPreview()
			end)
		elseif (field.kind == "choices") then
			self:BuildChoiceEditor(q)
		end
	end
end

function PANEL:BuildQuestionEditor(index, q)
	local head = self.scroll:Add("EditablePanel")
	head:Dock(TOP)
	head:DockMargin(0, GC.Scale(16), 0, GC.Scale(2))
	head:SetTall(GC.Scale(34))
	head.Paint = function(_, w, h)
		GC.DrawText(
			L("surveyQuestionS", string.format("%02d", index)),
			GC.GetFont("cond", 16),
			0,
			h - GC.Scale(7),
			GC.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_BOTTOM
		)
		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, h - GC.Scale(2), w, GC.Scale(2))
	end

	if (#self.def.questions > 1) then
		local rm = head:Add("ixGratuaButton")
		rm:Dock(RIGHT)
		rm:SetWide(GC.Scale(130))
		rm:SetActiveText(L("surveyDelete"))
		rm:SetButtonStyle("outline")
		rm:SetAccent(GC.colors.red)
		rm.DoClick = function() self:RemoveQuestion(index) end
	end

	self:AddTextField(L("surveyQuestionTextQuestion"), q.text, function(v)
		q.text = v
		self:RefreshPreview()
	end, true)

	local group = self.scroll:Add("ixGratuaChipGroup")
	group:Dock(TOP)
	group:DockMargin(0, GC.Scale(4), 0, GC.Scale(6))
	for _, def in ipairs(ix.survey.GetTypes()) do
		local chip = group:AddChip(L(def.name), def.id)
		chip:SetSelected(def.id == q.type)
	end
	group.OnChanged = function(_, _, value)
		if (!self.building) then
			self:ChangeType(index, value)
		end
	end

	self:BuildQuestionParams(q)
end

function PANEL:BuildLeft()
	self.building = true
	self.scroll:Clear()

	self:AddHeader(L("surveyBase"), "BASICS")
	self:AddTextField(L("surveySurveyTitleTitle"), self.def.title, function(v)
		self.def.title = v
		self:RefreshPreview()
	end)

	self:AddHeader(L("surveyQuestionList"), "QUESTIONS", function() return L("surveySPcs", #self.def.questions) end)
	for i, q in ipairs(self.def.questions) do
		self:BuildQuestionEditor(i, q)
	end

	local add = self.scroll:Add("ixGratuaButton")
	add:Dock(TOP)
	add:DockMargin(0, GC.Scale(10), 0, GC.Scale(4))
	add:SetTall(GC.Scale(46))
	add:SetActiveText(L("surveyAddQuestion"))
	add:SetButtonStyle("solid")
	add:SetAccent(GC.colors.green)
	add.DoClick = function() self:AddQuestion() end

	self:AddHeader(L("surveyAudience"), "AUDIENCE", function() return L("surveyRecipientsS", self:RecipientCount()) end)
	local audGroup = self.scroll:Add("ixGratuaChipGroup")
	audGroup:Dock(TOP)
	audGroup:DockMargin(0, GC.Scale(4), 0, GC.Scale(4))
	for _, audience in ipairs(ix.survey.GetAudiences()) do
		local count = self.context and self.context.audiences and self.context.audiences[audience.id] or 0
		local chip = audGroup:AddChip(L(audience.name).." · "..count, audience.id)
		chip:SetSelected(audience.id == self.def.audience)
	end
	audGroup.OnChanged = function(_, _, value)
		if (!self.building) then
			self.def.audience = value
			self:RefreshPreview()
		end
	end

	self:AddHeader(L("dlgbSettings"), "SETTINGS")
	self:AddToggleRow(L("surveyAnonymously"), self.def.settings.anon, function(s)
		self.def.settings.anon = s
		self:RefreshPreview()
	end)
	self:AddToggleRow(
		L("surveyShowTheResultToPlayers"),
		self.def.settings.results,
		function(s) self.def.settings.results = s end
	)
	self:AddToggleRow(L("surveyAllowAComment"), self.def.settings.comment, function(s)
		self.def.settings.comment = s
		self:RefreshPreview()
	end)
	self:AddToggleRow(L("surveyAnswerRequired"), self.def.settings.required, function(s) self.def.settings.required = s end)
	self:AddNumberRow(L("surveyResponseTimer"), L("surveyResponseTimerSec"), self.def.timer, 0, 600, 15, function(v)
		self.def.timer = v
		self:RefreshPreview()
	end)

	local pad = self.scroll:Add("EditablePanel")
	pad:Dock(TOP)
	pad:SetTall(GC.Scale(50))

	self.building = false

	if (!self._leftBuilt) then
		self._leftBuilt = true
		ix.survey.StaggerChildren(self.scroll, 0.018, 0.45)
	end
end

function PANEL:BuildRight()
	local label = self.right:Add("EditablePanel")
	label:Dock(TOP)
	label:SetTall(GC.Scale(34))
	label:DockMargin(0, 0, 0, GC.Scale(10))
	label.Paint = function(_, w, h)
		draw.NoTexture()
		surface.SetDrawColor(GC.colors.red)
		surface.DrawTexturedRectRotated(GC.Scale(7), h * 0.5, GC.Scale(10), GC.Scale(10), 45)
		GC.DrawText(
			L("surveyPreviewWhatThePlayerSees"),
			GC.GetFont("cond", 16),
			GC.Scale(20),
			h * 0.5,
			GC.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		GC.DrawText("PLAYER VIEW", GC.GetFont("aur", 12), w, h * 0.5, GC.colors.redMid, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	local cast = self.right:Add("EditablePanel")
	cast:Dock(BOTTOM)
	cast:SetTall(GC.Scale(96))
	cast:DockMargin(0, GC.Scale(14), 0, 0)
	cast.Paint = function(_, w, h)
		GC.DrawNotchedRect(0, 0, w, h, Color(15, 11, 10, 200))
		GC.DrawNotchedBorder(0, 0, w, h, GC.colors.redLine, GC.Scale(2))
	end

	local recip = cast:Add("EditablePanel")
	recip:Dock(LEFT)
	recip:SetWide(GC.Scale(180))
	recip:DockMargin(GC.Scale(18), 0, 0, 0)
	self.recipNum = recip:Add("ixGratuaLabel")
	self.recipNum:SetPreset("dispGlow")
	self.recipNum:SetTextSize(46)
	self.recipNum:SetText("0")
	self.recipNum:Dock(TOP)
	self.recipNum:DockMargin(0, GC.Scale(16), 0, 0)

	local recipCap = recip:Add("ixGratuaLabel")
	recipCap:SetPreset("sub")
	recipCap:SetTextSize(13)
	recipCap:SetText(L("surveyRecipients2"))
	recipCap:Dock(TOP)

	local btn = cast:Add("ixGratuaButton")
	btn:Dock(FILL)
	btn:DockMargin(GC.Scale(14), GC.Scale(20), GC.Scale(18), GC.Scale(20))
	btn:SetActiveText(L("surveyBroadcast2"))
	btn:SetButtonStyle("solid")
	btn:SetAccent(GC.colors.red)
	btn.DoClick = function()
		GC.editor.Confirm(L("surveySendTheSurveyToEvery"), function()
			if (IsValid(self)) then
				self:Broadcast()
			end
		end)
	end

	self.previewScroll = self.right:Add("ixGratuaScroll")
	self.previewScroll:Dock(FILL)

	self.card = self.previewScroll:Add("ixSurveyCard")
	self.card:Dock(TOP)
end

function PANEL:Broadcast()
	local questions = {}
	for _, q in ipairs(self.def.questions) do
		local config = {}
		for key, value in pairs(q.config or {}) do
			if (istable(value)) then
				local list = {}
				for _, item in ipairs(value) do list[#list + 1] = tostring(item) end
				config[key] = list
			elseif (isnumber(value) or isstring(value) or isbool(value)) then
				config[key] = value
			end
		end

		questions[#questions + 1] = {
			id = tostring(q.id),
			text = tostring(q.text or ""),
			type = ix.survey.types[q.type] and q.type or "scale",
			config = config
		}
	end

	netstream.Start("ixSurveyPublish", {
		title = tostring(self.def.title or ""),
		questions = questions,
		settings = {
			anon = self.def.settings.anon and true or false,
			results = self.def.settings.results and true or false,
			comment = self.def.settings.comment and true or false,
			required = self.def.settings.required and true or false
		},
		timer = tonumber(self.def.timer) or 60,
		audience = ix.survey.audiences[self.def.audience] and self.def.audience or "all"
	})

	self.sentCount = self:RecipientCount()
	self.sentAt = CurTime()
	self.sent:SetVisible(true)
	self.sent:MoveToFront()
	ix.survey.FadeIn(self.sent, 0, 0.3)
end

function PANEL:PaintHeader(w, h)
	local c = GC.colors

	GC.DrawText(L("surveyGmGameMaster"), GC.GetFont("cond", 14), 0, GC.Scale(8), c.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawGlowText(
		L("surveySurveyBuilder"),
		GC.GetFont("disp", 46),
		GC.GetFont("disp", 46, 24),
		0,
		GC.Scale(30),
		c.red,
		c.redGlow,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(L("surveyPutLivePollOnAir"), GC.GetFont("cond", 17), 0, GC.Scale(92), c.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawText(
		"LIVE POLL BUILDER · BROADCAST",
		GC.GetFont("aur", 12),
		GC.Scale(330),
		GC.Scale(96),
		c.redMid,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local online = self.context and self.context.online or 0
	draw.NoTexture()
	surface.SetDrawColor(c.green)
	surface.DrawTexturedRectRotated(GC.Scale(10), GC.Scale(130), GC.Scale(9), GC.Scale(9), 45)
	GC.DrawText(
		L("surveyOnlineSPlayers", online),
		GC.GetFont("cond", 15),
		GC.Scale(22),
		GC.Scale(123),
		c.green,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	surface.SetDrawColor(c.redLine)
	surface.DrawRect(0, h - GC.Scale(2), w, GC.Scale(2))
end

function PANEL:PaintSent(w, h)
	surface.SetDrawColor(8, 6, 6, 238)
	surface.DrawRect(0, 0, w, h)

	local c = GC.colors
	local age = CurTime() - (self.sentAt or 0)
	local e = 1 - (1 - math.Clamp(age / 0.5, 0, 1)) ^ 3
	local cy = h * 0.4

	local breathe = 0.5 + 0.5 * math.sin(CurTime() * 4)
	local ds = GC.Scale(24 + 9 * breathe)
	draw.NoTexture()
	surface.SetDrawColor(GC.WithAlpha(c.redGlow, (90 + 90 * breathe) * e))
	surface.DrawTexturedRectRotated(w * 0.5, cy - GC.Scale(82), ds * 1.7, ds * 1.7, 45)
	surface.SetDrawColor(GC.WithAlpha(c.red, 255 * e))
	surface.DrawTexturedRectRotated(w * 0.5, cy - GC.Scale(82), ds, ds, 45)

	local y = cy + (1 - e) * GC.Scale(22)
	GC.DrawGlowText(
		L("surveyLive"),
		GC.GetFont("disp", 64),
		GC.GetFont("disp", 64, 32),
		w * 0.5,
		y,
		GC.WithAlpha(c.red, 255 * e),
		GC.WithAlpha(c.redGlow, 255 * e),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	local e2 = 1 - (1 - math.Clamp((age - 0.12) / 0.5, 0, 1)) ^ 3
	GC.DrawText(
		L("surveySurveySentToSPlayers", (self.sentCount or 0)),
		GC.GetFont("cond", 20),
		w * 0.5,
		y + GC.Scale(56),
		GC.WithAlpha(c.tx, 255 * e2),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		"POLL BROADCAST · COLLECTING RESPONSES",
		GC.GetFont("aur", 13),
		w * 0.5,
		y + GC.Scale(84),
		GC.WithAlpha(c.redMid, 255 * e2),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(10, 8, 7, 244)
	surface.DrawRect(0, 0, w, h)
	GC.DrawScanlines(0, 0, w, h, 8)
end

function PANEL:PerformLayout(w, h)
	if (IsValid(self.close)) then
		self.close:SetPos(w - GC.ScaleW(96) - self.close:GetWide(), GC.Scale(80))
	end

	if (IsValid(self.sentBack)) then
		self.sentBack:SetPos(w * 0.5 - self.sentBack:GetWide() * 0.5, h * 0.4 + GC.Scale(130))
	end
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:Close()
	end
end

function PANEL:Close()
	if (self.closing) then return end
	self.closing = true
	if (ix.gui.surveyBuilder == self) then
		ix.gui.surveyBuilder = nil
	end
	ix.survey.FadeOutRemove(self, 0.2)
end

PANEL.curMul = 0
PANEL.wishMul = 3
PANEL.nextVarChange = 0

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.005

function PANEL:PaintOver(w, h)
	local GC = ix.gratua
	local factor = (self:GetAlpha() / 255)

	render.DrawMercFisheye(0.01 * factor)
	render.DrawMercChromaticAberration(0.02 * factor, true)
	render.DrawMercVHS1(self.vhsX * factor, self.vhsY * factor)

	if (GC.DrawNotchedScanlinesOpts) then
		GC.DrawNotchedScanlinesOpts(0, 0, w, h, false, {
			color = Color(22, 21, 21, 100),
			gap = GC.Scale(4),
			sweepColor = GC.WithAlpha(GC.Accent("red").main, 2)
		})
	end

	if (self.nextVarChange < CurTime()) then
		self.wishMul = math.random(1, 3)
		self.nextVarChange = CurTime() + 0.2
	end

	self.curMul = Lerp(FrameTime() * 3, self.curMul, self.wishMul)

	DrawBloom(0.65, self.curMul * factor, self.curMul * factor, self.curMul * factor, self.curMul * factor, 1, 1, 1, 1)

	render.DrawMercFilmGrain(3, 2, 0.075 * factor, 0, 0.7)
end

vgui.Register("ixSurveyBuilder", PANEL, "EditablePanel")
