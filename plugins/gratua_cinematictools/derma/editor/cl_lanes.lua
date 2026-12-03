local PANEL = {}

local function GC() return ix.gratua end
local function TR() return ix.cinematic.tree end
local function TL() return ix.cinematic.timeline end

function PANEL:Init()
	self.timeline = false
	self.rows = {}
	self.state = TR().NewState()
	self.playhead = 0
	self.selected = false
	self.needFit = true
	self:SetMouseInputEnabled(true)
end

function PANEL:RowH() return GC().Scale(TR().ROW_H_REF) end
function PANEL:HeaderH() return GC().Scale(TR().HEADER_H_REF) end
function PANEL:RulerH() return GC().Scale(22) end

function PANEL:SetTimeline(tl)
	self.timeline = tl
	self.needFit = true
	self.selected = false
end

function PANEL:SetRows(rows)
	self.rows = rows or {}
	self:ClampScroll()
end

function PANEL:SetState(state)
	self.state = state or TR().NewState()
end

function PANEL:GetScroll() return self.state.scrollY or 0 end

function PANEL:ViewH() return math.max(0, self:GetTall() - self:HeaderH()) end
function PANEL:MaxScroll() return TR().MaxScroll(#self.rows, self:RowH(), self:ViewH()) end

function PANEL:ClampScroll()
	return TR().SetScroll(self.state, self.state.scrollY, #self.rows, self:RowH(), self:ViewH())
end

function PANEL:SetScroll(y)
	TR().SetScroll(self.state, y, #self.rows, self:RowH(), self:ViewH())
end

function PANEL:Pps() return self.state.pps or 60 end
function PANEL:Scroll() return self.state.scroll or 0 end
function PANEL:TimeToX(t) return (t - self:Scroll()) * self:Pps() end
function PANEL:XToTime(x) return self:Scroll() + x / self:Pps() end

function PANEL:Duration()
	if (!self.timeline) then return 10 end
	local d = self.timeline.duration
	if (!d or d <= 0) then
		d = TL().ComputeDuration(self.timeline)
	end

	return math.max(d, self.playhead or 0, 5)
end

function PANEL:Fit()
	self.state.pps = math.Clamp(self:GetWide() / self:Duration(), GC().Scale(6), GC().Scale(400))
	self.state.scroll = 0
	self.needFit = false
end

function PANEL:SetRange(play)
	self.range = play and play.rangeOn and {from = play.rangeIn, to = play.rangeOut} or nil
end

function PANEL:SetPlayhead(t)
	self.playhead = math.max(0, t)

	if (self.OnPlayheadMoved) then
		self:OnPlayheadMoved(self.playhead)
	end
end

function PANEL:OnMouseWheeled(delta)
	local mx = self:CursorPos()

	if (input.IsKeyDown(KEY_LSHIFT)) then
		if (self:MaxScroll() <= 0) then return false end
		self:SetScroll(self:GetScroll() - delta * self:RowH())

		return true
	end

	local ct = self:XToTime(mx)
	self.state.pps = math.Clamp(self:Pps() * (delta > 0 and 1.15 or 1 / 1.15), GC().Scale(6), GC().Scale(600))
	self.state.scroll = math.max(0, ct - mx / self:Pps())

	return true
end

local function ED() return ix.cinematic.edit end

function PANEL:Snap() return self.state.snap or ED().NewSnapState() end

function PANEL:SnapAt(t, exclude)
	local snap = self:Snap()
	if (input.IsKeyDown(KEY_LCONTROL)) then
		snap = {frame = !snap.frame, edge = !snap.edge}
	end

	local cands = ED().Candidates(self.timeline, {
		exclude = exclude,
		playhead = self.playhead,
		duration = self:Duration()
	})
	local value, guide = ED().SnapTime(
		t,
		cands,
		ED().Tolerance(self:Pps()),
		snap,
		self.timeline and self.timeline.fps or 30
	)
	self._guide = guide

	return math.max(0, value)
end

function PANEL:Selection() return self.state.selection or {} end

function PANEL:SetSelection(sel)
	self.state.selection = sel or {}

	if (self.OnSelectionChanged) then
		self:OnSelectionChanged(self.state.selection)
	end
end

local function SelectionField(row)
	return row and row.field or false
end

local function IsSelected(set, item, row)
	return set[item] and set[item][ SelectionField(row) ] == true
end

function PANEL:SelectionSet()
	local set = {}
	for _, entry in ipairs(self:Selection()) do
		local fields = set[entry.item] or {}
		fields[ SelectionField(entry.row) ] = true
		set[entry.item] = fields
	end

	return set
end

function PANEL:ResolveRow(row)
	return self:TrackOf(row) or nil
end

function PANEL:SelectionSpan()
	local selection = self:Selection()
	if (#selection < 2) then return nil end

	local lo, hi = ED().Bounds(selection)
	if (!lo or hi - lo < 1e-4) then return nil end

	return lo, hi
end

function PANEL:HandleAt(mx, my)
	if (my < self:HeaderH()) then return nil end

	local lo, hi = self:SelectionSpan()
	if (!lo) then return nil end

	local grab = GC().Scale(7)
	if (math.abs(mx - self:TimeToX(lo)) <= grab) then return "left", lo, hi end
	if (math.abs(mx - self:TimeToX(hi)) <= grab) then return "right", lo, hi end
end

function PANEL:ItemAt(mx, my)
	local index = TR().RowAt(my - self:HeaderH(), self:RowH(), self:GetScroll(), #self.rows)
	local row = index and self.rows[index]
	local track = row and self:TrackOf(row)
	if (!track) then return nil, nil, nil, nil, index end

	local grab = GC().Scale(6)
	for _, item in ipairs(ED().ItemsOf(track, row.field)) do
		local x0 = self:TimeToX(item.t or 0)
		local x1 = self:TimeToX(ED().ItemEnd(item))
		if ((item.dur or 0) > 0 and x1 - x0 > GC().Scale(12)) then
			if (math.abs(mx - x1) <= grab) then return row, track, item, "right", index end
			if (math.abs(mx - x0) <= grab) then return row, track, item, "left", index end
		end

		if (mx >= x0 - grab and mx <= x1 + grab) then return row, track, item, nil, index end
	end

	return nil, nil, nil, nil, index
end

function PANEL:OnMousePressed(code)
	local mx, my = self:CursorPos()

	if (code == MOUSE_MIDDLE) then
		self.panning = {x = mx, scroll = self:Scroll()}
		self:MouseCapture(true)

		return
	end

	if (code == MOUSE_RIGHT) then
		local index = TR().RowAt(my - self:HeaderH(), self:RowH(), self:GetScroll(), #self.rows)
		local row = index and self.rows[index]
		local track = row and self:TrackOf(row)
		local _, _, item = self:ItemAt(mx, my)

		if (item and !IsSelected(self:SelectionSet(), item, row)) then
			self:SetSelection({{track = track, item = item, row = row}})
		end

		local menu = ix.cinematic.trackmenu.ForLanes(
			self.editor or self:GetParent(),
			self,
			row,
			track,
			item,
			self:XToTime(mx)
		)
		if (menu) then
			menu:Open(gui.MouseX(), gui.MouseY())
		end

		return
	end

	if (code != MOUSE_LEFT) then return end

	if (my < self:HeaderH()) then
		self.scrubbing = true
		self:MouseCapture(true)
		self:SetPlayhead(self:XToTime(mx))

		return
	end

	local side, lo, hi = self:HandleAt(mx, my)
	if (side) then
		self.scaling = {
			side = side,
			lo = lo,
			hi = hi,
			anchor = (side == "left") and hi or lo,
			ripple = input.IsKeyDown(KEY_LSHIFT),
			pending = true,
			pressX = mx
		}
		self:MouseCapture(true)

		return
	end

	local row, track, item, edge, index = self:ItemAt(mx, my)

	if (item) then
		local set = self:SelectionSet()
		if (!IsSelected(set, item, row)) then
			self:SetSelection({{track = track, item = item, row = row}})
		end

		self.drag = {
			item = item,
			track = track,
			edge = edge,
			grabT = self:XToTime(mx) - (item.t or 0),
			pressX = mx,
			pending = true,
			starts = {}
		}

		for _, entry in ipairs(self:Selection()) do
			self.drag.starts[entry.item] = entry.item.t or 0
		end

		self.drag.anchor = item.t or 0
		self:MouseCapture(true)

		return
	end

	if (index and self.rows[index] and self.OnSelectRow) then
		self:OnSelectRow(self.rows[index], index)
	end

	self.marquee = {
		x0 = mx,
		y0 = my,
		x1 = mx,
		y1 = my,
		row0 = index,
		additive = input.IsKeyDown(KEY_LSHIFT),
		active = false
	}
	self:MouseCapture(true)
end

function PANEL:FinishMarquee()
	local m = self.marquee
	self.marquee = false
	self:MouseCapture(false)
	if (!m) then return end

	if (!m.active) then
		if (!m.additive) then
			self:SetSelection({})
		end

		return
	end

	local r0 = m.row0 or TR().RowAt(m.y0 - self:HeaderH(), self:RowH(), self:GetScroll(), #self.rows)
	local r1 = TR().RowAt(m.y1 - self:HeaderH(), self:RowH(), self:GetScroll(), #self.rows)
	if (!r0 or !r1) then return end

	self:SetSelection(ED().BoxSelect(
		self.rows,
		function(row) return self:TrackOf(row) end,
		r0,
		r1,
		self:XToTime(m.x0),
		self:XToTime(m.x1),
		m.additive and self:Selection() or nil
	))
end

function PANEL:FinishDrag()
	local d = self.drag
	self.drag = false
	self._guide = nil
	self:MouseCapture(false)

	if (d and d.moved and self.OnEdit) then
		self:OnEdit()
	end
end

function PANEL:DeleteSelection()
	local n = ED().Delete(self:Selection())
	if (n > 0) then
		self:SetSelection({})

		if (self.OnEdit) then
			self:OnEdit()
		end
	end

	return n
end

function PANEL:NudgeSelection(bCoarse, dir)
	local step = ED().NudgeStep(self.timeline and self.timeline.fps, bCoarse) * dir

	if (ED().Move(self:Selection(), step) != 0 and self.OnEdit) then
		self:OnEdit()
	end
end

function PANEL:Think()
	if (self.scaling) then
		if (!input.IsMouseDown(MOUSE_LEFT)) then
			local moved = self.scaling.moved
			self.scaling = false
			self._guide = nil
			self:MouseCapture(false)

			if (moved and self.OnEdit) then
				self:OnEdit()
			end

			return
		end

		local mx = self:CursorPos()
		local sc = self.scaling
		if (sc.pending) then
			if (math.abs(mx - sc.pressX) < GC().Scale(4)) then return end
			sc.pending, sc.moved = false, true
		end

		local target = self:SnapAt(self:XToTime(mx))
		local span = (sc.side == "left") and (sc.anchor - sc.lo) or (sc.hi - sc.anchor)
		if (math.abs(span) < 1e-4) then return end

		local want = (sc.side == "left") and (sc.anchor - target) or (target - sc.anchor)
		local factor = math.Clamp(want / span, 0.02, 50)

		if (sc.ripple) then
			local before = select(2, ED().Bounds(self:Selection()))
			ED().Scale(self:Selection(), sc.anchor, factor)
			local after = select(2, ED().Bounds(self:Selection()))
			ED().Ripple(self.timeline, before, (after or 0) - (before or 0), self:Selection())
		else
			ED().Scale(self:Selection(), sc.anchor, factor)
		end

		sc.lo, sc.hi = ED().Bounds(self:Selection())

		return
	end

	if (self.drag) then
		if (!input.IsMouseDown(MOUSE_LEFT)) then
			self:FinishDrag()

			return
		end

		local mx = self:CursorPos()
		local d = self.drag
		if (d.pending) then
			if (math.abs(mx - d.pressX) < GC().Scale(4)) then return end
			d.pending, d.moved = false, true
		end

		if (d.edge) then
			ix.cinematic.edit.ResizeClip(
				d.item,
				d.edge,
				self:SnapAt(self:XToTime(mx), d.item),
				input.IsKeyDown(KEY_LSHIFT)
			)
		else
			local target = self:SnapAt(self:XToTime(mx) - d.grabT, d.item)
			local delta = target - (d.item.t or 0)
			ix.cinematic.edit.Move(self:Selection(), delta)
		end

		return
	end

	if (self.marquee) then
		if (!input.IsMouseDown(MOUSE_LEFT)) then
			self:FinishMarquee()

			return
		end

		local mx, my = self:CursorPos()
		self.marquee.x1, self.marquee.y1 = mx, my
		if (!self.marquee.active
			and math.abs(mx - self.marquee.x0) + math.abs(my - self.marquee.y0) > GC().Scale(5)) then
			self.marquee.active = true
		end

		return
	end

	if (self.panning) then
		if (!input.IsMouseDown(MOUSE_MIDDLE)) then
			self.panning = false
			self:MouseCapture(false)

			return
		end

		local mx = self:CursorPos()
		self.state.scroll = self.panning.scroll - (mx - self.panning.x) / self:Pps()
	elseif (self.scrubbing) then
		if (!input.IsMouseDown(MOUSE_LEFT)) then
			self.scrubbing = false
			self:MouseCapture(false)

			return
		end

		self:SetPlayhead(self:XToTime((self:CursorPos())))
	end
end

function PANEL:TrackOf(row)
	if (!row or !row.trackId or !self.timeline) then return nil end
	if (row.kind == "object" and row.expanded) then return nil end

	return TL().GetTrack(self.timeline, row.trackId)
end

local function LaneAccent(row)
	local c = ix.gratua.colors
	if (row.kind == "object") then return c.redHot end
	if (row.kind == "group") then return c.redMid end
	if (row.channel == "shots") then return c.redHot end
	if (row.channel == "audio") then return c.red end
	if (row.channel == "event") then return c.red end
	if (row.channel == "motion") then return c.red end
	return c.red
end

function PANEL:PaintDiamond(x, cy, r, col, bSel)
	local gc = GC()
	local pts = {
		{x = x, y = cy - r},
		{x = x + r, y = cy},
		{x = x, y = cy + r},
		{x = x - r, y = cy}
	}
	gc.DrawPoly(pts, bSel and gc.colors.tx or gc.colors.bg2)
	gc.StrokeClosed(pts, bSel and gc.colors.tx or col, math.max(1, gc.Scale(1.5)))
end

function PANEL:SegmentProgress(track, a, b, t)
	if (a.pos or b.pos) then
		local av = TL().EvalVectorField(track.keys, a.t or 0, "pos")
		local bv = TL().EvalVectorField(track.keys, b.t or 0, "pos")
		local cur = TL().EvalVectorField(track.keys, t, "pos")
		if (!av or !bv or !cur) then return nil end

		local span = av:Distance(bv)
		if (span < 1e-4) then return nil end

		return av:Distance(cur) / span
	end

	if (a.ang or b.ang) then
		local av = TL().EvalAngleField(track.keys, a.t or 0, "ang")
		local bv = TL().EvalAngleField(track.keys, b.t or 0, "ang")
		local cur = TL().EvalAngleField(track.keys, t, "ang")
		if (!av or !bv or !cur) then return nil end

		local span, walked = 0, 0
		for _, c in ipairs({"p", "y", "r"}) do
			span = span + math.abs(math.AngleDifference(bv[c], av[c]))
			walked = walked + math.abs(math.AngleDifference(cur[c], av[c]))
		end
		if (span < 1e-3) then return nil end

		return walked / span
	end

	local av, bv = tonumber(a.v), tonumber(b.v)
	if (av and bv and math.abs(bv - av) > 1e-6) then
		local cur = TL().EvalScalar(track, t)
		if (!cur) then return nil end

		return (cur - av) / (bv - av)
	end

	return nil
end

function PANEL:PaintEaseCurve(track, row, y, rowH, w, accent)
	local keys = track.keys
	if (!keys or #keys < 2) then return end

	local gc = GC()
	local pad = gc.Scale(6)
	local top, bot = y + pad, y + rowH - pad
	local stepPx = gc.Scale(5)
	local dim = (track.muted or row.muted) and 40 or 90

	surface.SetDrawColor(gc.WithAlpha(accent, dim))

	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		local x0, x1 = self:TimeToX(a.t or 0), self:TimeToX(b.t or 0)
		if (x1 < 0 or x0 > w or x1 - x0 < 3) then continue end

		local steps = math.Clamp(math.floor((x1 - x0) / stepPx), 2, 96)
		local prevX, prevY

		for s = 0, steps do
			local px = x0 + (x1 - x0) * (s / steps)
			local p = self:SegmentProgress(track, a, b, self:XToTime(px))
			if (!p) then
				prevX = nil
				break
			end

			local py = bot - math.Clamp(p, 0, 1) * (bot - top)
			if (prevX) then
				surface.DrawLine(prevX, prevY, px, py)
			end

			prevX, prevY = px, py
		end
	end
end

function PANEL:PaintKeyGlyph(x, cy, r, col, bSel, mode)
	local gc = GC()
	local fill = bSel and gc.colors.tx or gc.colors.bg2
	local line = bSel and gc.colors.tx or col

	if (mode == "step") then
		surface.SetDrawColor(fill)
		surface.DrawRect(x - r, cy - r, r * 2, r * 2)
		surface.SetDrawColor(line)
		surface.DrawOutlinedRect(x - r, cy - r, r * 2, r * 2, math.max(1, gc.Scale(1.5)))

		return
	end

	if (mode == "linear") then
		local pts = {
			{x = x, y = cy - r},
			{x = x + r, y = cy + r},
			{x = x - r, y = cy + r}
		}
		gc.DrawPoly(pts, fill)
		gc.StrokeClosed(pts, line, math.max(1, gc.Scale(1.5)))

		return
	end

	self:PaintDiamond(x, cy, r, col, bSel)

	if (mode == "broken") then
		surface.SetDrawColor(line)
		surface.DrawRect(x - math.max(1, gc.Scale(0.5)), cy - r, math.max(1, gc.Scale(1)), r * 2)
	elseif (mode == "ease") then
		surface.SetDrawColor(line)
		surface.DrawRect(
			x - math.max(1, gc.Scale(1)),
			cy - math.max(1, gc.Scale(1)),
			math.max(2, gc.Scale(2)),
			math.max(2, gc.Scale(2))
		)
	end
end

function PANEL:PaintRow(row, index, w)
	local gc, c = GC(), GC().colors
	local rowH = self:RowH()
	local y = self:HeaderH() + TR().RowY(index, rowH, self:GetScroll())
	if (y + rowH < self:HeaderH() or y > self:GetTall()) then return end

	if (index % 2 == 0) then
		surface.SetDrawColor(c.bg2.r, c.bg2.g, c.bg2.b, 255)
		surface.DrawRect(0, y, w, rowH)
	end

	surface.SetDrawColor(gc.WithAlpha(c.red, 20))
	surface.DrawRect(0, y + rowH - 1, w, 1)

	local cy = y + rowH * 0.5
	local accent = LaneAccent(row)
	local track = self:TrackOf(row)
	local set = self._selSet or {}

	if (track and track.clips) then
		for _, clip in ipairs(track.clips) do
			local x0 = self:TimeToX(clip.t or 0)
			local x1 = self:TimeToX((clip.t or 0) + (clip.dur or 0))
			if (x1 < 0 or x0 > w) then continue end
			local bw = math.max(gc.Scale(5), x1 - x0)
			surface.SetDrawColor(gc.WithAlpha(accent, 60))
			surface.DrawRect(x0, y + gc.Scale(5), bw, rowH - gc.Scale(10))

			surface.SetDrawColor(accent)
			surface.DrawRect(x0, y + gc.Scale(5), math.max(1, gc.Scale(2)), rowH - gc.Scale(10))

			if (IsSelected(set, clip, row)) then
				surface.SetDrawColor(c.tx)
				surface.DrawOutlinedRect(x0, y + gc.Scale(5), bw, rowH - gc.Scale(10), math.max(1, gc.Scale(2)))
			end

			if (row.channel == "shots" and (clip.blendIn or 0) > 0) then
				local bx = self:TimeToX((clip.t or 0) + clip.blendIn)
				draw.NoTexture()
				surface.SetDrawColor(gc.WithAlpha(c.redDim, 200))
				surface.DrawPoly({
					{x = x0, y = y + rowH - gc.Scale(5)},
					{x = bx, y = y + gc.Scale(5)},
					{x = bx, y = y + rowH - gc.Scale(5)}
				})
			end
		end

		return
	end

	if (track and track.keys) then
		self:PaintEaseCurve(track, row, y, rowH, w, accent)

		local r = gc.Scale(4)
		for _, key in ipairs(ED().ItemsOf(track, row.field)) do
			local x = self:TimeToX(key.t or 0)
			if (x < -r or x > w + r) then continue end
			self:PaintKeyGlyph(x, cy, r, accent, IsSelected(set, key, row), key.tm or "auto")
		end

		return
	end

	if (row.trackIds and #row.trackIds > 0 and !row.expanded) then
		local r = gc.Scale(2.5)
		surface.SetDrawColor(gc.WithAlpha(accent, 200))
		for _, id in ipairs(row.trackIds) do
			local t = TL().GetTrack(self.timeline, id)
			for _, key in ipairs((t and t.keys) or {}) do
				local x = self:TimeToX(key.t or 0)
				if (x >= -r and x <= w + r) then
					draw.NoTexture()
					surface.DrawPoly({
						{x = x, y = cy - r},
						{x = x + r, y = cy},
						{x = x, y = cy + r},
						{x = x - r, y = cy}
					})
				end
			end

			for _, clip in ipairs((t and t.clips) or {}) do
				local x = self:TimeToX(clip.t or 0)
				if (x >= 0 and x <= w) then
					surface.DrawRect(x, cy - r, math.max(1, gc.Scale(2)), r * 2)
				end
			end
		end
	end
end

function PANEL:PaintRuler(w)
	local gc, c = GC(), GC().colors
	local h = self:HeaderH()
	local rulerY = h - self:RulerH()

	surface.SetDrawColor(c.bg1)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(c.red)
	surface.DrawRect(0, h - math.max(1, gc.Scale(2)), w, math.max(1, gc.Scale(2)))

	local step = ix.cinematic.NiceTimeStep(self:Pps())
	local fps = (self.timeline and self.timeline.fps and self.timeline.fps > 0) and self.timeline.fps or 30
	local t = math.floor(self:Scroll() / step) * step
	local font = gc.GetFont("cond", 11)

	while (true) do
		local x = self:TimeToX(t)
		if (x > w) then break end
		if (x >= 0 and t >= 0) then
			surface.SetDrawColor(gc.WithAlpha(c.red, 150))
			surface.DrawRect(x, rulerY + self:RulerH() - gc.Scale(8), 1, gc.Scale(8))
			gc.DrawText(
				string.format("%.2f", t),
				font,
				x + gc.Scale(3),
				rulerY + gc.Scale(2),
				c.txDim,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
			gc.DrawText(
				tostring(math.Round(t * fps)).."f",
				font,
				x + gc.Scale(3),
				rulerY + gc.Scale(11),
				c.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
		end

		t = t + step
	end
end

function PANEL:Paint(w, h)
	local gc = GC()
	if (!gc or !gc.colors) then return end
	local c = gc.colors

	if (self.needFit and self.timeline) then
		self:Fit()
	end

	self:ClampScroll()

	surface.SetDrawColor(c.bg.r, c.bg.g, c.bg.b, 255)
	surface.DrawRect(0, 0, w, h)

	if (!self.timeline) then
		gc.DrawText(
			"NO TIMELINE",
			gc.GetFont("label", 15),
			w * 0.5,
			h * 0.5,
			c.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		return
	end

	self._selSet = self:SelectionSet()

	local sx, sy = self:LocalToScreen(0, self:HeaderH())
	render.SetScissorRect(sx, sy, sx + w, sy + h, true)

	for index, row in ipairs(self.rows) do
		self:PaintRow(row, index, w)
	end

	if (self._guide) then
		local gx = self:TimeToX(self._guide)
		if (gx >= 0 and gx <= w) then
			surface.SetDrawColor(gc.WithAlpha(c.tx, 200))
			surface.DrawRect(gx, self:HeaderH(), 1, h - self:HeaderH())
		end
	end

	local hlo, hhi = self:SelectionSpan()
	if (hlo) then
		local hy = self:HeaderH()
		local hh = h - hy
		for _, x in ipairs({self:TimeToX(hlo), self:TimeToX(hhi)}) do
			if (x >= -4 and x <= w + 4) then
				surface.SetDrawColor(gc.WithAlpha(c.tx, 200))
				surface.DrawRect(x - 1, hy, gc.Scale(2), hh)

				local gw, gh = gc.Scale(5), gc.Scale(14)
				surface.SetDrawColor(c.tx)
				surface.DrawRect(x - gw * 0.5, hy + hh * 0.5 - gh * 0.5, gw, gh)
			end
		end
	end

	if (self.marquee and self.marquee.active) then
		local m = self.marquee
		local rx, ry = math.min(m.x0, m.x1), math.min(m.y0, m.y1)
		local rw, rh = math.abs(m.x1 - m.x0), math.abs(m.y1 - m.y0)
		surface.SetDrawColor(gc.WithAlpha(c.red, 28))
		surface.DrawRect(rx, ry, rw, rh)
		surface.SetDrawColor(gc.WithAlpha(c.red, 200))
		surface.DrawOutlinedRect(rx, ry, rw, rh, 1)
	end

	render.SetScissorRect(0, 0, 0, 0, false)

	if (self.range) then
		local x0 = math.max(0, self:TimeToX(self.range.from))
		local x1 = math.min(w, self:TimeToX(self.range.to))
		local top = self:HeaderH()

		surface.SetDrawColor(0, 0, 0, 150)
		if (x0 > 0) then
			surface.DrawRect(0, top, x0, h - top)
		end

		if (x1 < w) then
			surface.DrawRect(x1, top, w - x1, h - top)
		end

		surface.SetDrawColor(c.redHot)
		surface.DrawRect(x0, top, math.max(1, gc.Scale(2)), h - top)
		surface.DrawRect(x1 - math.max(1, gc.Scale(2)), top, math.max(1, gc.Scale(2)), h - top)
		surface.DrawRect(x0, top, x1 - x0, math.max(1, gc.Scale(2)))
	end

	self:PaintRuler(w)

	local px = self:TimeToX(self.playhead)
	if (px >= 0 and px <= w) then
		surface.SetDrawColor(c.red)
		surface.DrawRect(px, 0, math.max(1, gc.Scale(2)), h)
		gc.DrawPoly(
			{
				{x = px - gc.Scale(5), y = 0},
				{x = px + gc.Scale(6), y = 0},
				{x = px, y = gc.Scale(8)}
			},
			c.red
		)
	end
end

vgui.Register("ixCineLanes", PANEL, "EditablePanel")
