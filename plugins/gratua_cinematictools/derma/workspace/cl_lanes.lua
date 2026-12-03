local WS = ix.gratua.workspace
local C = WS.colors
local PANEL = {}
local ROW, RULER, GUTTER = 28, 28, 190
local ROW_MIN, ROW_MAX, ROW_STEP = 22, 56, 5
local MIN_PPS, MAX_PPS, INITIAL_PPS = 2, 1200, 90
local SCROLL_ROWS_PER_NOTCH, ZOOM_PER_NOTCH = 2, 1.25
local MAX_GUTTER_FRACTION = 0.28
local RETIME_THRESHOLD = 3
local CHIP = Color(54, 55, 58)
local SELECTED_LANE = Color(43, 48, 56)
local STRIPE = Color(28, 28, 29)
local LANE_INDENT = 11

function PANEL:Init()
	self:SetMouseInputEnabled(true)
	self.rows = {}
	self.pps, self.start, self.scroll = WS.Scale(INITIAL_PPS), 0, 0
end

function PANEL:TrackStart()
	return math.min(WS.Scale(GUTTER), math.floor(self:GetWide() * MAX_GUTTER_FRACTION))
end

function PANEL:TimeOrigin()
	return self:TrackStart() + WS.Scale(8)
end

function PANEL:TickX(time)
	return self:TimeOrigin() + (time - self.start) * self.pps
end

function PANEL:TimeAt(x)
	return math.max(0, self.start + (x - self:TimeOrigin()) / self.pps)
end

function PANEL:Fit()
	local span = math.max(1, self:GetWide() - self:TimeOrigin() - WS.Scale(15))
	self.pps = math.Clamp(span / self.editor:Range(), MIN_PPS, MAX_PPS)
	self.start = 0
end

function PANEL:RevealTime(time)
	local span = (self:GetWide() - self:TimeOrigin() - WS.Scale(12)) / self.pps
	if (time < self.start or time > self.start + span) then
		self.start = math.max(0, time - span / 2)
	end
end

function PANEL:ClampScroll()
	local shown = math.max(1, math.floor((self:GetTall() - WS.Scale(RULER)) / self:RowHeight()))
	self.scroll = math.Clamp(self.scroll, 0, math.max(0, #self.rows - shown))
end

function PANEL:PerformLayout()
	self:ClampScroll()
end

function PANEL:RowHeight()
	return WS.Scale(self.rowHeight or ROW)
end

function PANEL:OnMouseWheeled(delta)
	if (self.drag) then return true end
	if (input.IsKeyDown(KEY_LALT) or input.IsKeyDown(KEY_RALT)) then
		self.rowHeight = math.Clamp((self.rowHeight or ROW) + delta * ROW_STEP, ROW_MIN, ROW_MAX)
		self:ClampScroll()
		return true
	end

	local x = self:CursorPos()
	local gutter = self:TrackStart()
	local ctrl = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)
	local shift = input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
	if (!ctrl and (x < gutter or shift)) then
		self.scroll = self.scroll - delta * SCROLL_ROWS_PER_NOTCH
		self:ClampScroll()
		return true
	end

	x = math.max(x, self:TimeOrigin())
	local anchor = self:TimeAt(x)
	self.pps = math.Clamp(self.pps * ZOOM_PER_NOTCH ^ delta, MIN_PPS, MAX_PPS)
	self.start = math.Clamp(anchor - (x - self:TimeOrigin()) / self.pps, 0, self.editor:Range())
	return true
end

function PANEL:SetRows(rows)
	self.rows = rows
	self:ClampScroll()
end

function PANEL:Locate(x, y)
	local relativeY = y - WS.Scale(RULER)
	if (relativeY < 0) then return end

	local row = self.rows[self.scroll + math.floor(relativeY / self:RowHeight()) + 1]
	if (!row or !row.track or x < self:TrackStart()) then return row end

	local list = row.track.keys or row.track.clips or {}
	for i = #list, 1, -1 do
		local item = list[i]
		if (row.field and item[row.field] == nil) then continue end

		local left = self:TickX(item.t or 0)
		local right = self:TickX((item.t or 0) + (item.dur or 0))
		local slop = WS.Scale(6)
		if (item.dur and x >= left and x <= math.max(left + slop, right)) then
			return row, item, x >= right - slop and right - left > slop * 2
		end

		if (!item.dur and math.abs(x - left) <= slop) then return row, item end
	end

	return row
end

function PANEL:OnMousePressed(code)
	if (self.drag or (code != MOUSE_LEFT and code != MOUSE_MIDDLE and code != MOUSE_RIGHT)) then return end

	local x, y = self:CursorPos()
	local inGutter = x < self:TrackStart()
	if (code == MOUSE_RIGHT) then
		local row, item = self:Locate(x, y)
		if (row and row.field) then return end

		if (item) then
			ix.cinematic.workspace.methods.ShowTimelineItemMenu(self.editor, row.track, item)
		elseif (inGutter and row and row.track) then
			self.editor:ShowGroupMemberMenu("timeline", row.track)
		elseif (inGutter and y >= WS.Scale(RULER)) then
			self.editor:ShowGroupMenu("timeline", row and row.folder)
		end
		return
	end

	self.editor:RequestFocus()
	if (code == MOUSE_MIDDLE) then
		self.drag = {mode = "pan", x = x, start = self.start, code = code}
	else
		local row, item, trim = self:Locate(x, y)
		if (inGutter and row and row.foldKey) then
			self.editor:ToggleTimelineFold(row.foldKey, row.folded)
			return
		end

		if (row and row.track) then self.editor:SelectTrack(row.track, item, row.field) end
		if (inGutter) then return end

		if (item) then
			self.editor:Seek(item.t)
			if (row.field) then return end

			self.drag = {
				mode = trim and "trim" or "move",
				x = x,
				code = code,
				item = item,
				track = row.track,
				start = trim and (item.t + item.dur) or item.t
			}
		else
			self.editor:Seek(self:TimeAt(x), true)
			self.drag = {mode = "seek", code = code}
		end
	end

	self:MouseCapture(true)
end

function PANEL:CancelDrag()
	if (!self.drag) then return end

	self.drag = nil
	self:MouseCapture(false)
end

function PANEL:SampleRetime(drag, x)
	local delta = x - drag.x
	if (!drag.final and math.abs(delta) < WS.Scale(RETIME_THRESHOLD)) then return end

	drag.final = self.editor:Snap(math.max(0, drag.start + delta / self.pps))
end

function PANEL:OnMouseReleased(code)
	local drag = self.drag
	if (!drag or code != drag.code) then return end

	local x = drag.item and self:CursorPos()
	self:CancelDrag()
	if (!x or !self:IsVisible() or !self.editor:OwnsInput()) then return end

	self:SampleRetime(drag, x)
	if (drag.final) then
		self.editor:Retime(drag.track, drag.item, drag.final, drag.mode == "trim")
	end
end

function PANEL:Think()
	local drag = self.drag
	if (!drag) then return end

	if (!self.editor:OwnsInput() or !self:IsVisible()) then
		self:CancelDrag()
		return
	end

	if (!input.IsMouseDown(drag.code)) then
		self:OnMouseReleased(drag.code)
		return
	end

	local x = self:CursorPos()
	if (drag.mode == "pan") then
		self.start = math.Clamp(drag.start - (x - drag.x) / self.pps, 0, self.editor:Range())
	elseif (drag.mode == "seek") then
		self.editor:Seek(self:TimeAt(x), true)
	else
		self:SampleRetime(drag, x)
	end
end

function PANEL:DisplayTime(item)
	local time, duration = item.t or 0, item.dur
	local drag = self.drag
	if (!drag or drag.item != item or !drag.final) then return time, duration end
	if (drag.mode == "trim") then return time, math.max(0, drag.final - time) end

	return drag.final, duration
end

function PANEL:PaintClip(row, item, duration, x, y, left, w, height, hovered)
	local pixels = duration * self.pps
	local first = math.max(left, x)
	local last = math.min(w, x + math.max(WS.Scale(5), math.floor(pixels)))
	if (last <= first) then return end

	local selected = self.editor.item == item
	local ink = selected and C.accent or row.ink
	local top, pad = y + WS.Scale(4), WS.Scale(8)
	local clipHeight, clipWidth = height - pad, last - first
	WS.Rect(selected and C.selected or CHIP, first, top, clipWidth, clipHeight)
	WS.Rect(ink, first, y + height - WS.Scale(5), clipWidth, 1)

	if (selected) then
		surface.SetDrawColor(C.accent)
		surface.DrawOutlinedRect(first, top, clipWidth, clipHeight)
	end

	if ((selected or hovered == item) and pixels > WS.Scale(12) and x + pixels <= w) then
		WS.Rect(ink, last - WS.Scale(3), top + WS.Scale(3), WS.Scale(2), clipHeight - WS.Scale(6))
	end

	WS.Text(self.editor:ItemLabel(row.track, item), "body", first + pad, y + height / 2, clipWidth - pad * 2)
end

local function PaintDiamond(x, y, left, w, selected, ink)
	if (x < left or x >= w) then return end

	local radius = WS.Scale(selected and 5 or 4)
	for dy = -radius, radius do
		local span = radius - math.abs(dy)
		local first, last = math.max(left, x - span), math.min(w, x + span + 1)
		WS.Rect(ink, first, y + dy, last - first, 1)
	end
end

function PANEL:PaintItems(row, y, left, w, height, hovered)
	if (!row.track) then return end

	local list = row.track.keys or row.track.clips or {}
	local cy = math.floor(y + height / 2)
	for _, item in ipairs(list) do
		if (row.field and item[row.field] == nil) then continue end

		local time, duration = self:DisplayTime(item)
		local x = math.floor(self:TickX(time))
		if (duration) then
			self:PaintClip(row, item, duration, x, y, left, w, height, hovered)
		else
			local selected = self.editor.item == item and self.editor.itemField == row.field
			PaintDiamond(x, cy, left, w, selected, selected and C.accent or row.ink)
		end
	end
end

function PANEL:PaintLaneLabel(row, y, height, gutter)
	local padding = WS.Scale(8)
	local center = math.floor(y + height / 2)
	local inset = padding + WS.Scale((row.depth or 0) * LANE_INDENT)
	if (row.foldKey) then
		local size = WS.Scale(3)
		surface.SetDrawColor(row.ink or C.muted)
		if (row.folded) then
			surface.DrawLine(inset, center - size, inset + size, center)
			surface.DrawLine(inset + size, center, inset, center + size)
		else
			surface.DrawLine(inset, center - size, inset + size, center)
			surface.DrawLine(inset + size, center, inset + size * 2, center - size)
		end
	elseif (row.ink) then
		local swatch = WS.Scale(5)
		WS.Rect(row.ink, inset, center - math.floor(swatch / 2), swatch, swatch)
	end

	local showCount = row.count and gutter >= WS.Scale(128)
	local reserve = showCount and WS.Scale(28) or padding
	if (showCount) then
		WS.Text(tostring(row.count), "data", gutter - padding, center, reserve, C.muted, TEXT_ALIGN_RIGHT)
	end

	local labelX = inset + WS.Scale(14)
	WS.Text(row.label, row.foldKey and "heading" or "body", labelX, center, gutter - labelX - reserve)
end

local function RulerFormat(step)
	if (step % 1 == 0) then return "%03.0f" end
	if (step * 10 % 1 == 0) then return "%05.1f" end

	return "%06.2f"
end

function PANEL:Paint(w, h)
	local ed = self.editor
	if (!ed or !ed.timeline) then return end

	local ruler, rowHeight, gutter = WS.Scale(RULER), self:RowHeight(), self:TrackStart()
	WS.Rect(C.well, 0, 0, w, h)
	WS.Band(w, math.min(ruler, h), C.ruler)
	WS.Rect(C.panel, 0, ruler, gutter, h - ruler)
	WS.Text(L("cineWTracks"), "heading", WS.Scale(10), ruler / 2, gutter - WS.Scale(20))

	for index = self.scroll + 1, #self.rows do
		local row = self.rows[index]
		local y = ruler + (index - self.scroll - 1) * rowHeight
		if (y >= h) then break end

		local selected = row.track and ed.track == row.track and ed.itemField == row.field
		local fill = row.foldKey and !row.track and C.bar or (index % 2 == 0 and STRIPE or C.base)
		WS.Rect(selected and SELECTED_LANE or fill, 0, y, w, rowHeight)
		self:PaintLaneLabel(row, y, rowHeight, gutter)
		WS.Rect(C.grid, 0, y + rowHeight - 1, w, 1)
	end

	local step = ix.cinematic.NiceTimeStep(self.pps)
	local format = RulerFormat(step)
	local last = self:TimeAt(w)
	for time = math.ceil(self.start / step) * step, last, step do
		local x = math.floor(self:TickX(time))
		WS.Rect(C.grid, x, ruler - WS.Scale(6), 1, h - ruler + WS.Scale(6))
		if (w - x >= WS.Scale(45)) then
			WS.Text(string.format(format, time), "data", x + WS.Scale(5), ruler / 2, w - x - WS.Scale(6), C.muted)
		end
	end

	WS.Rect(C.line, gutter - 1, 0, 1, h)
	local hovered
	if (self:IsHovered()) then
		local _, item = self:Locate(self:CursorPos())
		hovered = item
	end

	for index = self.scroll + 1, #self.rows do
		local y = ruler + (index - self.scroll - 1) * rowHeight
		if (y >= h) then break end
		self:PaintItems(self.rows[index], y, gutter, w, rowHeight, hovered)
	end

	local play = math.floor(self:TickX(ed.time))
	if (play >= gutter and play < w) then
		WS.Rect(C.accent, play, 0, 1, h)
		WS.Rect(C.accent, play - 2, 0, 5, WS.Scale(5))
	end
end

vgui.Register("ixCineWorkspaceLanes", PANEL, "EditablePanel")
