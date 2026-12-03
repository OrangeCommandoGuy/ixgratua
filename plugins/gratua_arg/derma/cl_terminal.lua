local GC = ix.gratua
local MATERIAL_ROOT = "gratua/ui_toolkit/terminal/"
local BACKGROUND = Material(MATERIAL_ROOT.."background_noised.png", "smooth")
local EMBLEM = Material(MATERIAL_ROOT.."empire_logo.png", "smooth")
local NAV_FRAME = Material(MATERIAL_ROOT.."navframe.png", "smooth")
local LOADING_BAR = Material(MATERIAL_ROOT.."loading_bar.png", "smooth")
local INK = Color(223, 62, 50)
local ANSWER_INK = Color(255, 187, 147)
local LOG_TINT = Color(223, 62, 50)
local BACKDROP = Color(8, 8, 8)
local SECTION_SHADE = Color(25, 25, 25, 100)
local TUNNEL_INK = Color(25, 25, 25)
local SCAN_INK = Color(22, 21, 21, 100)
local SCAN_SWEEP = Color(223, 62, 50, 2)
local SCAN_OPTIONS = {
	color = SCAN_INK,
	sweepColor = SCAN_SWEEP
}

local LOG_FONT_SIZE = 32
local TYPE_RATE = 180
local REVEAL_LIMIT = 0.45
local LOG_REFLOW = 0.24
local LOG_FADE_OUT = 0.3
local LOG_SLIDE_X = 12
local LOG_TOP_PAD = 4
local LOG_INSET = 12
local LOG_ROW_GAP = 6
local ENTRY_LINE_WIDTH = 2
local SEND_FLASH = 0.45
local SEND_TRAIL = 0.3
local SEND_BEAM = 0.22
local ROOM_REVEAL = 0.9
local BAR_SPEED = 162
local NAV_SPEED = 0.45
local NAV_ZOOM = 0.09
local NAV_PULSE_SHIFT = 24
local NAV_SWAY_X = 0.1
local NAV_SWAY_Y = 0.4
local NAV_SWAY_X_SIZE = 1
local NAV_SWAY_Y_SIZE = 4
local NAV_VERTICAL_SHIFT = 0.4
local EMBLEM_SIZE = 384
local INTRO_EMBLEM_Y = 0.4
local INTRO_BUTTON_Y = 0.65
local ACTIVE_EMBLEM_X = 0.775
local ACTIVE_EMBLEM_Y = 0.25
local PARALLAX_SPEED = 2
local EMBLEM_DRIFT = 0.015
local ACTION_DRIFT = 0.02
local LOG_DRIFT = -0.02
local START_FONT_SIZE = 64
local CONSOLE_BAR_HEIGHT = 32
local CONSOLE_REVEAL = 0.5
local CONSOLE_START_ALPHA = 40
local FULL_ALPHA = 255
local SCREEN_TRIM = 8
local LOG_TRIM_TOP = 2
local LOG_TRIM_BOTTOM = 8
local LOG_TRIM_INSET = 16
local NAV_TRIM_FACTOR = 0.75
local NAV_SIDE_WIDTH = 8
local NAV_SIDE_DRIFT = 0.5
local TUNNEL_INSET = 2
local TUNNEL_BOTTOM_HEIGHT = 8
local ENDING_REPEAT_MIN = 0.25
local ENDING_REPEAT_MAX = 0.75
local ENDING_REPEAT_SEED = 2303
local ENDING_REPEAT_MULTIPLIER = 48271
local ENDING_REPEAT_MODULUS = 2147483647
local ENDING_CUE_WINDOW = 0.75
local ENDING_SPAM = 0
local ENDING_RESPONSE = 1
local ENDING_CLEAR = 2
local ENDING_SUCCESS = 3
local EXIT_FADE_START = 0.35
local EXIT_DISTORTION = 0.016

local CRT = {
	bloomThreshold = 0.65,
	bloomStrength = 3.5,
	grainBlend = 3,
	grainSpeed = 2,
	grainStrength = 0.075,
	grainVariance = 0.7,
	fisheye = 0.03,
	chromatic = 0.02,
	vhsX = 0.003,
	vhsY = 0.001,
	glitch = 0.005,
	endingStrength = 0.01,
	endingRamp = 41.5
}

local STATUSES = {
	intro = "argRoomPending",
	testing = "argRoomTesting",
	lobby = "argRoomWaiting",
	ready = "argRoomReady",
	staff = "argRoomStaff",
	launching = "argAssigningTitle",
	playing = "argRoomPlaying"
}

local function DrawImage(mat, x, y, w, h, color)
	if (mat:IsError()) then return end

	surface.SetMaterial(mat)
	surface.SetDrawColor(color)
	surface.DrawTexturedRect(x, y, w, h)
end

local function AddLabel(parent, preset, size)
	local label = parent:Add("ixGratuaLabel")
	label:SetPreset(preset)
	label:SetTextSize(size)
	label:SetTextColor(INK)

	return label
end

local function Place(panel, x, y, w, h)
	panel:SetPos(x, y)
	panel:SetSize(w, h)
end

local function ActionWidth(button)
	surface.SetFont(button:GetButtonFont())

	return surface.GetTextSize(button:GetActiveText():utf8upper()) + GC.Scale(8)
end

local function UnitProgress(now, at, duration)
	return math.Clamp((now - at) / duration, 0, 1)
end

local LOG = {}

function LOG:Init()
	self:ClearRecords()
end

function LOG:Retire(record, at)
	if (#self.departing >= ix.arg.LOG_LIMIT) then table.remove(self.departing, 1) end

	record.outAt = at
	self.departing[#self.departing + 1] = record
end

function LOG:ClearRecords(at)
	if (at and self.first) then
		for index = self.first, #self.records do
			self:Retire(self.records[index], at)
		end
	else
		self.departing = {}
		self.nextRow = 0
		self.scrollFrom, self.scrollTo, self.scrollAt = nil, nil, nil
	end

	self.records = {}
	self.first = nil
end

local function ScrollRow(log, now)
	if (!log.scrollAt) then return log.scrollTo or 0 end

	local ease = math.ease.InOutSine(UnitProgress(now, log.scrollAt, LOG_REFLOW))

	return Lerp(ease, log.scrollFrom, log.scrollTo)
end

function LOG:PlaceRecord(record)
	record.lines = GC.WrapText(record.text, self.font, self.available)
	record.row = self.nextRow
	self.nextRow = self.nextRow + #record.lines
end

function LOG:UpdateWindow(at)
	local records = self.records
	local first = #records
	local remaining = self.capacity - #records[first].lines

	while (first > 1 and remaining >= #records[first - 1].lines) do
		first = first - 1
		remaining = remaining - #records[first].lines
	end

	local target = records[first].row
	local oldTarget = self.scrollTo
	if (oldTarget and target > oldTarget) then
		for index = 1, first - 1 do
			local record = records[index]
			if (record.row >= oldTarget) then self:Retire(record, at) end
		end

		self.scrollFrom, self.scrollAt = ScrollRow(self, at), at
	elseif (!oldTarget) then
		self.scrollFrom, self.scrollAt = target, nil
	end

	self.first, self.scrollTo = first, target
end

function LOG:Append(text, at, isAnswer)
	local records = self.records
	if (#records >= ix.arg.LOG_LIMIT) then
		local evicted = table.remove(records, 1)
		if (self.scrollTo and evicted.row >= self.scrollTo) then self:Retire(evicted, at) end
	end

	local record = {
		text = text:utf8upper(),
		at = at,
		ink = isAnswer and ANSWER_INK or INK
	}
	records[#records + 1] = record

	if (!self.font) then return end

	self:PlaceRecord(record)
	self:UpdateWindow(at)
end

function LOG:Measure(font, available, capacity, now)
	if (self.font == font and self.available == available and self.capacity == capacity) then return end

	self.font, self.available, self.capacity = font, available, capacity
	self.nextRow = 0
	self.departing = {}
	self.scrollFrom, self.scrollTo, self.scrollAt = nil, nil, nil

	for _, record in ipairs(self.records) do
		record.outAt = nil
		self:PlaceRecord(record)
	end

	if (#self.records > 0) then self:UpdateWindow(now) end
end

local function DrawRecord(record, font, x, y, top, bottom, rowHeight, now)
	local elapsed = now - record.at
	local arrival = 1 - (1 - UnitProgress(now, record.at, REVEAL_LIMIT)) ^ 3
	local departure = record.outAt and UnitProgress(now, record.outAt, LOG_FADE_OUT) or 0
	local opacity = arrival * (1 - departure)
	if (opacity <= 0) then return end

	x = x + GC.Scale(LOG_SLIDE_X) * (1 - arrival - departure)
	local ink = record.ink
	LOG_TINT.r, LOG_TINT.g, LOG_TINT.b = ink.r, ink.g, ink.b
	LOG_TINT.a = math.Round(opacity * FULL_ALPHA)

	local budget = elapsed >= REVEAL_LIMIT and math.huge or math.max(0, math.floor(elapsed * TYPE_RATE))
	for _, line in ipairs(record.lines) do
		if (y + rowHeight > bottom or budget <= 0) then break end

		local glyphs = utf8.len(line)
		local boundary = budget < glyphs and utf8.offset(line, budget + 1)
		local visible = boundary and line:sub(1, boundary - 1) or line
		if (y >= top) then GC.DrawText(visible, font, x, y, LOG_TINT) end

		budget = budget - glyphs
		y = y + rowHeight
	end
end

function LOG:Paint(w, h)
	local trim = math.max(1, math.Round(GC.Scale(LOG_TRIM_TOP)))
	local top = trim + GC.Scale(LOG_TOP_PAD)
	local bottom = h - GC.Scale(LOG_TRIM_INSET)
	local inset = GC.Scale(LOG_INSET)
	surface.SetDrawColor(SECTION_SHADE)
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(INK)
	surface.DrawRect(0, 0, w, trim)
	surface.DrawRect(0, bottom, w, GC.Scale(LOG_TRIM_BOTTOM))

	local font = GC.GetFont("cond", LOG_FONT_SIZE)
	local rowHeight = draw.GetFontHeight(font) + GC.Scale(LOG_ROW_GAP)
	local available = math.max(1, w - inset * 2 - GC.Scale(LOG_SLIDE_X))
	local now = CurTime()
	self:Measure(font, available, math.floor((bottom - top) / rowHeight), now)

	local origin = top - ScrollRow(self, now) * rowHeight
	for _, record in ipairs(self.departing) do
		DrawRecord(record, font, inset, origin + record.row * rowHeight, trim, bottom, rowHeight, now)
	end

	for index = self.first or 1, #self.records do
		local record = self.records[index]
		DrawRecord(record, font, inset, origin + record.row * rowHeight, trim, bottom, rowHeight, now)
	end
end

vgui.Register("ixArgTerminalLog", LOG, "Panel")

local ROW = {}

function ROW:Init()
	self.nameLabel = AddLabel(self, "body", 23)
	self.statusLabel = AddLabel(self, "label", 17)
	self.statusLabel:SetAlignX(TEXT_ALIGN_RIGHT)
	self.nameLabel:SetAlignY(TEXT_ALIGN_CENTER)
	self.statusLabel:SetAlignY(TEXT_ALIGN_CENTER)
end

function ROW:SetMember(member)
	self.nameLabel:SetText(member.name)
	self.statusLabel:SetText(L(STATUSES[member.status] or "argRoomPending"))
	self.statusLabel:SetTextColor(member.status == "ready" and GC.colors.green or INK)
end

function ROW:PerformLayout(w, h)
	local pad = GC.Scale(16)
	local statusWidth = GC.Scale(226)
	self.nameLabel:SetPos(pad, 0)
	self.nameLabel:SetSize(math.max(0, w - statusWidth - pad * 3), h)
	self.statusLabel:SetPos(w - statusWidth - pad, 0)
	self.statusLabel:SetSize(statusWidth, h)
end

vgui.Register("ixArgRosterRow", ROW, "Panel")

local function PaintEntry(self, w, h)
	local line = math.max(1, math.Round(GC.Scale(ENTRY_LINE_WIDTH)))
	surface.SetDrawColor(self:HasFocus() and INK or GC.colors.redLine)
	surface.DrawRect(0, h - line, w, line)
end

local function DrawTransmission(entry, elapsed)
	local fade = UnitProgress(elapsed, SEND_FLASH, SEND_TRAIL)
	local alpha = math.Round((1 - fade) * FULL_ALPHA)
	if (alpha <= 0) then return end

	local w, h = entry:GetSize()
	local x, y = entry:GetPos()
	local line = math.max(1, math.Round(GC.Scale(ENTRY_LINE_WIDTH)))
	local sent = UnitProgress(elapsed, 0, SEND_FLASH)
	local right = w * (1 - (1 - sent) ^ 2)
	local beam = w * SEND_BEAM
	surface.SetDrawColor(ANSWER_INK.r, ANSWER_INK.g, ANSWER_INK.b, alpha)
	surface.DrawRect(x + math.max(0, right - beam), y + h - line, math.min(right, beam), line)
end

local function PaintNavigation(self, w, h)
	local bar = self.tunnel:GetTall()
	local body = h - bar
	if (w <= 0 or body <= 0) then return end

	local edge = math.max(1, math.Round(GC.Scale(TUNNEL_INSET)))
	local bottom = math.max(1, math.Round(GC.Scale(TUNNEL_BOTTOM_HEIGHT)))
	surface.SetDrawColor(INK)
	surface.DrawRect(0, 0, w, bar)
	surface.DrawRect(w - edge, bar, edge, body)
	surface.DrawRect(0, h - bottom, w, bottom)
end

local function PaintNavigationBody(_, w, h)
	if (w <= 0 or h <= 0) then return end

	surface.SetDrawColor(SECTION_SHADE)
	surface.DrawRect(0, 0, w, h)

	local time = CurTime() * NAV_SPEED
	local progress = math.ease.InOutSine(math.abs(math.sin(time)))
	local scale = 1 - NAV_ZOOM * progress
	local width, height = w * scale, h * scale
	local offset = GC.Scale(NAV_PULSE_SHIFT) * progress
	local swayX = math.sin(time * NAV_SWAY_X) * GC.Scale(NAV_SWAY_X_SIZE)
	local swayY = math.cos(time * NAV_SWAY_Y) * GC.Scale(NAV_SWAY_Y_SIZE)
	local x = (w - width) * 0.5 + swayX + offset
	local y = (h - height) * 0.5 + swayY + offset * NAV_VERTICAL_SHIFT
	DrawImage(NAV_FRAME, x, y, width, height, INK)

	local drift = x + y
	local thickness = math.max(1, math.Round(drift * NAV_TRIM_FACTOR))
	surface.SetDrawColor(INK)
	surface.DrawOutlinedRect(0, 0, w, h, thickness)

	local inset = GC.Scale(TUNNEL_INSET)
	local sideW = GC.Scale(NAV_SIDE_WIDTH)
	local sideY = y + drift * NAV_SIDE_DRIFT
	local sideH = height - drift
	if (sideH <= 0) then return end

	surface.SetDrawColor(TUNNEL_INK)
	surface.DrawRect(x + inset, sideY, sideW, sideH)
	surface.DrawRect(w - x + inset, sideY, sideW, sideH)
end

local function PaintLoading(_, w, h)
	if (w <= 0 or h <= 0) then return end

	local x = (CurTime() * GC.Scale(BAR_SPEED)) % w
	DrawImage(LOADING_BAR, x, 0, w, h, INK)
	DrawImage(LOADING_BAR, x - w, 0, w, h, INK)
end

local function PaintSection(_, w, h)
	local bar = GC.Scale(CONSOLE_BAR_HEIGHT)
	surface.SetDrawColor(INK)
	surface.DrawRect(0, 0, w, bar)
	surface.SetDrawColor(SECTION_SHADE)
	surface.DrawRect(0, bar, w, h - bar)
end

local function Drift(panel, x, y, strength)
	if (!panel.anchorX or !panel:IsVisible()) then return end

	local targetX = math.Round(panel.anchorX + x * strength)
	local targetY = math.Round(panel.anchorY + y * strength)
	if (targetX != panel:GetX() or targetY != panel:GetY()) then
		panel:SetPos(targetX, targetY)
	end
end

local function Anchor(panel, x, y, w, h)
	panel.anchorX, panel.anchorY = x, y
	Place(panel, x, y, w, h)
end

local PANEL = {}

function PANEL:Init()
	self:SetSize(ScrW(), ScrH())
	self:MakePopup()

	self.emblem = self:Add("Panel")
	self.emblem.Paint = function(_, w, h) DrawImage(EMBLEM, 0, 0, w, h, INK) end

	self.navigation = self:Add("Panel")
	self.navigation.Paint = PaintNavigation
	self.navigationBody = self.navigation:Add("Panel")
	self.navigationBody.Paint = PaintNavigationBody
	self.navigationBody:SetMouseInputEnabled(false)

	self.log = self:Add("ixArgTerminalLog")

	self.consoleShade = self:Add("Panel")
	self.consoleShade.Paint = PaintSection
	self.consoleShade:SetMouseInputEnabled(false)
	self.loading = self:Add("Panel")
	self.loading.Paint = PaintLoading
	self.tunnel = AddLabel(self.navigation, "aur", 24)
	self.navigation.tunnel = self.tunnel
	self.tunnel:SetTextColor(TUNNEL_INK)
	self.tunnel:SetAlignX(TEXT_ALIGN_CENTER)
	self.tunnel:SetAlignY(TEXT_ALIGN_CENTER)
	self.tunnel:SetText(L("argTunnel"))

	self.heading = AddLabel(self, "cond", 44)
	self.status = AddLabel(self, "cond", 22)
	self.progress = AddLabel(self, "cond", 26)
	self.exitPreview = self:Add("ixGratuaButton")
	self.exitPreview:SetButtonStyle("ghost")
	self.exitPreview:SetAccent(INK)
	self.exitPreview:SetActiveText(L("argPreviewExit"))
	self.exitPreview.DoClick = function()
		if (self.snapshot and self.snapshot.monitorID) then
			ix.arg.MonitorAction(self, "close")
		else
			ix.arg.ClosePreview()
		end
	end

	self.monitorLabel = AddLabel(self, "cond", 22)
	self.monitorLabel:SetAlignX(TEXT_ALIGN_RIGHT)
	self.monitorRoom = self:Add("ixGratuaButton")
	self.monitorRoom:SetButtonStyle("ghost")
	self.monitorRoom:SetAccent(INK)
	self.monitorRoom:SetActiveText(L("argMonitorRoom"))
	self.monitorRoom.DoClick = function() ix.arg.MonitorAction(self, "room") end

	self.primary = self:Add("ixGratuaButton")
	self.primary:SetButtonStyle("ghost")
	self.primary:SetAccent(INK)
	self.primary.GetButtonFont = function(button)
		return GC.GetFont(self.intro and "disp" or "cond", button:GetTextSizeRef())
	end
	self.primary.DoClick = function() self:Activate() end
	self.entry = self:Add("ixGratuaEntry")
	self.entry:SetFlat(true, PaintEntry)
	self.entry:SetTextColor(INK)
	self.entry:SetEnterAllowed(true)
	self.entry:SetPlaceholderText(L("argAnswerPlaceholder"))
	self.entry.OnEnter = function() self:Activate() end
	self.roster = self:Add("ixGratuaScroll")
	self.rows = {}
	self.consoleLayers = {
		self.consoleShade,
		self.loading,
		self.heading,
		self.status
	}

	self:ApplyPhase({phase = "sync"})
end

function PANEL:Activate()
	if (self.snapshot and self.snapshot.monitorID) then return end
	if (self.roomShownAt and RealTime() < self.roomShownAt + ROOM_REVEAL) then return end

	local reason, answer, deadline = ix.arg.Submit(self.entry:GetText())
	if (reason) then
		self.status:SetText(L(reason))
	elseif (answer) then
		self.log:Append("// "..answer, CurTime(), true)
		self.sentAt = RealTime()
		self.replyPending = deadline

		self.status:SetTextColor(ANSWER_INK)
		self.status:SetText(L("argReplyPending"):utf8upper())
	end

	if (self.entry:IsVisible()) then self.entry:RequestFocus() end
end

function PANEL:UpdateRoster(members)
	for index, member in ipairs(members) do
		local row = self.rows[index]
		if (!IsValid(row)) then
			row = vgui.Create("ixArgRosterRow", self.roster:GetCanvas())
			row:Dock(TOP)
			row:DockMargin(0, 0, 0, GC.Scale(4))
			row:SetTall(GC.Scale(42))
			self.rows[index] = row
		end

		row:SetMember(member)
	end

	for index = #self.rows, #members + 1, -1 do
		self.rows[index]:Remove()
		self.rows[index] = nil
	end
end

function PANEL:ApplyMonitor(snapshot)
	local observing = snapshot.monitorID != nil
	self.monitorLabel:SetVisible(observing)
	self.monitorRoom:SetVisible(observing and snapshot.subject != nil)
	self.primary:SetEnabled(!observing)
	self.entry:SetEnabled(!observing)
	if (!observing) then return end

	if (snapshot.step) then
		self.monitorLabel:SetText(L("argMonitorProgress", snapshot.subject, snapshot.step, snapshot.total))
	elseif (snapshot.subject) then
		self.monitorLabel:SetText(L("argMonitorSubject", snapshot.subject))
	else
		self.monitorLabel:SetText(L("argMonitorRoomTitle"))
	end
end

function PANEL:ApplyPhase(snapshot)
	local phase = snapshot.phase
	local canAnswer = phase == "quiz" and snapshot.canAnswer == true
	local enterAnswer = canAnswer and !self.entry:IsVisible()
	local inRoom = phase == "lobby"
	local inConsole = phase == "boot" or phase == "quiz" or phase == "ending" or phase == "exit"
	local enterConsole = inConsole and !self.inConsole
	self.inConsole = inConsole
	self.intro = phase == "intro" or phase == "sync"

	self:ApplyMonitor(snapshot)
	self.exitPreview:SetActiveText(L(snapshot.monitorID and "argMonitorClose" or "argPreviewExit"))
	self.exitPreview:SetVisible(snapshot.preview == true or snapshot.monitorID != nil)
	self.entry:SetVisible(canAnswer)
	self.primary:SetVisible(phase == "intro" or canAnswer or inRoom)
	self.emblem:SetVisible(self.intro or inConsole)
	self.log:SetVisible(inConsole)
	self.navigation:SetVisible(inConsole)
	self.loading:SetVisible(inConsole)
	self.consoleShade:SetVisible(inConsole)
	self.roster:SetVisible(inRoom)
	self.progress:SetVisible(inRoom)
	self.heading:SetVisible(!self.intro)

	self.status:SetTextColor(INK)
	if (inRoom) then
		self.heading:SetText(L("argRoomTitle"))
		self.progress:SetText(L("argReadyCount", snapshot.ready, snapshot.required))
		self.primary:SetActiveText(L(snapshot.isReady and "argUnready" or "argMarkReady"))
		self.status:SetText(L(snapshot.reason or snapshot.roomStatus or "argRoomInstructions"))
		self:UpdateRoster(snapshot.roster)
	elseif (inConsole) then
		self.heading:SetText(L("argConsoleInteraction"))
		self.primary:SetActiveText(L("argTransmit"))
		self.status:SetText(phase == "quiz" and !canAnswer and L("argListen") or "")
	elseif (phase == "launching") then
		self.heading:SetText(L("argAssigningTitle"))
		self.status:SetText(L("argAssigningCopy"))
	elseif (phase == "playing") then
		self.heading:SetText(L("argRoomPlaying"))
		self.status:SetText(L("argMonitorPlaying"))
	else
		self.primary:SetActiveText(L("argHandProtocolAuthorisation"))
		self.status:SetText(phase == "sync" and L("argSync") or "")
	end

	self.primary:SetTextSizeRef(self.intro and START_FONT_SIZE or 24)

	if (enterConsole) then
		self.consoleShownAt = RealTime()
		self:UpdateConsoleReveal(self.consoleShownAt)
	elseif (!inConsole and self.consoleShownAt) then
		self:UpdateConsoleReveal(self.consoleShownAt + CONSOLE_REVEAL)
	end

	if (enterAnswer) then
		self.answerShownAt = RealTime()
		self:UpdateAnswerReveal(self.answerShownAt)
	elseif (!canAnswer and self.answerShownAt) then
		self:UpdateAnswerReveal(self.answerShownAt + CONSOLE_REVEAL)
	end

	self:InvalidateLayout()
end

local function RevealAlpha(started, now)
	local fraction = math.Clamp((now - started) / CONSOLE_REVEAL, 0, 1)
	local eased = 1 - (1 - fraction) ^ 3

	return math.Round(Lerp(eased, CONSOLE_START_ALPHA, FULL_ALPHA)), fraction >= 1
end

function PANEL:UpdateConsoleReveal(now)
	if (!self.consoleShownAt) then return end

	local alpha, finished = RevealAlpha(self.consoleShownAt, now)

	for _, panel in ipairs(self.consoleLayers) do
		panel:SetAlpha(alpha)
	end

	if (finished) then self.consoleShownAt = nil end
end

function PANEL:UpdateAnswerReveal(now)
	if (!self.answerShownAt) then return end

	local alpha, finished = RevealAlpha(self.answerShownAt, now)
	self.entry:SetAlpha(alpha)
	self.primary:SetAlpha(alpha)

	if (finished) then self.answerShownAt = nil end
end

function PANEL:RestoreMonitoredLog(snapshot, now)
	self.log:ClearRecords()
	self.timedIndex = 0
	if (snapshot.bootAt) then self:UpdateBoot(snapshot.bootAt, now, false) end

	for _, line in ipairs(snapshot.transcript or {}) do
		self.log:Append(L(line.key), line.at)
	end
end

function PANEL:ApplyTranscript(snapshot, previous, now)
	local phase = snapshot.phase
	if (phase == "exit") then
		self.log:ClearRecords()
		self.log:Append(L("argAuthorisationSuccessfulYouHaveDone"), snapshot.at - REVEAL_LIMIT)
		self.log:Append(L("argExitLog"), snapshot.at)
		return
	end

	if (phase == "boot" or (previous and previous.preview != snapshot.preview)) then
		self.log:ClearRecords()
	end

	if (snapshot.monitorID and phase != "boot") then
		self:RestoreMonitoredLog(snapshot, now)
		return
	end

	local replyTo = snapshot.answerReplyTo
	if (replyTo and previous and previous.token == replyTo) then
		ix.arg.PlayCue(false)
	end

	if (phase == "quiz") then
		if (previous and previous.phase == "boot") then self:UpdateBoot(previous.at, now, false) end

		self.log:Append(L(snapshot.prompt), snapshot.at or now)
	end
end

function PANEL:SetSnapshot(snapshot)
	local previous = self.snapshot
	local changed = !previous or previous.token != snapshot.token or previous.phase != snapshot.phase
	self.snapshot = snapshot

	if (snapshot.phase != "lobby") then
		self.roomShownAt = nil
	elseif (previous and (previous.phase == "exit" or previous.phase == "ending")) then
		self.roomShownAt = RealTime()
	end

	if (changed) then
		self:ApplyTranscript(snapshot, previous, CurTime())

		self.timedIndex = 0
		self.endingNextLine = snapshot.phase == "ending" and snapshot.at + ix.arg.ENDING_QUESTION_AT or nil
		self.endingSeed = ENDING_REPEAT_SEED
		self.endingStage = ENDING_SPAM
		self.replyPending = nil
		self.entry:SetText("")
	end

	if (changed or snapshot.phase == "lobby") then self:ApplyPhase(snapshot) end
	ix.arg.UpdateAudio(self, snapshot)

	if (changed and snapshot.canAnswer and !snapshot.monitorID) then self.entry:RequestFocus() end
end

function PANEL:UpdateBoot(at, now, audible)
	local lines = ix.arg.bootLines
	local elapsed = now - at
	local count = math.Clamp(math.floor((elapsed - ix.arg.BOOT_LEAD) / ix.arg.BOOT_INTERVAL) + 1, 0, #lines)
	if (count <= self.timedIndex) then return end

	for index = self.timedIndex + 1, count do
		local lineAt = at + ix.arg.BOOT_LEAD + (index - 1) * ix.arg.BOOT_INTERVAL
		self.log:Append(L(lines[index]), lineAt)
	end

	self.timedIndex = count
	if (audible) then ix.arg.PlayCue(false) end
end

function PANEL:UpdateEnding(at, now)
	if (now >= at + ix.arg.ENDING_DURATION) then return end

	local responseAt = at + ix.arg.ENDING_RESPONSE_AT
	local clearAt = at + ix.arg.ENDING_CLEAR_AT
	local successAt = at + ix.arg.ENDING_SUCCESS_AT
	local nextLine = self.endingNextLine
	local cueAt, clearing

	if (now < clearAt and nextLine and nextLine <= now and nextLine < responseAt) then
		local question = L("argDoYouBelieveLifeHas")
		repeat
			self.log:Append(question, nextLine)
			cueAt = nextLine
			self.endingSeed = self.endingSeed * ENDING_REPEAT_MULTIPLIER % ENDING_REPEAT_MODULUS
			local pulse = self.endingSeed / ENDING_REPEAT_MODULUS
			nextLine = nextLine + Lerp(pulse, ENDING_REPEAT_MIN, ENDING_REPEAT_MAX)
		until (nextLine > now or nextLine >= responseAt)

		self.endingNextLine = nextLine
	end

	if (self.endingStage == ENDING_SPAM and now >= responseAt) then
		self.endingStage = ENDING_RESPONSE
		if (now < clearAt) then
			self.log:Append(L("argNone"), responseAt)
			cueAt = responseAt
		end
	end

	if (self.endingStage == ENDING_RESPONSE and now >= clearAt) then
		self.log:ClearRecords(clearAt)
		self.endingStage = ENDING_CLEAR
		cueAt, clearing = clearAt, true
	end

	if (self.endingStage == ENDING_CLEAR and now >= successAt) then
		self.log:Append(L("argAuthorisationSuccessfulYouHaveDone"), successAt)
		self.endingStage = ENDING_SUCCESS
		cueAt, clearing = successAt, false
	end

	if (cueAt and now - cueAt <= ENDING_CUE_WINDOW) then ix.arg.PlayCue(clearing) end
end

function PANEL:UpdateDrift()
	local x, y = input.GetCursorPos()
	x = x - self:GetWide() * 0.5
	y = y - self:GetTall() * 0.5
	local f = 1 - math.exp(-RealFrameTime() * PARALLAX_SPEED)
	self.cursorX = Lerp(f, self.cursorX or 0, x)
	self.cursorY = Lerp(f, self.cursorY or 0, y)

	Drift(self.emblem, self.cursorX, self.cursorY, EMBLEM_DRIFT)
	Drift(self.log, self.cursorX, self.cursorY, LOG_DRIFT)
	if (self.intro) then Drift(self.primary, self.cursorX, self.cursorY, ACTION_DRIFT) end
end

function PANEL:Think()
	if (self:GetWide() != ScrW() or self:GetTall() != ScrH()) then self:SetSize(ScrW(), ScrH()) end

	self:UpdateDrift()
	local realNow = RealTime()
	self:UpdateConsoleReveal(realNow)
	self:UpdateAnswerReveal(realNow)

	if (self.sentAt and realNow - self.sentAt >= SEND_FLASH + SEND_TRAIL) then
		self.sentAt = nil
	end

	local snapshot = self.snapshot
	if (!snapshot) then return end

	local now = CurTime()
	ix.arg.TickAudio(self, now)

	if (self.replyPending and RealTime() >= self.replyPending) then
		self.replyPending = nil
		self.status:SetText(L("argReplyRetry"))
	end

	if (snapshot.phase == "boot") then
		self:UpdateBoot(snapshot.at, now, true)
	elseif (snapshot.phase == "ending") then
		self:UpdateEnding(snapshot.at, now)
	end
end

function PANEL:OnRemove()
	ix.arg.StopAudio(self)
end

function PANEL:PerformLayout(w, h)
	local s = GC.Scale
	local pad = s(48)
	local midX, midY = w * 0.5, h * 0.5
	local columnWidth = midX - pad * 2
	local headerH, inputH = s(48), s(64)
	local size = s(EMBLEM_SIZE)
	local exitW = ActionWidth(self.exitPreview)
	Place(self.exitPreview, w - pad - exitW, pad, exitW, headerH)
	if (self.monitorLabel:IsVisible()) then
		local roomW = ActionWidth(self.monitorRoom)
		Place(self.monitorRoom, w - pad - exitW - s(16) - roomW, pad, roomW, headerH)
		Place(self.monitorLabel, pad, 0, w - pad * 2, pad)
	end

	self.introEmblemX = midX - size * 0.5
	local emblemX = self.intro and self.introEmblemX or (w * ACTIVE_EMBLEM_X - size * 0.5)
	local emblemY = h * (self.intro and INTRO_EMBLEM_Y or ACTIVE_EMBLEM_Y) - size * 0.5
	Anchor(self.emblem, emblemX, emblemY, size, size)

	local actionW = math.min(ActionWidth(self.primary), w - pad * 2)
	if (self.intro) then
		Anchor(self.primary, (w - actionW) * 0.5, h * INTRO_BUTTON_Y - inputH * 0.5, actionW, inputH)
		self.status:SetAlignX(TEXT_ALIGN_CENTER)
		Place(self.status, pad, h * INTRO_BUTTON_Y, w - pad * 2, inputH)
		return
	end

	self.status:SetAlignX(TEXT_ALIGN_LEFT)
	if (self.inConsole) then
		self:LayoutConsole(midX, midY, columnWidth, pad, headerH, inputH, actionW)
		return
	end

	local roomW = w - pad * 2
	Place(self.heading, pad, pad, roomW, inputH)
	Place(self.progress, pad, pad + inputH, roomW, headerH)
	Place(self.roster, pad, pad + inputH + headerH, roomW, h - pad * 2 - inputH * 2 - headerH * 2)
	local statusY = self.roster:IsVisible() and h - pad - inputH - headerH or pad + inputH
	Place(self.status, pad, statusY, roomW, headerH)
	Place(self.primary, pad, h - pad - inputH, actionW, inputH)
end

function PANEL:LayoutConsole(midX, midY, width, pad, headerH, inputH, actionW)
	local bottomY = midY + pad
	local sectionH = midY - pad * 2
	local right = midX + pad
	local bar = GC.Scale(CONSOLE_BAR_HEIGHT)
	local headingY = bottomY + bar
	local inputY = headingY + headerH
	local loadingY = inputY + inputH + headerH
	local gap = GC.Scale(20)

	Anchor(self.log, pad, pad, width, sectionH)

	Place(self.navigation, right, bottomY, width, sectionH)
	Place(self.tunnel, 0, 0, width, bar)

	local inset = math.max(1, math.Round(GC.Scale(TUNNEL_INSET)))
	local bodyY = self.tunnel:GetTall()
	local bodyW = math.max(0, self.navigation:GetWide() - inset * 2)
	local bodyH = math.max(0, self.navigation:GetTall() - bodyY - inset)
	Place(self.navigationBody, inset, bodyY, bodyW, bodyH)

	Place(self.consoleShade, pad, bottomY, width, sectionH)
	Place(self.heading, pad, headingY, width, headerH)
	Place(self.entry, pad, inputY, width - actionW - gap, inputH)
	Place(self.primary, midX - pad - actionW, inputY, actionW, inputH)
	Place(self.status, pad, inputY + inputH, width, headerH)
	Place(self.loading, pad, loadingY, width, bottomY + sectionH - loadingY)
end

function PANEL:Paint(w, h)
	if (BACKGROUND:IsError()) then
		surface.SetDrawColor(BACKDROP)
		surface.DrawRect(0, 0, w, h)
	else
		DrawImage(BACKGROUND, 0, 0, w, h, color_white)
	end

	surface.SetDrawColor(INK)
	surface.DrawOutlinedRect(0, 0, w, h, math.max(1, math.Round(GC.Scale(SCREEN_TRIM))))
end

local function CanPaintTerminalCRT(panel, w, h)
	if (panel:GetAlpha() != FULL_ALPHA) then return false end
	if (surface.GetAlphaMultiplier() != 1) then return false end
	if (gui.IsGameUIVisible() or gui.IsConsoleVisible() or render.GetRenderTarget()) then return false end
	if (w != ScrW() or h != ScrH()) then return false end

	local paint = surface.GetPanelPaintState()
	if (!paint.scissor_enabled) then return false end
	if (paint.translate_x != 0 or paint.translate_y != 0) then return false end
	if (paint.scissor_left != 0 or paint.scissor_top != 0) then return false end

	return paint.scissor_right == w and paint.scissor_bottom == h
end

local function GetOverlayProgress(snapshot)
	if (!snapshot) then return 0, 0 end
	if (snapshot.phase == "exit") then return 0, UnitProgress(CurTime(), snapshot.at, ix.arg.EXIT_DURATION) end
	if (snapshot.phase != "ending") then return 0, 0 end

	local now = CurTime()
	local elapsed = now - snapshot.at - ix.arg.ENDING_MUSIC_AT
	local progress = 0
	if (elapsed > 0 and elapsed < CRT.endingRamp) then
		progress = elapsed / CRT.endingRamp
	end

	return progress, UnitProgress(now, snapshot.at + ix.arg.ENDING_DURATION, ix.arg.EXIT_DURATION)
end

local function PaintTerminalCRT(w, h, progress, exit)
	if (DrawBloom) then
		local strength = CRT.bloomStrength
		DrawBloom(CRT.bloomThreshold, strength, strength, strength, strength, 1, 1, 1, 1)
	end

	GC.DrawNotchedScanlinesOpts(0, 0, w, h, false, SCAN_OPTIONS)

	if (render.DrawMercFilmGrain) then
		render.DrawMercFilmGrain(CRT.grainBlend, CRT.grainSpeed, CRT.grainStrength, 0, CRT.grainVariance)
	end

	if (render.DrawMercFisheye) then
		render.DrawMercFisheye(CRT.fisheye)
	end

	if (render.DrawMercChromaticAberration) then
		render.DrawMercChromaticAberration(CRT.chromatic, true)
	end

	if (render.DrawMercVHS1) then
		render.DrawMercVHS1(Lerp(progress, CRT.vhsX, CRT.endingStrength) + exit * EXIT_DISTORTION, CRT.vhsY)
	end

	if (render.DrawMercVideoGlitch) then
		render.DrawMercVideoGlitch(Lerp(progress, CRT.glitch, CRT.endingStrength) + exit * EXIT_DISTORTION)
	end
end

function PANEL:PaintOver(w, h)
	if (!IsValid(self) or !self:IsVisible()) then return end
	if (self != ix.gui.argTerminal and self != ix.gui.argMonitor) then return end

	local progress, exit = GetOverlayProgress(self.snapshot)
	if (CanPaintTerminalCRT(self, w, h)) then
		PaintTerminalCRT(w, h, progress, exit)
	end

	local now = RealTime()
	if (self.inConsole and self.sentAt) then DrawTransmission(self.entry, now - self.sentAt) end

	local opacity = exit > EXIT_FADE_START and (exit - EXIT_FADE_START) / (1 - EXIT_FADE_START) or 0
	if (self.roomShownAt) then opacity = 1 - UnitProgress(now, self.roomShownAt, ROOM_REVEAL) end
	if (opacity <= 0) then return end

	local eased = math.ease.InOutSine(opacity)
	surface.SetDrawColor(0, 0, 0, math.Round(eased * FULL_ALPHA))
	surface.DrawRect(0, 0, w, h)
end

vgui.Register("ixGCImperialTerminal", PANEL, "EditablePanel")
