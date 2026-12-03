ix.gratua = ix.gratua or {}

local function Clamp01(x)
	return x < 0 and 0 or (x > 1 and 1 or x)
end

local function OutCubic(x)
	x = Clamp01(x)
	local i = 1 - x

	return 1 - i * i * i
end

local function OutQuint(x)
	x = Clamp01(x)
	local i = 1 - x

	return 1 - i * i * i * i * i
end

local function OutBack(x)
	x = Clamp01(x)
	local c1, c3 = 1.70158, 2.70158
	local i = x - 1

	return 1 + c3 * i * i * i + c1 * i * i
end

local function Up(s)
	return tostring(s or ""):utf8upper()
end

local function Wa(col, a)
	return Color(col.r, col.g, col.b, math.Clamp(a, 0, 255))
end

local function DrawDiamond(cx, cy, size, color)
	local h = size * 0.5

	ix.gratua.DrawPoly({
		{x = cx,     y = cy - h, u = 0, v = 0},
		{x = cx + h, y = cy,     u = 0, v = 0},
		{x = cx,     y = cy + h, u = 0, v = 0},
		{x = cx - h, y = cy,     u = 0, v = 0}
	}, color)
end

local function DrawRays(cx, cy, rIn, rOut, count, color, angleOff)
	local GC = ix.gratua
	local span = 360 / count

	for i = 0, count - 1 do
		local a1 = math.rad(angleOff + i * span)
		local a2 = math.rad(angleOff + i * span + 1.4)

		GC.DrawPoly({
			{x = cx + math.cos(a1) * rIn,  y = cy + math.sin(a1) * rIn,  u = 0, v = 0},
			{x = cx + math.cos(a1) * rOut, y = cy + math.sin(a1) * rOut, u = 0, v = 0},
			{x = cx + math.cos(a2) * rOut, y = cy + math.sin(a2) * rOut, u = 0, v = 0},
			{x = cx + math.cos(a2) * rIn,  y = cy + math.sin(a2) * rIn,  u = 0, v = 0}
		}, color)
	end
end

local function DrawHFadeBar(x, y, w, h, color, maxAlpha)
	if (w <= 0) then return end

	local slices = 64
	local sliceW = w / slices

	for i = 0, slices - 1 do
		local f = (i + 0.5) / slices
		local a
		if (f < 0.32) then
			a = f / 0.32
		elseif (f > 0.68) then
			a = (1 - f) / 0.32
		else
			a = 1
		end

		surface.SetDrawColor(color.r, color.g, color.b, maxAlpha * a)
		surface.DrawRect(x + i * sliceW, y, sliceW + 1, h)
	end
end

local function DrawSpaced(text, font, cx, cy, color, spacing)
	surface.SetFont(font)

	local chars, total = {}, 0

	for _, cp in utf8.codes(text) do
		local ch = utf8.char(cp)
		local cw = (ch == "·") and (spacing * 1.4) or (surface.GetTextSize(ch))
		chars[#chars + 1] = {ch = ch, w = cw}
		total = total + cw + spacing
	end

	total = total - spacing

	local x = cx - total * 0.5

	for _, c in ipairs(chars) do
		if (c.ch == "·") then
			DrawDiamond(x + c.w * 0.5, cy, spacing * 0.7, color)
		elseif (c.ch != " ") then
			draw.SimpleText(c.ch, font, x, cy, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		x = x + c.w + spacing
	end
end

local function ParseSub(str)
	if (!str or str == "") then return nil end

	local parts = {}

	for i, seg in ipairs(string.Explode("*", str)) do
		if (seg != "") then
			parts[#parts + 1] = {text = seg, hl = (i % 2 == 0)}
		end
	end

	return (#parts > 0) and parts or nil
end

if (ix.option) then
	ix.option.Add("gnEnabled", ix.type.bool, true, {category = "Grand Notifications"})
	ix.option.Add("gnSound", ix.type.bool, true, {category = "Grand Notifications"})
end

ix.gratua.grandPresets = {
	quest = {
		accent = "red",
		labelKey = "gcGNQuest",
		aurebesh = "CONTRACT COMPLETE",
		dotKey = "gcGNQuestDot"
	},
	level = {
		accent = "amber",
		labelKey = "gcGNLevel",
		aurebesh = "LEVEL UP",
		dotKey = "gcGNLevelDot"
	},
	codex = {
		accent = "cyan",
		labelKey = "gcGNCodex",
		aurebesh = "CODEX UNLOCKED",
		dotKey = "gcGNCodexDot"
	},
	skill = {
		accent = "green",
		labelKey = "gcGNSkill",
		aurebesh = "ABILITY UNLOCKED",
		dotKey = "gcGNSkillDot"
	},
	location = {
		accent = "purple",
		labelKey = "gcGNLocation",
		aurebesh = "NEW LOCATION",
		dotKey = "gcGNLocationDot"
	}
}

function ix.gratua.GrandDemo(kind)
	local demo = {
		quest = {
			type = "quest",
			title = L("gcGNDemoQuest"),
			sub = L("gcGNDemoQuestSub")
		},
		level = {
			type = "level",
			title = L("gcGNDemoLevel"),
			sub = L("gcGNDemoLevelSub")
		},
		codex = {
			type = "codex",
			title = L("gcGNDemoCodex"),
			sub = L("gcGNDemoCodexSub")
		},
		skill = {
			type = "skill",
			title = L("gcGNDemoSkill"),
			sub = L("gcGNDemoSkillSub")
		}
	}

	return table.Copy(demo[kind] or demo.quest)
end

local function Resolve(data)
	data = table.Copy(data or {})

	local preset = data.type and ix.gratua.grandPresets[data.type]
	if (preset) then
		data.accent = data.accent or preset.accent

		if (!data.label or data.label == "") then
			data.label = preset.labelKey and L(preset.labelKey) or ""
		end

		if (!data.aurebesh or data.aurebesh == "") then
			data.aurebesh = preset.aurebesh
		end

		if (!data.dotLabel or data.dotLabel == "") then
			data.dotLabel = preset.dotKey and L(preset.dotKey) or nil
		end
	end

	data.accent = data.accent or "red"

	return data
end

local PANEL = {}

local INTRO   = 0.45
local OUTRO   = 0.7
local RISE_PX = 18

function PANEL:Init()
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
end

function PANEL:SetData(data)
	self.data = data
	self.bornAt = CurTime()
	self.total = (data.duration and data.duration > 0) and data.duration or 6
	self.accentKey = data.accent or "red"
	self.subParts = ParseSub(data.sub)

	if (ix.option and ix.option.Get("gnSound", true) and data.sound != false) then
		surface.PlaySound(isstring(data.sound) and data.sound or "Helix.Notify")
	end

	return self
end

function PANEL:Think()
	if (!self.bornAt) then return end

	if (CurTime() - self.bornAt >= self.total) then
		local cb = self.onFinished
		self.onFinished = nil

		if (cb) then
			cb()
		end
	end
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	if (!GC or !self.data or !self.bornAt) then return end

	local c = GC.colors
	local accentInfo = GC.Accent(self.accentKey)
	local accent = accentInfo.main
	local accentGlow = accentInfo.glow or accent

	local function Sw(px) return GC.ScaleW(px) end
	local function Sh(px) return GC.ScaleH(px) end
	local function Ss(px) return GC.Scale(px) end

	local function FitPx(style, basePx, text, maxW)
		surface.SetFont(GC.GetFont(style, basePx))
		local tw = surface.GetTextSize(text)
		if (tw > maxW and tw > 0) then return math.max(8, math.floor(basePx * maxW / tw)) end

		return basePx
	end

	local age = CurTime() - self.bornAt
	local total = self.total

	local outroT = Clamp01((age - (total - OUTRO)) / OUTRO)
	local outFade = 1 - outroT
	local introFade = Clamp01(age / INTRO)
	local globalA = introFade * outFade
	local driftY = -OutQuint(outroT) * Sh(24)

	local cx = w * 0.5
	local maxW = w - Ss(80)

	do
		local bp = OutCubic(age / 0.6)
		local bandW = w * bp
		DrawHFadeBar(cx - bandW * 0.5, 0, bandW, Ss(4), accent, 0.25 * 255 * globalA)

		if (bp > 0.05) then
			GC.DrawGlow(cx - bandW * 0.5, -Ss(2), bandW, Ss(6), Wa(accentGlow, 70 * globalA), Ss(18))
		end
	end

	do
		local mp = OutCubic(age / 0.7)
		local mAlpha = mp * outFade
		local mScale = 1.06 - 0.06 * mp
		local medCY = Sh(203) + driftY

		DrawRays(
			cx,
			medCY,
			Ss(18) * mScale,
			Ss(90) * mScale,
			28,
			Wa(accent, 0.42 * 255 * mAlpha),
			CurTime() * 13
		)

		local pulse = 0.5 + 0.5 * math.sin(CurTime() * 2.2)
		GC.DrawGlowCircle(cx, medCY, Ss(150) * mScale, Wa(accentGlow, (55 + 35 * pulse) * mAlpha), Ss(22))

		GC.DrawRing(cx, medCY, Ss(67) * mScale, math.max(1, Ss(2)), Wa(accent, 230 * mAlpha), 64)
		GC.DrawRing(cx, medCY, Ss(60) * mScale, math.max(1, Ss(1)), Wa(accent, 80 * mAlpha), 64)

		local th = Ss(54) * mScale
		local tw = th * 120 / 90
	end

	do
		local rp = OutCubic((age - 0.05) / 0.6)
		local ra = Clamp01((age - 0.05) / 0.35) * outFade
		local rulesY = Sh(316) + driftY
		local segLen = Sw(300) * rp
		local segH = math.max(1, Ss(2))
		local cgap = Sw(18)

		surface.SetDrawColor(accent.r, accent.g, accent.b, 220 * ra)
		surface.DrawRect(cx - cgap - segLen, rulesY - segH * 0.5, segLen, segH)
		surface.DrawRect(cx + cgap, rulesY - segH * 0.5, segLen, segH)

		local da = Clamp01((age - 0.1) / 0.35) * outFade
		local dia = Ss(14) * math.Clamp(OutBack((age - 0.1) / 0.6), 0, 1.12)
		GC.DrawGlow(cx - dia * 0.5, rulesY - dia * 0.5, dia, dia, Wa(accentGlow, 35 * da), Ss(12))
		DrawDiamond(cx, rulesY, dia, Wa(accent, 235 * da))
	end

	local function Rise(refY, delay)
		local p = OutCubic((age - delay) / 0.6)
		return refY + (1 - p) * Sh(RISE_PX) + driftY, p * outFade
	end

	do
		local y, a = Rise(Sh(372), 0.12)
		local label = Up(self.data.label)
		local px = FitPx("disp", 74, label, maxW)
		GC.DrawGlowText(
			label,
			GC.GetFont("disp", px),
			GC.GetFont("disp", px, 40),
			cx,
			y,
			Wa(accent, 255 * a),
			Wa(accentGlow, 230 * a),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	if (self.data.aurebesh and self.data.aurebesh != "") then
		local y, a = Rise(Sh(426), 0.2)
		DrawSpaced(GC.AurText(Up(self.data.aurebesh)), GC.GetFont("aur", 21), cx, y, Wa(accent, 205 * a), Ss(7))
	end

	if (self.data.title and self.data.title != "") then
		local y, a = Rise(Sh(470), 0.3)
		GC.DrawText(
			self.data.title,
			GC.GetFont("val", FitPx("val", 34, self.data.title, maxW)),
			cx,
			y,
			Wa(c.tx, 255 * a),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	if (self.subParts) then
		local y, a = Rise(Sh(506), 0.4)
		local joined = ""

		for _, p in ipairs(self.subParts) do
			joined = joined..Up(p.text)
		end

		local f = GC.GetFont("val", FitPx("val", 18, joined, maxW))
		surface.SetFont(f)

		local diaS, diaGap, total2 = Ss(7), Ss(11), 0

		for _, p in ipairs(self.subParts) do
			total2 = total2 + surface.GetTextSize(Up(p.text))
		end

		total2 = total2 + diaS + diaGap

		local x = cx - total2 * 0.5
		DrawDiamond(x + diaS * 0.5, y, diaS, Wa(accent, 235 * a))
		x = x + diaS + diaGap

		for _, p in ipairs(self.subParts) do
			local t = Up(p.text)

			draw.SimpleText(
				t,
				f,
				x,
				y,
				Wa(p.hl and accent or c.txDim, 255 * a),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			x = x + surface.GetTextSize(t)
		end
	end
end

vgui.Register("ixGratuaGrandNotice", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	self:SetDrawOnTop(true)

	self.playlist = {}
	self.index = 0
	self.dotsAlpha = 0
end

function PANEL:Queue(data)
	if (!IsValid(self.current) and self.index >= #self.playlist) then
		self.playlist = {}
		self.index = 0
	end

	self.playlist[#self.playlist + 1] = data

	if (!IsValid(self.current)) then
		self:Advance()
	end

	return data
end

function PANEL:Advance()
	local nextData = self.playlist[self.index + 1]
	if (!nextData) then
		self.current = nil

		return
	end

	if (IsValid(ix.gui.characterMenu) and !ix.gui.characterMenu.bClosing) then
		timer.Simple(0.5, function()
			if (IsValid(self) and !IsValid(self.current)) then
				self:Advance()
			end
		end)

		return
	end

	self.index = self.index + 1

	local notice = self:Add("ixGratuaGrandNotice")
	notice:SetSize(ScrW(), ScrH())
	notice:SetPos(0, 0)
	notice.manager = self
	notice:SetData(nextData)
	notice.onFinished = function()
		if (IsValid(notice)) then
			notice:Remove()
		end

		self:Advance()
	end

	self.current = notice
end

function PANEL:Clear()
	if (IsValid(self.current)) then
		self.current:Remove()
	end

	self.current = nil
	self.playlist = {}
	self.index = 0
end

function PANEL:Think()
	if (self:GetWide() != ScrW() or self:GetTall() != ScrH()) then
		self:SetSize(ScrW(), ScrH())
	end

	local target = (IsValid(self.current) and #self.playlist > 1) and 255 or 0
	self.dotsAlpha = ix.gratua.Approach(self.dotsAlpha, target, 8)
end

function PANEL:PaintOver(w, h)
	local GC = ix.gratua
	if (!GC) then return end

	local alpha = self.dotsAlpha or 0
	if (alpha < 2 or #self.playlist < 2) then return end

	local font = GC.GetFont("label", 12)
	surface.SetFont(font)

	local diaS, pad, itemGap = GC.Scale(9), GC.Scale(10), GC.Scale(28)

	local caps, widths, total = {}, {}, 0

	for i, it in ipairs(self.playlist) do
		caps[i] = Up(it.dotLabel or "")
		widths[i] = (caps[i] != "") and surface.GetTextSize(caps[i]) or 0
		total = total + diaS + ((caps[i] != "") and (pad + widths[i]) or 0)
	end

	total = total + itemGap * (#self.playlist - 1)

	local x = w * 0.5 - total * 0.5
	local y = GC.ScaleH(952)

	for i, it in ipairs(self.playlist) do
		local accent = GC.Accent(it.accent or "red").main
		local active = (i == self.index)
		local da = (active and 1 or 0.4) * (alpha / 255)

		DrawDiamond(x + diaS * 0.5, y, diaS, Wa(accent, 255 * da))
		x = x + diaS

		if (caps[i] != "") then
			x = x + pad

			draw.SimpleText(
				caps[i],
				font,
				x,
				y,
				Wa(GC.colors.txFaint, 255 * (active and 1 or 0.7) * (alpha / 255)),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			x = x + widths[i]
		end

		x = x + itemGap
	end
end

vgui.Register("ixGratuaGrandNoticeManager", PANEL, "EditablePanel")

function ix.gratua.GetGrandManager()
	if (!IsValid(ix.gui.gratuaGrand)) then
		ix.gui.gratuaGrand = vgui.Create("ixGratuaGrandNoticeManager")
	end

	return ix.gui.gratuaGrand
end

function ix.gratua.GrandNotify(data)
	if (ix.option and !ix.option.Get("gnEnabled", true)) then return end

	local mgr = ix.gratua.GetGrandManager()
	if (!IsValid(mgr)) then return end

	return mgr:Queue(Resolve(data))
end

function ix.gratua.GrandClear()
	if (IsValid(ix.gui.gratuaGrand)) then
		ix.gui.gratuaGrand:Clear()
	end
end

net.Receive("ixGratuaGrandNotify", function()
	local data = {}
	data.type = net.ReadString()
	data.accent = net.ReadString()
	data.label = net.ReadString()
	data.aurebesh = net.ReadString()
	data.title = net.ReadString()
	data.sub = net.ReadString()
	data.dotLabel = net.ReadString()
	data.duration = net.ReadFloat()

	for k, v in pairs(data) do
		if (v == "") then
			data[k] = nil
		end
	end

	ix.gratua.GrandNotify(data)
end)

concommand.Add("gratua_grandnotify", function(_, _, args)
	local kind = args[1]

	if (kind and ix.gratua.grandPresets[kind]) then
		ix.gratua.GrandNotify(ix.gratua.GrandDemo(kind))
	else
		for _, k in ipairs({"quest", "level", "codex", "skill"}) do
			ix.gratua.GrandNotify(ix.gratua.GrandDemo(k))
		end
	end
end)

if (IsValid(ix.gui.gratuaGrand)) then
	ix.gui.gratuaGrand:Remove()
end

ix.gui.gratuaGrand = vgui.Create("ixGratuaGrandNoticeManager")
