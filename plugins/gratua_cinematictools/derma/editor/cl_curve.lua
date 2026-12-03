local PANEL = {}

local function GC() return ix.gratua end
local function TR() return ix.cinematic.tree end
local function TL() return ix.cinematic.timeline end

function PANEL:Init()
	self.timeline = false
	self.state = TR().NewState()
	self.channels = {}
	self.selected = false
	self.playhead = 0
	self:SetMouseInputEnabled(true)
end

function PANEL:SetTimeline(tl)
	self.timeline = tl
	self.channels = {}
end

function PANEL:SetState(state) self.state = state or TR().NewState() end
function PANEL:SetPlayhead(t) self.playhead = t or 0 end

function PANEL:Pps() return self.state.pps or 60 end
function PANEL:Scroll() return self.state.scroll or 0 end
function PANEL:TimeToX(t) return (t - self:Scroll()) * self:Pps() end
function PANEL:XToTime(x) return self:Scroll() + x / self:Pps() end
function PANEL:GutterW() return GC().Scale(44) end

function PANEL:Field(row, track)
	if (row.channel == "bone") then return (track.axis == "pos") and "pos" or "ang" end
	if (row.channel == "motion") then return (row.name == "move") and "pos" or "ang" end
	if (row.channel == "xform") then return row.field or self.xformField or "pos" end
	return "v"
end

function PANEL:HasXform()
	for _, ch in ipairs(self.channels or {}) do
		if (ch.row.channel == "xform") then return true end
	end

	return false
end

function PANEL:Comps(field)
	if (field == "pos") then return {"x", "y", "z"} end
	if (field == "ang") then return {"p", "y", "r"} end
	return {false}
end

function PANEL:KeyValue(key, field, comp)
	if (field == "v") then return tonumber(key.v) or 0 end
	if (field == "fov") then return tonumber(key.fov) or 0 end
	local holder = key[field]

	return (holder and tonumber(holder[comp])) or 0
end

function PANEL:SetChannels(rows)
	self.channels = {}
	for _, row in ipairs(rows or {}) do
		if (row.kind == "channel" and row.trackId) then
			local track = TL().GetTrack(self.timeline, row.trackId)
			if (track and track.keys and #track.keys > 0) then
				self.channels[#self.channels + 1] = {row = row, track = track}
			end
		end
	end

	self:Rescale()
end

function PANEL:Rescale()
	local lo, hi
	for _, ch in ipairs(self.channels) do
		local field = self:Field(ch.row, ch.track)
		for _, comp in ipairs(self:Comps(field)) do
			for _, key in ipairs(ch.track.keys) do
				local v = self:KeyValue(key, field, comp)
				lo = lo and math.min(lo, v) or v
				hi = hi and math.max(hi, v) or v
			end
		end
	end

	if (!lo) then
		lo, hi = 0, 1
	end

	if (hi - lo < 1e-3) then
		lo, hi = lo - 1, hi + 1
	end

	local pad = (hi - lo) * 0.12
	self.lo, self.hi = lo - pad, hi + pad
end

function PANEL:ValueToY(v)
	local lo, hi = self.lo or 0, self.hi or 1

	return (1 - (v - lo) / (hi - lo)) * self:GetTall()
end

function PANEL:YToValue(y)
	local lo, hi = self.lo or 0, self.hi or 1

	return lo + (1 - y / math.max(1, self:GetTall())) * (hi - lo)
end

function PANEL:HitKey(mx, my)
	local r = GC().Scale(7)
	for _, ch in ipairs(self.channels) do
		local field = self:Field(ch.row, ch.track)
		for _, comp in ipairs(self:Comps(field)) do
			for index, key in ipairs(ch.track.keys) do
				local x = self:TimeToX(key.t or 0)
				local y = self:ValueToY(self:KeyValue(key, field, comp))
				if ((x - mx) ^ 2 + (y - my) ^ 2 <= r * r) then
					return {
						ch = ch,
						key = key,
						index = index,
						field = field,
						comp = comp
					}
				end
			end
		end
	end
end

function PANEL:OnMouseWheeled(delta)
	local mx = self:CursorPos()
	local ct = self:XToTime(mx)

	self.state.pps = math.Clamp(
		self:Pps() * (delta > 0 and 1.15 or 1 / 1.15),
		GC().Scale(6),
		GC().Scale(600)
	)
	self.state.scroll = math.max(0, ct - mx / self:Pps())

	return true
end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end

	local mx, my = self:CursorPos()

	for _, chip in ipairs(self._chips or {}) do
		if (mx >= chip.x and mx <= chip.x + chip.w and my >= chip.y and my <= chip.y + chip.h) then
			self.xformField = chip.field
			self.selected = false
			self:Rescale()

			return
		end
	end

	local hit = self:HitKey(mx, my)
	self.selected = hit or false

	if (hit) then
		self.drag = {
			hit = hit,
			pending = true,
			pressX = mx,
			pressY = my
		}
		self:MouseCapture(true)
	end
end

function PANEL:Think()
	if (!self.drag) then return end

	if (!input.IsMouseDown(MOUSE_LEFT)) then
		local moved = self.drag.moved
		self.drag = false
		self:MouseCapture(false)

		if (moved) then
			self:Rescale()

			if (self.OnEdit) then
				self:OnEdit()
			end
		end

		return
	end

	local mx, my = self:CursorPos()
	local d = self.drag
	if (d.pending) then
		if (math.abs(mx - d.pressX) + math.abs(my - d.pressY) < GC().Scale(4)) then return end
		d.pending, d.moved = false, true
	end

	local hit = d.hit
	local value = math.Round(self:YToValue(my), 3)

	if (hit.field == "v") then
		hit.key.v = value
	elseif (hit.field == "fov") then
		hit.key.fov = value
	else
		local cur = hit.key[hit.field]

		if (isvector(cur)) then
			hit.key[hit.field] = {x = cur.x, y = cur.y, z = cur.z}
		elseif (isangle(cur)) then
			hit.key[hit.field] = {p = cur.p, y = cur.y, r = cur.r}
		elseif (!istable(cur)) then
			hit.key[hit.field] = {}
		end

		hit.key[hit.field][hit.comp] = value
	end

	if (!input.IsKeyDown(KEY_LSHIFT)) then
		local snap = self.state.snap or ix.cinematic.edit.NewSnapState()
		hit.key.t = math.max(0, (ix.cinematic.edit.SnapTime(
			self:XToTime(mx),
			nil,
			ix.cinematic.edit.Tolerance(self:Pps()),
			{frame = snap.frame, edge = false},
			(self.timeline and self.timeline.fps) or 30
		)))
		table.sort(hit.ch.track.keys, function(a, b) return (a.t or 0) < (b.t or 0) end)
	end
end

local COMP_SHIFT = {0, -38, 38}

function PANEL:ChannelColour(index, compIndex)
	local c = GC().colors
	local base = (index % 2 == 0) and c.red or c.redHot
	local shift = COMP_SHIFT[compIndex] or 0

	return Color(
		math.Clamp(base.r + shift, 0, 255),
		math.Clamp(base.g + shift * 0.5, 0, 255),
		math.Clamp(base.b + shift * 0.5, 0, 255),
		255
	)
end

function PANEL:PaintCurve(ch, index, w)
	local gc, c = GC(), GC().colors
	local field = self:Field(ch.row, ch.track)

	for ci, comp in ipairs(self:Comps(field)) do
		local col = self:ChannelColour(index, ci)
		local prev
		local stepPx = gc.Scale(4)

		for step = 0, math.ceil(w / stepPx) do
			local x = step * stepPx
			local value
			if (field == "fov") then
				value = select(3, TL().EvalXform(ch.track, self:XToTime(x)))
			else
				value = TL().EvalChannel(ch.track, self:XToTime(x), field)
			end

			local n = 0
			if (field == "v") then
				n = tonumber(value) or 0
			elseif (field == "fov") then
				n = tonumber(value) or 75
			elseif (value) then
				n = tonumber(value[comp]) or 0
			end

			local y = self:ValueToY(n)
			if (prev) then
				surface.SetDrawColor(col)
				surface.DrawLine(prev.x, prev.y, x, y)
			end

			prev = {x = x, y = y}
		end

		local r = gc.Scale(4)
		for _, key in ipairs(ch.track.keys) do
			local x = self:TimeToX(key.t or 0)
			if (x >= -r and x <= w + r) then
				local y = self:ValueToY(self:KeyValue(key, field, comp))
				local sel = self.selected and self.selected.key == key and self.selected.comp == comp
				local pts = {
					{x = x, y = y - r},
					{x = x + r, y = y},
					{x = x, y = y + r},
					{x = x - r, y = y}
				}
				gc.DrawPoly(pts, sel and c.tx or c.ink)
				gc.StrokeClosed(pts, sel and c.tx or col, math.max(1, gc.Scale(1.5)))
			end
		end
	end
end

function PANEL:Paint(w, h)
	local gc = GC()
	if (!gc or !gc.colors) then return end
	local c = gc.colors

	surface.SetDrawColor(c.ink.r, c.ink.g, c.ink.b, 255)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(c.red)
	surface.DrawRect(0, 0, w, math.max(1, gc.Scale(1)))

	if (#self.channels == 0) then
		gc.DrawText(
			"SELECT A KEYED CHANNEL",
			gc.GetFont("cond", 13),
			w * 0.5,
			h * 0.5,
			c.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		return
	end

	for i = 0, 4 do
		local lo, hi = self.lo or 0, self.hi or 1
		local v = lo + (hi - lo) * (i / 4)
		local y = self:ValueToY(v)
		surface.SetDrawColor(gc.WithAlpha(c.redLine, 55))
		surface.DrawRect(self:GutterW(), math.floor(y), w - self:GutterW(), 1)
		gc.DrawText(
			string.format("%.1f", v),
			gc.GetFont("cond", 10),
			self:GutterW() - gc.Scale(5),
			y,
			c.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end

	local sx, sy = self:LocalToScreen(0, 0)
	render.SetScissorRect(sx, sy, sx + w, sy + h, true)

	for index, ch in ipairs(self.channels) do
		self:PaintCurve(ch, index, w)
	end

	render.SetScissorRect(0, 0, 0, 0, false)

	local px = self:TimeToX(self.playhead or 0)
	if (px >= 0 and px <= w) then
		surface.SetDrawColor(c.red)
		surface.DrawRect(px, 0, math.max(1, gc.Scale(2)), h)
	end

	self._chips = nil
	if (self:HasXform()) then
		self._chips = {}
		local cx = self:GutterW() + gc.Scale(8)
		local active = self.xformField or "pos"

		for _, field in ipairs({"pos", "ang", "fov"}) do
			local label = string.upper(field)
			surface.SetFont(gc.GetFont("cond", 11))
			local tw = (surface.GetTextSize(label)) + gc.Scale(14)
			local rect = {
				x = cx,
				y = gc.Scale(6),
				w = tw,
				h = gc.Scale(17),
				field = field
			}

			surface.SetDrawColor(field == active and c.red or gc.WithAlpha(c.red, 40))
			surface.DrawRect(rect.x, rect.y, rect.w, rect.h)
			gc.DrawText(
				label,
				gc.GetFont("cond", 11),
				rect.x + rect.w * 0.5,
				rect.y + rect.h * 0.5,
				field == active and c.ink or c.tx,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)

			self._chips[#self._chips + 1] = rect
			cx = cx + tw + gc.Scale(4)
		end
	end
end

vgui.Register("ixCineCurve", PANEL, "EditablePanel")
