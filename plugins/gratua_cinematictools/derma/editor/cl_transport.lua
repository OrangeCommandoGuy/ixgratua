local PANEL = {}

local function GC() return ix.gratua end
local function TP() return ix.cinematic.transport end

function PANEL:Init()
	self.state = TP().NewState()
	self.snap = ix.cinematic.edit.NewSnapState()
	self.buttons = {}
	self:Build()
end

function PANEL:SetState(state)
	self.state = state or TP().NewState()
	self:Sync()
end

function PANEL:SetSnap(snap)
	self.snap = snap or ix.cinematic.edit.NewSnapState()
	self:Sync()
end

function PANEL:Button(text, widest, onClick, accent)
	local gc = GC()
	local b = self:Add("ixGratuaButton")
	b:Dock(LEFT)
	gc.DockMargin(b, 0, 8, 5, 8)
	b:SetTextSizeRef(13)
	b:SetActiveText(text)
	b:SetAccent(accent or gc.colors.red)

	surface.SetFont(b:GetButtonFont())
	b:SetWide(surface.GetTextSize(tostring(widest or text):utf8upper()) + gc.Scale(20))
	b:SetKeyboardInputEnabled(false)
	b.DoClick = function() onClick(b) end

	self.buttons[#self.buttons + 1] = b

	return b
end

function PANEL:Separator()
	local gc = GC()
	local s = self:Add("EditablePanel")
	s:Dock(LEFT)
	s:SetWide(math.max(1, gc.Scale(1)))
	gc.DockMargin(s, 4, 12, 9, 12)
	s.Paint = function(_, w, h)
		surface.SetDrawColor(GC().colors.redLine)
		surface.DrawRect(0, 0, w, h)
	end
end

function PANEL:Build()
	local gc = GC()

	self.btnPlay = self:Button("PLAY", "PAUSE", function()
		TP().TogglePlay(self.state, self:Duration())
		self:Sync()
	end, gc.colors.redHot)

	self:Button("|<", nil, function()
		TP().Seek(self.state, 0, self:Duration())
		self:Emit()
	end)
	self:Button("<", nil, function() self:Jump(-1) end)
	self:Button(">", nil, function() self:Jump(1) end)
	self:Button(">|", nil, function()
		TP().Seek(self.state, self:Duration(), self:Duration())
		self:Emit()
	end)

	self:Separator()

	self.btnMode = self:Button("LOOP", "BOUNCE", function()
		TP().CycleMode(self.state)
		self:Sync()
	end)
	self.btnSpeed = self:Button("1x", "0.25x", function()
		TP().CycleSpeed(self.state)
		self:Sync()
	end)

	self:Separator()

	self.btnFrameSnap = self:Button("FRAME", "FRAME", function()
		self.snap.frame = !self.snap.frame
		self:Sync()
	end)
	self.btnEdgeSnap = self:Button("EDGE", "EDGE", function()
		self.snap.edge = !self.snap.edge
		self:Sync()
	end)
	self.btnLock = self:Button("LOCK", "LOCK", function()
		self.state.lockPlayhead = !self.state.lockPlayhead
		self:Sync()
	end)

	self:Separator()

	self.btnRange = self:Button("RANGE", "RANGE", function()
		if (self.OnToggleRange) then
			self:OnToggleRange()
		end

		self:Sync()
	end)

	self.btnRec = self:Button("REC", "REC", function()
		self.state.record = !self.state.record
		self:Sync()

		if (self.OnStateChanged) then
			self:OnStateChanged()
		end
	end, gc.colors.redHot)

	self.btnDisplay = self:Button("SECONDS", "TIMECODE", function()
		TP().CycleDisplay(self.state)
		self:Sync()
	end)

	self:Sync()
end

function PANEL:Duration()
	return (self.OnGetDuration and self:OnGetDuration()) or 0
end

function PANEL:Jump(dir)
	if (self.OnJump) then
		self:OnJump(dir)
	end

	self:Emit()
end

function PANEL:Emit()
	if (self.OnPlayheadMoved) then
		self:OnPlayheadMoved(self.state.playhead)
	end
end

local function Mark(button, on)
	if (!IsValid(button)) then return end
	button:SetAccent(on and ix.gratua.colors.redHot or ix.gratua.colors.redDim)
end

function PANEL:Sync()
	local s = self.state
	if (IsValid(self.btnPlay)) then
		self.btnPlay:SetActiveText(s.playing and "PAUSE" or "PLAY")
	end

	if (IsValid(self.btnMode)) then
		self.btnMode:SetActiveText(string.upper(s.mode or "loop"))
	end

	if (IsValid(self.btnSpeed)) then
		self.btnSpeed:SetActiveText((s.speed or 1).."x")
	end

	if (IsValid(self.btnDisplay)) then
		self.btnDisplay:SetActiveText(string.upper(s.display or "seconds"))
	end

	Mark(self.btnFrameSnap, self.snap.frame)
	Mark(self.btnEdgeSnap, self.snap.edge)
	Mark(self.btnLock, s.lockPlayhead)
	Mark(self.btnRange, s.rangeOn)
	Mark(self.btnRec, s.record)
end

function PANEL:Paint(w, h)
	local gc, c = GC(), GC().colors

	surface.SetDrawColor(c.surfaceBot.r, c.surfaceBot.g, c.surfaceBot.b, 255)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(c.red)
	surface.DrawRect(0, 0, w, math.max(2, gc.Scale(2)))

	surface.SetDrawColor(c.redLine)
	surface.DrawRect(0, h - 1, w, 1)

	local s = self.state
	local fps = (self.OnGetFPS and self:OnGetFPS()) or 30
	local cur = TP().Format(s.playhead or 0, fps, s.display)
	local total = TP().Format(self:Duration(), fps, s.display)

	local cy = h * 0.5
	local rx = w - gc.Scale(18)
	gc.DrawText(total, gc.GetFont("disp", 19), rx, cy, c.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

	surface.SetFont(gc.GetFont("disp", 19))
	local tw = surface.GetTextSize(total)
	gc.DrawText("/", gc.GetFont("disp", 17), rx - tw - gc.Scale(8), cy, c.redDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

	gc.DrawText(cur, gc.GetFont("disp", 24), rx - tw - gc.Scale(20), cy, c.redHot, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

	if (s.record) then
		surface.SetFont(gc.GetFont("disp", 24))
		local cw = surface.GetTextSize(cur)
		local r = gc.Scale(5)
		local dx = rx - tw - gc.Scale(20) - cw - gc.Scale(16)
		surface.SetDrawColor(c.redHot)
		surface.DrawRect(dx - r, cy - r, r * 2, r * 2)
	end
end

vgui.Register("ixCineTransport", PANEL, "EditablePanel")
