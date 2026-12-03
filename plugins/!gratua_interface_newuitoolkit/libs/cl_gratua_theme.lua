ix.gratua = ix.gratua or {}

ix.gratua.colors = ix.gratua.colors or {}
ix.gratua.accents = ix.gratua.accents or {}
ix.gratua.cats = ix.gratua.cats or {}

local function Assign(target, values)
	for k in pairs(target) do
		target[k] = nil
	end

	for k, v in pairs(values) do
		target[k] = v
	end
end

function ix.gratua.BuildTheme()
	local c = {
		bg       = Color(10, 8, 7),
		bg1      = Color(13, 11, 10),
		bg2      = Color(18, 14, 13),
		ink      = Color(6, 5, 4),

		surface    = Color(14, 11, 10),
		surfaceTop = Color(18, 14, 13),
		surfaceBot = Color(9, 7, 6),
		well       = Color(8, 6, 5),

		red      = Color(223, 62, 50),
		redHot   = Color(255, 77, 61),
		redMid   = Color(178, 42, 33),
		redDim   = Color(201, 50, 35),
		redLine  = Color(223, 62, 50, 87),
		redGhost = Color(223, 62, 50, 26),
		redGlow  = Color(255, 77, 61, 140),

		amber     = Color(244, 163, 42),
		amberDim  = Color(244, 163, 42, 77),
		amberGhost = Color(244, 163, 42, 20),
		cyan      = Color(47, 195, 214),
		cyanDim   = Color(47, 195, 214, 77),
		cyanGhost = Color(47, 195, 214, 20),
		green     = Color(95, 201, 76),
		greenDim  = Color(95, 201, 76, 77),
		greenGhost = Color(95, 201, 76, 20),
		purple    = Color(176, 106, 224),
		purpleDim = Color(176, 106, 224, 77),

		hot        = Color(255, 125, 46),
		hotDim     = Color(255, 125, 46, 77),
		hotGhost   = Color(255, 125, 46, 20),
		hotGlow    = Color(255, 125, 46, 128),
		violet     = Color(167, 121, 232),
		violetDim  = Color(167, 121, 232, 77),
		violetGhost = Color(167, 121, 232, 20),

		tx       = Color(242, 221, 214),
		txEntry  = Color(212, 187, 178),
		txDim    = Color(169, 137, 127),
		txFaint  = Color(126, 100, 92)
	}

	hook.Run("GratuaThemeAdjust", c)

	c.lineRest = c.lineRest or Color(c.red.r, c.red.g, c.red.b, 160)
	c.lineHover = c.lineHover or Color(c.red.r, c.red.g, c.red.b, 255)

	Assign(ix.gratua.colors, c)

	Assign(ix.gratua.accents, {
		red = {
			main = c.red,
			dim = c.redLine,
			ghost = c.redGhost,
			glow = c.redGlow
		},
		green = {
			main = c.green,
			dim = c.greenDim,
			ghost = c.greenGhost,
			glow = c.greenDim
		},
		cyan = {
			main = c.cyan,
			dim = c.cyanDim,
			ghost = c.cyanGhost,
			glow = c.cyanDim
		},
		amber = {
			main = c.amber,
			dim = c.amberDim,
			ghost = c.amberGhost,
			glow = c.amberDim
		},
		purple = {
			main = c.purple,
			dim = c.purpleDim,
			ghost = c.violetGhost,
			glow = c.purpleDim
		},
		hot = {
			main = c.hot,
			dim = c.hotDim,
			ghost = c.hotGhost,
			glow = c.hotGlow
		},
		violet = {
			main = c.violet,
			dim = c.violetDim,
			ghost = c.violetGhost,
			glow = c.violetDim
		}
	})

	Assign(ix.gratua.cats, {
		spawn  = ix.gratua.accents.green,
		flow   = ix.gratua.accents.red,
		map    = ix.gratua.accents.cyan,
		player = ix.gratua.accents.hot,
		scene  = ix.gratua.accents.violet,
		none = {
			main = c.txDim,
			dim = c.redGhost,
			ghost = Color(c.txDim.r, c.txDim.g, c.txDim.b, 15),
			glow = Color(0, 0, 0, 0)
		}
	})

	hook.Run("GratuaThemeChanged")
end

function ix.gratua.ReloadTheme()
	ix.gratua.BuildTheme()
end

ix.gratua.BuildTheme()

hook.Add("InitializedPlugins", "ixGratuaTheme", function()
	ix.gratua.ReloadTheme()
end)

function ix.gratua.Accent(key)
	return ix.gratua.accents[key] or ix.gratua.accents.red
end

function ix.gratua.Cat(key)
	return ix.gratua.cats[key] or ix.gratua.cats.none
end

function ix.gratua.WithAlpha(color, alpha)
	return Color(color.r, color.g, color.b, alpha)
end

function ix.gratua.LerpColor(t, a, b)
	return Color(
		Lerp(t, a.r, b.r),
		Lerp(t, a.g, b.g),
		Lerp(t, a.b, b.b),
		Lerp(t, a.a or 255, b.a or 255)
	)
end

function ix.gratua.Approach(current, target, speed)
	return Lerp(1 - math.exp(-(speed or ix.gratua.HOVER_SPEED) * FrameTime()), current or 0, target)
end

ix.gratua.SHADOW = {
	control = {
		alpha = 90,
		spread = 10,
		accent = 70
	},
	rest = {
		alpha = 110,
		spread = 14,
		accent = 50
	},
	raised = {
		alpha = 150,
		spread = 22,
		accent = 60
	},
	overlay = {
		alpha = 190,
		spread = 34,
		accent = 75
	}
}

local REF_W, REF_H = 1920, 1080

function ix.gratua.Scale(px)
	if (ix.gratua.static3D2D) then return px end
	return px * math.min(ScrW() / REF_W, ScrH() / REF_H)
end

function ix.gratua.ScaleW(px)
	if (ix.gratua.static3D2D) then return px end
	return px / REF_W * ScrW()
end

function ix.gratua.ScaleH(px)
	if (ix.gratua.static3D2D) then return px end
	return px / REF_H * ScrH()
end

function ix.gratua.FracW(f)
	return f * ScrW()
end

function ix.gratua.FracH(f)
	return f * ScrH()
end

local function RefBox(a, b, c, d)
	if (b == nil) then
		b, c, d = a, a, a
	elseif (c == nil) then
		c, d = a, b
	end

	return ix.gratua.Scale(a), ix.gratua.Scale(b), ix.gratua.Scale(c), ix.gratua.Scale(d)
end

function ix.gratua.DockMargin(pnl, a, b, c, d)
	pnl:DockMargin(RefBox(a, b, c, d))

	return pnl
end

function ix.gratua.DockPadding(pnl, a, b, c, d)
	pnl:DockPadding(RefBox(a, b, c, d))

	return pnl
end

local function FontAvailable(family)
	local sample = "Проверка WIDTH 0123"
	local probeName = "ixGratuaFontProbe_"..family:gsub("%W", "")

	surface.CreateFont(probeName, {
		font = family,
		size = 32,
		weight = 600,
		extended = true,
		antialias = true
	})
	surface.CreateFont("ixGratuaFontProbeSentinel", {
		font = "ixGratuaNoSuchFont",
		size = 32,
		weight = 600,
		extended = true,
		antialias = true
	})

	surface.SetFont(probeName)
	local w = surface.GetTextSize(sample)

	surface.SetFont("ixGratuaFontProbeSentinel")
	local sentinel = surface.GetTextSize(sample)

	return w > 0 and w != sentinel
end

local family = "Tahoma"

for _, candidate in ipairs({"Sofia Sans", "Roboto"}) do
	if (FontAvailable(candidate)) then
		family = candidate
		break
	end
end

local aurFamily = FontAvailable("Aurebesh") and "Aurebesh" or family

ix.gratua.fontFamily = family

ix.gratua.fontStyles = {
	disp = {font = family, weight = 900},
	label = {font = family, weight = 800},
	cond = {font = family, weight = 600},
	body = {font = family, weight = 400},
	sub  = {font = family, weight = 600},
	val  = {font = family, weight = 700},
	aur  = {font = aurFamily, weight = 600},
	dispItalic = {font = family, weight = 900, italic = true}
}

ix.gratua.fontCache = {}
ix.gratua.aurFonts = ix.gratua.aurFonts or {}

function ix.gratua.GetFont(style, px, blur, scan)
	local scaled = math.max(1, math.Round(ix.gratua.Scale(px)))
	local b = blur and math.Clamp(math.Round(ix.gratua.Scale(blur)), 1, 8) or 0
	local s = scan and math.max(2, math.Round(scan)) or 0
	local key = style.."_"..scaled..(b > 0 and ("_b"..b) or "")..(s > 0 and ("_s"..s) or "")
	local cached = ix.gratua.fontCache[key]

	if (cached) then
		return cached
	end

	local def = ix.gratua.fontStyles[style] or ix.gratua.fontStyles.cond
	local name = "ixGratuaFont_"..key

	surface.CreateFont(name, {
		font = def.font,
		extended = true,
		size = scaled,
		weight = def.weight,
		antialias = true,
		italic = def.italic or false,
		blursize = b > 0 and b or nil,
		scanlines = s > 0 and s or nil
	})

	ix.gratua.fontCache[key] = name

	if (style == "aur") then
		ix.gratua.aurFonts[name] = true
	end

	return name
end

function ix.gratua.FitNotch(w, h, n)
	if (!n) then return nil end

	local tl = math.max(0, n.tl or 0)
	local tr = math.max(0, n.tr or 0)
	local br = math.max(0, n.br or 0)
	local bl = math.max(0, n.bl or 0)
	local width = math.max(tl + tr, bl + br)
	local height = math.max(tl + bl, tr + br)
	local largest = math.max(tl, tr, br, bl)
	local factor = math.min(
		1,
		width > 0 and math.max(0, w) / width or 1,
		height > 0 and math.max(0, h) / height or 1,
		largest > 0 and math.max(0, math.min(w, h)) * 0.5 / largest or 1
	)

	return {tl = tl * factor, tr = tr * factor, br = br * factor, bl = bl * factor}
end

local VERTEX_EPSILON = 0.00001

function ix.gratua.NotchedPoly(x, y, w, h, n)
	if (w <= 0 or h <= 0) then return {} end

	n = ix.gratua.FitNotch(w, h, n)
	local tl = n and n.tl or 0
	local tr = n and n.tr or 0
	local br = n and n.br or 0
	local bl = n and n.bl or 0

	local verts = {}
	local function Add(px, py)
		local previous = verts[#verts]
		if (previous and math.abs(previous.x - px) <= VERTEX_EPSILON
			and math.abs(previous.y - py) <= VERTEX_EPSILON) then return end

		verts[#verts + 1] = {x = px, y = py, u = 0, v = 0}
	end

	if (tl > 0) then
		Add(x + tl, y)
	else
		Add(x, y)
	end

	if (tr > 0) then
		Add(x + w - tr, y)
		Add(x + w, y + tr)
	else
		Add(x + w, y)
	end

	if (br > 0) then
		Add(x + w, y + h - br)
		Add(x + w - br, y + h)
	else
		Add(x + w, y + h)
	end

	if (bl > 0) then
		Add(x + bl, y + h)
		Add(x, y + h - bl)
	else
		Add(x, y + h)
	end

	if (tl > 0) then
		Add(x, y + tl)
	end

	return verts
end

function ix.gratua.Notch(size, corners)
	corners = corners or "all"

	if (corners == "all") then
		return {tl = size, tr = size, br = size, bl = size}
	end

	local n = {}
	if (corners:find("tl")) then
		n.tl = size
	end

	if (corners:find("tr")) then
		n.tr = size
	end

	if (corners:find("br")) then
		n.br = size
	end

	if (corners:find("bl")) then
		n.bl = size
	end

	return n
end

function ix.gratua.ScaleNotch(n)
	if (!n) then return nil end

	return {
		tl = n.tl and ix.gratua.Scale(n.tl) or nil,
		tr = n.tr and ix.gratua.Scale(n.tr) or nil,
		br = n.br and ix.gratua.Scale(n.br) or nil,
		bl = n.bl and ix.gratua.Scale(n.bl) or nil
	}
end

local translit = {
	["а"]="a",
	["б"]="b",
	["в"]="v",
	["г"]="g",
	["д"]="d",
	["е"]="e",
	["ё"]="e",
	["ж"]="zh",
	["з"]="z",
	["и"]="i",
	["й"]="y",
	["к"]="k",
	["л"]="l",
	["м"]="m",
	["н"]="n",
	["о"]="o",
	["п"]="p",
	["р"]="r",
	["с"]="s",
	["т"]="t",
	["у"]="u",
	["ф"]="f",
	["х"]="h",
	["ц"]="c",
	["ч"]="ch",
	["ш"]="sh",
	["щ"]="sch",
	["ъ"]="",
	["ы"]="y",
	["ь"]="",
	["э"]="e",
	["ю"]="yu",
	["я"]="ya"
}

function ix.gratua.Codeify(text, length, fallback)
	length = length or 4
	local out = {}

	for _, cp in utf8.codes(tostring(text or ""):utf8lower()) do
		local ch = utf8.char(cp)
		local mapped = translit[ch]

		if (mapped) then
			out[#out + 1] = mapped
		elseif (#ch == 1 and ch:match("%w")) then
			out[#out + 1] = ch
		end
	end

	local code = table.concat(out):upper()
	if (code == "") then
		code = tostring(fallback or "")
	end

	return code:sub(1, length)
end

function ix.gratua.Clamp(value, low, high)
	if (value < low) then
		return low
	elseif (value > high) then
		return high
	end

	return value
end

local Clamp = ix.gratua.Clamp

ix.gratua.HOVER_SPEED = 12

ix.gratua.HOVER_SPEED_FAST = 22
ix.gratua.PRESS_SPEED = 22

function ix.gratua.CursorOver(panel)
	local seen = panel.ixCursorIn

	if (seen != nil) then
		return seen
	end

	return panel:IsHovered()
end

function ix.gratua.TrackCursor(panel)
	local enter, exit = panel.OnCursorEntered, panel.OnCursorExited

	panel.OnCursorEntered = function(self, ...)
		self.ixCursorIn = true

		if (enter) then
			return enter(self, ...)
		end
	end

	panel.OnCursorExited = function(self, ...)
		self.ixCursorIn = false

		if (exit) then
			return exit(self, ...)
		end
	end

	return panel
end

function ix.gratua.Anim(panel, key, target, speed)
	local store = panel.ixAnim

	if (!store) then
		store = {}
		panel.ixAnim = store
	end

	local current = store[key]

	if (current == nil) then
		store[key] = target

		return target
	end

	current = Lerp(1 - math.exp(-(speed or ix.gratua.HOVER_SPEED_FAST) * FrameTime()), current, target)

	if (math.abs(current - target) < 0.001) then
		current = target
	end

	store[key] = current

	return current
end

function ix.gratua.Age(panel)
	if (!panel.ixBorn) then
		panel.ixBorn = SysTime()
	end

	return SysTime() - panel.ixBorn
end

local lastHoverFrame, lastPressFrame = -1, -1

function ix.gratua.PlayHover()
	if (FrameNumber() == lastHoverFrame) then return end
	lastHoverFrame = FrameNumber()
	EmitSound("gratua/bank/cyberpunk/ui_menu_hover.wav", Vector(), -2, CHAN_AUTO, 0.2, 75, 0, math.random(90, 110))
end

function ix.gratua.PlayPress()
	if (FrameNumber() == lastPressFrame) then return end
	lastPressFrame = FrameNumber()
	EmitSound("gratua/bank/elysium/switch-0"..math.random(1, 4)..".wav", Vector(), -2, CHAN_AUTO, 1, 75, 0, math.random(90, 110))
end

local function FocusRoot(pnl)
	local root = pnl
	local depth = 0

	while (depth < 60) do
		local parent = root:GetParent()
		if (!IsValid(parent) or parent == root or (vgui.GetWorldPanel and parent == vgui.GetWorldPanel())) then break end
		root = parent
		depth = depth + 1
	end

	return root
end

local function CollectFocusable(pnl, out)
	local children = pnl:GetChildren()
	if (!istable(children)) then return end

	for _, child in ipairs(children) do
		if (IsValid(child) and child:IsVisible()) then
			if (child.ixFocusable and child.IsEnabled and child:IsEnabled() != false) then
				out[#out + 1] = child
			end
			CollectFocusable(child, out)
		end
	end
end

function ix.gratua.FocusMove(current, dir)
	local list = {}
	CollectFocusable(FocusRoot(current), list)
	if (#list == 0) then return end

	table.sort(list, function(a, b)
		local ax, ay = a:LocalToScreen(0, 0)
		local bx, by = b:LocalToScreen(0, 0)
		if (ay != by) then return ay < by end
		return ax < bx
	end)

	local idx = 0
	for i, pnl in ipairs(list) do
		if (pnl == current) then
			idx = i
			break
		end
	end

	local target = list[(idx - 1 + dir) % #list + 1]

	if (IsValid(target)) then
		target.ixFocusByMouse = nil
		target:SetKeyboardInputEnabled(true)
		target:RequestFocus()
	end
end

function ix.gratua.Focusable(PANEL)
	PANEL.ixFocusable = true

	local pressOld = PANEL.OnMousePressed
	function PANEL:OnMousePressed(code)
		self.ixFocusByMouse = true
		self:SetKeyboardInputEnabled(true)
		self:RequestFocus()

		if (pressOld) then
			pressOld(self, code)
		end
	end

	local keyOld = PANEL.OnKeyCodePressed
	function PANEL:OnKeyCodePressed(key)
		if (key == KEY_ENTER or key == KEY_PAD_ENTER or key == KEY_SPACE) then
			local byMouse = self.ixFocusByMouse
			self:OnMousePressed(MOUSE_LEFT)
			self:OnMouseReleased(MOUSE_LEFT)
			self.ixFocusByMouse = byMouse

			return true
		end

		if (key == KEY_TAB) then
			ix.gratua.FocusMove(self, input.IsKeyDown(KEY_LSHIFT) and -1 or 1)

			return true
		end

		if (keyOld) then return keyOld(self, key) end
	end

	local overOld = PANEL.PaintOver
	function PANEL:PaintOver(w, h)
		if (overOld) then
			overOld(self, w, h)
		end

		if (self:HasFocus() and !self.ixFocusByMouse) then
			local GC = ix.gratua
			local notch
			if (isfunction(self.SafeNotch)) then
				notch = self:SafeNotch(h)
			elseif (isfunction(self.GetNotch)) then
				notch = self:GetNotch()
			end

			GC.DrawNotchedBorder(0, 0, w, h, GC.colors.lineHover, math.max(1, GC.Scale(1)), notch)
			GC.DrawStateGlow(0, 0, w, h, GC.WithAlpha(GC.colors.redHot, 60), 1, {outer = 8, notch = notch})
		end
	end
end

function ix.gratua.Pressable(PANEL)
	local downOld = PANEL.OnMousePressed
	function PANEL:OnMousePressed(code)
		if (code == MOUSE_LEFT) then
			self.bPressed = true
		end

		if (downOld) then
			downOld(self, code)
		end
	end

	local upOld = PANEL.OnMouseReleased
	function PANEL:OnMouseReleased(code)
		if (code == MOUSE_LEFT) then
			self.bPressed = false
		end

		if (upOld) then
			upOld(self, code)
		end
	end

	local exitOld = PANEL.OnCursorExited
	function PANEL:OnCursorExited()
		self.bPressed = false

		if (exitOld) then
			exitOld(self)
		end
	end

	function PANEL:PressFrac()
		local held = self.bPressed and input.IsMouseDown(MOUSE_LEFT)
		if (!held) then
			self.bPressed = false
		end

		self.pressFrac = ix.gratua.Approach(self.pressFrac, held and 1 or 0, ix.gratua.PRESS_SPEED)

		return self.pressFrac
	end
end
