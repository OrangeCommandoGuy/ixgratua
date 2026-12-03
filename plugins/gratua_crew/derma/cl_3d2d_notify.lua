DEFINE_BASECLASS("ix3D2DObject")

local GC = ix.gratua

local U = 3.6
local FONT_SCALE = 2.5

local PW_D, PH_D = 660, 232

local LEFT_D  = 34
local RIGHT_D = 20
local TOP_D   = 16
local GAP_X_D = 16
local GAP_Y_D = 5
local PADV_D  = 7
local DIAM_D  = 13
local RAIL_DX = 22
local SLIDE_D = 16

local TAG_PX       = 16
local MSG_PX       = 25
local MSG_FRESH_PX = 27
local SEQ_PX       = 12

local LIFETIME  = 10
local INTRO     = 0.45
local OUTRO     = 0.55
local MAX_LINES = 5
local HARD_MAX  = 9

local ADD_SOUND = "hfg/interface/sub_select.mp3"

local CEN, LFT, RGT = TEXT_ALIGN_CENTER, TEXT_ALIGN_LEFT, TEXT_ALIGN_RIGHT

local PRESETS = {
	system    = {accent = "red",   labelKey = "gcNotifSystem"},
	alert     = {hot = true,       labelKey = "gcNotifAlert"},
	credits   = {accent = "amber", labelKey = "gcNotifCredits"},
	comms     = {accent = "cyan",  labelKey = "gcNotifComms"},
	objective = {accent = "green", labelKey = "gcNotifObjective"},
	loot      = {tone = "tx",      labelKey = "gcNotifLoot"}
}

local DEFAULT_CAT = "system"

local AGE_OPACITY = {[0] = 1, [1] = 1, [2] = 0.92, [3] = 0.74, [4] = 0.56, [5] = 0.4}

local function AgeMul(idx)
	return AGE_OPACITY[idx] or 0.4
end

local function Ux(px)
	return px * U
end

local function Ca(c, m)
	return Color(c.r, c.g, c.b, math.Clamp((c.a or 255) * m, 0, 255))
end

local function Clamp01(x)
	return x < 0 and 0 or (x > 1 and 1 or x)
end

local function Approach(cur, tgt, spd)
	return cur and Lerp(math.Clamp(FrameTime() * spd, 0, 1), cur, tgt) or tgt
end

local function CatColor(preset)
	if (preset.tone) then return GC.colors[preset.tone] or GC.colors.tx end
	if (preset.hot) then return GC.colors.redHot end
	return GC.Accent(preset.accent or "red").main
end

local fontCache = {}

local function FontFor(style, designPx)
	local px = math.max(1, math.Round(designPx * FONT_SCALE))
	local key = style.."_"..px
	if (fontCache[key]) then return fontCache[key] end

	local def = GC.fontStyles[style] or GC.fontStyles.cond
	local name = "ixGCNotify_"..key
	surface.CreateFont(name, {
		font = def.font,
		extended = true,
		size = px,
		weight = def.weight,
		antialias = true,
		italic = def.italic or false
	})

	fontCache[key] = name

	return name
end

local function TextHeight(font)
	surface.SetFont(font)
	local _, th = surface.GetTextSize(L("crewAya"))

	return th
end

local function ShadowText(text, font, x, y, color, ax, ay)
	draw.SimpleText(text, font, x + U, y + U, Ca(GC.colors.ink, (color.a or 255) * 0.85), ax, ay)

	return draw.SimpleText(text, font, x, y, color, ax, ay)
end

local function Diamond(cx, cy, size, col)
	local hh = size * 0.5
	GC.DrawPoly({
		{x = cx,      y = cy - hh, u = 0, v = 0},
		{x = cx + hh, y = cy,      u = 0, v = 0},
		{x = cx,      y = cy + hh, u = 0, v = 0},
		{x = cx - hh, y = cy,      u = 0, v = 0}
	}, col)
end

local PANEL = {}

function PANEL:Init()
	self:Initialize()
end

function PANEL:Initialize()
	self:Baseclass_Init()

	if (IsValid(ix.gui.gcNotify)) then
		ix.gui.gcNotify:Remove()
	end

	ix.gui.gcNotify = self

	self:SetSize(math.ceil(PW_D * U), math.ceil(PH_D * U))
	self:Stop()
	self:SetAlpha(255)

	self.bGhostTrack = true
	self.lines = {}
	self.maxLines = MAX_LINES
end

function PANEL:GetGhostFocus()
	return Ux(PW_D * 0.3), (TOP_D + 55) * U
end

function PANEL:AddLine(text, category)
	text = tostring(text or ""):Trim()
	if (text == "") then return end

	local preset = PRESETS[category] or PRESETS[DEFAULT_CAT]
	self.seq = (self.seq or math.random(24, 200)) + math.random(4, 24)
	self.lines[#self.lines + 1] = {
		text = text,
		preset = preset,
		tag = L(preset.labelKey):utf8upper(),
		seq = ("0x%02X"):format(self.seq % 256),
		born = CurTime(),
		fade = nil,
		y = nil
	}

	surface.PlaySound(ADD_SOUND)
end

function PANEL:UpdateLines()
	local lines = self.lines
	local now = CurTime()

	for i = 1, #lines do
		local ln = lines[i]
		if (!ln.fade and now - ln.born >= LIFETIME) then
			ln.fade = now
		end
	end

	local live = 0

	for i = #lines, 1, -1 do
		if (!lines[i].fade) then
			live = live + 1

			if (live > self.maxLines) then
				lines[i].fade = now
			end
		end
	end

	for i = #lines, 1, -1 do
		local ln = lines[i]
		if (ln.fade and now - ln.fade >= OUTRO) then
			table.remove(lines, i)
		end
	end

	while (#lines > HARD_MAX) do
		table.remove(lines, 1)
	end
end

function PANEL:Think()
	if (!IsValid(LocalPlayer())) then return end

	self:UpdateLines()
end

function PANEL:MeasureLine(ln, tagFont, seqFont, tagX, rightPanel)
	if (!ln._tagW) then
		surface.SetFont(tagFont)
		ln._tagW = surface.GetTextSize(ln.tag)

		surface.SetFont(seqFont)
		ln._seqText = GC.AurText(ln.seq)
		ln._seqW = surface.GetTextSize(ln._seqText)
	end

	if (ln._wrapFresh != ln._fresh) then
		ln._wrapFresh = ln._fresh

		local msgFont = FontFor(ln._fresh and "val" or "cond", ln._fresh and MSG_FRESH_PX or MSG_PX)
		local msgX = tagX + ln._tagW + GAP_X_D * U
		local msgMaxW = (rightPanel - ln._seqW - GAP_X_D * U) - msgX

		ln._msgFont = msgFont
		ln._msgX = msgX
		ln._msgLineH = TextHeight(msgFont)
		ln._msgLines = GC.WrapText(ln.text, msgFont, math.max(Ux(80), msgMaxW))
	end

	ln._rowH = #ln._msgLines * ln._msgLineH + PADV_D * U * 2
end

function PANEL:Paint(w, h)
	if (!ix.gratua or !GC) then return end
	if (!IsValid(LocalPlayer())) then return end

	local lines = self.lines
	local n = #lines
	if (n == 0) then return end

	local gAlpha = self.ghostAlpha or 1
	if (gAlpha <= 0.004) then return end

	local now = CurTime()
	local leftPanel = Ux(LEFT_D)
	local rightPanel = Ux(PW_D - RIGHT_D)
	local tagX = leftPanel + (DIAM_D + GAP_X_D) * U
	local tagFont = FontFor("label", TAG_PX)
	local seqFont = FontFor("aur", SEQ_PX)

	local top = TOP_D * U

	for i = 1, n do
		local ln = lines[i]
		ln._fresh = (i == n)
		self:MeasureLine(ln, tagFont, seqFont, tagX, rightPanel)
		ln.y = Approach(ln.y, top, 14)
		top = top + ln._rowH + GAP_Y_D * U
	end

	self.shaderMaskTime = now
	self:PaintLines(gAlpha, now)
end

function PANEL:ShouldDrawShaderMask()
	return #self.lines > 0 and (self.ghostAlpha or 1) * self:GetAlpha() > ix.shadermask.MIN_ALPHA
end

function PANEL:PaintShaderMask()
	if (!self.shaderMaskTime or #self.lines == 0) then return end

	self:PaintLines((self.ghostAlpha or 1) * surface.GetAlphaMultiplier(), self.shaderMaskTime)
end

function PANEL:PaintLines(alpha, now)
	local lines = self.lines
	local n = #lines
	local drift = math.sin(now * 0.8976) * (6 * U)
	local leftPanel = Ux(LEFT_D)
	local rightPanel = Ux(PW_D - RIGHT_D)
	local diamCX = leftPanel + DIAM_D * U * 0.5
	local tagX = leftPanel + (DIAM_D + GAP_X_D) * U
	local tagFont = FontFor("label", TAG_PX)
	local seqFont = FontFor("aur", SEQ_PX)
	local multiplier = surface.GetAlphaMultiplier()

	surface.SetAlphaMultiplier(alpha)

	local railTop = lines[1].y + drift + 4 * U
	local railBot = lines[n].y + lines[n]._rowH + drift - 4 * U
	if (railBot > railTop) then
		surface.SetDrawColor(Ca(GC.colors.redLine, 0.6))
		surface.DrawRect(Ux(LEFT_D - RAIL_DX), railTop, math.max(1, U), railBot - railTop)
	end

	for i = 1, n do
		local ln = lines[i]
		local introFade = Clamp01((now - ln.born) / INTRO)
		introFade = 1 - (1 - introFade) * (1 - introFade)

		local outFade = ln.fade and (1 - Clamp01((now - ln.fade) / OUTRO)) or 1
		local a = introFade * outFade * AgeMul(n - i)

		if (a > 0.004) then
			local color = CatColor(ln.preset)
			local slide = (1 - introFade) * SLIDE_D * U
			local cy = ln.y + drift + ln._rowH * 0.5

			GC.DrawGlowCircle(diamCX - slide, cy, DIAM_D * U * 1.6, Ca(color, a * 0.5), 5 * U)
			Diamond(diamCX - slide, cy, DIAM_D * U, Ca(color, a))

			ShadowText(ln.tag, tagFont, tagX - slide, cy, Ca(color, a), LFT, CEN)

			draw.SimpleText(
				ln._seqText,
				seqFont,
				rightPanel - slide,
				cy,
				Ca(GC.colors.txFaint, a * 0.7),
				RGT,
				CEN
			)

			local count = #ln._msgLines
			local lineY = cy - (count - 1) * ln._msgLineH * 0.5

			for k = 1, count do
				ShadowText(
					ln._msgLines[k],
					ln._msgFont,
					ln._msgX - slide,
					lineY,
					Ca(GC.colors.tx, a),
					LFT,
					CEN
				)
				lineY = lineY + ln._msgLineH
			end
		end
	end

	surface.SetAlphaMultiplier(multiplier)
end

vgui.Register("ixGCNotify", PANEL, "ix3D2DObject")
