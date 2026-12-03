local GC = ix.gratua
local ss = ix.storyops.ss
local PALETTE = ix.storyops.palette
local C, A = ix.storyops.C, ix.storyops.A
local Over = ix.storyops.Over
local DrawTracked, TrackedWidth = ix.storyops.DrawTracked, ix.storyops.TrackedWidth
local Hover, Press, Enter = ix.storyops.Hover, ix.storyops.Press, ix.storyops.Enter
local Clamp = ix.storyops.Clamp

local PANEL = ix.storyops.PANEL
local SUBTABS = ix.storyops.SUBTABS
local PHASE_PHRASE = ix.storyops.PHASE_PHRASE
local OUTCOME_PHRASE = ix.storyops.OUTCOME_PHRASE
local ISSUE_PHRASE = ix.storyops.ISSUE_PHRASE
local clockText = ix.storyops.ClockText
local dateText = ix.storyops.DateText

local FORGET_GRACE = 5

function PANEL:Forget(kind, id)
	self.forgotten = self.forgotten or {}
	self.forgotten[kind..":"..tostring(id)] = SysTime()

	self:ApplyForgotten()
	self:Rebuild(true)
end

function PANEL:IsForgotten(kind, id)
	local at = (self.forgotten or {})[kind..":"..tostring(id)]

	return at != nil and (SysTime() - at) < FORGET_GRACE
end

function PANEL:ReapForgotten()
	if (!self.forgotten) then
		return
	end

	local alive = {}

	for _, account in ipairs(self.data.accounts or {}) do
		alive["account:"..tostring(account.steamID)] = true

		for _, entry in ipairs(account.characters or {}) do
			alive["char:"..tostring(entry.charID)] = true
		end
	end

	for key, at in pairs(self.forgotten) do
		if (!alive[key] or (SysTime() - at) >= FORGET_GRACE) then
			self.forgotten[key] = nil
		end
	end
end

function PANEL:SetData(data)
	data = istable(data) and data or {}

	self.registry = istable(data.registry) and data.registry or self.registry
	self.data = data

	self.timeAt = RealTime()

	self:ReapForgotten()
	self:ApplyForgotten()
	self:Rebuild()
end

function PANEL:ApplyForgotten()
	if (!self.forgotten or !next(self.forgotten)) then
		return
	end

	local accounts = {}

	for _, account in ipairs(self.data.accounts or {}) do
		if (!self:IsForgotten("account", account.steamID)) then
			local characters = {}

			for _, entry in ipairs(account.characters or {}) do
				if (!self:IsForgotten("char", entry.charID)) then
					characters[#characters + 1] = entry
				end
			end

			local copy = table.Copy(account)
			copy.characters = characters
			accounts[#accounts + 1] = copy
		end
	end

	self.data.accounts = accounts
end

function PANEL:SetRecord(record)
	if (!istable(record)) then
		return
	end

	self.records[record.serial] = record
	self.pendingRecords[record.serial] = nil

	if (self.tab == "history" and self.selection.history == record.serial) then
		self:RebuildDetail()
	end
end

function PANEL:AllCharacters()
	local out = {}

	for _, account in ipairs(self.data.accounts or {}) do
		for _, entry in ipairs(account.characters or {}) do
			out[#out + 1] = entry
		end
	end

	return out
end

function PANEL:FindAccount(steamID)
	for _, account in ipairs(self.data.accounts or {}) do
		if (tostring(account.steamID) == steamID) then
			return account
		end
	end
end

function PANEL:FindCrew(id)
	for _, crew in ipairs(self.data.crews or {}) do
		if (tostring(crew.id) == id) then
			return crew
		end
	end
end

function PANEL:FindCharacter(charID)
	for _, entry in ipairs(self:AllCharacters()) do
		if (tostring(entry.charID) == tostring(charID)) then
			return entry
		end
	end
end

function PANEL:AccountOf(charID)
	for _, account in ipairs(self.data.accounts or {}) do
		for _, entry in ipairs(account.characters or {}) do
			if (tostring(entry.charID) == tostring(charID)) then
				return account
			end
		end
	end
end

function PANEL:Matches(...)
	if (self.filter == "") then
		return true
	end

	for i = 1, select("#", ...) do
		if (ix.storyadmin.MatchesSearch(select(i, ...), self.filter)) then
			return true
		end
	end

	return false
end

function PANEL:CurrentCharacter()
	local account = self:FindAccount(tostring(self.selection.players or ""):sub(6))

	if (!account or #(account.characters or {}) == 0) then
		return nil, account
	end

	local index = Clamp(self.charIndex[self.selection.players] or 1, 1, #account.characters)
	return account.characters[index], account
end

local function SaveScroll(scroll)
	local bar = IsValid(scroll) and scroll:GetVBar()
	return IsValid(bar) and bar.Scroll or 0
end

local function RestoreScroll(scroll, offset)
	if (IsValid(scroll) and offset > 0) then
		scroll:InvalidateLayout(true)
		scroll:GetVBar():SetScroll(offset)
	end
end

function PANEL:DetailView()
	return table.concat({self.tab, tostring(self.sub[self.tab]),
		tostring(self.selection[self.tab]),
		tostring(self.charIndex[self.selection[self.tab] or ""])}, "|")
end

function PANEL:RailSignature()
	return table.concat({
		util.CRC(util.TableToJSON(self.data.accounts or {})),
		util.CRC(util.TableToJSON(self.data.crews or {})),
		util.CRC(util.TableToJSON(self.data.dialogues or {})),
		util.CRC(util.TableToJSON(self.data.records or {})),
		self.tab, tostring(self.selection[self.tab]), self.filter,
		tostring(self.problemsOnly), tostring(self.onlineOnly), tostring(self.sortMode)
	}, "|")
end

function PANEL:DetailSignature()
	local subject

	if (self.tab == "players") then
		subject = self:CurrentCharacter()
	elseif (self.tab == "crews") then
		subject = self:FindCrew(tostring(self.selection.crews or ""):sub(6))
	elseif (self.tab == "dialogues") then
		for _, session in ipairs(self.data.dialogues or {}) do
			if ("dlg:"..tostring(session.uid) == self.selection.dialogues) then
				subject = session
				break
			end
		end
	else
		subject = self.records[self.selection.history]
	end

	return self:DetailView().."|"..util.CRC(util.TableToJSON(subject or {}))
		.."|"..util.TableToJSON(self.folds or {})
end

function PANEL:Rebuild(bForce)
	if (!IsValid(self.list)) then
		return
	end

	self.legend = {
		{"^", "storyOpsLegendList"}, {"1-5", "storyOpsLegendSub"},
		{"/", "storyOpsLegendSearch"}, {"P", "storyOpsLegendProblems"},
		{"O", "storyOpsLegendOnline"}
	}

	local rail = self:RailSignature()

	if (bForce or rail != self.railSignature) then
		self.railSignature = rail
		self:RebuildRail()
	end

	local detail = self:DetailSignature()

	if (bForce or detail != self.detailSignature) then
		local view = self:DetailView()

		self.detailSignature = detail

		self:RebuildDetail(view != self.detailViewKey)
		self.detailViewKey = view
	end

	self:SizeTabs()
end

function PANEL:RebuildRail()
	local offset = SaveScroll(self.list)
	local kept = self.rowPanels or {}

	self.rowPanels = {}
	self.rowOrder = 0
	self.keptRows = kept
	self.railHead:Clear()
	self.rowKeys = {}

	self:BuildRailHead()

	if (self.tab == "players") then
		self:RailPlayers()
	elseif (self.tab == "crews") then
		self:RailCrews()
	elseif (self.tab == "dialogues") then
		self:RailDialogues()
	else
		self:RailHistory()
	end

	for key, panel in pairs(kept) do
		if (!self.rowPanels[key] and IsValid(panel)) then
			panel:Remove()
		end
	end

	self.keptRows = nil

	if (#self.rowKeys == 0) then
		if (!IsValid(self.railEmpty)) then
			self.railEmpty = self.list:Add("EditablePanel")
			self.railEmpty:Dock(TOP)
			self.railEmpty:SetTall(ss(60))
			self.railEmpty.Paint = function(_, w, h)
				GC.DrawText(L("storyAdminEmpty"), GC.GetFont("sub", 13), w * 0.5, h * 0.5,
					C.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
		end

		self.railEmpty:SetZPos(9999)
		self.railEmpty:SetVisible(true)
	elseif (IsValid(self.railEmpty)) then
		self.railEmpty:SetVisible(false)
	end

	RestoreScroll(self.list, offset)
end

function PANEL:ClaimRow(key, class)
	local panel = (self.keptRows or {})[key]

	if (!IsValid(panel) or panel:GetName() != class) then
		if (IsValid(panel)) then
			panel:Remove()
		end

		panel = self.list:Add(class)
		panel:Dock(TOP)

		panel.enterDelay = (self.rowOrder or 0) * 0.018
	end

	self.rowOrder = (self.rowOrder or 0) + 1
	panel:SetZPos(self.rowOrder)
	panel:SetVisible(true)

	self.rowPanels[key] = panel
	return panel
end

function PANEL:BuildRailHead()
	local counts = self.railHead:Add("EditablePanel")
	counts:Dock(TOP)
	counts:SetTall(ss(15))

	local text = self:RailSummary():utf8upper()
	counts.Paint = function(_, w, h)
		DrawTracked(text, GC.GetFont("sub", 11.5), 0, h * 0.5, C.txFaint, 0.13)
	end

	if (self.tab != "players" and self.tab != "crews") then
		return
	end

	local chips = self.railHead:Add("EditablePanel")
	chips:Dock(TOP)
	chips:SetTall(ss(28))
	GC.DockMargin(chips, 0, 9, 0, 0)

	local made = {}

	local function Chip(phrase, keycap, active, onClick)
		local button = chips:Add("ixStoryBtn")
		button:SetLabel(L(phrase))
		button:SetKeycap(keycap)
		button:SetVariant(active and "pri" or "")
		button.DoClick = onClick

		made[#made + 1] = button
	end

	chips.PerformLayout = function(pnl, w)
		local gap = ss(6)
		local each = math.floor((w - gap * (#made - 1)) / math.max(1, #made))

		for index, button in ipairs(made) do
			button:SetPos((index - 1) * (each + gap), 0)
			button:SetSize(each, ss(28))
		end
	end

	Chip("storyAdminOnlyProblems", "P", self.problemsOnly, function() self:ToggleProblems() end)

	if (self.tab == "players") then
		Chip("storyOpsOnlineOnly", "O", self.onlineOnly, function() self:ToggleOnline() end)
	end

	Chip(self.sortMode == "issues" and "storyAdminSortIssues" or "storyAdminSortName", nil, false, function()
		self.sortMode = (self.sortMode == "issues") and "name" or "issues"
		self:Rebuild()
	end)
end

function PANEL:RailSummary()
	if (self.tab == "players") then
		local online, total, bad = 0, 0, 0

		for _, account in ipairs(self.data.accounts or {}) do
			total = total + 1

			if (account.online) then
				online = online + 1
			end

			for _, entry in ipairs(account.characters or {}) do
				if (ix.storyadmin.WorstSeverity(entry.issues) >= ix.storyadmin.SEVERITY.warn) then
					bad = bad + 1
					break
				end
			end
		end

		return L("storyOpsRailPlayers", total, online, bad)
	elseif (self.tab == "crews") then
		local bad = 0

		for _, crew in ipairs(self.data.crews or {}) do
			if (ix.storyadmin.WorstSeverity(crew.issues) >= ix.storyadmin.SEVERITY.warn) then
				bad = bad + 1
			end
		end

		return L("storyAdminSumCrews", #(self.data.crews or {}), bad)
	elseif (self.tab == "dialogues") then
		return L("storyAdminSumDialogues", #(self.data.dialogues or {}))
	end

	return L("storyAdminSumHistory", #(self.data.records or {}))
end

function PANEL:AddGroup(text, count)
	local group = self:ClaimRow("grp:"..tostring(text), "EditablePanel")
	group:SetTall(ss(25))

	group.Paint = function(_, w, h)
		surface.SetDrawColor(C.bg2)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(A("red", 20))
		surface.DrawRect(0, 0, w, 1)
		surface.SetDrawColor(A("red", 33))
		surface.DrawRect(0, h - 1, w, 1)

		local font = GC.GetFont("sub", 10.5)
		local label = tostring(text):utf8upper()
		local x = ss(12) + DrawTracked(label, font, ss(12), h * 0.5, C.txFaint, 0.18) + ss(8)

		GC.DrawText(tostring(count), font, w - ss(12), h * 0.5, C.txFaint,
			TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

		surface.SetDrawColor(A("red", 41))
		surface.DrawRect(x, h * 0.5, math.max(0, w - x - ss(30)), 1)
	end
end

function PANEL:AddRow(key, name, sub, lead)
	self.rowKeys[#self.rowKeys + 1] = key

	local row = self:ClaimRow("row:"..tostring(key), "ixStoryRow")
	row:SetRow(name, sub, lead)
	row:SetSelected(self.selection[self.tab] == key)
	row:SetAttention(false)
	row:SetRight(nil)
	row:SetBadge(nil)
	row.DoClick = function() self:Select(key) end

	return row
end

function PANEL:RailPlayers()
	local online, offline = {}, {}

	for _, account in ipairs(self.data.accounts or {}) do
		local worst, busy, lead = 0, nil, nil

		for _, entry in ipairs(account.characters or {}) do
			worst = math.max(worst, ix.storyadmin.WorstSeverity(entry.issues))

			if (!entry.offline and !busy) then
				if (#(entry.sessions or {}) > 0) then
					lead = L("storyOpsInDialogueTag")
					busy = entry.sessions[1].id.." · "..tostring(entry.sessions[1].node)
				elseif (entry.quests and entry.quests[1]) then
					local view = entry.quests[1]
					busy = view.name..L("storyOpsStep", tostring(view.stageIndex or "?"),
						tostring(view.stageCount or "?"))
				end
			end
		end

		local names = {account.nick, account.steamID}
		for _, entry in ipairs(account.characters or {}) do
			names[#names + 1] = entry.name
		end

		local hit = self:Matches(unpack(names))
		local wanted = (!self.problemsOnly or worst >= ix.storyadmin.SEVERITY.warn)
			and (!self.onlineOnly or account.online)

		if (hit and wanted) then
			local record = {account = account, worst = worst, busy = busy, lead = lead}

			if (account.online) then
				online[#online + 1] = record
			else
				offline[#offline + 1] = record
			end
		end
	end

	local function Sorter(a, b)
		if (self.sortMode == "issues" and a.worst != b.worst) then
			return a.worst > b.worst
		end

		return tostring(a.account.nick) < tostring(b.account.nick)
	end

	table.sort(online, Sorter)
	table.sort(offline, Sorter)

	local function Emit(list, groupPhrase)
		if (#list == 0) then
			return
		end

		self:AddGroup(L(groupPhrase), #list)

		for _, record in ipairs(list) do
			local account = record.account
			local count = #(account.characters or {})
			local sub = record.busy or L("storyOpsCharCount", count, dateText(account.lastJoin))

			local row = self:AddRow("acct:"..tostring(account.steamID), account.nick or account.steamID,
				sub, record.lead)
			row:SetAttention(record.worst >= ix.storyadmin.SEVERITY.warn)
			row:SetRight(account.online and L("storyAdminOnlineTag") or dateText(account.lastJoin),
				account.online and "on" or nil)

			if (record.worst >= ix.storyadmin.SEVERITY.warn) then
				row:SetBadge(L("storyOpsDesync"))
			end
		end
	end

	Emit(online, "storyOpsGroupOnline")
	Emit(offline, "storyOpsGroupOffline")
end

function PANEL:RailCrews()
	local list = {}

	for _, crew in ipairs(self.data.crews or {}) do
		local worst = ix.storyadmin.WorstSeverity(crew.issues)

		if (self:Matches(crew.name, crew.id, crew.questID, crew.questName)
			and (!self.problemsOnly or worst >= ix.storyadmin.SEVERITY.warn)) then
			list[#list + 1] = {crew = crew, worst = worst}
		end
	end

	table.sort(list, function(a, b)
		if (self.sortMode == "issues" and a.worst != b.worst) then
			return a.worst > b.worst
		end

		return tostring(a.crew.name) < tostring(b.crew.name)
	end)

	for _, record in ipairs(list) do
		local crew = record.crew
		local online = 0

		for _, member in ipairs(crew.members or {}) do
			if (member.online) then
				online = online + 1
			end
		end

		local row = self:AddRow("crew:"..tostring(crew.id), crew.name,
			crew.questName or L("storyAdminNoCrewQuest"))
		row:SetAttention(record.worst >= ix.storyadmin.SEVERITY.warn)
		row:SetRight(online.."/"..#(crew.members or {}), online > 0 and "on" or nil)

		if (record.worst >= ix.storyadmin.SEVERITY.warn) then
			row:SetBadge(L("storyOpsDesync"))
		end
	end
end

function PANEL:RailDialogues()
	for _, session in ipairs(self.data.dialogues or {}) do
		local names = {}

		for _, participant in ipairs(session.participants or {}) do
			names[#names + 1] = participant.name
		end

		local who = table.concat(names, ", ")

		if (self:Matches(session.id, who, session.node)) then
			local phrase = PHASE_PHRASE[session.phase or "line"]
			local row = self:AddRow("dlg:"..tostring(session.uid), session.id, who)

			row:SetRight(phrase and L(phrase) or session.phase, session.phase == "check" and "warn" or nil)
		end
	end
end

function PANEL:RailHistory()
	for _, header in ipairs(self.data.records or {}) do
		if (self:Matches(header.id, header.name, header.who, header.crew)) then
			local phrase = OUTCOME_PHRASE[header.outcome]
			local row = self:AddRow(header.serial, header.name or header.id,
				(header.who or "?").." · "..clockText(header.at))

			local state
			if (header.outcome == "failed" or header.outcome == "aborted") then
				state = "warn"
			elseif (header.outcome == "completed") then
				state = "on"
			end

			row:SetRight(phrase and L(phrase) or header.outcome, state)
		end
	end
end

function PANEL:Section(column, phrase, aux)
	local head = column:Add("EditablePanel")
	head:Dock(TOP)
	head:SetTall(ss(15))
	GC.DockMargin(head, 0, 16, 0, 9)

	head.Paint = function(_, w, h)
		local font = GC.GetFont("sub", 11.5)
		local text = L(phrase):utf8upper()
		local x = DrawTracked(text, font, 0, h * 0.5, C.red, 0.2) + ss(12)
		local auxW = 0

		if (aux) then
			auxW = DrawTracked(tostring(aux):utf8upper(), GC.GetFont("sub", 11), w, h * 0.5,
				C.txFaint, 0.1, TEXT_ALIGN_RIGHT) + ss(12)
		end

		local run = math.max(0, w - x - auxW)
		local band = math.max(1, math.floor(run / 40))

		for i = 0, run - 1, band do
			surface.SetDrawColor(A("red", Lerp(i / math.max(1, run), 87, 15)))
			surface.DrawRect(x + i, h * 0.5, band, 1)
		end
	end

	return head
end

function PANEL:Hint(column, text)
	local row = column:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(ss(17))
	GC.DockMargin(row, 0, -3, 0, 9)

	row.Paint = function(_, w, h)
		GC.DrawText(text, GC.GetFont("cond", 12.5), 0, h * 0.5, C.txFaint,
			TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	return row
end

function PANEL:Line(column, text, tone, size)
	local row = column:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(ss(20))

	row.Paint = function(_, w, h)
		local font = GC.GetFont("cond", size or 13.5)
		GC.DrawText(GC.editor.Ellipsize(tostring(text or ""), font, w), font, 0, h * 0.5,
			tone or C.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	return row
end

function PANEL:Field(column, label, value, onCommit, bMono)
	local field = column:Add("ixStoryField")
	field:Dock(TOP)
	field:SetField(label, value, onCommit != nil)
	field:SetMono(bMono)
	field.OnCommit = onCommit

	return field
end

function PANEL:RemovableField(column, label, value, onCommit, onRemove)
	local field = self:Field(column, label, value, onCommit)

	local remove = field:Add("ixStoryBtn")
	remove:Dock(RIGHT)
	remove:SetSizeClass("sm")
	remove:SetLabel(L("storyOpsRemove"))
	remove:SizeToLabel()
	remove:SetWide(remove:GetWide())
	GC.DockMargin(remove, 0, ss(4), 0, ss(4))
	remove.DoClick = onRemove

	field.reserveRight = remove:GetWide() + ss(10)

	return field
end

function PANEL:FieldGrid(column)
	local grid = column:Add("EditablePanel")
	grid:Dock(TOP)
	GC.DockMargin(grid, 0, 0, 0, 4)

	local fields = {}

	grid.AddField = function(pnl, label, value, onCommit, bMono)
		local field = pnl:Add("ixStoryField")
		field:SetField(label, value, onCommit != nil)
		field:SetMono(bMono)
		field.OnCommit = onCommit

		fields[#fields + 1] = field
		return field
	end

	grid.PerformLayout = function(pnl, w)
		local gap = ss(34)
		local colW = math.floor((w - gap) * 0.5)
		local rowH = ss(30)
		local rows = math.ceil(#fields * 0.5)

		for index, field in ipairs(fields) do
			local col = (index > rows) and 1 or 0
			local row = (index > rows) and (index - rows - 1) or (index - 1)

			field:SetPos(col * (colW + gap), row * rowH)
			field:SetSize(colW, rowH)
		end

		pnl:SetTall(math.max(rowH, rows * rowH))
	end

	return grid
end

function PANEL:Objective(column, text, count, tag, tone)
	local row = column:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(ss(26))

	row.Paint = function(_, w, h)
		surface.SetDrawColor(A("red", 26))
		surface.DrawRect(0, h - 1, w, 1)

		local edge = w - ss(4)

		if (tag) then
			edge = edge - DrawTracked(tostring(tag):utf8upper(), GC.GetFont("sub", 10.5),
				edge, h * 0.5, tone or C.txFaint, 0.1, TEXT_ALIGN_RIGHT) - ss(12)
		end

		if (count) then
			local valueFont = GC.GetFont("val", 13.5)
			surface.SetFont(valueFont)

			GC.DrawText(tostring(count), valueFont, edge, h * 0.5, tone or C.tx,
				TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

			edge = edge - surface.GetTextSize(tostring(count)) - ss(14)
		end

		local font = GC.GetFont("cond", 13.5)
		GC.DrawText(GC.editor.Ellipsize(tostring(text), font, math.max(0, edge - ss(18))),
			font, ss(10), h * 0.5, C.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	return row
end

function PANEL:Fold(column, key, title, sub, state, badge)
	self.folds = self.folds or {}

	local fold = column:Add("ixStoryFold")
	fold:Dock(TOP)
	fold:SetHeader(title, sub, state, badge)
	fold:SetOpen(self.folds[key] == true)

	fold.OnToggled = function(_, bOpen)
		self.folds[key] = bOpen or nil

		self.detailSignature = self:DetailSignature()
	end

	return fold
end

function PANEL:Card(column, title, variant)
	local card = column:Add("ixStoryCard")
	card:Dock(TOP)
	GC.DockMargin(card, 0, 0, 0, 12)
	card:SetCard(title, variant)

	return card
end

function PANEL:Meter(column, label, frac, bGreen)
	local row = column:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(ss(28))
	GC.DockMargin(row, 0, 0, 0, 6)

	frac = Clamp(frac or 0, 0, 1)

	row.Paint = function(_, w, h)
		local tone = bGreen and C.green or C.red
		local font = GC.GetFont("cond", 13.5)

		GC.DrawText(GC.editor.Ellipsize(tostring(label), font, w - ss(50)), font, 0, ss(9),
			C.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		GC.DrawText(math.Round(frac * 100).."%", GC.GetFont("val", 12), w, ss(9), tone,
			TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

		surface.SetDrawColor(Over(PALETTE.red, 0.12, {12, 9, 8}))
		surface.DrawRect(0, h - ss(5), w, ss(5))
		surface.SetDrawColor(tone)
		surface.DrawRect(0, h - ss(5), w * frac, ss(5))
	end

	return row
end

function PANEL:StepBar(column, done, total)
	total = math.max(1, math.floor(total or 1))
	done = Clamp(math.floor(done or 0), 0, total)

	local row = column:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(ss(6))
	GC.DockMargin(row, 0, 6, 0, 0)

	row.Paint = function(_, w, h)
		local gap = ss(3)
		local each = (w - gap * (total - 1)) / total

		for index = 1, total do
			local x = (index - 1) * (each + gap)

			if (index <= done) then
				surface.SetDrawColor(C.red)
				surface.DrawRect(x, 0, each, h)
			elseif (index == done + 1) then
				surface.SetDrawColor(Over(PALETTE.red, 0.3, {12, 9, 8}))
				surface.DrawRect(x, 0, each, h)
				surface.SetDrawColor(C.red)
				surface.DrawOutlinedRect(x, 0, each, h, math.max(1, ss(1)))
			else
				surface.SetDrawColor(Over(PALETTE.red, 0.14, {12, 9, 8}))
				surface.DrawRect(x, 0, each, h)
			end
		end
	end

	return row
end

function PANEL:Buttons(column, specs)
	if (#specs == 0) then
		return
	end

	local row = column:Add("EditablePanel")
	row:Dock(TOP)
	GC.DockMargin(row, 0, 0, 0, 8)
	row:SetTall(ss(28))

	local made = {}

	for _, spec in ipairs(specs) do
		local button = row:Add("ixStoryBtn")
		button:SetLabel(spec.text)
		button:SetKeycap(spec.key)
		button:SetVariant(spec.danger and "dgr" or (spec.primary and "pri" or ""))
		button.DoClick = spec.fn

		if (spec.disabled) then
			button:SetEnabled2(false)
		end

		made[#made + 1] = button
	end

	row.PerformLayout = function(pnl, w)
		local height, gap = ss(28), ss(8)
		local x, y = 0, 0

		for _, button in ipairs(made) do
			button:SizeToLabel()

			local width = math.min(button:GetWide(), math.max(ss(60), w))

			if (x > 0 and x + width > w) then
				x = 0
				y = y + height + gap
			end

			button:SetPos(x, y)
			button:SetSize(width, height)

			x = x + width + gap
		end

		pnl:SetTall(y + height)
	end

	return row
end

function PANEL:Check(column, status, id, desc, fixText, fixFn)
	local row = column:Add("ixStoryChk")
	row:Dock(TOP)
	row:SetCheck(status, id, desc)

	if (fixFn) then
		local button = row:Add("ixStoryBtn")
		button:Dock(RIGHT)
		button:SetLabel(fixText)
		button:SizeToLabel(20)
		button:SetWide(button:GetWide())
		GC.DockMargin(button, 0, 5, 0, 5)
		button.DoClick = fixFn
		row.fixWide = button:GetWide() + ss(12)
	end

	return row
end

function PANEL:Issues(column, issues, fixText, fixFn)
	if (#(issues or {}) == 0) then
		return self:Line(column, L("storyAdminNoIssues"), C.green)
	end

	for _, issue in ipairs(issues) do
		local phrase = ISSUE_PHRASE[issue.id]
		local status = "ok"

		if (issue.severity >= ix.storyadmin.SEVERITY.error) then
			status = "fail"
		elseif (issue.severity == ix.storyadmin.SEVERITY.warn) then
			status = "warn"
		end

		local detail = issue.detail or (issue.members and table.concat(issue.members, ", ")) or ""
		local canFix = fixFn and issue.severity >= ix.storyadmin.SEVERITY.warn

		self:Check(column, status, phrase and L(phrase) or issue.id, detail,
			canFix and fixText or nil, canFix and fixFn or nil)
	end
end

vgui.Register("ixGratuaStoryAdmin", PANEL, "EditablePanel")
