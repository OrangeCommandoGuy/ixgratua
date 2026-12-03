local GC = ix.gratua

local surface = surface
local draw = draw
local math = math
local input = input
local render = render
local CurTime = CurTime

local CANVAS = 900
local CENTER = 0

local SEG_OUTER = 300
local SEG_INNER = 154
local HUB_R = 148
local LABEL_R = (SEG_OUTER + SEG_INNER) * 0.5

local GLYPH_DY = -32
local NAME_DY = 0
local DESC_DY = 21
local GLYPH_R = 12

local RING_R = 362
local RING_GHOST = 344
local DASH_COUNT = 60
local DASH_FILL = 0.5
local DASH_TH = 3
local RING_SPIN = 6

local BACK_DEPTH = 14
local LABEL_DEPTH = 7

local BASE_BAND_ALPHA = 0.06
local HL_ALPHA = 0.9

local FLY_X = 372
local FLY_W = 384
local FLY_ITEM_H = 78
local FLY_ITEM_GAP = 12
local FLY_HEAD_H = 34
local FLY_HEAD_GAP = 16
local FLY_PAD = 18
local FLY_ICON = 40

local CLICK_SOUND = "helix/ui/press.wav"

local function ColMul(color, alpha)
	return Color(color.r, color.g, color.b, (color.a or 255) * alpha)
end

local function DrawDisc(cx, cy, radius, seg, color)
	local poly = {{x = cx, y = cy}}

	for i = 0, seg do
		local a = math.rad((i / seg) * -360)
		poly[#poly + 1] = {x = cx + math.sin(a) * radius, y = cy + math.cos(a) * radius}
	end

	surface.SetDrawColor(color)
	draw.NoTexture()
	surface.DrawPoly(poly)
end

local function GenerateArch(cx, cy, outerRadius, innerRadius, segments, angle, offset)
	local arch = {}
	local step = angle / segments

	for i = segments, 0, -1 do
		local theta = math.rad(offset + step * i)
		arch[#arch + 1] = {x = cx + math.cos(theta) * innerRadius, y = cy + math.sin(theta) * innerRadius}
	end

	for i = 0, segments do
		local theta = math.rad(offset + step * i)
		arch[#arch + 1] = {x = cx + math.cos(theta) * outerRadius, y = cy + math.sin(theta) * outerRadius}
	end

	return arch
end

local function ArchCenter(radius, angle, offset)
	local mid = math.rad(offset + angle * 0.5)
	return CENTER + math.cos(mid) * radius, CENTER + math.sin(mid) * radius
end

local function Diamond(cx, cy, r, color)
	surface.SetDrawColor(color)
	draw.NoTexture()
	surface.DrawPoly({
		{x = cx, y = cy - r},
		{x = cx + r, y = cy},
		{x = cx, y = cy + r},
		{x = cx - r, y = cy}
	})
end

local function Disc(cx, cy, radius, color)
	if (RNDX) then
		RNDX().Circle(cx, cy, radius * 2):Color(color):Draw()
	else
		DrawDisc(cx, cy, radius, 64, color)
	end
end

local function RingOutline(cx, cy, radius, color, thickness)
	if (RNDX) then
		RNDX().Circle(cx, cy, radius * 2):Outline(thickness or 2):Color(color):Draw()
	else
		for i = 0, (thickness or 2) - 1 do
			surface.DrawCircle(cx, cy, radius - i, color.r, color.g, color.b, color.a or 255)
		end
	end
end

local function Band(cx, cy, outerR, innerR, color)
	if (RNDX) then
		RNDX().Circle(cx, cy, outerR * 2):Outline(outerR - innerR):Color(color):Draw()
	else
		surface.SetDrawColor(color)
		draw.NoTexture()
		surface.DrawPoly(GenerateArch(cx, cy, outerR, innerR, 96, 360, 0))
	end
end

local function Box(x, y, w, h, radius, color)
	if (RNDX) then
		RNDX().Rect(x, y, w, h):Rad(radius):Color(color):Draw()
	else
		surface.SetDrawColor(color)
		draw.NoTexture()
		surface.DrawRect(x, y, w, h)
	end
end

local function BoxOutline(x, y, w, h, radius, color, thickness)
	if (RNDX) then
		RNDX().Rect(x, y, w, h):Rad(radius):Outline(thickness or 2):Color(color):Draw()
	else
		surface.SetDrawColor(color)
		surface.DrawOutlinedRect(x, y, w, h, thickness or 1)
	end
end

local function DashedRing(cx, cy, radius, spin, color)
	draw.NoTexture()
	surface.SetDrawColor(color)

	local slot = 360 / DASH_COUNT
	local r0, r1 = radius - DASH_TH * 0.5, radius + DASH_TH * 0.5

	for i = 0, DASH_COUNT - 1 do
		local a0 = math.rad(spin + i * slot)
		local a1 = math.rad(spin + i * slot + slot * DASH_FILL)
		local c0, s0 = math.cos(a0), math.sin(a0)
		local c1, s1 = math.cos(a1), math.sin(a1)

		surface.DrawPoly({
			{x = cx + c0 * r0, y = cy + s0 * r0},
			{x = cx + c0 * r1, y = cy + s0 * r1},
			{x = cx + c1 * r1, y = cy + s1 * r1},
			{x = cx + c1 * r0, y = cy + s1 * r0}
		})
	end
end

local function StencilPie(radius, offset, angle)
	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilWriteMask(255)
	render.SetStencilTestMask(255)
	render.SetStencilReferenceValue(1)
	render.SetStencilPassOperation(STENCILOPERATION_KEEP)
	render.SetStencilZFailOperation(STENCILOPERATION_KEEP)
	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_NEVER)
	render.SetStencilFailOperation(STENCILOPERATION_REPLACE)

	local poly = {{x = CENTER, y = CENTER}}
	local n = math.max(2, math.ceil(angle / 4))

	for i = 0, n do
		local a = math.rad(offset + angle * (i / n))
		poly[#poly + 1] = {x = CENTER + math.cos(a) * radius, y = CENTER + math.sin(a) * radius}
	end

	surface.SetDrawColor(255, 255, 255, 255)
	draw.NoTexture()
	surface.DrawPoly(poly)

	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_EQUAL)
	render.SetStencilFailOperation(STENCILOPERATION_KEEP)
end

local function MatrixLines(color)
	local a = ColMul(color, 0.35)

	for i = 1, 5 do
		local r = SEG_INNER + (SEG_OUTER - SEG_INNER) * (i / 6)
		RingOutline(CENTER, CENTER, r, a, 1)
	end
end

local function HighlightArc(offset, angle, color)
	if (angle >= 359.9) then
		Band(CENTER, CENTER, SEG_OUTER, SEG_INNER, color)
		return
	end

	StencilPie(SEG_OUTER + 40, offset, angle)
	Band(CENTER, CENTER, SEG_OUTER, SEG_INNER, color)
	MatrixLines(ColMul(GC.colors.ink, color.a / 255))
	render.SetStencilEnable(false)
end

local PANEL = {}

function PANEL:Init()
	if (IsValid(ix.gui.wheelOptions)) then
		ix.gui.wheelOptions:Remove()
	end

	ix.gui.wheelOptions = self

	self:SetSize(CANVAS, CANVAS)
	self:SetMouseInputEnabled(false)
	self:SetPaintedManually(true)

	self.options = {}
	self.segments = {}
	self.openFrac = 0
	self.plxX = 0
	self.plxY = 0
	self.hovered = nil
	self.activeSeg = nil
	self.hoveredItem = nil
	self.flySeg = nil
	self.flyFrac = 0
	self.mouseWasDown = false
end

function PANEL:BuildSegments()
	self.segments = {}
	self.activeSeg = nil
	self.hoveredItem = nil
	self.flySeg = nil

	local count = #self.options
	if (count == 0) then return end

	local interval = 360 / count
	local base = -90 - interval * 0.5

	for i = 1, count do
		local option = self.options[i]
		local items

		if (option.items and #option.items > 0) then
			items = {}

			for j = 1, #option.items do
				local it = option.items[j]

				items[j] = {
					parent = self,
					id = it.id,
					text = tostring(it.text or it.id or ""):utf8upper(),
					sub = it.sub,
					status = it.status,
					accent = it.accent,
					statusColor = it.statusColor,
					statusFunc = it.statusFunc,
					clickFunc = it.clickFunc,
					hover = 0
				}
			end
		end

		self.segments[i] = {
			parent = self,
			id = option.id,
			text = tostring(option.text or option.id or ""):utf8upper(),
			desc = option.desc,
			accent = option.accent,
			clickFunc = option.clickFunc,
			items = items,
			angle = (count == 1) and 360 or interval,
			offset = base + interval * (i - 1),
			hover = 0
		}
	end
end

function PANEL:GetHovered(mx, my)
	local dx, dy = mx - CENTER, my - CENTER
	local dist = math.sqrt(dx * dx + dy * dy)

	if (dist < SEG_INNER or dist > SEG_OUTER) then return end

	local ang = math.deg(math.atan2(dy, dx))

	for i = 1, #self.segments do
		local seg = self.segments[i]

		if ((ang - seg.offset) % 360 < seg.angle) then
			return seg
		end
	end
end

function PANEL:FlyoutGeom(seg)
	seg = seg or self.activeSeg
	local n = (seg and seg.items) and #seg.items or 0
	local blockH = FLY_HEAD_H + FLY_HEAD_GAP + n * FLY_ITEM_H + math.max(0, n - 1) * FLY_ITEM_GAP

	return -blockH * 0.5, blockH, n
end

function PANEL:GetFlyoutHovered(mx, my)
	local seg = self.activeSeg
	if (!seg or !seg.items or #seg.items == 0) then return nil, false end

	local top, blockH, n = self:FlyoutGeom(seg)
	if (mx < FLY_X or mx > FLY_X + FLY_W or my < top or my > top + blockH) then return nil, false end

	local iy = top + FLY_HEAD_H + FLY_HEAD_GAP

	for i = 1, n do
		if (my >= iy and my <= iy + FLY_ITEM_H) then return seg.items[i], true end
		iy = iy + FLY_ITEM_H + FLY_ITEM_GAP
	end

	return nil, true
end

function PANEL:UpdateInput()
	local mx, my = self.aimX, self.aimY
	if (!mx) then return end

	self.plxX = math.Clamp(mx / SEG_OUTER, -1, 1)
	self.plxY = math.Clamp(my / SEG_OUTER, -1, 1)

	local seg = self:GetHovered(mx, my)
	local item, inFly = nil, false

	if (self.activeSeg and self.activeSeg.items) then
		item, inFly = self:GetFlyoutHovered(mx, my)
	end

	if (inFly) then
		self.hovered = self.activeSeg
		self.hoveredItem = item
	elseif (seg) then
		self.hovered = seg
		self.hoveredItem = nil
	else
		self.hovered = (self.activeSeg and self.activeSeg.items) and self.activeSeg or nil
		self.hoveredItem = nil
	end

	local down = input.IsMouseDown(MOUSE_LEFT)

	if (down and !self.mouseWasDown) then
		if (self.hoveredItem) then
			self:TriggerItem(self.hoveredItem)
		elseif (seg) then
			if (seg.items and #seg.items > 0) then
				self:ToggleCategory(seg)
			elseif (seg.clickFunc) then
				self:Trigger(seg)
			end
		end
	end

	self.mouseWasDown = down
end

function PANEL:ToggleCategory(seg)
	surface.PlaySound(CLICK_SOUND)

	self.activeSeg = (self.activeSeg == seg) and nil or seg
	self.hoveredItem = nil
end

function PANEL:Trigger(seg)
	if (!seg or !seg.clickFunc) then return end

	surface.PlaySound(CLICK_SOUND)
	seg.clickFunc(seg)
end

function PANEL:TriggerItem(item)
	if (!item or !item.clickFunc) then return end

	if (item.statusFunc) then
		local _, _, enabled = item.statusFunc(item)
		if (enabled == false) then return end
	end

	surface.PlaySound(CLICK_SOUND)
	item.clickFunc(item)
end

function PANEL:Close()
	if (ix.handWheel) then
		ix.handWheel:Close()
	end
end

function PANEL:PaintFlyout(frac)
	local active = self.activeSeg
	local hasFly = active and active.items and #active.items > 0

	if (hasFly) then
		self.flySeg = active
	end

	self.flyFrac = Lerp(math.Clamp(FrameTime() * 14, 0, 1), self.flyFrac or 0, hasFly and 1 or 0)

	local seg = self.flySeg
	if (self.flyFrac <= 0.01 or !seg or !seg.items) then return end

	local ff = self.flyFrac
	local ox = FLY_X + (1 - ff) * 26
	local top, _, n = self:FlyoutGeom(seg)

	local red = GC.colors.red
	local redLine = GC.colors.redLine
	local ink = GC.colors.ink
	local tx = GC.colors.tx
	local redMid = GC.colors.redMid

	surface.SetAlphaMultiplier(frac * ff)

	surface.SetDrawColor(red.r, red.g, red.b, 210)
	surface.DrawRect(SEG_OUTER + 14, CENTER - 1, ox - (SEG_OUTER + 14), 2)
	Diamond(ox, CENTER, 5, red)

	local headFont = GC.GetFontExact("cond", 18)
	local hy = top + FLY_HEAD_H * 0.5
	Diamond(ox + 7, hy, 6, red)
	draw.SimpleText(seg.text.." · CALL-IN", headFont, ox + 20, hy, red, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	local nameFont = GC.GetFontExact("disp", 26)
	local subFont = GC.GetFontExact("aur", 13)
	local stFont = GC.GetFontExact("cond", 15)

	local iy = top + FLY_HEAD_H + FLY_HEAD_GAP

	for i = 1, n do
		local item = seg.items[i]
		item.hover = Lerp(math.Clamp(FrameTime() * 14, 0, 1), item.hover or 0, (item == self.hoveredItem) and 1 or 0)

		local accent = item.accent or red
		local hx = ox + item.hover * 6
		local cy = iy + FLY_ITEM_H * 0.5

		local stText, stCol, enabled = item.status, item.statusColor, true
		if (item.statusFunc) then
			stText, stCol, enabled = item.statusFunc(item)
			if (enabled == nil) then
				enabled = true
			end
		end

		local dim = enabled and 1 or 0.78

		Box(hx, iy, FLY_W, FLY_ITEM_H, 4, ColMul(ink, 0.55 + 0.2 * item.hover))

		if (item.hover > 0.01) then
			Box(hx, iy, FLY_W, FLY_ITEM_H, 4, ColMul(accent, 0.12 * item.hover))
		end

		BoxOutline(hx, iy, FLY_W, FLY_ITEM_H, 4, GC.LerpColor(item.hover, redLine, accent), 2)

		local icx = hx + FLY_PAD
		BoxOutline(icx, cy - FLY_ICON * 0.5, FLY_ICON, FLY_ICON, 3, redLine, 1)
		Diamond(icx + FLY_ICON * 0.5, cy, 8, ColMul(accent, dim))

		local tX = icx + FLY_ICON + 14

		if (item.sub) then
			draw.SimpleText(item.text, nameFont, tX, cy - 9, ColMul(tx, dim), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(
				GC.AurText(tostring(item.sub):utf8upper()),
				subFont,
				tX,
				cy + 13,
				ColMul(redMid, 0.9 * dim),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		else
			draw.SimpleText(item.text, nameFont, tX, cy, ColMul(tx, dim), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		if (stText) then
			draw.SimpleText(
				tostring(stText):utf8upper(),
				stFont,
				hx + FLY_W - FLY_PAD,
				cy,
				stCol or GC.colors.green,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end

		iy = iy + FLY_ITEM_H + FLY_ITEM_GAP
	end
end

function PANEL:Paint(w, h)
	local frac = self.openFrac or 1
	if (frac <= 0.01) then return end

	local red = GC.colors.red
	local redLine = GC.colors.redLine
	local redHot = GC.colors.redHot
	local redGhost = GC.colors.redGhost
	local txDim = GC.colors.txDim
	local ink = GC.colors.ink

	if (self.bAcceptInput and self.aimX) then
		self:UpdateInput()
	end

	local rx, ry = -(self.plxX or 0) * BACK_DEPTH, -(self.plxY or 0) * BACK_DEPTH
	local lx, ly = (self.plxX or 0) * LABEL_DEPTH, (self.plxY or 0) * LABEL_DEPTH

	surface.SetAlphaMultiplier(frac)

	Disc(CENTER, CENTER, SEG_OUTER, ColMul(ink, 0.82))

	Band(CENTER, CENTER, SEG_OUTER, SEG_INNER, ColMul(red, BASE_BAND_ALPHA))

	for i = 1, #self.segments do
		local seg = self.segments[i]
		seg.hover = Lerp(math.Clamp(FrameTime() * 12, 0, 1), seg.hover or 0, (seg == self.hovered) and 1 or 0)

		if (seg.hover > 0.01) then
			HighlightArc(seg.offset, seg.angle, ColMul(seg.accent or red, HL_ALPHA * seg.hover))
		end
	end

	local count = #self.segments
	if (count > 1) then
		for i = 1, count do
			local a = math.rad(self.segments[i].offset)
			local cs, sn = math.cos(a), math.sin(a)

			surface.SetDrawColor(redLine)
			surface.DrawLine(CENTER + cs * SEG_INNER, CENTER + sn * SEG_INNER, CENTER + cs * SEG_OUTER, CENTER + sn * SEG_OUTER)
		end
	end

	RingOutline(CENTER, CENTER, SEG_OUTER, redLine, 2)
	RingOutline(CENTER, CENTER, SEG_INNER, redLine, 2)

	RingOutline(CENTER + rx, CENTER + ry, RING_GHOST, redGhost, 1)

	DashedRing(CENTER + rx, CENTER + ry, RING_R, (CurTime() * RING_SPIN) % 360, redLine)

	local nameFont = GC.GetFontExact("disp", 30)
	local descFont = GC.GetFontExact("aur", 14)

	for i = 1, #self.segments do
		local seg = self.segments[i]
		local tcx, tcy = ArchCenter(LABEL_R, seg.angle, seg.offset)
		tcx, tcy = tcx + lx, tcy + ly

		local glyphCol = GC.LerpColor(seg.hover, red, ink)
		if (seg.hover < 0.5) then
			Diamond(tcx, tcy + GLYPH_DY, GLYPH_R + 2, ColMul(redHot, 0.25 * (1 - seg.hover)))
		end
		Diamond(tcx, tcy + GLYPH_DY, GLYPH_R, glyphCol)

		local textCol = GC.LerpColor(seg.hover, txDim, ink)
		draw.SimpleText(seg.text, nameFont, tcx, tcy + NAME_DY, textCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

		if (seg.desc) then
			local descCol = GC.LerpColor(seg.hover, ColMul(GC.colors.redMid, 0.7), ColMul(ink, 0.7))
			draw.SimpleText(
				GC.AurText(tostring(seg.desc):utf8upper()),
				descFont,
				tcx,
				tcy + DESC_DY,
				descCol,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
	end

	Disc(CENTER, CENTER, HUB_R, ColMul(ink, 0.95))
	RingOutline(CENTER, CENTER, HUB_R, red, 2)

	local hubLabel = GC.GetFontExact("cond", 22)
	local hubSel = GC.GetFontExact("disp", 42)
	local hubKey = GC.GetFontExact("label", 20)

	if (self.hovered) then
		draw.SimpleText(L("wheelSelected"), hubLabel, CENTER, CENTER - 46, txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText(self.hovered.text, hubSel, CENTER, CENTER - 8, redHot, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText(L("wheelLmbSelect"), hubKey, CENTER, CENTER + 40, txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	else
		draw.SimpleText(L("wheelWheel"), hubLabel, CENTER, CENTER - 20, txDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText(
			L("wheelHoverToPick"),
			hubKey,
			CENTER,
			CENTER + 16,
			ColMul(txDim, 0.7),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	self:PaintFlyout(frac)

	surface.SetAlphaMultiplier(1)
end

vgui.Register("ixWheel", PANEL, "Panel")
