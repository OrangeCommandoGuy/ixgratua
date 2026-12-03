local PLUGIN = PLUGIN
local UI = ix.balance.ui

local function Scale(px)
	return ix.gratua.Scale(px)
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

local PANEL = {}

function PANEL:Init()
	ix.gui.balance = self

	local GC = ix.gratua

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)

	self.tab = ix.balance.ui.STATE.tab or "overview"
	self.selection = table.Copy(ix.balance.ui.STATE.selection or {})
	self.problemsOnly = ix.balance.ui.STATE.problemsOnly == true
	self.auto = ix.balance.ui.STATE.auto != false
	self.data = {
		indicators = {},
		tuners = {},
		advisor = {},
		events = {},
		health = {},
		ops = {},
		sample = {}
	}
	self.filter = ""
	self.nextRefresh = CurTime() + ix.balance.ui.REFRESH_INTERVAL
	self.rowKeys = {}
	self.tunerRows = {}
	self.tabButtons = {}

	self:BuildBar()
	self:BuildLive()

	self.body = self:Add("EditablePanel")
	self.body:Dock(FILL)
	GC.DockPadding(self.body, ix.balance.ui.PAD_X, ix.balance.ui.PAD_T, ix.balance.ui.PAD_X, ix.balance.ui.PAD_B)

	self.rail = self.body:Add("EditablePanel")
	self.rail:Dock(LEFT)
	self.rail:SetWide(Scale(ix.balance.ui.RAIL_W))
	self.rail.Paint = function(_, w, h) PLUGIN:PaintPane(w, h) end

	self.railHead = self.rail:Add("EditablePanel")
	self.railHead:Dock(TOP)
	self.railHead:SetTall(Scale(34))
	self.railHead.Paint = function(_, w, h) self:PaintRailHead(w, h) end

	self.list = self.rail:Add("ixGratuaScroll")
	self.list:Dock(FILL)

	self.detail = self.body:Add("EditablePanel")
	self.detail:Dock(FILL)
	GC.DockMargin(self.detail, ix.balance.ui.GAP, 0, 0, 0)
	self.detail.Paint = function(_, w, h) PLUGIN:PaintPane(w, h) end

	self.detailScroll = self.detail:Add("ixGratuaScroll")
	self.detailScroll:Dock(FILL)
	GC.DockMargin(self.detailScroll, 14, 12, 14, 12)

	self:Rebuild(true)
end

function PANEL:BuildBar()
	local GC = ix.gratua
	local bar = self:Add("EditablePanel")

	bar:Dock(TOP)
	bar:SetTall(Scale(ix.balance.ui.BAR_H))

	bar.Paint = function(_, w, h)
		GC.DrawHeaderBand(0, 0, w, h, "red", {})
	end

	self.bar = bar

	local title = bar:Add("EditablePanel")
	title:Dock(LEFT)
	title:SetWide(Scale(ix.balance.ui.TITLE_W))
	title.Paint = function(_, w, h)
		GC.DrawTracked(L("balTitle"), GC.GetFont("disp", 20), Scale(ix.balance.ui.PAD_X), h * 0.5 - Scale(9), GC.colors.tx, 0.12)
		GC.DrawText(
			L("balSubtitle"),
			GC.GetFont("cond", 11),
			Scale(ix.balance.ui.PAD_X),
			h * 0.5 + Scale(8),
			GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	for index, tab in ipairs(ix.balance.ui.TABS) do
		local button = bar:Add("ixBalanceTab")
		button:Dock(LEFT)
		GC.DockMargin(button, 0, 12, 0, 12)
		button:SetTab(L(tab.phrase), tostring(index), self.tab == tab.key)
		button.DoClick = function()
			self:SetTab(tab.key)
		end

		self.tabButtons[tab.key] = button
	end

	local close = bar:Add("ixBalanceButton")
	close:Dock(RIGHT)
	GC.DockMargin(close, 8, 14, ix.balance.ui.PAD_X, 14)
	close:SetLabel(L("balClose"), 14)
	close:SetWide(Scale(96))
	close.DoClick = function()
		self:Remove()
	end

	local refresh = bar:Add("ixBalanceButton")
	refresh:Dock(RIGHT)
	GC.DockMargin(refresh, 8, 14, 0, 14)
	refresh:SetLabel(L("balRefresh"), 14)
	refresh:SetWide(Scale(110))
	refresh.DoClick = function()
		self:Request(true)
	end

	local auto = bar:Add("ixBalanceButton")
	auto:Dock(RIGHT)
	GC.DockMargin(auto, 8, 14, 0, 14)
	auto:SetLabel(L("balAuto"), 14)
	auto:SetWide(Scale(84))
	auto:SetActive(self.auto)
	auto.DoClick = function()
		self:ToggleAuto()
	end

	self.autoButton = auto

	local search = bar:Add("ixGratuaEntry")
	search:Dock(RIGHT)
	GC.DockMargin(search, 8, 16, 12, 16)
	search:SetWide(Scale(ix.balance.ui.SEARCH_W))
	search:SetEntryFont("cond", 16)
	search:SetTextInsetRef(12)
	search:SetFlat(true, function(entry, w, h)
		surface.SetDrawColor(GC.WithAlpha(GC.colors.ink, 160))
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(GC.WithAlpha(GC.Accent("red").main, entry:HasFocus() and 220 or 90))
		surface.DrawRect(0, h - Scale(2), w, Scale(2))
	end)
	search:SetPlaceholderText(L("balSearchHint"))
	search:SetUpdateOnType(true)

	search.OnValueChange = function(entry)
		self.filter = tostring(entry:GetValue() or "")
		self:Rebuild()
	end

	local typedOld = search.OnKeyCodeTyped

	search.OnKeyCodeTyped = function(entry, key)
		if (key == KEY_ESCAPE or key == KEY_ENTER or key == KEY_PAD_ENTER) then
			self:RequestFocus()
			return true
		end

		if (typedOld) then
			return typedOld(entry, key)
		end
	end

	self.searchEntry = search
end

function PANEL:BuildLive()
	local GC = ix.gratua
	local live = self:Add("EditablePanel")

	live:Dock(TOP)
	live:SetTall(Scale(ix.balance.ui.LIVE_H))
	GC.DockPadding(live, ix.balance.ui.PAD_X, 6, ix.balance.ui.PAD_X, 6)
	live.Paint = function(_, w, h) self:PaintLive(w, h) end

	self.live = live
	self.meters = {}

	for _, domain in ipairs(ix.balance.DOMAINS) do
		local block = live:Add("EditablePanel")
		block:Dock(LEFT)
		block:SetWide(Scale(ix.balance.ui.LIVE_BLOCK_W))
		block.domain = domain
		block.Paint = function(_, w, h) self:PaintLiveBlock(block, w, h) end

		local meter = block:Add("ixGratuaMeter")
		meter:SetTotal(ix.balance.ui.METER_SEGMENTS)
		meter:SetAccent("cyan")
		meter:SetFraction(0, true)
		block.PerformLayout = function(_, w, h)
			meter:SetPos(0, h - Scale(10))
			meter:SetSize(w - Scale(24), Scale(6))
		end

		self.meters[domain] = meter
	end
end

function PANEL:PaintLiveBlock(block, w, h)
	local GC = ix.gratua
	local score = (self.data.health or {})[block.domain]
	local accent = PLUGIN:ScoreAccent(score)
	local text = score and (tostring(math.Round(score))..L("balScoreSuffix")) or L("balScoreNone")
	local title = L(UI.DOMAIN_PHRASE[block.domain]):utf8upper()

	GC.DrawTracked(title, GC.GetFont("sub", 11), 0, Scale(4), GC.colors.txDim, 0.14)
	GC.DrawText(
		text,
		GC.GetFont("val", 15),
		w - Scale(24),
		Scale(4),
		PLUGIN:AccentColor(accent or "cyan"),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:DataAge()
	local minutes = tonumber(self.data.minutes) or 0
	local sample = self.data.sample or {}

	return L("balDataAge", PLUGIN:Duration(minutes * 60), tostring(sample.players or 0), tostring(sample.bots or 0))
end

function PANEL:PaintLive(w, h)
	local GC = ix.gratua
	local overall = (self.data.health or {}).overall
	local x = Scale(ix.balance.ui.PAD_X) + Scale(ix.balance.ui.LIVE_BLOCK_W) * #ix.balance.DOMAINS + Scale(10)
	local verdict = overall and L("balOverall", tostring(math.Round(overall))) or L("balOverallNone")

	GC.DrawText(
		verdict,
		GC.GetFont("label", 15),
		x,
		h * 0.5 - Scale(8),
		PLUGIN:AccentColor(PLUGIN:ScoreAccent(overall) or "cyan"),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		self:DataAge(),
		GC.GetFont("cond", 12),
		x,
		h * 0.5 + Scale(9),
		GC.colors.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 60))
	surface.DrawRect(Scale(ix.balance.ui.PAD_X), h - 1, w - Scale(ix.balance.ui.PAD_X) * 2, 1)
end

function PANEL:PaintRailHead(w, h)
	local GC = ix.gratua
	local count = #(self.rowKeys or {})
	local text = self.problemsOnly and L("balRailProblems", count) or L("balRailAll", count)

	GC.DrawTracked(text:utf8upper(), GC.GetFont("sub", 11), Scale(14), h * 0.5 - Scale(6), GC.colors.txDim, 0.14)

	surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 60))
	surface.DrawRect(0, h - 1, w, 1)
end

function PANEL:UpdateLive()
	local health = self.data.health or {}

	for domain, meter in pairs(self.meters) do
		local score = health[domain]

		meter:SetAccent(PLUGIN:ScoreAccent(score) or "cyan")
		meter:SetFraction(score and (score / 100) or 0)
	end
end

function PANEL:SetData(snapshot)
	if (!istable(snapshot)) then
		return
	end

	self.data = snapshot
	self.dataAt = CurTime()
	self:UpdateLive()
	self:Rebuild()
end

function PANEL:OwnsPanel(other)
	local node = other

	while (IsValid(node)) do
		if (node == self) then
			return true
		end

		node = node:GetParent()
	end

	return false
end

function PANEL:ReclaimFocus()
	local focus = vgui.GetKeyboardFocus()

	if (!IsValid(focus) or focus == self or !self:OwnsPanel(focus)) then
		return
	end

	if (isfunction(focus.GetText) and isfunction(focus.SetCaretPos)) then
		return
	end

	self:RequestFocus()
end

function PANEL:Think()
	self:ReclaimFocus()

	if (!self.auto or CurTime() < self.nextRefresh) then
		return
	end

	self:Request()
end

function PANEL:Request()
	self.nextRefresh = CurTime() + ix.balance.ui.REFRESH_INTERVAL
	netstream.Start("ixBalanceRefresh")
end

function PANEL:SetTab(key)
	if (self.tab == key) then
		return
	end

	self.tab = key

	for tabKey, button in pairs(self.tabButtons) do
		button.active = (tabKey == key)
	end

	self:Rebuild()
end

function PANEL:CycleTab(delta)
	local index = 1

	for i, tab in ipairs(ix.balance.ui.TABS) do
		if (tab.key == self.tab) then
			index = i
			break
		end
	end

	self:SetTab(ix.balance.ui.TABS[(index - 1 + delta) % #ix.balance.ui.TABS + 1].key)
end

function PANEL:Select(key)
	self.selection[self.tab] = key
	self:Rebuild()
end

function PANEL:GoTo(tab, key)
	self.selection[tab] = key
	self.tab = tab

	for tabKey, button in pairs(self.tabButtons) do
		button.active = (tabKey == tab)
	end

	self:Rebuild()
end

function PANEL:MoveSelection(delta)
	local keys = self.rowKeys or {}

	if (#keys == 0) then
		return
	end

	local index = 0

	for i, key in ipairs(keys) do
		if (key == self.selection[self.tab]) then
			index = i
			break
		end
	end

	if (index == 0) then
		index = (delta > 0) and 0 or 1
	end

	self:Select(keys[(index - 1 + delta) % #keys + 1])
end

function PANEL:ToggleProblems()
	self.problemsOnly = !self.problemsOnly
	self:Rebuild()
end

function PANEL:ToggleAuto()
	self.auto = !self.auto

	if (IsValid(self.autoButton)) then
		self.autoButton:SetActive(self.auto)
	end
end

function PANEL:OnApplied(ack)
	self.lastAck = ack
	self.lastAckAt = CurTime()
	self:Request(true)
end

function PANEL:SetProjection(projection)
	self.projection = projection
	self.detailSignature = nil
	self:Rebuild()
end

local NUMBER_KEYS = {_G.KEY_1 or -101, _G.KEY_2 or -102, _G.KEY_3 or -103,
	_G.KEY_4 or -104, _G.KEY_5 or -105, _G.KEY_6 or -106}

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:Remove()
		return true
	end

	if (IsValid(self.searchEntry) and self.searchEntry:HasFocus()) then
		return
	end

	if (key == KEY_DOWN) then
		self:MoveSelection(1)
		return true
	elseif (key == KEY_UP) then
		self:MoveSelection(-1)
		return true
	elseif (key == KEY_TAB) then
		self:CycleTab(input.IsShiftDown() and -1 or 1)
		return true
	elseif (key == (_G.KEY_SLASH or -107) or (key == KEY_F and input.IsControlDown())) then
		self.searchEntry:RequestFocus()
		return true
	elseif (key == KEY_P) then
		self:ToggleProblems()
		return true
	elseif (key == KEY_A) then
		self:ToggleAuto()
		return true
	elseif (key == KEY_R) then
		self:Request(true)
		return true
	end

	for index, code in ipairs(NUMBER_KEYS) do
		if (key == code and ix.balance.ui.TABS[index]) then
			self:SetTab(ix.balance.ui.TABS[index].key)
			return true
		end
	end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(ix.gratua.colors.bg)
	surface.DrawRect(0, 0, w, h)
end

function PANEL:PaintOver(w, h)
	local GC = ix.gratua
	local factor = self:GetAlpha() / 255

	render.DrawMercChromaticAberration(UI.FX_ABERRATION * factor, true)
	render.DrawMercVHS1(UI.FX_VHS * factor, UI.FX_VHS * factor)
	GC.DrawNotchedScanlinesOpts(0, 0, w, h, false, {
		color = Color(22, 21, 21, 100),
		gap = GC.Scale(4),
		sweepColor = GC.WithAlpha(GC.Accent("red").main, 2)
	})
	GC.DrawBloomPass({
		octaves = 12,
		threshold = 0.65,
		strength = math.sin(CurTime() * 2),
		size = 24,
		color = Color(255, 120, 100)
	})
	render.DrawMercFilmGrain(3, 2, UI.FX_GRAIN * factor, 0, 0.7)

	local ops = self.data.ops or {}
	local y = h - Scale(16)
	local font = GC.GetFont("sub", 10.5)
	local cost = L("balCost", PLUGIN:Compact(ops.hookMs or 0, 2), PLUGIN:Compact(ops.closeMs or 0, 2),
		PLUGIN:Compact((ops.snapshotBytes or 0) / 1024, 1), L(ops.profiling and "balOn" or "balOff"))

	if ((ops.missingKeys or 0) > 0) then
		cost = cost.."  ·  "..L("balMissingKeys", ops.missingKeys)
	end

	GC.DrawText(
		cost, font, Scale(UI.PAD_X), y,
		GC.WithAlpha(GC.colors.txFaint, 170), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		L("balLegend"), font, w - Scale(UI.PAD_X), y,
		GC.WithAlpha(GC.colors.txFaint, 150), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER
	)
end

function PANEL:OnRemove()
	ix.balance.ui.STATE.tab = self.tab
	ix.balance.ui.STATE.selection = table.Copy(self.selection)
	ix.balance.ui.STATE.problemsOnly = self.problemsOnly
	ix.balance.ui.STATE.auto = self.auto

	if (ix.gui.balance == self) then
		ix.gui.balance = nil
	end
end

function PANEL:Result(id)
	return (self.data.indicators or {})[id]
end

function PANEL:TunerEntry(id)
	return (self.data.tuners or {})[id] or {}
end

function PANEL:CanManage()
	return self.data.canManage == true
end

function PANEL:Registry()
	return ix.balance.ui.registry or {indicators = {}, tuners = {}, headline = {}}
end

function PANEL:AddHead(parent, text)
	local head = parent:Add("ixBalanceHead")
	head:Dock(TOP)
	ix.gratua.DockMargin(head, 0, 8, 0, 4)
	head:SetText(text)

	return head
end

function PANEL:AddText(parent, text, style, px)
	local block = parent:Add("ixBalanceText")
	block:Dock(TOP)
	ix.gratua.DockMargin(block, 0, 2, 0, 6)
	block:SetText(text, style, px)

	return block
end

function PANEL:AddCard(parent, id, opts)
	local def = PLUGIN:IndicatorDef(id)

	if (!def) then
		return nil
	end

	local card = parent:Add("ixBalanceCard")
	card:Dock(TOP)
	ix.gratua.DockMargin(card, 0, 0, 0, 10)
	card:SetIndicator(def, self:Result(id), PLUGIN:ClientSeries(id), opts)
	card.DoClick = function()
		if (ix.balance.ui.DOMAIN_TABS[def.domain]) then
			self:GoTo(def.domain, "ind:"..id)
		end
	end
	card.OnChip = function(_, tunerID)
		local row = self.tunerRows[tunerID]

		if (IsValid(row) and IsValid(self.detailScroll) and self.detailScroll.ScrollToChild) then
			self.detailScroll:ScrollToChild(row)
		end
	end

	return card
end

function PANEL:AddTunerRow(parent, id)
	local def = PLUGIN:TunerDef(id)

	if (!def) then
		return nil
	end

	local row = parent:Add("ixBalanceTunerRow")
	row:Dock(TOP)
	row:SetTuner(def, self:TunerEntry(id), self:CanManage())

	self.tunerRows[id] = row

	return row
end

function PANEL:AddAdviceRow(parent, item)
	local row = parent:Add("ixBalanceAdviceRow")
	row:Dock(TOP)
	row:SetAdvice(item, self:CanManage())

	return row
end

function PANEL:AddBars(parent, rows)
	local bars = parent:Add("ixBalanceBars")
	bars:Dock(TOP)
	ix.gratua.DockMargin(bars, 0, 4, 0, 8)
	bars:SetRows(rows)

	return bars
end

function PANEL:AddPlot(parent, class, tall)
	local plot = parent:Add(class)

	plot:Dock(TOP)
	plot:SetTall(Scale(tall or ix.balance.ui.PLOT_H))
	ix.gratua.DockMargin(plot, 0, 4, 0, 10)

	return plot
end

function PANEL:AddArea(parent, id, def)
	local series = PLUGIN:ClientSeries(id)

	if (#series < 2) then
		return nil
	end

	local result = self:Result(id)
	local area = self:AddPlot(parent, "ixBalanceArea", ix.balance.ui.PLOT_H)

	area:SetSeries(series)
	area:SetAccent(PLUGIN:BandAccent(result) or "cyan")
	area:SetFormatter(function(value) return PLUGIN:FormatValue(value, def) end)

	if (def.band and def.kind == "value") then
		area:SetBand(def.band[1], def.band[2])
	end

	return area
end

function PANEL:AddBullet(parent, def)
	local result = self:Result(def.id)

	if (!def.band or def.kind != "value" or !result or result.v == nil) then
		return nil
	end

	self:AddHead(parent, L("balChartBand"))

	local bullet = self:AddPlot(parent, "ixBalanceBullet", ix.balance.ui.BULLET_H)

	bullet:SetBullet(def, result)

	return bullet
end

function PANEL:LegendRows(axes)
	local rows = {}

	for _, axis in ipairs(axes) do
		rows[#rows + 1] = {
			label = axis.label,
			value = (axis.score or 0) / 100,
			accent = axis.accent,
			text = tostring(math.Round(axis.score or 0))
		}
	end

	return rows
end

function PANEL:RadarAxes()
	local axes = {}

	for _, def in ipairs(self:Registry().indicators) do
		local result = self:Result(def.id)

		if (result and result.score) then
			axes[#axes + 1] = {
				id = def.id,
				domain = def.domain,
				label = PLUGIN:IndicatorLabel(def.id),
				value = result.score / 100,
				accent = PLUGIN:BandAccent(result) or "cyan",
				score = result.score
			}
		end
	end

	table.sort(axes, function(a, b)
		if (a.score == b.score) then
			return a.id < b.id
		end

		return a.score < b.score
	end)

	while (#axes > ix.balance.ui.RADAR_AXES) do
		table.remove(axes)
	end

	table.sort(axes, function(a, b)
		if (a.domain == b.domain) then
			return a.id < b.id
		end

		return a.domain < b.domain
	end)

	return axes
end

function PANEL:AddTable(parent, columns, rows)
	local grid = parent:Add("ixBalanceTable")
	grid:Dock(TOP)
	ix.gratua.DockMargin(grid, 0, 4, 0, 8)
	grid:SetTable(columns, rows)

	return grid
end

function PANEL:TunersFor(id)
	local def = PLUGIN:IndicatorDef(id)
	local out, seen = {}, {}

	for _, tunerID in ipairs(def and def.moves or {}) do
		if (PLUGIN:TunerDef(tunerID) and !seen[tunerID]) then
			seen[tunerID] = true
			out[#out + 1] = tunerID
		end
	end

	for _, tuner in ipairs(self:Registry().tuners or {}) do
		if (tuner.moves and tuner.moves[id] and !seen[tuner.id]) then
			seen[tuner.id] = true
			out[#out + 1] = tuner.id
		end
	end

	return out
end

function PANEL:SourceRows()
	local result = self:Result("ecoSources")
	local rows = {}

	for _, row in ipairs(result and result.rows or {}) do
		rows[#rows + 1] = {
			label = PLUGIN:SourceLabel(row.key)..L("balSourceIn"),
			value = row.faucet,
			accent = "green",
			text = string.Comma(math.Round(row.faucet))
		}
		rows[#rows + 1] = {
			label = PLUGIN:SourceLabel(row.key)..L("balSourceOut"),
			value = row.sink,
			accent = "red",
			text = string.Comma(math.Round(row.sink))
		}
	end

	return rows
end

function PANEL:ListRows(id)
	local result = self:Result(id)
	local rows = {}

	for _, row in ipairs(result and result.rows or {}) do
		local detail = ""

		if (row.value != nil) then
			detail = PLUGIN:Compact(tonumber(row.value) or 0)
		elseif (row.minted) then
			detail = L(
				"balMintDetail",
				string.Comma(math.Round(row.money or 0)),
				PLUGIN:Compact(row.party or 1, 1),
				string.Comma(math.Round(row.minted or 0))
			)
		elseif (row.sell and row.buy) then
			detail = L("balArbitrageDetail", string.Comma(math.Round(row.sell)), string.Comma(math.Round(row.buy)))
		elseif (row.z) then
			detail = L(
				"balOutlierDetail",
				tostring(row.metric),
				PLUGIN:Compact(tonumber(row.value) or 0),
				string.format("%.1f", row.z)
			)
		elseif (row.damage) then
			detail = L("balUntunedDetail", tostring(row.damage), tostring(row.rpm))
		elseif (row.n) then
			detail = tostring(math.Round(row.n))
		end

		rows[#rows + 1] = {tostring(row.key), detail}
	end

	return rows
end

function PANEL:WeaponRows()
	local result = self:Result("cmbWeaponTable")
	local rows = {}

	for _, row in ipairs(result and result.rows or {}) do
		rows[#rows + 1] = {
			tostring(row.key),
			tostring(math.Round(row.n or 0)),
			PLUGIN:Compact(row.dmgPerHit or 0, 1),
			tostring(math.Round(row.kills or 0)),
			row.killTime and PLUGIN:Compact(row.killTime, 1) or "—",
			row.z and string.format("%.1f", row.z) or "—",
			accent = row.z and math.abs(row.z) >= ix.balance.OUTLIER_Z and "red" or nil
		}
	end

	return rows
end

function PANEL:BotRows()
	local result = self:Result("cmbBotClassTable")
	local rows = {}

	for _, row in ipairs(result and result.rows or {}) do
		rows[#rows + 1] = {
			tostring(row.key),
			tostring(math.Round(row.n or 0)),
			PLUGIN:Compact(row.dmgPerMin or 0, 1),
			tostring(math.Round(row.downs or 0)),
			tostring(math.Round(row.deaths or 0)),
			tostring(math.Round(row.killed or 0))
		}
	end

	return rows
end

function PANEL:MatchesFilter(text)
	if (self.filter == "") then
		return true
	end

	return tostring(text or ""):utf8lower():find(self.filter:utf8lower(), 1, true) != nil
end

function PANEL:IsProblem(result)
	if (!result) then
		return false
	end

	return result.band == "low" or result.band == "high"
end

function PANEL:DomainIndicators(domain)
	local values, others = {}, {}

	for _, def in ipairs(self:Registry().indicators) do
		if (def.domain == domain) then
			if (def.kind == "value") then
				values[#values + 1] = def
			else
				others[#others + 1] = def
			end
		end
	end

	for _, def in ipairs(others) do
		values[#values + 1] = def
	end

	return values
end

function PANEL:WorstInDomain(domain)
	local worstID, worstScore

	for _, def in ipairs(self:Registry().indicators) do
		if (def.domain == domain) then
			local result = self:Result(def.id)
			local score = result and result.score

			if (score and (!worstScore or score < worstScore)) then
				worstID, worstScore = def.id, score
			end
		end
	end

	return worstID and ("ind:"..worstID) or nil
end

function PANEL:ProblemIndicators()
	local out = {}

	for _, def in ipairs(self:Registry().indicators) do
		local result = self:Result(def.id)

		if (self:IsProblem(result)) then
			out[#out + 1] = {def = def, result = result}
		end
	end

	table.sort(out, function(a, b)
		local sa, sb = a.result.score or 0, b.result.score or 0

		if (sa == sb) then
			return a.def.id < b.def.id
		end

		return sa < sb
	end)

	return out
end

function PANEL:DetailView()
	return self.tab.."|"..tostring(self.selection[self.tab])
end

function PANEL:RailSignature()
	local data = self.data
	local firstEvent = (data.events or {})[1]

	return table.concat({
		util.CRC(util.TableToJSON(data.indicators or {})),
		util.CRC(util.TableToJSON(data.health or {})),
		util.CRC(util.TableToJSON(data.advisor or {})),
		tostring(firstEvent and firstEvent.serial or 0),
		self.tab, tostring(self.selection[self.tab]), self.filter, tostring(self.problemsOnly)
	}, "|")
end

function PANEL:ShownTunerValues(ids)
	local values = {}

	for _, id in ipairs(ids or {}) do
		local row = self.tunerRows[id]

		if (IsValid(row) and row:IsArmed()) then
			values[id] = row.entry
		else
			values[id] = self:TunerEntry(id)
		end
	end

	return values
end

function PANEL:AdviceKey(item)
	return "adv:"..tostring(item.tuner)..":"..tostring(item.indicator)
end

function PANEL:AdviceByKey(key)
	for _, item in ipairs(self.data.advisor or {}) do
		if (self:AdviceKey(item) == key) then
			return item
		end
	end

	return nil
end

function PANEL:EventKey(event)
	return "ev:"..tostring(event.serial)
end

function PANEL:EventByKey(key)
	for _, event in ipairs(self.data.events or {}) do
		if (self:EventKey(event) == key) then
			return event
		end
	end

	return nil
end

function PANEL:EventText(event)
	if (!event) then
		return ""
	end

	if (event.kind == "tuner") then
		local tuner = PLUGIN:TunerDef(event.tuner)
		local from = tuner and PLUGIN:FormatTuner(event.from, tuner) or tostring(event.from)
		local to = tuner and PLUGIN:FormatTuner(event.to, tuner) or tostring(event.to)

		return L("balEventTuner", tostring(event.by or "?"), PLUGIN:TunerLabel(tostring(event.tuner)), from, to)
	elseif (event.kind == "gap") then
		return L("balEventGap", tostring(event.minutes or 0))
	end

	return tostring(event.kind)
end

function PANEL:ChartFingerprint(id)
	local charts = PLUGIN:Charts()
	local out = {series = #PLUGIN:ClientSeries(id)}

	if (id == "ecoGini" and charts.lorenz) then
		out.lorenz = #charts.lorenz
	end

	if (ix.balance.ui.FLOW_INDICATORS[id] and charts.stack) then
		local total = 0

		for _, row in ipairs(charts.stack) do
			total = total + (row.total or 0)
		end

		out.stack = #charts.stack
		out.flow = math.floor(total)
	end

	if (id == "ecoSupplyTotal" and charts.heat) then
		out.heat = #charts.heat
	end

	if (id == "cmbWeaponTable" or id == "cmbWeaponOutliers") then
		out.cloud = #PLUGIN:WeaponCloud()
	end

	local _, histogram = PLUGIN:ReservoirFor(id)

	if (histogram) then
		out.samples = histogram.n
		out.peak = histogram.peak
	end

	return out
end

function PANEL:DetailSubject()
	local key = tostring(self.selection[self.tab] or "")

	if (self.tab == "overview") then
		local headline = {}

		for _, id in ipairs(self:Registry().headline or {}) do
			headline[id] = self:Result(id)
		end

		return {health = self.data.health, headline = headline, advisor = self.data.advisor, ops = self.data.ops}
	elseif (ix.balance.ui.DOMAIN_TABS[self.tab]) then
		local id = key:sub(5)

		return {
			result = self:Result(id),
			sources = (id == "ecoFaucet" or id == "ecoSink") and self:Result("ecoSources") or nil,
			tuners = self:ShownTunerValues(self:TunersFor(id)),
			charts = self:ChartFingerprint(id),
			canManage = self.data.canManage
		}
	elseif (self.tab == "advisor") then
		local item = self:AdviceByKey(key)

		return {
			item = item,
			result = item and self:Result(item.indicator) or nil,
			tuners = item and self:ShownTunerValues({item.tuner}) or {},
			projection = self.projection and (self.projection.tuner..":"..tostring(self.projection.candidate)) or "",
			canManage = self.data.canManage
		}
	end

	return {event = self:EventByKey(key)}
end

function PANEL:DetailSignature()
	return self:DetailView().."|"..util.CRC(util.TableToJSON(self:DetailSubject()))
end

function PANEL:Rebuild(bForce)
	if (!IsValid(self.list)) then
		return
	end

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
end

function PANEL:ClaimRow(key, class)
	local panel = (self.keptRows or {})[key]

	if (!IsValid(panel) or panel:GetName() != class) then
		if (IsValid(panel)) then
			panel:Remove()
		end

		panel = self.list:Add(class)
		panel:Dock(TOP)
	end

	self.rowOrder = (self.rowOrder or 0) + 1
	panel:SetZPos(self.rowOrder)
	panel:SetVisible(true)
	self.rowPanels[key] = panel

	return panel
end

function PANEL:AddRailRow(key, data)
	local row = self:ClaimRow(key, "ixBalanceRow")

	data.key = key
	data.selected = (self.selection[self.tab] == key)
	row:SetRow(data)
	row.DoClick = function()
		if (data.jump) then
			self:GoTo(data.jump, data.jumpKey or key)
		else
			self:Select(key)
		end
	end

	self.rowKeys[#self.rowKeys + 1] = key

	return row
end

function PANEL:RebuildRail()
	local offset = SaveScroll(self.list)
	local kept = self.rowPanels or {}

	self.rowPanels = {}
	self.rowOrder = 0
	self.keptRows = kept
	self.rowKeys = {}

	if (self.tab == "overview") then
		self:RailOverview()
	elseif (ix.balance.ui.DOMAIN_TABS[self.tab]) then
		self:RailDomain(self.tab)
	elseif (self.tab == "advisor") then
		self:RailAdvisor()
	else
		self:RailEvents()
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
			self.railEmpty:SetTall(Scale(60))
			self.railEmpty.Paint = function(_, w, h)
				local GC = ix.gratua
				GC.DrawText(
					L("balEmpty"),
					GC.GetFont("sub", 13),
					w * 0.5,
					h * 0.5,
					GC.colors.txFaint,
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_CENTER
				)
			end
		end

		self.railEmpty:SetZPos(9999)
		self.railEmpty:SetVisible(true)
	elseif (IsValid(self.railEmpty)) then
		self.railEmpty:SetVisible(false)
	end

	if (self.selection[self.tab] == nil and self.rowKeys[1] and self.tab != "overview") then
		self.selection[self.tab] = self.rowKeys[1]
		self.detailSignature = nil
	end

	RestoreScroll(self.list, offset)
end

function PANEL:RailOverview()
	local health = self.data.health or {}

	for _, domain in ipairs(ix.balance.DOMAINS) do
		local score = health[domain]

		self:AddRailRow("dom:"..domain, {
			title = L(ix.balance.ui.DOMAIN_PHRASE[domain]),
			value = score and tostring(math.Round(score)) or L("balScoreNone"),
			accent = PLUGIN:ScoreAccent(score) or nil,
			sub = L("balDomainScore"),
			jump = domain,
			jumpKey = self:WorstInDomain(domain)
		})
	end

	for _, entry in ipairs(self:ProblemIndicators()) do
		local def = entry.def

		if (self:MatchesFilter(PLUGIN:IndicatorLabel(def.id))) then
			self:AddRailRow("ind:"..def.id, {
				title = PLUGIN:IndicatorLabel(def.id),
				value = (def.kind == "value") and PLUGIN:FormatValue(entry.result.v, def) or tostring(entry.result.count or 0),
				accent = PLUGIN:BandAccent(entry.result),
				sub = L(ix.balance.ui.DOMAIN_PHRASE[def.domain] or "balDomainEconomy"),
				jump = ix.balance.ui.DOMAIN_TABS[def.domain] and def.domain or nil
			})
		end
	end
end

function PANEL:RailDomain(domain)
	for _, def in ipairs(self:DomainIndicators(domain)) do
		local result = self:Result(def.id)
		local bShow = self:MatchesFilter(PLUGIN:IndicatorLabel(def.id)) and (!self.problemsOnly or self:IsProblem(result))

		if (bShow) then
			local value

			if (def.kind == "value") then
				value = PLUGIN:FormatValue(result and result.v, def)
			else
				value = tostring(result and result.count or 0)
			end

			self:AddRailRow("ind:"..def.id, {
				title = PLUGIN:IndicatorLabel(def.id),
				value = value,
				accent = PLUGIN:BandAccent(result),
				sub = (result and result.band == "nodata") and L("balNoData") or (PLUGIN:TrendText(result) or "")
			})
		end
	end
end

function PANEL:RailAdvisor()
	for _, item in ipairs(self.data.advisor or {}) do
		local tuner = PLUGIN:TunerDef(item.tuner)

		if (tuner and self:MatchesFilter(PLUGIN:TunerLabel(item.tuner))) then
			self:AddRailRow(self:AdviceKey(item), {
				title = PLUGIN:TunerLabel(item.tuner),
				value = PLUGIN:FormatTuner(item.suggested, tuner),
				accent = (item.score or 0) >= ix.balance.ui.SCORE_FAIR and "amber" or "red",
				sub = PLUGIN:IndicatorLabel(item.indicator)
			})
		end
	end
end

function PANEL:RailEvents()
	for _, event in ipairs(self.data.events or {}) do
		local text = self:EventText(event)

		if (self:MatchesFilter(text)) then
			self:AddRailRow(self:EventKey(event), {
				title = text,
				value = (tonumber(event.at) or 0) > 0 and os.date("%H:%M", event.at) or "",
				accent = (event.kind == "gap") and "amber" or "cyan"
			})
		end
	end
end

function PANEL:RebuildDetail(bViewChanged)
	local scroll = self.detailScroll

	if (!IsValid(scroll)) then
		return
	end

	local offset = bViewChanged and 0 or SaveScroll(scroll)

	scroll:Clear()
	self.tunerRows = {}

	if (self.tab == "overview") then
		self:DetailOverview(scroll)
	elseif (ix.balance.ui.DOMAIN_TABS[self.tab]) then
		self:DetailIndicator(scroll, tostring(self.selection[self.tab] or ""):sub(5))
	elseif (self.tab == "advisor") then
		self:DetailAdvice(scroll, self:AdviceByKey(tostring(self.selection[self.tab] or "")))
	else
		self:DetailEvent(scroll, self:EventByKey(tostring(self.selection[self.tab] or "")))
	end

	RestoreScroll(scroll, offset)
end

function PANEL:DetailOverview(scroll)
	local GC = ix.gratua
	local headline = self:Registry().headline or {}
	local columns = ix.balance.ui.OVERVIEW_COLUMNS
	local rowPanel

	self:AddHead(scroll, L("balChartHealth"))

	local axes = self:RadarAxes()
	local health = scroll:Add("EditablePanel")
	health:Dock(TOP)
	health:SetTall(Scale(ix.balance.ui.RADAR_H))
	GC.DockMargin(health, 0, 4, 0, 10)
	self.healthBlock = health

	local overall = health:Add("ixBalanceGauge")
	overall:SetGauge((self.data.health or {}).overall, L("balOverallShort"))
	overall:SetEmphasis(true)

	local gauges = {overall}

	for _, domain in ipairs(ix.balance.DOMAINS) do
		local block = health:Add("ixBalanceGauge")

		block:SetGauge((self.data.health or {})[domain], L(ix.balance.ui.DOMAIN_PHRASE[domain]))
		gauges[#gauges + 1] = block
	end

	local radar = health:Add("ixBalanceRadar")
	radar:SetAxes(axes)

	local legend = health:Add("ixBalanceLegend")
	legend:SetRows(self:LegendRows(axes))

	self.healthRadar = radar
	self.healthLegend = legend

	health.PerformLayout = function(_, w, h)
		local gap = Scale(ix.balance.ui.GAP)
		local cell = math.floor(math.min(w * 0.46, h * 0.85 * #gauges) / #gauges)

		for index, block in ipairs(gauges) do
			block:SetPos((index - 1) * cell, 0)
			block:SetSize(cell, h)
		end

		local x = cell * #gauges + gap
		local rest = math.max(0, w - x)
		local square = math.min(rest, h)
		local spare = rest - square - gap

		radar:SetPos(x, 0)

		if (#axes > 0 and spare >= Scale(ix.balance.ui.LEGEND_MIN_W)) then
			radar:SetSize(square, h)
			radar:SetCompact(true)
			legend:SetVisible(true)
			legend:SetPos(x + square + gap, 0)
			legend:SetSize(spare, h)
		else
			radar:SetSize(rest, h)
			radar:SetCompact(false)
			legend:SetVisible(false)
		end
	end

	for index, id in ipairs(headline) do
		if ((index - 1) % columns == 0) then
			rowPanel = scroll:Add("EditablePanel")
			rowPanel:Dock(TOP)
			rowPanel:SetTall(Scale(ix.balance.ui.CARD_H))
			GC.DockMargin(rowPanel, 0, 0, 0, 10)
			rowPanel.cards = {}
			rowPanel.PerformLayout = function(row, w, h)
				local gap = Scale(10)
				local cardW = math.floor((w - gap * (columns - 1)) / columns)

				for cardIndex, card in ipairs(row.cards) do
					card:SetPos((cardIndex - 1) * (cardW + gap), 0)
					card:SetSize(cardW, h)
				end
			end
		end

		local def = PLUGIN:IndicatorDef(id)

		if (def) then
			local card = rowPanel:Add("ixBalanceCard")
			card:SetIndicator(def, self:Result(id), PLUGIN:ClientSeries(id), {compact = true})
			card.DoClick = function()
				if (ix.balance.ui.DOMAIN_TABS[def.domain]) then
					self:GoTo(def.domain, "ind:"..id)
				end
			end

			rowPanel.cards[#rowPanel.cards + 1] = card
		end
	end

	self:AddHead(scroll, L("balTabAdvisor"))

	local advice = self.data.advisor or {}

	if (#advice == 0) then
		self:AddText(scroll, L("balAdvisorEmpty"))
	end

	for index = 1, math.min(#advice, ix.balance.ui.OVERVIEW_ADVICE) do
		self:AddAdviceRow(scroll, advice[index])
	end
end

function PANEL:AddCharts(scroll, id, def)
	local charts = PLUGIN:Charts()

	self:AddBullet(scroll, def)

	if (PLUGIN:ClientSeries(id) and #PLUGIN:ClientSeries(id) > 1) then
		self:AddHead(scroll, L("balChartHistory"))
		self:AddArea(scroll, id, def)
	end

	if (id == "ecoGini" and charts.lorenz) then
		self:AddHead(scroll, L("balChartWealth"))

		local lorenz = self:AddPlot(scroll, "ixBalanceLorenz", ix.balance.ui.PLOT_SQUARE_H)
		local result = self:Result(id)

		lorenz:SetCurve(charts.lorenz, result and result.v)
	end

	if (ix.balance.ui.FLOW_INDICATORS[id]) then
		if (charts.stack) then
			self:AddHead(scroll, L("balChartFlow"))
			self:AddPlot(scroll, "ixBalanceStack", ix.balance.ui.PLOT_TALL_H):SetStack(charts.stack)
		end

		local sources = self:Result("ecoSources")

		if (sources and sources.rows and #sources.rows > 0) then
			self:AddHead(scroll, L("balChartWaterfall"))
			self:AddPlot(scroll, "ixBalanceWaterfall", ix.balance.ui.PLOT_TALL_H):SetFlows(sources.rows)
		end
	end

	if (id == "ecoSupplyTotal" and charts.heat) then
		self:AddHead(scroll, L("balChartHeat"))
		self:AddPlot(scroll, "ixBalanceHeat", ix.balance.ui.PLOT_SQUARE_H):SetHeat(charts.heat)
	end

	if (id == "cmbWeaponTable" or id == "cmbWeaponOutliers") then
		local cloud = PLUGIN:WeaponCloud()

		if (#cloud > 1) then
			self:AddHead(scroll, L("balChartWeaponCloud"))
			self:AddPlot(scroll, "ixBalanceScatter", ix.balance.ui.PLOT_SQUARE_H)
				:SetPoints(cloud, L("balChartAxisDmgHit"), L("balChartAxisKills"))
		end
	end

	local key, histogram = PLUGIN:ReservoirFor(id)

	if (histogram) then
		self:AddHead(scroll, L("balChartSpread"))
		self:AddText(scroll, PLUGIN:ReservoirLabel(key))
		self:AddPlot(scroll, "ixBalanceHisto", ix.balance.ui.PLOT_H)
			:SetHistogram(histogram, PLUGIN:ReservoirFormatter(key), PLUGIN:BandAccent(self:Result(id)) or "cyan")
	end
end

function PANEL:DetailIndicator(scroll, id)
	local def = PLUGIN:IndicatorDef(id)

	if (!def) then
		self:AddText(scroll, L("balSelect"))

		return
	end

	self:AddCard(scroll, id, {compact = false, chips = true, selected = true})

	local desc = PLUGIN:IndicatorDesc(id)

	if (desc) then
		self:AddText(scroll, desc)
	end

	local tuners = self:TunersFor(id)

	if (#tuners > 0) then
		self:AddHead(scroll, L("balTuners"))

		for _, tunerID in ipairs(tuners) do
			self:AddTunerRow(scroll, tunerID)
		end
	end

	self:AddCharts(scroll, id, def)

	if (id == "ecoFaucet" or id == "ecoSink") then
		self:AddHead(scroll, L("balSources"))
		self:AddBars(scroll, self:SourceRows())
	elseif (id == "ecoSources") then
		self:AddBars(scroll, self:SourceRows())
	elseif (id == "cmbWeaponTable") then
		self:AddHead(scroll, L("balRelated"))
		self:AddTable(scroll, {
			L("balColWeapon"),
			L("balColHits"),
			L("balColDmgHit"),
			L("balColKills"),
			L("balColKillTime"),
			L("balColZ")
		}, self:WeaponRows())
	elseif (id == "cmbBotClassTable") then
		self:AddHead(scroll, L("balRelated"))
		self:AddTable(scroll, {
			L("balColBot"),
			L("balColMinutes"),
			L("balColDmgMin"),
			L("balColDowns"),
			L("balColDeaths"),
			L("balColKilled")
		}, self:BotRows())
	elseif (id == "ecoItemSupply") then
		self:AddHead(scroll, L("balRelated"))
		self:AddTable(scroll, {L("balColItem"), L("balColCount")}, self:ListRows(id))
	elseif (def.kind != "value") then
		self:AddHead(scroll, L("balRelated"))
		self:AddTable(scroll, {L("balColEntry"), L("balColDetail")}, self:ListRows(id))
	end
end

function PANEL:DetailAdvice(scroll, item)
	if (!item) then
		self:AddText(scroll, (#(self.data.advisor or {}) == 0) and L("balAdvisorEmpty") or L("balSelect"))

		return
	end

	local tuner = PLUGIN:TunerDef(item.tuner)
	local indicator = PLUGIN:IndicatorDef(item.indicator)
	if (!tuner or !indicator) then
		return
	end

	self:AddCard(scroll, item.indicator, {compact = false, chips = false, selected = true})
	self:AddAdviceRow(scroll, item)

	for _, effect in ipairs(item.effects or {}) do
		local effectDef = PLUGIN:IndicatorDef(effect.indicator)
		if (effectDef and effect.to) then
			self:AddText(scroll, L(
				"balEffect",
				PLUGIN:IndicatorLabel(effect.indicator),
				PLUGIN:FormatValue(effect.from, effectDef),
				PLUGIN:FormatValue(effect.to, effectDef)
			))
		end
	end

	self:AddHead(scroll, L("balTuners"))

	local row = self:AddTunerRow(scroll, item.tuner)

	self:AddHead(scroll, L("balProject"))

	local GC = ix.gratua
	local spark = scroll:Add("ixBalanceSpark")
	spark:Dock(TOP)
	spark:SetTall(Scale(ix.balance.ui.SPARK_DETAIL_H))
	GC.DockMargin(spark, 0, 4, 0, 8)
	spark:SetAccent("cyan")

	local projection = self.projection

	if (projection and projection.tuner == item.tuner) then
		spark:SetSeries(projection.series)
		self:AddText(scroll, L("balProjectSummary", PLUGIN:FormatTuner(projection.candidate, tuner), tostring(projection.hours),
			string.Comma(math.Round(projection.faucet or 0)), string.Comma(math.Round(projection.sink or 0))))

		for indicatorID, summary in pairs(projection.summary or {}) do
			local summaryDef = PLUGIN:IndicatorDef(indicatorID)
			if (summaryDef and summary.to) then
				self:AddText(scroll, L(
					"balEffect",
					PLUGIN:IndicatorLabel(indicatorID),
					PLUGIN:FormatValue(summary.from, summaryDef),
					PLUGIN:FormatValue(summary.to, summaryDef)
				))
			end
		end
	else
		spark:SetSeries({})
	end

	local button = scroll:Add("ixBalanceButton")
	button:Dock(TOP)
	button:SetTall(Scale(ix.balance.ui.BUTTON_H))
	button:SetWide(Scale(160))
	GC.DockMargin(button, 0, 4, 0, 8)
	button:SetLabel(L("balProject"), 13)
	button.DoClick = function()
		local candidate = IsValid(row) and row:Draft() or item.suggested

		if (candidate == nil) then
			candidate = item.suggested
		end

		PLUGIN:RequestProjection(item.tuner, candidate, ix.balance.ui.PROJECT_HOURS)
	end
end

function PANEL:DetailEvent(scroll, event)
	if (!event) then
		self:AddText(scroll, (#(self.data.events or {}) == 0) and L("balEventNone") or L("balSelect"))

		return
	end

	self:AddHead(scroll, (tonumber(event.at) or 0) > 0 and os.date("%Y-%m-%d %H:%M:%S", event.at) or L("balTabEvents"))
	self:AddText(scroll, self:EventText(event), "label", 15)

	if (event.kind == "tuner" and PLUGIN:TunerDef(event.tuner)) then
		self:AddHead(scroll, L("balTuners"))
		self:AddTunerRow(scroll, event.tuner)
	end
end

ix.balance.ui.PANEL = PANEL
vgui.Register("ixGratuaBalance", PANEL, "EditablePanel")

local function GetPanel()
	local existing = ix.gui.balance

	return IsValid(existing) and existing or nil
end

netstream.Hook("ixBalanceOpen", function(payload)
	if (!istable(payload) or !istable(payload.registry) or !istable(payload.snapshot)) then
		return
	end

	PLUGIN:SetRegistry(payload.registry)
	PLUGIN:MergeSnapshot(payload.snapshot)

	local existing = GetPanel()

	if (!existing) then
		existing = vgui.Create("ixGratuaBalance")
		existing:MakePopup()
	end

	existing:SetData(ix.balance.ui.snapshot)
end)

netstream.Hook("ixBalanceSnapshot", function(snapshot)
	if (!istable(snapshot)) then
		return
	end

	PLUGIN:MergeSnapshot(snapshot)

	local existing = GetPanel()

	if (existing) then
		existing:SetData(ix.balance.ui.snapshot)
	end
end)

netstream.Hook("ixBalanceApplied", function(ack)
	if (!istable(ack)) then
		return
	end

	PLUGIN:ClearPending(ack.tuner)

	local existing = GetPanel()

	if (existing) then
		existing:OnApplied(ack)
	end
end)

netstream.Hook("ixBalanceProjection", function(projection)
	local existing = GetPanel()

	if (existing and istable(projection)) then
		existing:SetProjection(projection)
	end
end)
