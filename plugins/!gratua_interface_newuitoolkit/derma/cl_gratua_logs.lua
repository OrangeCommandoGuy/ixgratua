local GC = ix.gratua

local function Ss(px) return GC.Scale(px) end

local LOGS_PER_PAGE = 25
local SEARCH_COOLDOWN = 3

local COLUMNS = {
	{key = "id",      frac = 0.07, phrase = "gcLogColID"},
	{key = "time",    frac = 0.17, phrase = "gcLogColTime"},
	{key = "steamid", frac = 0.19, phrase = "gcLogColSteam"},
	{key = "text",    frac = 0.57, phrase = "gcLogColText"}
}

local DEATH_WORDS = {"died", "death", "killed"}
local KNOCK_WORDS = {"knocked"}

local function MatchesAny(text, words)
	text = text:lower()

	for i = 1, #words do
		if (text:find(words[i], 1, true)) then return true end
	end

	return false
end

local function FitText(text, font, maxW)
	surface.SetFont(font)

	if (maxW <= 0 or surface.GetTextSize(text) <= maxW) then return text end

	local budget = maxW - surface.GetTextSize("...")
	local len = utf8.len(text) or text:len()

	while (len > 1) do
		local candidate = text:utf8sub(1, len)
		if (surface.GetTextSize(candidate) <= budget) then return candidate.."..." end

		len = len - 1
	end

	return "..."
end

local function ColumnX(w, index)
	local x = 0

	for i = 1, index - 1 do
		x = x + w * COLUMNS[i].frac
	end

	return x, w * COLUMNS[index].frac
end

local PANEL = {}

function PANEL:Init()
	ix.gui.logs = self

	self.page = 1
	self.requestedLogTypes = {}
	self.requestedLogs = {}
	self.rows = {}

	self.side = self:Add("ixGratuaPanel")
	self.side:SetVariant("panel")
	self.side:SetBrackets("tlbr")
	self.side:Dock(LEFT)
	self.side:SetWide(Ss(392))
	self.side:DockPadding(Ss(22), Ss(20), Ss(22), Ss(20))

	self.search = self.side:Add("ixGratuaButton")
	self.search:SetButtonStyle("solid")
	self.search:SetActiveText(L("gcLogSearch"))
	self.search:Dock(BOTTOM)
	self.search:SetTall(Ss(54))
	GC.DockMargin(self.search, 0, 16, 0, 0)
	self.search.DoClick = function() self:Search() end

	self.filters = self.side:Add("ixGratuaScroll")
	self.filters:Dock(FILL)

	self.main = self:Add("EditablePanel")
	self.main:Dock(FILL)
	GC.DockMargin(self.main, 22, 0, 0, 0)

	self.head = self.main:Add("EditablePanel")
	self.head:Dock(TOP)
	self.head:SetTall(Ss(38))
	self.head.Paint = function(_, w, h)
		local c = GC.colors
		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(c.red, 16))
		GC.DrawNotchedBorder(0, 0, w, h, c.redLine, math.max(1, Ss(1)))

		for i = 1, #COLUMNS do
			local x, cw = ColumnX(w, i)
			GC.DrawText(
				L(COLUMNS[i].phrase),
				GC.GetFont("label", 17),
				x + Ss(12),
				h * 0.5,
				c.red,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			if (i > 1) then
				surface.SetDrawColor(GC.WithAlpha(c.red, 40))
				surface.DrawRect(x, Ss(7), math.max(1, Ss(1)), h - Ss(14))
			end
		end
	end

	self:BuildPager()

	self.list = self.main:Add("ixGratuaScroll")
	self.list:Dock(FILL)
	GC.DockMargin(self.list, 0, 8, 0, 8)

	netstream.Start("ixRequestLogTypes")
	self:Rebuild()
end

function PANEL:AddField(labelPhrase, placeholderPhrase)
	local field = self.filters:Add("ixGratuaField")
	field:Dock(TOP)
	GC.DockMargin(field, 0, 0, Ss(8), 14)
	field:SetLabel(L(labelPhrase))
	field:SetPlaceholder(L(placeholderPhrase))
	field:SetEntryTall(46)
	field:SizeToContents()

	field.entry:SetEnterAllowed(true)
	field.entry.OnEnter = function() self:Search() end

	return field
end

function PANEL:AddToggle(labelPhrase, bDefault)
	local row = self.filters:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(Ss(44))
	GC.DockMargin(row, 0, 0, Ss(8), 12)

	local toggle = row:Add("ixGratuaToggle")
	toggle:Dock(RIGHT)
	toggle:SetWide(Ss(88))
	toggle:SetState(bDefault and true or false)

	local label = row:Add("ixGratuaLabel")
	label:SetPreset("label")
	label:SetTextSize(18)
	label:SetText(L(labelPhrase))
	label:Dock(FILL)

	return toggle
end

function PANEL:Rebuild()
	if (!IsValid(self.filters)) then return end

	self.filters:Clear()

	self.fAfter = self:AddField("gcLogAfter", "gcLogTimeHint")
	self.fAfter.entry:SetValue(ix.option and ix.option.Get("logDefaultTime", "1d") or "1d")

	self.fBefore = self:AddField("gcLogBefore", "gcLogTimeHint")
	self.fSteamID = self:AddField("gcLogSteamID", "gcLogSteamHint")
	self.fText = self:AddField("gcLogText", "gcLogTextHint")
	self.fDistance = self:AddField("gcLogDistance", "gcLogDistanceHint")
	self.fMap = self:AddField("gcLogMap", "gcLogMapHint")

	if (!table.IsEmpty(self.requestedLogTypes)) then
		local field = self.filters:Add("ixGratuaField")
		field:Dock(TOP)
		GC.DockMargin(field, 0, 0, Ss(8), 14)
		field:SetLabel(L("gcLogType"))
		field:SizeToContents()

		local options = {
			{value = "", text = L("gcLogTypeAny")},
			{value = "raw", text = "raw"}
		}
		local types = table.Copy(self.requestedLogTypes)
		table.sort(types)

		for i = 1, #types do
			options[#options + 1] = {value = types[i], text = types[i]}
		end

		local select = field:Add("ixGratuaSelect")
		select:Dock(TOP)
		select:SetTall(Ss(46))
		GC.DockMargin(select, 0, 8, 0, 0)
		select:SetOptions(options)
		select:SetValue("")

		field.entry:Remove()
		self.fType = select
	end

	self.tDesc = self:AddToggle("gcLogReversed", true)
	self.tHighlight = self:AddToggle("gcLogHighlight", true)

	self:FillLogs()
end

function PANEL:BuildPager()
	self.pager = self.main:Add("EditablePanel")
	self.pager:Dock(BOTTOM)
	self.pager:SetTall(Ss(50))

	self.first = self.pager:Add("ixGratuaButton")
	self.first:SetActiveText(L("gcLogFirstPage"))
	self.first:Dock(LEFT)
	self.first:SetWide(Ss(210))
	self.first.DoClick = function()
		if (self.page == 1) then return end
		self.page = 1
		self:UpdatePage()
	end

	self.next = self.pager:Add("ixGratuaButton")
	self.next:SetActiveText(">")
	self.next:Dock(RIGHT)
	self.next:SetWide(Ss(64))
	self.next.DoClick = function()
		self.page = self.page + 1
		self:UpdatePage()
	end

	self.prev = self.pager:Add("ixGratuaButton")
	self.prev:SetActiveText("<")
	self.prev:Dock(RIGHT)
	self.prev:SetWide(Ss(64))
	GC.DockMargin(self.prev, 0, 0, 8, 0)
	self.prev.DoClick = function()
		if (self.page <= 1) then return end
		self.page = self.page - 1
		self:UpdatePage()
	end

	self.pageLabel = self.pager:Add("ixGratuaLabel")
	self.pageLabel:SetPreset("label")
	self.pageLabel:SetTextSize(19)
	self.pageLabel:SetAlignX(TEXT_ALIGN_CENTER)
	self.pageLabel:Dock(FILL)
	self.pageLabel:SetText(L("gcLogPage", self.page))
end

function PANEL:AddRow(record, index)
	local row = self.list:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(Ss(30))
	row:SetCursor("hand")
	row.record = record

	local text = tostring(record.text or "")
	local bDeath = MatchesAny(text, DEATH_WORDS)
	local bKnock = !bDeath and record.log_type != "chat" and MatchesAny(text, KNOCK_WORDS)

	local cells = {
		tostring(record.id or "?"),
		os.date("%Y-%m-%d %X", tonumber(record.datetime) or 0),
		record.steamid and util.SteamIDFrom64(record.steamid) or "?",
		text
	}

	row.hover = 0
	row.Paint = function(s, w, h)
		local c = GC.colors
		s.hover = GC.Approach(s.hover, s:IsHovered() and 1 or 0)

		if (index % 2 == 0) then
			surface.SetDrawColor(GC.WithAlpha(c.ink, 90))
			surface.DrawRect(0, 0, w, h)
		end

		if (self.tHighlight and self.tHighlight:GetState()) then
			if (bDeath) then
				surface.SetDrawColor(GC.WithAlpha(c.red, 30))
				surface.DrawRect(0, 0, w, h)
			elseif (bKnock) then
				surface.SetDrawColor(GC.WithAlpha(c.amber, 26))
				surface.DrawRect(0, 0, w, h)
			end
		end

		if (s.hover > 0.01) then
			surface.SetDrawColor(GC.WithAlpha(c.redHot, 26 * s.hover))
			surface.DrawRect(0, 0, w, h)

			surface.SetDrawColor(GC.WithAlpha(c.red, 200 * s.hover))
			surface.DrawRect(0, 0, math.max(1, Ss(2)), h)
		end

		local textColor = bDeath and c.red or (bKnock and c.amber or c.txDim)
		local font = GC.GetFont("val", 17)

		for i = 1, #COLUMNS do
			local x, cw = ColumnX(w, i)
			local value = cells[i]

			if (i == #COLUMNS) then
				if (s.fitWidth != cw) then
					s.fitWidth = cw
					s.fitText = FitText(value, font, cw - Ss(20))
				end

				value = s.fitText
			end

			GC.DrawText(
				value,
				font,
				x + Ss(12),
				h * 0.5,
				(i == #COLUMNS) and textColor or c.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end
	end

	row.OnMousePressed = function(s, code)
		if (code == MOUSE_RIGHT) then
			self:OpenRecordMenu(record)
		end
	end

	self.rows[#self.rows + 1] = row

	return row
end

function PANEL:AddNotice(phrase, ...)
	local label = self.list:Add("ixGratuaLabel")
	label:SetPreset("label")
	label:SetTextSize(19)
	label:SetTextColor(GC.colors.txFaint)
	label:SetAlignX(TEXT_ALIGN_CENTER)
	label:SetText(L(phrase, ...))
	label:Dock(TOP)
	label:SetTall(Ss(40))
	GC.DockMargin(label, 0, 20, 0, 0)

	self.rows[#self.rows + 1] = label
end

function PANEL:FillLogs(bPage)
	if (!IsValid(self.list)) then return end

	self.list:Clear()
	self.rows = {}

	local data = self:GetCache(self.page) or self.requestedLogs
	self.lineCount = 0

	if (isnumber(data)) then
		self:AddNotice("gcLogCooldown", data)
	elseif (istable(data) and !table.IsEmpty(data)) then
		local index = 0

		for _, record in pairs(data) do
			index = index + 1
			self:AddRow(record, index)
		end

		self.lineCount = index
		self:SetCache(self.page, table.Copy(data))
	else
		self:AddNotice("gcLogEmpty")
	end

	if (bPage) then
		self:UpdatePage(true)
	end
end

function PANEL:OpenRecordMenu(record)
	local menu = DermaMenu()
	menu:SetPos(input.GetCursorPos())

	menu:AddOption(L("gcLogCopy"), function()
		SetClipboardText("["..os.date("%Y-%m-%d %X", tonumber(record.datetime) or 0).."] "..tostring(record.text or ""))
	end)

	if (record.steamid) then
		menu:AddOption(L("gcLogCopySteam"), function()
			SetClipboardText(util.SteamIDFrom64(record.steamid))
		end)

		menu:AddOption(L("gcLogCopySteam64"), function()
			SetClipboardText(record.steamid)
		end)
	end

	if (record.pos_x) then
		local pos = Vector(record.pos_x, record.pos_y, record.pos_z)

		if (CAMI.PlayerHasAccess(LocalPlayer(), "Helix - Tp", nil)) then
			menu:AddOption(L("gcLogTeleport"), function()
				netstream.Start("ixLogTeleport", pos)
			end)
		end

		menu:AddOption(L("gcLogMark"), function()
			local plugin = ix.plugin.list["betterlogs"]
			if (plugin and plugin.LogMark) then
				plugin:LogMark(pos, record)
			end
		end)
	end

	menu:MakePopup()
end

function PANEL:Search()
	local curTime = CurTime()

	if (self.nextSearch and self.nextSearch > curTime) then
		LocalPlayer():NotifyLocalized("gcLogCooldown", math.ceil(self.nextSearch - curTime))
		return
	end

	self.nextSearch = curTime + SEARCH_COOLDOWN
	self.page = 1

	self:SetCache()
	surface.PlaySound("helix/ui/press.wav")
	self:RequestLogs()
end

function PANEL:RequestLogs()
	netstream.Start("ixRequestLogs", {
		before = ix.util.GetStringTime(self.fBefore.entry:GetValue()),
		after = ix.util.GetStringTime(self.fAfter.entry:GetValue()),
		steamid = self.fSteamID.entry:GetValue(),
		distance = tonumber(self.fDistance.entry:GetValue()),
		text = self.fText.entry:GetValue(),
		logType = self.fType and self.fType:GetValue() or nil,
		map = self.fMap.entry:GetValue(),
		logsPerPage = LOGS_PER_PAGE,
		currentPage = self.page,
		desc = self.tDesc:GetState()
	})
end

function PANEL:UpdatePage(bNoRequest)
	self.prev:SetDisabled(self.page == 1)
	self.next:SetDisabled((self.lineCount or 0) < LOGS_PER_PAGE)
	self.pageLabel:SetText(L("gcLogPage", self.page))

	if (bNoRequest) then return end

	if (self:GetCache(self.page)) then
		self:FillLogs(true)
	else
		self:RequestLogs()
	end
end

function PANEL:GetCache(page)
	local client = LocalPlayer()
	client.logCache = client.logCache or {}
	return client.logCache[page]
end

function PANEL:SetCache(page, cache)
	local client = LocalPlayer()
	client.logCache = client.logCache or {}

	if (page) then
		client.logCache[page] = cache
	else
		client.logCache = {}
	end
end

vgui.Register("ixGratuaLogs", PANEL, "EditablePanel")
