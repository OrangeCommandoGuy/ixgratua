local PANEL = {}

local backgroundColor = Color(10, 8, 7)
local blackClr = Color(8, 8, 8, 255)

local cos, sin, rad = math.cos, math.sin, math.rad

local function DrawDiamond(cx, cy, size, color)
	draw.NoTexture()
	surface.SetDrawColor(color.r, color.g, color.b, color.a or 255)
	surface.DrawTexturedRectRotated(cx, cy, size, size, 45)
end

local function DrawSpoke(GC, cx, cy, r, len, thick, color, deg)
	local a = rad(deg)
	local ca, sa = cos(a), sin(a)
	local nx, ny = -sa, ca
	local hw = thick * 0.5
	local r2 = r + len
	GC.DrawPoly({
		{x = cx + ca * r - nx * hw, y = cy + sa * r - ny * hw, u = 0, v = 0},
		{x = cx + ca * r2 - nx * hw, y = cy + sa * r2 - ny * hw, u = 0, v = 0},
		{x = cx + ca * r2 + nx * hw, y = cy + sa * r2 + ny * hw, u = 0, v = 0},
		{x = cx + ca * r + nx * hw, y = cy + sa * r + ny * hw, u = 0, v = 0}
	}, color)
end

local function DrawRadialTicks(GC, cx, cy, r, count, len, thick, color, rot)
	for i = 0, count - 1 do
		DrawSpoke(GC, cx, cy, r, len, thick, color, rot + i * (360 / count))
	end
end

local function DrawArc(GC, cx, cy, r, thick, color, deg0, degSpan, segs)
	segs = segs or math.max(4, math.floor(degSpan / 8))
	local hw = thick * 0.5
	local px, py
	for i = 0, segs do
		local a = rad(deg0 + degSpan * i / segs)
		local x, y = cx + cos(a) * r, cy + sin(a) * r
		if (px) then
			local dx, dy = x - px, y - py
			local len = math.sqrt(dx * dx + dy * dy)
			if (len > 0) then
				local nx, ny = -dy / len * hw, dx / len * hw
				GC.DrawPoly({
					{x = px - nx, y = py - ny, u = 0, v = 0},
					{x = x - nx, y = y - ny, u = 0, v = 0},
					{x = x + nx, y = y + ny, u = 0, v = 0},
					{x = px + nx, y = py + ny, u = 0, v = 0}
				}, color)
			end
		end
		px, py = x, y
	end
end

local function DrawChamferBracket(GC, ax, ay, bx, by, cx, cy, thick, color, inset)
	local dx, dy = bx - ax, by - ay
	local len = math.sqrt(dx * dx + dy * dy)
	if (len <= 0) then return end

	local ux, uy = dx / len, dy / len
	local nx, ny = -uy, ux
	local mx, my = (ax + bx) * 0.5, (ay + by) * 0.5

	if (nx * (cx - mx) + ny * (cy - my) < 0) then
		nx, ny = -nx, -ny
	end

	local ox, oy = nx * inset, ny * inset
	local pull = len * 0.14
	local hw = thick * 0.5
	local a1x, a1y = ax + ux * pull + ox, ay + uy * pull + oy
	local b1x, b1y = bx - ux * pull + ox, by - uy * pull + oy

	GC.DrawPoly({
		{x = a1x - nx * hw, y = a1y - ny * hw, u = 0, v = 0},
		{x = b1x - nx * hw, y = b1y - ny * hw, u = 0, v = 0},
		{x = b1x + nx * hw, y = b1y + ny * hw, u = 0, v = 0},
		{x = a1x + nx * hw, y = a1y + ny * hw, u = 0, v = 0}
	}, color)
end

local function PushNotchStencil(GC, x, y, w, h, n)
	GC._stencilGuard = true

	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilWriteMask(0xFF)
	render.SetStencilTestMask(0xFF)
	render.SetStencilReferenceValue(1)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)

	render.OverrideColorWriteEnable(true, false)
	GC.DrawNotchedRect(x, y, w, h, color_white, n)
	render.OverrideColorWriteEnable(false, false)

	render.SetStencilCompareFunction(STENCIL_EQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)
end

local function PopStencil()
	ix.gratua._stencilGuard = nil
	render.SetStencilEnable(false)
end

local function MatSize(mat)
	local w, h = mat:GetInt("$realwidth"), mat:GetInt("$realheight")
	if (!w or w <= 0 or !h or h <= 0) then
		w, h = mat:Width(), mat:Height()
	end

	return w, h
end

function PANEL:StartMusic(snd)
	if (!snd or !snd.path) then return end

	self.music = CreateSound(game.GetWorld(), snd.path)
	self.music:SetSoundLevel(0)
	self.music:Play()
	self.music:ChangeVolume(0.75)

	timer.Simple((snd.time.m * 60) + snd.time.s, function()
		if (IsValid(self)) then
			self.music:Stop()
			self.music = nil
			self:StartMusic(snd)
		end
	end)
end

function PANEL:Init()
	if (IsValid(ix.gui.gmwait)) then
		ix.gui.gmwait:Remove()
	end

	ix.gui.gmwait = self

	self:SetSize(ScrW(), ScrH())
	self:SetAlpha(0)
	self:AlphaTo(255, 1)
	self:MakePopup()

	self.fade = 0
end

function PANEL:BuildCodex()
	if (!ix.codex or !ix.codex.BuildReader) then return end

	self.faction = nil
	if (self.factionKey) then
		for _, e in pairs(ix.codex.GetAll()) do
			if (e.Get and e:Get("gmwaitFaction") == self.factionKey) then
				self.faction = e
				break
			end
		end
	end

	self.accentKey = (self.faction and self.faction.GetAccent and self.faction:GetAccent()) or "red"
	self.codexEntry = self.faction
	self.codexMode = self.faction and "reader" or "index"

	self.codex = self:Add("ixGratuaScroll")
	self.codex:SetMouseInputEnabled(true)

	self.backBtn = self:Add("ixGratuaButton")
	self.backBtn:SetButtonStyle("ghost")
	self.backBtn:SetActiveText(L("codexBack"))
	self.backBtn:SetTextSizeRef(14)
	self.backBtn:SetVisible(false)
	if (ix.gratua) then
		local a = ix.gratua.Accent(self.accentKey)
		self.backBtn:SetAccent(a.main)
		self.backBtn:SetAccentHot(a.main)
	end
	self.backBtn.DoClick = function() self:ShowIndex() end

	if (self.faction) then
		self:RenderCodex()
	else
		self:ShowIndex()
	end
end

function PANEL:RenderCodex()
	if (!IsValid(self.codex) or !self.codexEntry) then return end

	self.codexMode = "reader"
	self.codex:Clear()
	ix.codex.BuildReader(self.codex, self.codexEntry)

	local canvas = self.codex.GetCanvas and self.codex:GetCanvas()
	if (IsValid(canvas)) then
		for i, child in ipairs(canvas:GetChildren()) do
			child.DoOpen = function(_, target) self:NavTo(target) end
			if (ix.codex.Introduce) then
				ix.codex.Introduce(child, math.min(0.04 + (i - 1) * 0.045, 0.5))
			end
		end
	end

	if (self.codex.VBar) then
		self.codex.VBar:SetScroll(0)
	end

	if (IsValid(self.backBtn)) then
		if (!self.backBtn:IsVisible() and ix.codex.Introduce) then
			ix.codex.Introduce(self.backBtn, 0.2)
		end
		self.backBtn:SetVisible(true)
		self:InvalidateLayout()
	end
end

function PANEL:NavTo(target)
	local entry = (isstring(target) and ix.codex.Get(target)) or target
	if (!istable(entry)) then return end
	if (self.codexMode == "reader" and entry == self.codexEntry) then return end

	self.codexEntry = entry
	self:RenderCodex()

	if (ix.gratua) then
		ix.gratua.PlayPress()
	end
end

function PANEL:ShowIndex()
	if (!IsValid(self.codex)) then return end
	local GC = ix.gratua
	if (!GC) then return end

	self.codexMode = "index"
	self.codex:Clear()

	if (self.codex.VBar) then
		self.codex.VBar:SetScroll(0)
	end

	if (IsValid(self.backBtn)) then
		self.backBtn:SetVisible(false)
	end

	if (GC.PlayPress) then
		GC.PlayPress()
	end

	local row = 0
	local function Cascade(panel)
		row = row + 1
		if (ix.codex.Introduce) then
			ix.codex.Introduce(panel, math.min((row - 1) * 0.035, 0.45))
		end
	end

	for _, group in ipairs(ix.codex.GetGrouped()) do
		local cat = group.category

		local headAcc = GC.Accent(self.accentKey or "red").main
		local head = self.codex:Add("EditablePanel")
		head:Dock(TOP)
		head:DockMargin(0, GC.Scale(12), GC.Scale(8), GC.Scale(6))
		head:SetTall(GC.Scale(30))
		head.Paint = function(_, w, h)
			local label = tostring(cat.name or cat.id):utf8upper()
			GC.DrawText(
				label,
				GC.GetFont("label", 15),
				0,
				h * 0.5,
				GC.LerpColor(0.35, headAcc, color_white),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			surface.SetFont(GC.GetFont("label", 15))
			local tw = surface.GetTextSize(label)
			surface.SetDrawColor(GC.WithAlpha(headAcc, 160))
			surface.DrawRect(tw + GC.Scale(14), h * 0.5, math.max(0, w - tw - GC.Scale(14)), math.max(1, GC.Scale(2)))
		end
		Cascade(head)

		for _, entry in ipairs(group.entries) do
			local card = self.codex:Add("ixCodexCard")
			card:SetEntry(entry)
			card:Dock(TOP)
			card:DockMargin(0, 0, GC.Scale(8), GC.Scale(8))
			card:SetTall(GC.Scale(74))
			card.DoClick = function() self:NavTo(entry) end
			Cascade(card)
		end
	end

	self.codex:InvalidateLayout(true)
end

function PANEL:Build(faction, profileMat, logoMat, music)
	self:StartMusic(music)

	self.factionKey = faction
	self.artPath = profileMat
	self.artMat = profileMat and Material(profileMat) or nil

	self:BuildCodex()
	self.accentKey = self.accentKey or "red"
	self:InvalidateLayout(true)
end

function PANEL:Think()
	self.fade = math.min(1, (self.fade or 0) + FrameTime() * 2.2)
end

function PANEL:RefMap()
	local w, h = self:GetSize()
	local sc = math.min(w / 1920, h / 1080)
	local ox, oy = (w - 1920 * sc) * 0.5, (h - 1080 * sc) * 0.5
	return sc, ox, oy
end

local DOCK = {x = 1212, y = 150, w = 654, h = 850}
local DOCK_HEAD, DOCK_PAD = 58, 26

function PANEL:PerformLayout()
	if (!IsValid(self.codex)) then return end
	local sc, ox, oy = self:RefMap()
	self.codex:SetPos(ox + (DOCK.x + DOCK_PAD) * sc, oy + (DOCK.y + DOCK_HEAD) * sc)
	self.codex:SetSize((DOCK.w - DOCK_PAD * 2) * sc, (DOCK.h - DOCK_HEAD - DOCK_PAD) * sc)

	if (IsValid(self.backBtn)) then
		self.backBtn:SizeToContents()
		self.backBtn:SetPos(ox + (DOCK.x + DOCK.w - DOCK_PAD) * sc - self.backBtn:GetWide(), oy + (DOCK.y + 20) * sc)
	end
end

function PANEL:Paint(w, h)
	local GC = ix.gratua

	local c = GC.colors
	local sc, ox, oy = self:RefMap()
	local function X(rx)
		return ox + rx * sc
	end

	local function Y(ry)
		return oy + ry * sc
	end

	local function S(rp)
		return rp * sc
	end

	local nx, ny = GC.CursorParallax()

	local acc = GC.Accent(self.accentKey or "red")

	GC.MGFXBegin(self, w, h)
	local afac = self:GetAlpha() / 255
	GC.WornChamfer(0, 0, w, h, 0, "all", {
		fill = GC.WithAlpha(c.ink, 255 * afac),
		worn = {
			color =  GC.WithAlpha(c.ink, 255 * afac),
			edgeColor = GC.WithAlpha(acc.main or c.red, 45 * afac),
			fractal = 0.9,
			grain = 0.5,
			scratches = 0.75,
			edge = 0.7,
			scale = GC.Scale(12),
			grainScale = GC.Scale(0.1),
			scratchScale = GC.Scale(0.001),
			scratchWidth = GC.Scale(0.000009),
			edgeWidth = GC.Scale(72),
			angle = -42,
			warp = 1
		}
	})
	GC.MGFXEnd()

	if (RNDX) then
		GC.DrawGlow(X(1140), Y(-160), S(900), S(560), GC.WithAlpha(acc.main, 16), S(260))
		GC.DrawGlow(X(-200), Y(720), S(760), S(560), GC.WithAlpha(acc.main, 12), S(240))
	end

	self:PaintScanrail(GC, c, X, Y, S, acc)

	self:PaintHeader(GC, c, X, Y, S, acc)

	self:PaintStage(GC, c, X, Y, S, acc, nx, ny)

	self:PaintDockFrame(GC, c, X, Y, S, acc)

	self:PaintRuler(GC, c, X, Y, S, acc)

	self:PaintAdminHint(GC, c, X, Y, S, acc)

	GC.DrawScanlines(0, 0, w, h, 14)
end

function PANEL:PaintScanrail(GC, c, X, Y, S, acc)
	GC.DrawTickRail(X(0), Y(24), S(1920), S(10), GC.WithAlpha(acc.main, 120))

	local sweep = (CurTime() * 0.12) % 1
	surface.SetDrawColor(GC.LerpColor(0.35, acc.main, color_white))
	surface.DrawRect(X(sweep * 1920), Y(24), math.max(1, S(3)), S(10))
end

function PANEL:PaintHeader(GC, c, X, Y, S, acc)
	local t = CurTime()
	local accMain = acc.main

	local oy = Y(48)
	local oy2 = Y(48)
	local pulse = 0.45 + 0.55 * math.abs(sin(t * 2.2))
	DrawDiamond(X(60.5), Y(74) + oy, S(13), GC.WithAlpha(accMain, 255 * pulse))

	local tx = X(90)
	GC.DrawGlowText(
		L("gmwaitTitle"),
		GC.GetFont("disp", 30),
		GC.GetFont("disp", 30, 6),
		tx,
		Y(52) + oy,
		accMain,
		GC.WithAlpha(acc.glow, 100 + 55 * pulse),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawAurText(
		"GAME MASTER · STAGING THE NEXT ACT",
		GC.GetFont("aur", 13),
		tx,
		Y(80) + oy,
		GC.WithAlpha(accMain, 165),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local rEdge = X(1866)

	local pipS, pipGap, pipN = S(9), S(13), 5
	local head = (t * 3.4) % (pipN + 1.6)
	local px = rEdge - pipS * 0.5
	for i = 1, pipN do
		local d = head - (i - 1)
		local b = (d >= 0 and d < 1.6) and (1 - d / 1.6) or 0
		DrawDiamond(px, Y(57.5) + oy2, pipS, c.txFaint)
		if (b > 0) then
			b = 0.25 + 0.75 * b
			DrawDiamond(px, Y(57.5) + oy2, pipS, GC.WithAlpha(accMain, 255 * b))
		end
		px = px - pipGap
	end

	GC.DrawText(
		L("gmwaitPrep"),
		GC.GetFont("label", 15),
		px - S(14),
		Y(50) + oy,
		c.txDim,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
	GC.DrawAurText(
		"CLAN ORDO TERMINAL · BUILD "..(Schema and Schema.version or "3.2.0"),
		GC.GetFont("aur", 12),
		rEdge,
		Y(84) + oy,
		GC.WithAlpha(accMain, 165),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:PaintStage(GC, c, X, Y, S, acc, nx, ny)
	local t = CurTime()
	local a = self.fade or 1
	local accMain, accGlow = acc.main, acc.glow
	local entry = self.faction

	local sx, sy, sw, sh = X(54), Y(150), S(1138), S(850)
	local notchSz = S(38)
	local stageN = GC.Notch(notchSz, "tr bl")

	GC.DrawNotchedRect(sx, sy, sw, sh, GC.WithAlpha(c.bg, 235), stageN)
	GC.DrawNotchedGradient(sx, sy, sw, sh, GC.WithAlpha(c.ink, 150), stageN)

	local px, py, pw, ph = X(57), Y(153), S(1132), S(844)
	local over = S(60)

	PushNotchStencil(GC, sx, sy, sw, sh, stageN)
	local dcx, dcy = X(760), Y(470)
	local dbx, dby = nx * S(26), ny * S(26)
	GC.DrawDotField(
		px + dbx - over,
		py + dby - over,
		pw + over * 2,
		ph + over * 2,
		GC.WithAlpha(accMain, 14 * a),
		S(46),
		math.max(1, S(2))
	)

	local gcx, gcy = dcx + dbx, dcy + dby
	for k = 0, 2 do
		DrawArc(GC, gcx, gcy, S(300), math.max(1, S(2)), GC.WithAlpha(accMain, 26 * a), t * 9 + k * 120, 74)
	end

	for k = 0, 1 do
		DrawArc(GC, gcx, gcy, S(338), math.max(1, S(1.5)), GC.WithAlpha(accMain, 16 * a), -t * 5 + k * 180 + 36, 128)
	end

	for k = 0, 23 do
		DrawArc(GC, gcx, gcy, S(252), math.max(1, S(1.5)), GC.WithAlpha(accMain, 14 * a), t * 2.5 + k * 15, 7, 2)
	end

	DrawRadialTicks(
		GC,
		gcx,
		gcy,
		S(352),
		60,
		S(9),
		math.max(1, S(1)),
		GC.WithAlpha(accMain, 12 * a),
		-t * 5
	)

	for k = 0, 1 do
		local oa = rad(t * 14 + k * 180)
		DrawDiamond(
			gcx + cos(oa) * S(300),
			gcy + sin(oa) * S(300),
			S(8),
			GC.WithAlpha(accMain, (60 + 35 * sin(t * 2 + k * 3)) * a)
		)
	end

	local ef = (t / 4.2) % 1
	GC.DrawRing(
		gcx,
		gcy,
		S(80) + ef * S(290),
		math.max(1, S(1.5)),
		GC.WithAlpha(accMain, 30 * (1 - ef) * a)
	)

	local abx, aby = nx * S(10), ny * S(10)
	if (self.artMat and !self.artMat:IsError()) then
		local iw, ih = MatSize(self.artMat)
		if (iw > 0 and ih > 0) then
			local fit = math.max((pw + over * 2) / iw, (ph + over * 2) / ih)
			local dw, dh = iw * fit, ih * fit
			surface.SetMaterial(self.artMat)
			surface.SetDrawColor(150, 150, 150, 255 * a)
			surface.DrawTexturedRect(px + (pw - dw) * 0.5 + abx, py + (ph - dh) * 0.5 + aby, dw, dh)
		end
	else
		GC.DrawDiagonalHatch(px + abx, py + aby, pw, ph, GC.WithAlpha(accMain, 26 * a), S(30))
	end

	local fogClr = GC.LerpColor(0.55, accMain, c.tx)
	if (RNDX) then
		for i = 1, 3 do
			local phi = i * 2.3
			local fw, fh = S(520 + i * 130), S(300)
			local fx = px + pw * (0.5 + 0.42 * sin(t * (0.05 + i * 0.017) + phi)) + abx
			local fy = py + ph * (0.16 * i) + sin(t * 0.06 + phi) * S(26) + aby
			GC.DrawGlow(fx - fw * 0.5, fy - fh * 0.5, fw, fh, GC.WithAlpha(fogClr, (13 + i * 4) * a), S(170))
		end
	else
		GC.DrawGradient(px - over, py + ph * 0.2, pw + over * 2, ph * 0.5, GC.WithAlpha(fogClr, 26 * a), true)
	end

	GC.DrawGradient(px, py + ph * 0.4, pw, ph * 0.6, GC.WithAlpha(c.ink, 100), true)

	GC.DrawGradient(px, py, pw, ph * 0.45, GC.WithAlpha(c.ink, 120), false)
	PopStencil()

	GC.DrawNotchedScanlinesOpts(sx, sy, sw, sh, stageN, {
		color = GC.WithAlpha(c.ink, 30),
		gap = S(4),
		sweepColor = GC.WithAlpha(accMain, 40),
		sweepPeriod = 5
	})

	GC.DrawNotchedBorder(sx, sy, sw, sh, GC.WithAlpha(accMain, 90), math.max(1, S(2)), stageN)

	local ccx, ccy = sx + sw * 0.5, sy + sh * 0.5
	local bt = math.max(1, S(3))
	GC.DrawBrackets(sx, sy, sw, sh, S(54), bt, accMain, "tl br", S(14))
	DrawChamferBracket(GC, sx + sw - notchSz, sy, sx + sw, sy + notchSz, ccx, ccy, bt, accMain, S(9))
	DrawChamferBracket(GC, sx + notchSz, sy + sh, sx, sy + sh - notchSz, ccx, ccy, bt, accMain, S(9))

	GC.DrawText(
		L("gmwaitDossier"),
		GC.GetFont("label", 15),
		X(111),
		Y(203),
		GC.WithAlpha(c.txDim, 255 * a),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local capX = X(111) + (1 - a) * S(28)

	DrawDiamond(capX + S(6.5), Y(750), S(13), GC.WithAlpha(accMain, 255 * a))
	local tag = entry and entry:GetTag() or ""
	if (tag == "" and entry) then
		tag = entry:GetTitle()
	end

	GC.DrawText(
		tag:utf8upper(),
		GC.GetFont("label", 15),
		capX + S(26),
		Y(743.5),
		GC.WithAlpha(accMain, 255 * a),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local name = entry and entry:GetTitle():utf8upper() or "—"
	GC.DrawGlowText(
		name,
		GC.GetFont("disp", 60),
		GC.GetFont("disp", 60, 8),
		capX,
		Y(778),
		GC.WithAlpha(accMain, 255 * a),
		GC.WithAlpha(accGlow, 90 + 50 * math.abs(sin(t * 1.3))),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local aurn = entry and entry:GetSubtitle() or ""
	if (aurn != "") then
		GC.DrawAurText(
			aurn:utf8upper(),
			GC.GetFont("aur", 15),
			capX,
			Y(865.8),
			GC.WithAlpha(accMain, 165 * a),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP,
			true
		)
	end

	local desc = entry and (entry:GetSummary() != "" and entry:GetSummary() or entry:GetContent()) or ""
	if (desc != "") then
		local font = GC.GetFont("body", 23)
		local lines = GC.WrapText(desc, font, S(660))
		surface.SetFont(font)
		local _, lh = surface.GetTextSize("Ag")
		local dy = Y(900)
		for i = 1, math.min(#lines, 2) do
			GC.DrawText(lines[i], font, capX, dy, GC.WithAlpha(c.txDim, 255 * a), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
			dy = dy + lh
		end
	end
end

function PANEL:PaintDockFrame(GC, c, X, Y, S, acc)
	local dx, dy, dw, dh = X(DOCK.x), Y(DOCK.y), S(DOCK.w), S(DOCK.h)
	local n = GC.Notch(S(20), "tr")

	GC.DrawNotchedRect(dx, dy, dw, dh, GC.WithAlpha(c.surface, 235), n)
	GC.DrawNotchedGradient(dx, dy, dw, dh, GC.WithAlpha(c.surfaceTop, 130), n)
	GC.DrawNotchedBorder(dx, dy, dw, dh, GC.WithAlpha(acc.main, 90), math.max(1, S(2)), n)
	GC.DrawBrackets(dx, dy, dw, dh, S(26), math.max(1, S(2)), acc.main, "tl br", S(10))

	local hx, hy = dx + S(DOCK_PAD), dy + S(18)
	GC.DrawText(L("gmwaitCodexTitle"), GC.GetFont("disp", 24), hx, hy, acc.main, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	if (self.codexMode == "index" and ix.codex) then
		local total = table.Count(ix.codex.GetAll())
		GC.DrawText(
			L("gmwaitUnlocked", total, total),
			GC.GetFont("label", 13),
			dx + dw - S(DOCK_PAD),
			hy + S(6),
			c.txDim,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)
	end
	surface.SetDrawColor(GC.WithAlpha(acc.main, 120))
	surface.DrawRect(hx, dy + S(DOCK_HEAD) - S(4), dw - S(DOCK_PAD) * 2, math.max(1, S(2)))

	if (!IsValid(self.codex)) then
		GC.DrawText(
			L("gmwaitCodexEmpty"),
			GC.GetFont("label", 15),
			dx + dw * 0.5,
			dy + dh * 0.5,
			c.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:PaintRuler(GC, c, X, Y, S, acc)
	local rx, ry, rw = X(1306), Y(1011), S(560)
	local rh = S(13)
	GC.DrawPoly({
		{x = rx,      y = ry + rh * 0.35, u = 0, v = 0},
		{x = rx + rw, y = ry,             u = 0, v = 0},
		{x = rx + rw, y = ry + rh,        u = 0, v = 0},
		{x = rx,      y = ry + rh,        u = 0, v = 0}
	}, GC.WithAlpha(acc.main, 235))

	local g = (CurTime() * 0.2) % 1
	surface.SetDrawColor(GC.LerpColor(0.35, acc.main, color_white))
	surface.DrawRect(rx + g * rw, ry + rh * (1 - g) * 0.35, math.max(1, S(2)), rh * (0.65 + 0.35 * g))
end

function PANEL:PaintAdminHint(GC, c, X, Y, S, acc)
	if (!LocalPlayer():IsAdmin()) then return end

	GC.DrawText(
		L("gmwaitAdminHide"),
		GC.GetFont("label", 13),
		X(54),
		Y(1011),
		GC.WithAlpha(acc.main, 150),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:Close(bInstant)
	self.bClosing = true

	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)

	if (bInstant) then
		self:Remove()
		return
	end

	if (self.music) then
		self.music:ChangeVolume(0, 1)
	end

	LocalPlayer():ScreenFade(SCREENFADE.IN, blackClr, 0.1, 2)
	self:AlphaTo(0, 1, 0, function() self:Remove() end)
end

PANEL.curMul = 0
PANEL.wishMul = 3
PANEL.nextVarChange = 0

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.005

function PANEL:PaintOver(w, h)
	local GC = ix.gratua
	local factor = (self:GetAlpha() / 255)

	render.DrawMercFisheye(0.01 * factor)
	render.DrawMercChromaticAberration(0.02 * factor, true)
	render.DrawMercVHS1(self.vhsX * factor, self.vhsY * factor)

	if (GC.DrawNotchedScanlinesOpts) then
		GC.DrawNotchedScanlinesOpts(0, 0, w, h, false, {
			color = Color(22, 21, 21, 100),
			gap = GC.Scale(4),
			sweepColor = GC.WithAlpha(GC.Accent("red").main, 2)
		})
	end

	if (self.nextVarChange < CurTime()) then
		self.wishMul = math.random(1, 3)
		self.nextVarChange = CurTime() + 0.2
	end

	self.curMul = GC.Approach(self.curMul, self.wishMul, 3)

	DrawBloom(0.65, self.curMul * factor, self.curMul * factor, self.curMul * factor, self.curMul * factor, 1, 1, 1, 1)

	render.DrawMercFilmGrain(3, 2, 0.075 * factor, 0, 0.7)
end

function PANEL:OnRemove()
	if (self.music) then
		self.music:Stop()
		self.music = nil
	end

	if (ix.gui.gmwait == self) then
		ix.gui.gmwait = nil
	end
end

vgui.Register("ixGMWait", PANEL, "Panel")
