local GC = ix.gratua

ix.storyops = ix.storyops or {}

do
	local missing = {}

	for _, name in ipairs({
		"Anim",
		"Age",
		"CursorOver",
		"TrackCursor",
		"DrawTracked",
		"TrackedWidth",
		"BuildDotField",
		"DrawBuiltDotField"
	}) do
		if (!isfunction(GC[name])) then
			missing[#missing + 1] = name
		end
	end

	if (#missing > 0) then
		ErrorNoHalt(
			"[Story Ops] the interface toolkit is out of date - missing ix.gratua."
				..table.concat(missing, ", ix.gratua.").."\n"
		)
	end
end

local function Ss(px)
	return GC.Scale(px)
end

ix.storyops.ss = Ss

local function Clamp(value, low, high)
	if (value < low) then
		return low
	elseif (value > high) then
		return high
	end

	return value
end

ix.storyops.Clamp = Clamp

local PALETTE = {
	bg = {10, 8, 7},
	bg2 = {18, 14, 13},
	ink = {6, 5, 4},
	paneTop = {18, 14, 13},
	paneBot = {8, 6, 5},
	red = {232, 54, 42},
	redHot = {255, 77, 61},
	redMid = {178, 42, 33},
	amber = {244, 163, 42},
	cyan = {47, 195, 214},
	green = {95, 201, 76},
	tx = {242, 221, 214},
	txDim = {169, 137, 127},
	txFaint = {110, 87, 81}
}

ix.storyops.palette = PALETTE

local MEASURED = {
	{2, 8},
	{6, 14},
	{12, 20},
	{19, 26},
	{26, 32},
	{33, 38},
	{40, 44},
	{46, 50},
	{53, 56},
	{60, 62}
}

local function CompensateOf(v)
	if (v <= 0) then
		return 0
	end

	if (v >= 60) then
		return math.min(255, v + 2)
	end

	for i = 1, #MEASURED - 1 do
		local lo, hi = MEASURED[i], MEASURED[i + 1]

		if (v >= lo[1] and v <= hi[1]) then
			local t = (v - lo[1]) / math.max(1, hi[1] - lo[1])

			return lo[2] + (hi[2] - lo[2]) * t
		end
	end

	return v * 4
end

local COMPENSATED = {}

for v = 0, 255 do
	COMPENSATED[v] = math.Round(CompensateOf(v))
end

local colourCache = {}

local function Toned(r, g, b, a)
	r = COMPENSATED[math.Round(r)] or 0
	g = COMPENSATED[math.Round(g)] or 0
	b = COMPENSATED[math.Round(b)] or 0
	a = math.Round(a)

	local key = ((r * 256 + g) * 256 + b) * 256 + a
	local colour = colourCache[key]

	if (!colour) then
		colour = Color(r, g, b, a)
		colourCache[key] = colour
	end

	return colour
end

function ix.storyops.Tone(rgb, alpha)
	return Toned(rgb[1], rgb[2], rgb[3], alpha or 255)
end

function ix.storyops.Over(rgb, alpha, baseRGB)
	baseRGB = baseRGB or PALETTE.bg
	local a = alpha or 1
	local inv = 1 - a

	return Toned(
		rgb[1] * a + baseRGB[1] * inv,
		rgb[2] * a + baseRGB[2] * inv,
		rgb[3] * a + baseRGB[3] * inv,
		255
	)
end

local Tone, Over = ix.storyops.Tone, ix.storyops.Over

local C = {}

for key, rgb in pairs(PALETTE) do
	C[key] = Tone(rgb)
end

ix.storyops.C = C

function ix.storyops.A(key, alpha)
	local rgb = PALETTE[key]

	return Toned(rgb[1], rgb[2], rgb[3], Clamp(alpha, 0, 255))
end

local A = ix.storyops.A

ix.storyops.DrawTracked, ix.storyops.TrackedWidth = GC.DrawTracked, GC.TrackedWidth

local DrawTracked, TrackedWidth = GC.DrawTracked, GC.TrackedWidth

function ix.storyops.Hover(panel)
	return GC.Anim(panel, "hover", GC.CursorOver(panel) and 1 or 0, GC.HOVER_SPEED_FAST)
end

function ix.storyops.Press(panel)
	local at = panel.ixPressed

	if (!at) then
		return 0
	end

	local frac = 1 - Clamp((SysTime() - at) / 0.28, 0, 1)

	if (frac <= 0) then
		panel.ixPressed = nil
	end

	return frac
end

function ix.storyops.Punch(panel)
	panel.ixPressed = SysTime()
end

function ix.storyops.Enter(panel, time, delay)
	local t = (GC.Age(panel) - (delay or 0)) / (time or 0.22)

	return 1 - (1 - Clamp(t, 0, 1)) ^ 3
end

local Hover, Press, Enter = ix.storyops.Hover, ix.storyops.Press, ix.storyops.Enter

function ix.storyops.DotField(panel, w, h, spacing, size, fade)
	local field = panel.ixDotField

	if (!field or field.w != math.Round(w) or field.h != math.Round(h)) then
		field = GC.BuildDotField(w, h, spacing, size, fade)
		panel.ixDotField = field
	end

	return field
end

local PANE_TOP, PANE_BOT = Tone(PALETTE.paneTop), Tone(PALETTE.paneBot)

function ix.storyops.PaintPane(w, h)
	local band = math.max(1, math.floor(h / 48))

	for y = 0, h - 1, band do
		local t = y / h
		surface.SetDrawColor(
			Lerp(t, PANE_TOP.r, PANE_BOT.r),
			Lerp(t, PANE_TOP.g, PANE_BOT.g),
			Lerp(t, PANE_TOP.b, PANE_BOT.b),
			Lerp(t, 179, 153)
		)
		surface.DrawRect(0, y, w, band)
	end

	surface.SetDrawColor(Tone(PALETTE.red, 87))
	surface.DrawOutlinedRect(0, 0, w, h, 1)

	local size, thick = Ss(14), math.max(1, Ss(2))
	surface.SetDrawColor(Tone(PALETTE.red))
	surface.DrawRect(0, 0, size, thick)
	surface.DrawRect(0, 0, thick, size)
	surface.DrawRect(w - size, h - thick, size, thick)
	surface.DrawRect(w - thick, h - size, thick, size)
end

local function MixRaw(rgb, alpha, base)
	return {
		rgb[1] * alpha + base[1] * (1 - alpha),
		rgb[2] * alpha + base[2] * (1 - alpha),
		rgb[3] * alpha + base[3] * (1 - alpha)
	}
end

local function LerpRaw(t, a, b)
	return {Lerp(t, a[1], b[1]), Lerp(t, a[2], b[2]), Lerp(t, a[3], b[3])}
end

local BAR_TOP = MixRaw(PALETTE.red, 0.15, PALETTE.bg)
local BAR_MID = MixRaw({20, 9, 7}, 0.5, PALETTE.bg)
local BAR_BOT = MixRaw({8, 6, 5}, 0.2, PALETTE.bg)

function ix.storyops.BarRaw(f)
	if (f < 0.62) then
		return LerpRaw(f / 0.62, BAR_TOP, BAR_MID)
	end

	return LerpRaw((f - 0.62) / 0.38, BAR_MID, BAR_BOT)
end

local BarRaw = ix.storyops.BarRaw

local REFRESH_INTERVAL = 2

local BAR_H, LIVE_H, RAIL_W = 68, 34, 434
local PAD_X, PAD_T, PAD_B, GAP = 20, 12, 26, 12

local TABS = {
	{key = "players", phrase = "storyAdminTabPlayers"},
	{key = "crews", phrase = "storyAdminTabCrews"},
	{key = "dialogues", phrase = "storyAdminTabDialogues"},
	{key = "history", phrase = "storyAdminTabHistory"}
}

local SUBTABS = {
	players = {
		"storyAdminSubProfile",
		"storyAdminSubQuests",
		"storyAdminSubCodex",
		"storyAdminSubState",
		"storyAdminSubChecks"
	},
	crews = {"storyAdminSubQuests", "storyAdminSubMembers", "storyAdminSubChecks"}
}

local PHASE_PHRASE = {
	line = "storyAdminPhaseLine",
	decision = "storyAdminPhaseDecision",
	check = "storyAdminPhaseCheck",
	resolve = "storyAdminPhaseResolve",
	closed = "storyAdminPhaseClosed"
}

local OUTCOME_PHRASE = {
	completed = "storyAdminOutcomeCompleted",
	failed = "storyAdminOutcomeFailed",
	abandoned = "storyAdminOutcomeAbandoned",
	ended = "storyAdminOutcomeEnded",
	aborted = "storyAdminOutcomeAborted"
}

local ISSUE_PHRASE = {
	noMembers = "storyAdminIssueNoMembers",
	noQuest = "storyAdminIssueNoQuest",
	missingQuest = "storyAdminIssueMissingQuest",
	alreadyFinished = "storyAdminIssueAlreadyFinished",
	nodeDesync = "storyAdminIssueNodeDesync",
	notTracking = "storyAdminIssueNotTracking",
	noQuests = "storyAdminIssueNoQuests",
	missingDef = "storyAdminIssueMissingDef",
	stalledNode = "storyAdminIssueStalledNode",
	untracked = "storyAdminIssueUntracked"
}

local STATE = {
	tab = "players",
	sub = {},
	selection = {},
	charIndex = {},
	problemsOnly = false,
	onlineOnly = false,
	sortMode = "issues"
}

local function ClockText(stamp)
	if (!tonumber(stamp) or stamp <= 0) then
		return ""
	end

	return os.date("%H:%M:%S", stamp)
end

local function DateText(stamp)
	if (!tonumber(stamp) or stamp <= 0) then
		return "-"
	end

	return os.date("%Y-%m-%d", stamp)
end

local PANEL = {}

function PANEL:Init()
	ix.gui.storyAdmin = self

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)

	self.tab = STATE.tab or "players"
	self.data = {}
	self.filter = ""
	self.auto = true
	self.nextRefresh = CurTime() + REFRESH_INTERVAL
	self.selection = table.Copy(STATE.selection or {})
	self.sub = table.Copy(STATE.sub or {})
	self.charIndex = table.Copy(STATE.charIndex or {})
	self.problemsOnly = STATE.problemsOnly == true
	self.onlineOnly = STATE.onlineOnly == true
	self.sortMode = STATE.sortMode or "issues"
	self.records = {}
	self.pendingRecords = {}
	self.rowKeys = {}

	self:BuildBar()
	self:BuildLive()

	self.body = self:Add("EditablePanel")
	self.body:Dock(FILL)
	GC.DockPadding(self.body, PAD_X, PAD_T, PAD_X, PAD_B)

	self.rail = self.body:Add("EditablePanel")
	self.rail:Dock(LEFT)
	self.rail:SetWide(Ss(RAIL_W))
	self.rail.Paint = function(_, w, h) ix.storyops.PaintPane(w, h) end

	self.railHead = self.rail:Add("EditablePanel")
	self.railHead:Dock(TOP)
	self.railHead:SetTall(Ss(72))
	GC.DockPadding(self.railHead, 12, 9, 12, 10)
	self.railHead.Paint = function(_, w, h)
		surface.SetDrawColor(A("red", 41))
		surface.DrawRect(0, h - 1, w, 1)
	end

	self.list = self.rail:Add("ixGratuaScroll")
	self.list:Dock(FILL)

	self.detail = self.body:Add("EditablePanel")
	self.detail.Paint = function(_, w, h) ix.storyops.PaintPane(w, h) end
	self.detail:Dock(FILL)
	GC.DockMargin(self.detail, GAP, 0, 0, 0)

	self.detailHead = self.detail:Add("EditablePanel")
	self.detailHead:Dock(TOP)
	self.detailHead:SetTall(Ss(112))
	GC.DockPadding(self.detailHead, 18, 12, 18, 0)
	self.detailHead.Paint = function(_, w, h)
		local tint = Over(PALETTE.red, 0.07, PALETTE.paneTop)
		local band = math.max(1, math.floor(h / 24))

		for y = 0, h - 1, band do
			surface.SetDrawColor(tint.r, tint.g, tint.b, math.floor(255 * (1 - y / h)))
			surface.DrawRect(0, y, w, band)
		end

		surface.SetDrawColor(A("red", 41))
		surface.DrawRect(0, h - 1, w, 1)
	end

	self.cols = self.detail:Add("EditablePanel")
	self.cols:Dock(FILL)
	GC.DockPadding(self.cols, 18, 14, 18, 30)

	local colsW = ScrW() - Ss(PAD_X) * 2 - Ss(RAIL_W) - Ss(GAP) - Ss(36)

	self.colR = self.cols:Add("ixGratuaScroll")
	self.colR:Dock(RIGHT)
	self.colR:SetWide(math.floor((colsW - Ss(22)) / 2.6))

	self.colL = self.cols:Add("ixGratuaScroll")
	self.colL:Dock(FILL)
	GC.DockMargin(self.colL, 0, 0, 22, 0)

	self.toasts = self:Add("ixStoryToasts")
	self.toasts:SetMouseInputEnabled(false)

	self:Rebuild()
end

function PANEL:PerformLayout(w, h)
	if (IsValid(self.toasts)) then
		self.toasts:SetSize(Ss(560), Ss(300))
		self.toasts:SetPos(w - Ss(560) - Ss(22), h - Ss(300) - Ss(22))
	end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(C.bg)
	surface.DrawRect(0, 0, w, h)
end

function PANEL:PaintOver(w, h)
	local y = h - Ss(15)
	local x = Ss(PAD_X)
	local font = GC.GetFont("sub", 10.5)

	for _, hint in ipairs(self.legend or {}) do
		x = x + ix.storyops.DrawKey(hint[1], x, y - Ss(8), Ss(16), 45, 10) + Ss(5)
		x = x + DrawTracked(L(hint[2]):utf8upper(), font, x, y, A("txFaint", 158), 0.12) + Ss(14)
	end
end

function PANEL:Toast(tag, message)
	if (IsValid(self.toasts)) then
		self.toasts:Push(tag, message)
	end
end

function PANEL:BuildBar()
	local bar = self:Add("EditablePanel")
	bar:Dock(TOP)
	bar:SetTall(Ss(BAR_H))
	self.bar = bar

	bar.Paint = function(_, w, h)
		local top = Over(PALETTE.red, 0.15)
		local mid = Over({20, 9, 7}, 0.5)
		local bot = Over({8, 6, 5}, 0.2)
		local band = math.max(1, math.floor(h / 24))

		for y = 0, h - 1, band do
			local f = y / h
			local from, to, t

			if (f < 0.62) then
				from, to, t = top, mid, f / 0.62
			else
				from, to, t = mid, bot, (f - 0.62) / 0.38
			end

			surface.SetDrawColor(Lerp(t, from.r, to.r), Lerp(t, from.g, to.g), Lerp(t, from.b, to.b), 255)
			surface.DrawRect(0, y, w, band)
		end

		surface.SetDrawColor(Tone(PALETTE.red, 87))
		surface.DrawRect(0, h - 1, w, 1)
	end

	local brand = bar:Add("EditablePanel")
	brand:Dock(LEFT)
	brand:SetWide(Ss(302))

	local function BrandPlate(pnl, w, h)
		if (pnl.plate and pnl.plate.w == w and pnl.plate.h == h) then
			return pnl.plate
		end

		local band = math.max(1, math.floor(h / 34))
		local cut = Ss(26)
		local cells = {}

		for y = 0, h - 1, band do
			local rowW = w - cut * (y / h)
			local steps = math.max(1, math.floor(rowW / Ss(10)))
			local stepW = rowW / steps
			local base = BarRaw(y / h)
			local run

			for i = 0, steps - 1 do
				local t = (i * stepW) / rowW
				local colour = Tone(MixRaw(PALETTE.red, 0.20 * (1 - t) ^ 1.15, base))

				if (run and run[5] == colour) then
					run[3] = (i + 1) * stepW - run[1] + 1
				else
					run = {i * stepW, y, stepW + 1, band, colour}
					cells[#cells + 1] = run
				end
			end
		end

		pnl.plate = {w = w, h = h, cells = cells}

		return pnl.plate
	end

	brand.Paint = function(pnl, w, h)
		local cut = Ss(26)

		for _, cell in ipairs(BrandPlate(pnl, w, h).cells) do
			surface.SetDrawColor(cell[5])
			surface.DrawRect(cell[1], cell[2], cell[3], cell[4])
		end

		local cutFrac = cut / w

		local dots = ix.storyops.DotField(
			pnl,
			w,
			h,
			Ss(16),
			math.max(1, Ss(1.3)),
			function(fx, fy)
				local edge = 1 - cutFrac * fy

				if (fx >= edge) then
					return 0
				end

				local ramp = (1 - fx / edge) ^ 1.15
				local soft = 1 - Clamp((math.abs(fy - 0.5) - 0.16) / 0.34, 0, 1) ^ 2

				return ramp * soft
			end)

		GC.DrawBuiltDotField(dots, 0, 0, A("redMid", 71))

		GC.DrawGlowText(
			L("storyAdminTitle"),
			GC.GetFont("disp", 33),
			GC.GetFont("disp", 33, 6),
			Ss(22),
			Ss(24),
			C.redHot,
			A("redHot", 102),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		GC.DrawAurText(
			"NARRATIVE CONTROL",
			GC.GetFont("aur", 12),
			Ss(22),
			Ss(42),
			A("redMid", 184),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end

	self.tabButtons = {}

	for index, tab in ipairs(TABS) do
		local button = bar:Add("EditablePanel")
		button:Dock(LEFT)
		button:SetWide(Ss(150))
		GC.DockMargin(button, index == 1 and 26 or 2, 0, 0, 0)
		button:SetMouseInputEnabled(true)
		button:SetCursor("hand")
		button.index = index

		button.Layout = function(pnl)
			local label = L(tab.phrase):utf8upper()
			local count = self:TabCount(tab.key)
			local wide = Ss(26) * 2 + ix.storyops.KeyWidth(index, 10.5) + Ss(9)
				+ TrackedWidth(label, GC.GetFont("label", 18), 0.11)

			if (count) then
				surface.SetFont(GC.GetFont("val", 13))
				wide = wide + Ss(9) + surface.GetTextSize(count)
			end

			pnl:SetWide(math.Round(wide))
		end

		button.Paint = function(pnl, w, h)
			local on = self.tab == tab.key
			local top = h - Ss(44)
			local hf = Hover(pnl)
			local sf = GC.Anim(pnl, "on", on and 1 or 0, GC.HOVER_SPEED_FAST)

			if (sf > 0.01) then
				local hi, lo = Over(PALETTE.red, 0.24, {20, 9, 7}), Over(PALETTE.red, 0.05, {20, 9, 7})
				local band = math.max(1, math.floor(Ss(44) / 18))

				for y = 0, Ss(44) - 1, band do
					local t = y / Ss(44)

					surface.SetDrawColor(
						Lerp(t, hi.r, lo.r),
						Lerp(t, hi.g, lo.g),
						Lerp(t, hi.b, lo.b),
						255 * sf
					)
					surface.DrawRect(0, top + y, w, band)
				end

				surface.SetDrawColor(A("red", 87 * sf))
				surface.DrawOutlinedRect(0, top, w, Ss(44), math.max(1, Ss(1)))
				surface.SetDrawColor(C.redHot)
				surface.DrawRect(w * 0.5 * (1 - sf), h - Ss(2), w * sf, Ss(2))
			end

			if (hf > 0.01 and sf < 0.99) then
				surface.SetDrawColor(A("red", 26 * hf * (1 - sf)))
				surface.DrawRect(0, top, w, Ss(44))
			end

			local pf = Press(pnl)

			if (pf > 0) then
				surface.SetDrawColor(A("red", 80 * pf))
				surface.DrawRect(0, top, w, Ss(44))
			end

			local font = GC.GetFont("label", 18)
			local label = L(tab.phrase):utf8upper()
			local mid = h - Ss(22)
			local x = Ss(26)

			x = x + ix.storyops.DrawKey(index, x, mid - Ss(9), Ss(18), 61, 10.5) + Ss(9)

			local labelW = DrawTracked(
				label,
				font,
				x,
				mid,
				on and C.redHot or (hf > 0.5 and C.tx or C.txDim),
				0.11
			)

			local count = self:TabCount(tab.key)

			if (count) then
				GC.DrawText(
					count,
					GC.GetFont("val", 13),
					x + labelW + Ss(9),
					mid + Ss(1),
					on and C.red or C.txFaint,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)
			end
		end

		button.OnCursorEntered = function(pnl) GC.PlayHover(pnl) end
		button.OnMousePressed = function(pnl)
			GC.PlayPress(pnl)
			ix.storyops.Punch(pnl)
			self:SetTab(tab.key)
		end

		GC.TrackCursor(button)

		self.tabButtons[tab.key] = button
	end

	self.close = bar:Add("ixStoryBtn")
	self.close:Dock(RIGHT)
	GC.DockMargin(self.close, 14, 15, PAD_X, 15)
	self.close:SetSizeClass("x")
	self.close:SetLabel(L("storyAdminClose"))
	self.close:SetKeycap("ESC")
	self.close:SizeToLabel()
	self.close.DoClick = function() self:Remove() end

	self.refresh = bar:Add("ixStoryBtn")
	self.refresh:Dock(RIGHT)
	GC.DockMargin(self.refresh, 14, 15, 0, 15)
	self.refresh:SetSizeClass("x")
	self.refresh:SetLabel(L("storyAdminRefresh"))
	self.refresh:SetKeycap("R")
	self.refresh:SizeToLabel()
	self.refresh.DoClick = function()
		self:Request(true)
		self:Toast(L("storyOpsTagRefresh"), L("storyOpsRefreshed"))
	end

	local autoBox = bar:Add("EditablePanel")
	autoBox:Dock(RIGHT)
	autoBox:SetMouseInputEnabled(true)
	autoBox:SetCursor("hand")
	GC.DockMargin(autoBox, 14, 0, 0, 0)

	autoBox:SetWide(
		math.Round(
			TrackedWidth(
				L("storyAdminAuto"):utf8upper(),
				GC.GetFont("sub", 11),
				0.14
			) + Ss(8 + 44)
		)
	)

	autoBox.Paint = function(_, w, h)
		local font = GC.GetFont("sub", 11)

		DrawTracked(L("storyAdminAuto"):utf8upper(), font, 0, h * 0.5, C.txFaint, 0.14)

		local sw, sh = Ss(44), Ss(20)
		local x, y = w - sw, h * 0.5 - sh * 0.5

		surface.SetDrawColor(0, 0, 0, 102)
		surface.DrawRect(x, y, sw, sh)
		surface.SetDrawColor(self.auto and C.red or A("red", 87))
		surface.DrawOutlinedRect(x, y, sw, sh, math.max(1, Ss(1)))

		surface.SetDrawColor(self.auto and C.redHot or C.txFaint)
		surface.DrawRect(x + (self.auto and Ss(22) or Ss(2)), y + Ss(2), Ss(18), sh - Ss(4))
	end
	autoBox.OnMousePressed = function(pnl)
		GC.PlayPress(pnl)
		self.auto = !self.auto
		self:Toast(L("storyOpsTagAuto"), L(self.auto and "storyOpsAutoOn" or "storyOpsAutoOff"))
	end

	local searchBox = bar:Add("EditablePanel")
	searchBox:Dock(RIGHT)
	searchBox:SetWide(Ss(388))
	GC.DockMargin(searchBox, 14, 15, 0, 15)
	searchBox.Paint = function(_, w, h)
		local focused = IsValid(self.searchEntry) and self.searchEntry:HasFocus()

		surface.SetDrawColor(Over(PALETTE.red, focused and 0.1 or 0.05, {20, 9, 7}))
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(focused and C.red or A("red", 87))
		surface.DrawOutlinedRect(0, 0, w, h, math.max(1, Ss(1)))

		if (!focused and (self.filter == "")) then
			ix.storyops.DrawKey("/", w - Ss(10) - ix.storyops.KeyWidth("/"), h * 0.5 - Ss(9.5), Ss(19))
		end
	end

	self.searchEntry = ix.storyops.FlatEntry(searchBox, "val", 16, 0)
	searchBox.PerformLayout = function(pnl, w, h)
		self.searchEntry:SetPos(Ss(12), 0)
		self.searchEntry:SetSize(w - Ss(12) - Ss(10 + 19 + 8), h)
	end

	self.searchEntry:SetPlaceholderText(L("storyAdminSearchHint"))
	self.searchEntry:SetUpdateOnType(true)
	self.searchEntry.OnValueChange = function(entry)
		self.filter = string.Trim(entry:GetValue() or "")
		self:Rebuild()
	end
end

function PANEL:SizeTabs()
	for _, button in pairs(self.tabButtons or {}) do
		if (IsValid(button) and button.Layout) then
			button:Layout()
		end
	end
end

function PANEL:TabCount(key)
	if (key == "players") then
		local online, total = 0, 0

		for _, account in ipairs(self.data.accounts or {}) do
			total = total + #(account.characters or {})

			for _, entry in ipairs(account.characters or {}) do
				if (!entry.offline) then
					online = online + 1
				end
			end
		end

		return online.."/"..total
	elseif (key == "crews") then
		return tostring(#(self.data.crews or {}))
	elseif (key == "dialogues") then
		return tostring(#(self.data.dialogues or {}))
	end

	return tostring(#(self.data.records or {}))
end

function PANEL:BuildLive()
	local live = self:Add("EditablePanel")
	live:Dock(TOP)
	live:SetTall(Ss(LIVE_H))
	GC.DockPadding(live, PAD_X, 0, PAD_X, 0)
	self.live = live

	live.Paint = function(_, w, h)
		surface.SetDrawColor(Over(PALETTE.red, 0.045))
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(A("red", 41))
		surface.DrawRect(0, h - 1, w, 1)

		local stats = self:LiveStats()
		local x = Ss(PAD_X)
		local font = GC.GetFont("sub", 12)
		local numFont = GC.GetFont("val", 14)

		for index, stat in ipairs(stats) do
			local tone = C.tx
			local dot = C.txFaint

			if (stat.state == "on") then
				dot = C.green
			elseif (stat.state == "warn") then
				dot = C.amber
				tone = C.amber
			end

			GC.DrawFilledCircle(x + Ss(3.5), h * 0.5, Ss(3.5), dot)
			x = x + Ss(7 + 7)

			surface.SetFont(numFont)
			GC.DrawText(stat.value, numFont, x, h * 0.5, tone, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			x = x + surface.GetTextSize(tostring(stat.value)) + Ss(7)

			x = x + DrawTracked(stat.label:utf8upper(), font, x, h * 0.5, C.txDim, 0.1) + Ss(18)

			if (index < #stats) then
				surface.SetDrawColor(A("red", 36))
				surface.DrawRect(x, 0, 1, h)
				x = x + Ss(18)
			end
		end

		DrawTracked(
			(L("storyOpsServerTime").."  "..ClockText(self:ServerTime())):utf8upper(),
			GC.GetFont("sub", 12),
			w - Ss(PAD_X),
			h * 0.5,
			C.txFaint,
			0.16,
			TEXT_ALIGN_RIGHT
		)
	end
end

function PANEL:ServerTime()
	local base = tonumber(self.data.time)

	if (!base or base <= 0) then
		return 0
	end

	return base + (RealTime() - (self.timeAt or RealTime()))
end

function PANEL:LiveStats()
	local online, onQuest, inDialogue = 0, 0, 0

	for _, account in ipairs(self.data.accounts or {}) do
		for _, entry in ipairs(account.characters or {}) do
			if (!entry.offline) then
				online = online + 1

				if (#(entry.quests or {}) > 0) then
					onQuest = onQuest + 1
				end

				if (#(entry.sessions or {}) > 0) then
					inDialogue = inDialogue + 1
				end
			end
		end
	end

	local desync = 0
	for _, crew in ipairs(self.data.crews or {}) do
		if (ix.storyadmin.WorstSeverity(crew.issues) >= ix.storyadmin.SEVERITY.warn) then
			desync = desync + 1
		end
	end

	return {
		{
			value = online,
			label = L("storyOpsLiveOnline"),
			state = online > 0 and "on" or nil
		},
		{value = onQuest, label = L("storyOpsLiveOnQuest")},
		{value = inDialogue, label = L("storyOpsLiveInDialogue")},
		{
			value = desync,
			label = L("storyOpsLiveDesync"),
			state = desync > 0 and "warn" or nil
		}
	}
end

function PANEL:OnRemove()
	STATE.tab = self.tab
	STATE.sub = table.Copy(self.sub)
	STATE.selection = table.Copy(self.selection)
	STATE.charIndex = table.Copy(self.charIndex)
	STATE.problemsOnly = self.problemsOnly
	STATE.onlineOnly = self.onlineOnly
	STATE.sortMode = self.sortMode

	if (ix.gui.storyAdmin == self) then
		ix.gui.storyAdmin = nil
	end
end

function PANEL:Think()
	self:ThinkTransition()

	if (!self.auto or CurTime() < self.nextRefresh) then
		return
	end

	self:Request()
end

function PANEL:Request(bForce)
	if (bForce) then
		self.nextRefresh = 0
	end

	self.nextRefresh = CurTime() + REFRESH_INTERVAL
	netstream.Start("ixStoryAdminRefresh")
end

function PANEL:SetTab(key)
	if (self.tab == key) then
		return
	end

	self.tab = key
	self:Rebuild()
end

function PANEL:CycleTab(delta)
	local index = 1

	for i, tab in ipairs(TABS) do
		if (tab.key == self.tab) then
			index = i
			break
		end
	end

	self:SetTab(TABS[(index - 1 + delta) % #TABS + 1].key)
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

function PANEL:SelectSub(index)
	local phrases = SUBTABS[self.tab]

	if (!phrases or !phrases[index] or self.sub[self.tab] == index) then
		return
	end

	self.sub[self.tab] = index
	self:Rebuild()
end

function PANEL:Select(key)
	self.selection[self.tab] = key

	if (self.tab == "players") then
		self.charIndex[key] = 1
	end

	self:Rebuild()
end

function PANEL:GoTo(tab, key)
	self.selection[tab] = key
	self.tab = tab
	self:Rebuild()
end

function PANEL:ToggleProblems()
	self.problemsOnly = !self.problemsOnly
	self:Rebuild()
end

function PANEL:ToggleOnline()
	self.onlineOnly = !self.onlineOnly
	self:Rebuild()
end

local NUMBER_KEYS = {
	_G.KEY_1 or -101,
	_G.KEY_2 or -102,
	_G.KEY_3 or -103,
	_G.KEY_4 or -104,
	_G.KEY_5 or -105,
	_G.KEY_6 or -106
}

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
	elseif (key == (_G.KEY_SLASH or -105) or (key == KEY_F and input.IsControlDown())) then
		self.searchEntry:RequestFocus()
		return true
	elseif (key == KEY_P) then
		self:ToggleProblems()
		return true
	elseif (key == KEY_O) then
		self:ToggleOnline()
		return true
	elseif (key == KEY_R) then
		self:Request(true)
		return true
	end

	for index, code in ipairs(NUMBER_KEYS) do
		if (key == code) then
			if (input.IsShiftDown() or !SUBTABS[self.tab]) then
				self:SetTab(TABS[index] and TABS[index].key or self.tab)
			else
				self:SelectSub(index)
			end

			return true
		end
	end
end

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.005

function PANEL:PaintOver(w, h)
	local GC = ix.gratua
	local factor = (self:GetAlpha() / 255)

	render.DrawMercChromaticAberration(0.02 * factor, true)
	render.DrawMercVHS1(self.vhsX * factor, self.vhsY * factor)

	if (GC.DrawNotchedScanlinesOpts) then
		GC.DrawNotchedScanlinesOpts(
			0,
			0,
			w,
			h,
			false,
			{
				color = Color(22, 21, 21, 100),
				gap = GC.Scale(4),
				sweepColor = GC.WithAlpha(GC.Accent("red").main, 2)
			}
		)
	end

	GC.DrawBloomPass({
		octaves = 12,
		threshold = 0.65,
		strength = 1 * math.sin(CurTime() * 2),
		size = 24,
		color = Color(255, 120, 100)
	})

	render.DrawMercFilmGrain(3, 2, 0.075 * factor, 0, 0.7)
end

ix.storyops.PANEL = PANEL
ix.storyops.TABS = TABS
ix.storyops.SUBTABS = SUBTABS
ix.storyops.PHASE_PHRASE = PHASE_PHRASE
ix.storyops.OUTCOME_PHRASE = OUTCOME_PHRASE
ix.storyops.ISSUE_PHRASE = ISSUE_PHRASE
ix.storyops.ClockText = ClockText
ix.storyops.DateText = DateText

netstream.Hook("ixStoryAdminOpen", function(payload)
	local panel = ix.gui.storyAdmin

	if (!IsValid(panel)) then
		panel = vgui.Create("ixGratuaStoryAdmin")
		panel:MakePopup()
	end

	panel:SetData(payload)
end)

netstream.Hook("ixStoryAdminSnapshot", function(payload)
	local panel = ix.gui.storyAdmin

	if (IsValid(panel)) then
		panel:SetData(payload)
	end
end)

netstream.Hook("ixStoryAdminRecordData", function(payload)
	local panel = ix.gui.storyAdmin

	if (IsValid(panel)) then
		panel:SetRecord(payload)
	end
end)
