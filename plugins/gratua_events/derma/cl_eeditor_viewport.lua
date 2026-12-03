local gc = ix.gratua
local function UI() return ix.event.editorUI end

local PANEL = {}

function PANEL:Init()
	self:SetMouseInputEnabled(true)
	self:SetKeyboardInputEnabled(false)
end

function PANEL:SetEditor(ed) self.editor = ed end

function PANEL:Tool() return IsValid(self.editor) and self.editor.tool or "select" end

function PANEL:Def() return IsValid(self.editor) and self.editor.eventDef end

function PANEL:Activate()
	if (ix.cinematic and ix.cinematic.flycam) then
		self.fc = ix.cinematic.flycam
		self.fc:Activate()
	end

	self:SyncPreviews()
end

function PANEL:Deactivate()
	if (self.fc) then
		self.fc:Deactivate()
		self.fc = nil
	end

	self:ClearPreviews()
end

function PANEL:CamPos() return self.fc and self.fc.pos or EyePos() end

function PANEL:CamAng()
	return self.fc and self.fc.ang or (IsValid(LocalPlayer()) and LocalPlayer():EyeAngles()) or Angle()
end

function PANEL:Looking() return self.fc and self.fc:IsLooking() end

function PANEL:AimTrace()
	local mx, my = gui.MousePos()
	local dir = gui.ScreenToVector(mx, my)
	local origin = self:CamPos()

	return util.TraceLine({
		start = origin,
		endpos = origin + dir * 16384,
		filter = LocalPlayer()
	})
end

local function EntAng(def)
	local a = def.ang or {}

	return Angle(a.p or a[1] or 0, a.y or a[2] or 0, a.r or a[3] or 0)
end

local function EntPos(def)
	local p = def.pos or {}

	return Vector(p.x or p[1] or 0, p.y or p[2] or 0, p.z or p[3] or 0)
end

local function EntScale(def)
	return tonumber(def.scale) or (def.params and tonumber(def.params.scale)) or 1
end

local function ClosestAxisS(origin, dir, r0, rd)
	local w0 = origin - r0
	local b = dir:Dot(rd)
	local denom = 1 - b * b
	if (math.abs(denom) < 1e-6) then return 0 end
	return (b * rd:Dot(w0) - dir:Dot(w0)) / denom
end

function PANEL:PreviewModel(def)
	if (def.kind == "prop") then return def.params and def.params.model end
	if (def.kind == "npc") then return (def.params and def.params.model) or "models/humans/group01/male_07.mdl" end
	if (def.kind == "nextbot") then
		local map = IsValid(self.editor) and self.editor.nbModels
		local entry = map and map[def.class]
		if (entry) then
			local u = def.params and def.params.unitClass
			return (u and entry.units and entry.units[u]) or entry.model
		end
		return "models/humans/group02/male_04.mdl"
	end
end

function PANEL:ClearPreviews()
	for _, m in pairs(self.previews or {}) do
		if (IsValid(m)) then
			m:Remove()
		end
	end

	self.previews = {}
end

function PANEL:SyncPreviews()
	local d = self:Def()
	self.previews = self.previews or {}

	local want = {}

	for _, def in ipairs((d and d.placedEntities) or {}) do
		local model = !def.hidden and self:PreviewModel(def)
		if (model) then
			want[def.id] = model
		end
	end

	for id, m in pairs(self.previews) do
		if (!IsValid(m) or want[id] != m.ixModel) then
			if (IsValid(m)) then
				m:Remove()
			end

			self.previews[id] = nil
		end
	end

	for id, model in pairs(want) do
		if (!IsValid(self.previews[id])) then
			local m = ClientsideModel(model)
			if (IsValid(m)) then
				m:SetNoDraw(false)
				m.ixModel = model
				self.previews[id] = m
			end
		end
	end

	self:UpdatePreviews()
end

function PANEL:UpdatePreviews()
	local d = self:Def()
	if (!d) then return end

	local byId = {}

	for _, def in ipairs(d.placedEntities or {}) do
		byId[def.id] = def
	end

	local sel = IsValid(self.editor) and self.editor.selEntity

	for id, m in pairs(self.previews or {}) do
		local def = byId[id]
		if (def and IsValid(m)) then
			m:SetPos(EntPos(def))
			m:SetAngles(EntAng(def))
			m:SetModelScale(EntScale(def))
			m:SetColor(id == sel and color_white or Color(190, 195, 205))
		end
	end
end

function PANEL:Think()
	if (!self:Def()) then return end

	if (self.gizmo) then
		self:UpdateGizmoDrag()
	end

	self:UpdatePreviews()

	if ((self.nextSync or 0) < CurTime()) then
		self.nextSync = CurTime() + 0.25
		self:SyncPreviews()
	end
end

local AXIS_LABEL = {x = "X", y = "Y", z = "Z"}

local GIZ_AXES = {
	{comp = "x", dir = Vector(1, 0, 0), col = gc.colors.red},
	{comp = "y", dir = Vector(0, 1, 0), col = gc.colors.green},
	{comp = "z", dir = Vector(0, 0, 1), col = gc.colors.cyan}
}

local function GizRings(ang)
	local c = gc.colors

	return {
		{
			comp = "y",
			n = Vector(0, 0, 1),
			u = Vector(1, 0, 0),
			v = Vector(0, 1, 0),
			col = c.amber
		},
		{
			comp = "p",
			n = ang:Right(),
			u = ang:Forward(),
			v = ang:Up(),
			col = c.cyan
		},
		{
			comp = "r",
			n = ang:Forward(),
			u = ang:Right(),
			v = ang:Up(),
			col = c.green
		}
	}
end

function PANEL:GizmoLen(pos)
	return math.max(gc.Scale(16), self:CamPos():Distance(pos) * 0.13)
end

function PANEL:RingCenter(pos, len) return pos + Vector(0, 0, math.min(len, gc.Scale(40))) end

function PANEL:HitGizmo(mx, my)
	if (!IsValid(self.editor) or !self.editor.selEntity) then return end
	local def = self.editor:FindEntity(self.editor.selEntity)
	if (!def or def.hidden) then return end

	local pos = EntPos(def)
	local ang = EntAng(def)
	local len = self:GizmoLen(pos)
	local tol = gc.Scale(14)

	local center = self:RingCenter(pos, len)
	do
		local ringR = len * 1.15
		local bestRing, bestRD

		for _, ring in ipairs(GizRings(ang)) do
			for i = 0, 47 do
				local th = i / 48 * math.pi * 2
				local s = (center + (ring.u * math.cos(th) + ring.v * math.sin(th)) * ringR):ToScreen()
				if (s.visible) then
					local d = (s.x - mx) ^ 2 + (s.y - my) ^ 2
					if (d <= tol * tol and (!bestRD or d < bestRD)) then
						bestRing, bestRD = ring, d
					end
				end
			end
		end

		if (bestRing) then
			return {
				mode = "ring",
				def = def,
				ring = bestRing,
				center = center
			}
		end
	end

	local bestAxis, bestAD

	for _, ax in ipairs(GIZ_AXES) do
		for t = 3, 10 do
			local s = (pos + ax.dir * len * (t / 10)):ToScreen()
			if (s.visible) then
				local d = (s.x - mx) ^ 2 + (s.y - my) ^ 2
				if (d <= tol * tol and (!bestAD or d < bestAD)) then
					bestAxis, bestAD = ax, d
				end
			end
		end
	end

	if (bestAxis) then
		return {
			mode = "axis",
			def = def,
			axis = bestAxis,
			origin = pos
		}
	end

	local sc = pos:ToScreen()
	if (sc.visible and (sc.x - mx) ^ 2 + (sc.y - my) ^ 2 <= gc.Scale(13) ^ 2) then
		return {mode = "free", def = def}
	end
end

function PANEL:StartGizmoDrag(hit)
	local camPos = self:CamPos()
	local rd = gui.ScreenToVector(gui.MousePos())
	local g = {
		mode = hit.mode,
		def = hit.def,
		pending = true,
		px = gui.MouseX(),
		py = gui.MouseY()
	}

	if (hit.mode == "axis") then
		g.origin, g.dir, g.comp = hit.origin, hit.axis.dir, hit.axis.comp
		g.basePos = EntPos(hit.def)
		g.s0 = ClosestAxisS(hit.origin, hit.axis.dir, camPos, rd)
	elseif (hit.mode == "ring") then
		g.center, g.ring = hit.center, hit.ring
		g.a0 = EntAng(hit.def)

		local pl = util.IntersectRayWithPlane(camPos, rd, hit.center, hit.ring.n)
		g.theta0 = pl and math.atan2((pl - hit.center):Dot(hit.ring.v), (pl - hit.center):Dot(hit.ring.u)) or 0
	end

	self.gizmo = g
	self:MouseCapture(true)
end

function PANEL:UpdateGizmoDrag()
	local g = self.gizmo
	if (!g) then return end

	if (!input.IsMouseDown(MOUSE_LEFT)) then
		self.gizmo = nil
		self:MouseCapture(false)

		return
	end

	if (g.pending) then
		if (math.abs(gui.MouseX() - g.px) + math.abs(gui.MouseY() - g.py) < gc.Scale(4)) then return end
		g.pending = false
	end

	local camPos = self:CamPos()
	local rd = gui.ScreenToVector(gui.MousePos())

	if (g.mode == "axis") then
		local s = ClosestAxisS(g.origin, g.dir, camPos, rd)
		local np = g.basePos + g.dir * (s - g.s0)
		g.def.pos = {x = np.x, y = np.y, z = np.z}
	elseif (g.mode == "ring") then
		local hit = util.IntersectRayWithPlane(camPos, rd, g.center, g.ring.n)
		if (hit) then
			local dd = hit - g.center
			local theta = math.atan2(dd:Dot(g.ring.v), dd:Dot(g.ring.u))
			local ang = Angle(g.a0.p, g.a0.y, g.a0.r)
			ang:RotateAroundAxis(g.ring.n, math.deg(theta - g.theta0))
			g.def.ang = {p = math.Round(ang.p, 1), y = math.Round(ang.y, 1), r = math.Round(ang.r, 1)}
		end
	else
		local tr = self:AimTrace()
		if (tr.Hit) then
			g.def.pos = {x = tr.HitPos.x, y = tr.HitPos.y, z = tr.HitPos.z}
		end
	end

	if (IsValid(self.editor)) then
		self.editor:MarkDirty()
	end
end

function PANEL:PickEntity()
	local d = self:Def()
	if (!d or !istable(d.placedEntities)) then return end

	local mx, my = gui.MousePos()
	local rad = gc.Scale(90) ^ 2
	local best, bestDist

	for _, def in ipairs(d.placedEntities) do
		if (!def.hidden) then
			local s = EntPos(def):ToScreen()
			if (s.visible) then
				local dist = (s.x - mx) ^ 2 + (s.y - my) ^ 2
				if ((!bestDist or dist < bestDist) and dist < rad) then
					best, bestDist = def, dist
				end
			end
		end
	end

	return best
end

function PANEL:OnMousePressed(code)
	if (self:Looking()) then return end
	local tool = self:Tool()

	if (IsValid(self.editor) and self.editor.posPick) then
		if (code == MOUSE_LEFT) then
			local tr = self:AimTrace()
			if (tr.Hit) then
				self.editor:DoPosPick(tr.HitPos)

				return
			end
		end

		self.editor:DoPosPick(nil)

		return
	end

	if (code == MOUSE_RIGHT) then
		if (tool == "area" and IsValid(self.editor)) then
			self.editor:AreaClose()
		end

		return
	end

	if (code != MOUSE_LEFT) then return end

	if (tool != "place" and tool != "area") then
		local hit = self:HitGizmo(gui.MousePos())
		if (hit) then
			self:StartGizmoDrag(hit)

			return
		end
	end

	if (tool == "place") then
		local tr = self:AimTrace()
		if (tr.Hit and IsValid(self.editor)) then
			self.editor:PlaceAt(tr.HitPos)
		end
	elseif (tool == "area") then
		local tr = self:AimTrace()
		if (tr.Hit and IsValid(self.editor)) then
			self.editor:AreaPoint(tr.HitPos)
		end
	else
		local ent = self:PickEntity()
		if (IsValid(self.editor)) then
			self.editor:SelectEntity(ent and ent.id or nil)
		end
	end
end

function PANEL:OnMouseReleased()
	if (self.gizmo) then
		self.gizmo = nil
		self:MouseCapture(false)
	end
end

function PANEL:Proj(v)
	local s = v:ToScreen()

	return s.x - self.ox, s.y - self.oy, s.visible
end

function PANEL:Paint(w, h)
	self.ox, self.oy = self:LocalToScreen(0, 0)
	local d = self:Def()
	self:PaintArea(d)
	self:PaintLeaders(d, w, h)
	self:PaintEntities(d)
	self:PaintGizmo(d)
	self:PaintFrame(w, h)
end

function PANEL:PaintEntities(d)
	if (!d or !istable(d.placedEntities)) then return end

	local sel = IsValid(self.editor) and self.editor.selEntity
	local fwd = self:CamAng():Forward()
	local camPos = self:CamPos()
	local node = IsValid(self.editor) and self.editor:SelectedNode()
	local refs = node and istable(node.refs) and node.refs

	for _, def in ipairs(d.placedEntities) do
		local wpos = EntPos(def)
		if (!def.hidden and fwd:Dot(wpos - camPos) > 0) then
			local lx, ly, vis = self:Proj(wpos)
			if (vis) then
				local on = def.id == sel
				local dim = refs and !on and !table.HasValue(refs, def.id)
				self:Billboard(def, lx, ly, on, dim)
			end
		end
	end
end

function PANEL:Billboard(def, x, y, on, dim)
	local col = UI().EntKindColor(def.kind)
	local a = dim and 105 or 255
	local name = tostring(def.name or def.class or def.id or "?")
	local sub = tostring(def.class or def.kind or "")

	local f = gc.GetFont("cond", 15)
	local fs = gc.GetFont("cond", 11)
	surface.SetFont(f)
	local tw = surface.GetTextSize(name)
	local bw = gc.Scale(30) + math.min(tw, gc.Scale(180)) + gc.Scale(14)
	local bh = gc.Scale(34)
	local bx, by = x - bw * 0.5, y - bh - gc.Scale(10)

	surface.SetDrawColor(col.r, col.g, col.b, a * 0.55)
	surface.DrawLine(x, by + bh, x, y)

	local notch = gc.Notch(gc.Scale(9), "trbl")
	gc.DrawNotchedRect(bx, by, bw, bh, Color(12, 9, 8, dim and 150 or 236), notch)
	gc.DrawNotchedBorder(bx, by, bw, bh, gc.WithAlpha(col, a), gc.Scale(on and 3 or 1.5), notch)

	local badge = def.num and tostring(def.num) or "•"
	gc.DrawText(
		badge,
		gc.GetFont("disp", 15),
		bx + gc.Scale(16),
		by + bh * 0.5,
		gc.WithAlpha(col, a),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		UI().Ellipsize(name, f, gc.Scale(180)),
		f,
		bx + gc.Scale(30),
		by + bh * 0.32,
		gc.WithAlpha(gc.colors.tx, a),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		UI().Ellipsize(sub, fs, gc.Scale(180)),
		fs,
		bx + gc.Scale(30),
		by + bh * 0.72,
		gc.WithAlpha(gc.colors.txFaint, a),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:DrawPrism(a, opts)
	local verts = a.regionVerts or a.verts
	if (!istable(verts) or #verts < 1) then return end
	opts = opts or {}

	local zMin, zMax = a.zMin or 0, a.zMax or 160
	local n = #verts
	local hot = UI().hot
	local sel, drawing, dim = opts.selected, opts.drawing, opts.dim
	local floorA = sel and 220 or (dim and 60 or 150)
	local riserA = sel and 90 or (dim and 24 or 60)
	local topA = sel and 150 or (dim and 40 or 90)

	local function Proj(v, z)
		local x, y, vis = self:Proj(Vector(v.x, v.y, z))

		return {x = x, y = y, visible = vis}
	end

	for i = 1, n do
		local va, vb = verts[i], verts[(i % n) + 1]
		local a0, a1 = Proj(va, zMin), Proj(va, zMax)
		if (a0.visible and a1.visible) then
			surface.SetDrawColor(hot.r, hot.g, hot.b, riserA)
			surface.DrawLine(a0.x, a0.y, a1.x, a1.y)
		end

		if (n >= 2 and (i < n or !drawing)) then
			local b0, b1 = Proj(vb, zMin), Proj(vb, zMax)
			if (a0.visible and b0.visible) then
				surface.SetDrawColor(hot.r, hot.g, hot.b, floorA)
				surface.DrawLine(a0.x, a0.y, b0.x, b0.y)
			end

			if (a1.visible and b1.visible) then
				local cc = gc.colors.cyan
				surface.SetDrawColor(cc.r, cc.g, cc.b, topA)
				surface.DrawLine(a1.x, a1.y, b1.x, b1.y)
			end
		end

		if (a0.visible) then
			if (sel or drawing) then
				gc.DrawText(
					"P"..i,
					gc.GetFont("cond", 12),
					a0.x,
					a0.y - gc.Scale(14),
					hot,
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_CENTER
				)

				surface.SetDrawColor(hot.r, hot.g, hot.b, 255)
				surface.DrawRect(a0.x - gc.Scale(3), a0.y - gc.Scale(3), gc.Scale(6), gc.Scale(6))
			end

			if (i == 1 and opts.label) then
				gc.DrawText(
					opts.label,
					gc.GetFont("label", 13),
					a0.x,
					a0.y - gc.Scale(28),
					gc.WithAlpha(hot, sel and 255 or 150),
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_CENTER
				)
			end
		end
	end
end

function PANEL:PaintArea(d)
	if (d) then
		local sel = IsValid(self.editor) and self.editor.selType == "area" and self.editor.selZone
		local zones = istable(d.areas) and d.areas or {}
		for i, z in ipairs(zones) do
			self:DrawPrism(z, {selected = z.id == sel, dim = sel and z.id != sel, label = L("eventZS", i)})
		end
	end

	local draft = IsValid(self.editor) and self.editor.areaDraft
	if (draft) then
		self:DrawPrism(draft, {selected = true, drawing = self:Tool() == "area"})
	end
end

function PANEL:PaintLeaders(d, w, h)
	if (!d or !istable(d.placedEntities)) then return end
	local node = IsValid(self.editor) and self.editor:SelectedNode()
	if (!node or !istable(node.refs)) then return end

	local byId = {}

	for _, def in ipairs(d.placedEntities) do
		byId[def.id] = def
	end

	local col = UI().CatColor(UI().CategoryOf(node.kind or node.type))
	local cx, cy = w * 0.5, h * 0.5

	for _, rid in ipairs(node.refs) do
		local def = byId[rid]
		if (def) then
			local lx, ly, vis = self:Proj(EntPos(def))
			if (vis) then
				surface.SetDrawColor(col.r, col.g, col.b, 190)
				surface.DrawLine(cx, cy, lx, ly)
			end
		end
	end
end

function PANEL:PaintGizmo(d)
	if (!d or !IsValid(self.editor) or !self.editor.selEntity) then return end
	local def
	for _, e in ipairs(d.placedEntities or {}) do
		if (e.id == self.editor.selEntity) then
			def = e
			break
		end
	end

	if (!def or def.hidden) then return end

	local pos = EntPos(def)
	local ang = EntAng(def)
	local len = self:GizmoLen(pos)
	local active = self:Tool() != "area"

	local bx, by, bvis = self:Proj(pos)
	if (!bvis) then return end

	local g = self.gizmo
	local dragMode = g and g.mode
	local hov = !g and self:HitGizmo(gui.MousePos())
	local litAxis = (dragMode == "axis" and g.comp) or (hov and hov.mode == "axis" and hov.axis.comp)
	local litRing = (dragMode == "ring" and g.ring.comp) or (hov and hov.mode == "ring" and hov.ring.comp)
	local litHub = (dragMode == "free") or (hov and hov.mode == "free")

	local center, ringR = self:RingCenter(pos, len), len * 1.15
	for _, ring in ipairs(GizRings(ang)) do
		local lit = litRing == ring.comp
		local col = gc.WithAlpha(ring.col, lit and 255 or (active and 135 or 90))
		local pvx, pvy, pvv

		for i = 0, 48 do
			local th = i / 48 * math.pi * 2
			local cx, cy, cv = self:Proj(center + (ring.u * math.cos(th) + ring.v * math.sin(th)) * ringR)
			if (cv and pvv) then
				ix.gratua.editor.ThickLine(pvx, pvy, cx, cy, gc.Scale(lit and 2.5 or 1.5), col)
			end

			pvx, pvy, pvv = cx, cy, cv
		end
	end

	for _, ax in ipairs(GIZ_AXES) do
		local lit = litAxis == ax.comp
		local a = lit and 255 or (active and 210 or 150)
		local tx, ty, vis = self:Proj(pos + ax.dir * len)
		if (vis) then
			ix.gratua.editor.ThickLine(
				bx,
				by,
				tx,
				ty,
				gc.Scale((active and 3 or 2) + (lit and 1 or 0)),
				gc.WithAlpha(ax.col, a)
			)

			surface.SetDrawColor(ax.col.r, ax.col.g, ax.col.b, a)
			local r = gc.Scale(lit and 5 or 4)
			surface.DrawRect(tx - r, ty - r, r * 2, r * 2)
			gc.DrawText(
				AXIS_LABEL[ax.comp],
				gc.GetFont("label", 13),
				tx + gc.Scale(6),
				ty - gc.Scale(4),
				gc.WithAlpha(ax.col, a),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_BOTTOM
			)
		end
	end

	draw.NoTexture()
	surface.SetDrawColor(litHub and gc.colors.amber or gc.colors.tx)
	local hr = gc.Scale(litHub and 6 or 5)
	surface.DrawPoly({
		{x = bx, y = by - hr},
		{x = bx + hr, y = by},
		{x = bx, y = by + hr},
		{x = bx - hr, y = by}
	})
end

function PANEL:PaintFrame(w, h)
	gc.DrawBrackets(0, 0, w, h, gc.Scale(34), math.max(2, gc.Scale(3)), gc.colors.red, "all")

	local tool = self:Tool()
	local hint = tool == "area" and L("eventLmbPointRmbCloseLalt")
		or L("eventLmbActionLaltLookWasd")
	gc.DrawText(
		hint,
		gc.GetFont("cond", 13),
		gc.Scale(16),
		gc.Scale(14),
		gc.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local flabel = ({
		select = L("storyAdminPhaseDecision"),
		place = L("eventPlace"),
		area = L("trColZone")
	})[tool] or tool
	local pf = gc.GetFont("label", 12)
	surface.SetFont(pf)
	local ptw = surface.GetTextSize(L("eventFocusS", flabel))
	local pw = ptw + gc.Scale(38)
	local ph = gc.Scale(28)
	local px, py = w - pw - gc.Scale(16), gc.Scale(12)
	local pnotch = gc.Notch(gc.Scale(10), "tr")
	gc.DrawNotchedRect(px, py, pw, ph, gc.WithAlpha(gc.colors.well, 180), pnotch)
	gc.DrawNotchedBorder(px, py, pw, ph, gc.colors.redLine, math.max(1, gc.Scale(2)), pnotch)

	local dr = gc.Scale(4)
	draw.NoTexture()
	surface.SetDrawColor(gc.colors.amber)
	surface.DrawTexturedRectRotated(px + gc.Scale(14), py + ph * 0.5, dr * 2, dr * 2, 45)

	gc.DrawText(
		L("eventFocus"),
		pf,
		px + gc.Scale(24),
		py + ph * 0.5,
		gc.colors.amber,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	surface.SetFont(pf)
	local lw = surface.GetTextSize(L("eventFocus"))
	gc.DrawText(
		flabel,
		pf,
		px + gc.Scale(24) + lw,
		py + ph * 0.5,
		gc.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	if (tool == "area") then
		local a = self.editor.areaDraft
		local pts = a and a.regionVerts and #a.regionVerts or 0
		local segs = {
			{big = L("eventSPoints2", pts)},
			{key = L("eventLmb"), lb = L("eventPlace2")},
			{key = L("eventRmb"), lb = L("eventClose")},
			{lb = L("eventHeightSSu", (a and a.zMin or 0), (a and a.zMax or 160))}
		}

		local bigF = gc.GetFont("disp", 20)
		local keyF = gc.GetFont("disp", 13)
		local lbF = gc.GetFont("cond", 13)
		local padX = gc.Scale(18)
		local total = 0
		for _, s in ipairs(segs) do
			local sw = 0
			if (s.big) then
				surface.SetFont(bigF)
				sw = surface.GetTextSize(s.big)
			end

			if (s.key) then
				surface.SetFont(keyF)
				sw = sw + surface.GetTextSize(s.key) + gc.Scale(16)
			end

			if (s.lb) then
				surface.SetFont(lbF)
				sw = sw + surface.GetTextSize(s.lb)
			end

			s.w = sw + padX * 2
			total = total + s.w
		end

		local hh = gc.Scale(46)
		local hx, hy = (w - total) * 0.5, h - hh - gc.Scale(20)
		local hnotch = gc.Notch(gc.Scale(14), "trbl")
		gc.DrawSurfacePanel(hx, hy, total, hh, {
			notch = hnotch,
			border = UI().hot,
			borderT = math.max(2, gc.Scale(2))
		})

		local x = hx
		for i, s in ipairs(segs) do
			local cx2 = x + padX
			local cy2 = hy + hh * 0.5
			if (s.big) then
				gc.DrawText(s.big, bigF, cx2, cy2, UI().hot, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			end

			if (s.key) then
				surface.SetFont(keyF)
				local kw = surface.GetTextSize(s.key)
				surface.SetDrawColor(UI().hot)
				surface.DrawRect(cx2, cy2 - gc.Scale(9), kw + gc.Scale(10), gc.Scale(18))
				gc.DrawText(
					s.key,
					keyF,
					cx2 + gc.Scale(5),
					cy2,
					gc.colors.ink,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)
				cx2 = cx2 + kw + gc.Scale(16)
			end

			if (s.lb) then
				gc.DrawText(s.lb, lbF, cx2, cy2, gc.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			end

			x = x + s.w

			if (i < #segs) then
				surface.SetDrawColor(gc.WithAlpha(UI().hot, 50))
				surface.DrawRect(x, hy + gc.Scale(8), 1, hh - gc.Scale(16))
			end
		end
	end
end

vgui.Register("ixEventViewport", PANEL, "EditablePanel")
