local GC = ix.gratua

local PALETTES = {
	green = {
		main = Color(98, 222, 54),
		hot = Color(155, 255, 92),
		mid = Color(56, 154, 34),
		dim = Color(29, 83, 20),
		line = Color(98, 222, 54, 90),
		ghost = Color(98, 222, 54, 26),
		glow = Color(155, 255, 92, 150),
		tx = Color(207, 232, 196)
	},
	red = {
		main = Color(232, 54, 42),
		hot = Color(255, 77, 61),
		mid = Color(178, 42, 33),
		dim = Color(110, 35, 29),
		line = Color(232, 54, 42, 87),
		ghost = Color(232, 54, 42, 26),
		glow = Color(255, 77, 61, 140),
		tx = Color(242, 221, 214)
	},
	cyan = {
		main = Color(47, 195, 214),
		hot = Color(120, 230, 245),
		mid = Color(28, 120, 134),
		dim = Color(16, 66, 74),
		line = Color(47, 195, 214, 90),
		ghost = Color(47, 195, 214, 26),
		glow = Color(120, 230, 245, 150),
		tx = Color(206, 235, 240)
	},
	amber = {
		main = Color(244, 163, 42),
		hot = Color(255, 200, 96),
		mid = Color(150, 100, 26),
		dim = Color(80, 54, 14),
		line = Color(244, 163, 42, 90),
		ghost = Color(244, 163, 42, 26),
		glow = Color(255, 200, 96, 150),
		tx = Color(240, 226, 200)
	}
}

ix.minigame = ix.minigame or {}
ix.minigame.palettes = PALETTES

local function FamDerive(main, hot, mid, dim)
	local h, s, v = ColorToHSV(main)
	hot = hot or HSVToColor(h, math.max(0, s - 0.12), math.min(1, v + 0.18))
	mid = mid or HSVToColor(h, s, v * 0.62)
	dim = dim or HSVToColor(h, s, v * 0.34)

	return {
		main = main,
		hot = hot,
		mid = mid,
		dim = dim,
		line = ColorAlpha(main, 90),
		ghost = ColorAlpha(main, 26),
		glow = ColorAlpha(hot, 150),
		tx = HSVToColor(h, 0.12, 0.93)
	}
end

local function RebuildPalettes()
	local kit = ix.gratua and ix.gratua.colors
	if (!kit or !kit.red) then return end

	local fams = {
		red = FamDerive(kit.red, kit.redHot, kit.redMid, kit.redDim),
		green = FamDerive(kit.green),
		cyan = FamDerive(kit.cyan),
		amber = FamDerive(kit.amber)
	}

	for key, fam in pairs(fams) do
		local pal = PALETTES[key]
		if (pal) then
			for k, v in pairs(fam) do pal[k] = v end
		end
	end
end

RebuildPalettes()

hook.Add("GratuaThemeChanged", "ixMinigamePalettes", RebuildPalettes)

local gradL = Material("vgui/gradient-l")
local gradR = Material("vgui/gradient-r")
local gradU = Material("vgui/gradient-u")
local gradD = Material("vgui/gradient-d")

local CHROME = {
	devNotch = 30,
	screenNotch = 26,
	border = 2,
	grilleW = 96,
	grilleY = 13,
	grilleH = 6,
	statusW = 10,
	statusInset = 46,
	cornerSize = 7,
	cornerInset = 13,
	cornerInsetFar = 20,
	barFont = 12,
	footAurFont = 11,
	footRail = 78,
	footRailGap = 110,
	insetGlow = 46,
	scanGap = 3
}

local C_DEV_BG = Color(20, 23, 18, 100)
local C_DEV_GRAD = Color(0, 0, 0, 120)
local C_DEV_BORDER = Color(0, 0, 0, 200)
local C_GRILLE = Color(8, 9, 7)
local C_CORNER = Color(36, 40, 32)
local C_SCREEN_BG = Color(11, 16, 9, 252)
local C_SCAN = Color(120, 255, 80, 10)
local C_INSET = Color(4, 6, 3, 150)

local function ChevronGlyph(i) return (i == 1) and "o" or "t" end

local function ToColor(v)
	if (IsColor(v)) then return v end
	if (istable(v)) then return Color(v[1] or v.r or 255, v[2] or v.g or 255, v[3] or v.b or 255, v[4] or v.a or 255) end
	return v
end

function ix.minigame:ResolvePalette(mg)
	local base = PALETTES[mg and mg:GetAccent()] or PALETTES.green
	local custom = mg and mg:GetCustomPalette()
	if (!custom) then
		return base
	end

	local out = {}
	for k, v in pairs(base) do out[k] = v end
	for k, v in pairs(custom) do out[k] = ToColor(v) end
	return out
end

local PANEL = {}

function PANEL:GetPalette()
	return self.pal
end

function PANEL:Init()
	if (IsValid(ix.gui.minigame)) then
		ix.gui.minigame:Remove()
	end
	ix.gui.minigame = self

	self.pal = PALETTES.green
	self.barLeft = L("mgReclamatorMkIv")
	self.barRight = L("mgProtocol")
	self.footRight = "RECLAMATOR · v4.1"
	self.soundSuccess = "hfg/interface/secret_area.mp3"
	self.soundFail = "hfg/interface/shieldcon_empty.mp3"
	self.backdropAlpha = 220
	self.vignette = 1
	self.mData = {timeRestriction = 30}
	self.startTime = CurTime()
	self.bFailed = false
	self.resolved = false
	self.bHosted = false

	self.device = self:Add("EditablePanel")
	self.device.Paint = function(_, w, h) self:PaintDevice(w, h) end

	self.screen = self.device:Add("EditablePanel")
	self.screen:Dock(FILL)
	self.screen.Paint = function(_, w, h) self:PaintScreen(w, h) end

	self.bar = self.screen:Add("EditablePanel")
	self.bar:Dock(TOP)
	self.bar.Paint = function(_, w, h) self:PaintBar(w, h) end

	self.foot = self.screen:Add("EditablePanel")
	self.foot:Dock(BOTTOM)
	self.foot.Paint = function(_, w, h) self:PaintFoot(w, h) end

	self.timeBar = self.screen:Add("EditablePanel")
	self.timeBar:Dock(BOTTOM)
	self.timeBar.Paint = function(_, w, h) self:PaintTimeBar(w, h) end

	self:BuildChromeCache()
end

function PANEL:LayoutChrome()
	local pad = ix.gratua.Scale(18)
	self.screen:DockMargin(pad, pad, pad, pad)
	self.screen:DockPadding(ix.gratua.Scale(24), ix.gratua.Scale(18), ix.gratua.Scale(24), ix.gratua.Scale(14))

	self.bar:SetTall(ix.gratua.Scale(24))
	self.bar:DockMargin(0, 0, 0, ix.gratua.Scale(10))

	self.foot:SetTall(ix.gratua.Scale(22))
	self.foot:DockMargin(0, ix.gratua.Scale(8), 0, 0)

	self.timeBar:SetTall(ix.gratua.Scale(4))
	self.timeBar:DockMargin(0, ix.gratua.Scale(6), 0, 0)
end

function PANEL:BuildChromeCache()
	local pmid = self.pal.mid
	self.cc = {
		footChevron = GC.WithAlpha(pmid, 130),
		footRail = GC.WithAlpha(pmid, 90),
		footAur = GC.WithAlpha(pmid, 160)
	}

	self.scanOpts = {
		gap = GC.Scale(CHROME.scanGap),
		color = GC.WithAlpha(self.pal.hot, C_SCAN.a),
		sweep = false
	}
end

function PANEL:SetDeviceSize(refW, refH)
	if (self.bHosted) then
		self.device:SetSize(refW, refH)
		self.device:SetPos(0, 0)
		self:SetSize(refW, refH)

		return
	end

	local dw, dh = ix.gratua.Scale(refW), ix.gratua.Scale(refH)
	self.device:SetSize(dw, dh)
	self.device:SetPos((ScrW() - dw) * 0.5, (ScrH() - dh) * 0.5)
end

function PANEL:PresentFullscreen()
	self.bHosted = false

	ix.gratua.static3D2D = nil

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:MakePopup()
	self:SetKeyboardInputEnabled(true)
	self:SetAlpha(0)
	self:AlphaTo(255, 0.25, 0)
end

function PANEL:PresentHosted(host)
	self.bHosted = true
	self.host = host
	self:SetPaintedManually(true)
	self.device:SetPaintedManually(true)
end

function PANEL:SetWorldTransform(pos, ang, res)
	self.wtPos, self.wtAng, self.wtRes = pos, ang, res
end

function PANEL:Render3D2D(pos, ang, res)
	if (!self.bHosted or !IsValid(self.device)) then return end
	self:SetWorldTransform(pos, ang, res)

	local prevStatic = ix.gratua.static3D2D
	ix.gratua.static3D2D = true

	vgui.Start3D2D(pos, ang, res)
		render.DepthRange(0, 0)
			self.device:Paint3D2D()
		render.DepthRange(0, 1)
	vgui.End3D2D()

	ix.gratua.static3D2D = prevStatic
end

function PANEL:ProjectCursor()
	if (!self.wtPos or !self.bHosted) then return end

	local view = render.GetViewSetup()
	if (!view) then return end

	local mx, my = input.GetCursorPos()
	if (mx == 0 and my == 0) then
		mx, my = ScrW() * 0.5, ScrH() * 0.5
	end

	local dir = gui.ScreenToVector(mx, my)
	local hit = util.IntersectRayWithPlane(view.origin, dir, self.wtPos, self.wtAng:Up())
	if (!hit) then return end
	if (WorldToLocal(view.origin, Angle(0, 0, 0), self.wtPos, self.wtAng).z < 0) then return end

	local lp = WorldToLocal(hit, Angle(0, 0, 0), self.wtPos, self.wtAng)

	return lp.x / self.wtRes, -lp.y / self.wtRes
end

function PANEL:CursorIn(panel)
	if (self.bHosted) then
		local cx, cy = self:ProjectCursor()
		if (!cx) then return -1e9, -1e9 end

		local px, py = 0, 0
		local p = panel
		while (IsValid(p) and p != self.device) do
			local x, y = p:GetPos()
			px, py = px + x, py + y
			p = p:GetParent()
		end

		return cx - px, cy - py
	end

	if (!IsValid(panel)) then return 0, 0 end
	return panel:CursorPos()
end

function PANEL:LoadGame(id, context)
	local mg = ix.minigame and ix.minigame:Get(id) or nil
	if (!mg) then
		ErrorNoHalt("[gratua] minigame not registered: "..tostring(id).."\n")
		self:Close()
		return
	end

	self.mg = mg
	self.mData = setmetatable({timeRestriction = mg:ResolveTimeRestriction(context)}, {__index = mg})

	local prevStatic = ix.gratua.static3D2D
	ix.gratua.static3D2D = self.bHosted or nil

	self.pal = ix.minigame:ResolvePalette(mg)
	self:BuildChromeCache()
	self.barLeft = mg:GetBarLeft()
	self.barRight = mg:GetBarRight()
	self.footRight = mg:GetFootRight()
	self.soundSuccess = mg:GetSoundSuccess()
	self.soundFail = mg:GetSoundFail()
	self.backdropAlpha = mg:GetBackdropAlpha()
	self.vignette = mg:GetVignette()
	self.bar:SetVisible(mg:ShouldShowBar())
	self.foot:SetVisible(mg:ShouldShowFoot())
	self.timeBar:SetVisible(mg:ShouldShowTimer())

	self:LayoutChrome()
	self:SetDeviceSize(mg:GetDeviceSize())
	self.startTime = CurTime()

	local gamePanel = self.screen:Add(mg:GetPanelClass())
	if (!IsValid(gamePanel)) then
		ErrorNoHalt("[gratua] minigame panel not registered: "..tostring(mg:GetPanelClass()).."\n")
		ix.gratua.static3D2D = prevStatic
		self:Close()
		return
	end
	gamePanel:Dock(FILL)

	gamePanel.device = self
	gamePanel.pal = self.pal
	gamePanel.mData = mg
	gamePanel.content = gamePanel
	gamePanel.context = context
	self.context = context
	gamePanel.Success = function(_, payload) self:Success(payload) end
	gamePanel.Fail = function(_) self:Fail() end
	gamePanel.Close = function(_) self:Close() end
	gamePanel.ShowResult = function(_, data) self:ShowResult(data) end

	self.game = gamePanel

	if (gamePanel.OnBuild) then
		local ok, err = pcall(gamePanel.OnBuild, gamePanel)
		if (!ok) then
			ErrorNoHalt("[gratua] minigame build failed ("..tostring(id).."): "..tostring(err).."\n")
			self:Close()
		end
	end

	ix.gratua.static3D2D = prevStatic
end

function PANEL:PaintDevice(w, h)
	local notch = GC.Notch(GC.Scale(CHROME.devNotch), "all")

	GC.DrawNotchedRect(0, 0, w, h, C_DEV_BG, notch)
	GC.DrawNotchedGradient(0, 0, w, h, C_DEV_GRAD, notch, false)
	GC.DrawNotchedBorder(0, 0, w, h, C_DEV_BORDER, GC.Scale(CHROME.border), notch)

	local grilleW = GC.Scale(CHROME.grilleW)
	local grilleY = GC.Scale(CHROME.grilleY)
	local grilleH = GC.Scale(CHROME.grilleH)

	surface.SetDrawColor(C_GRILLE)
	surface.DrawRect(w * 0.5 - grilleW * 0.5, grilleY, grilleW, grilleH)

	local statusW = GC.Scale(CHROME.statusW)

	surface.SetDrawColor(self.pal.dim)
	surface.DrawRect(w - GC.Scale(CHROME.statusInset), grilleY, statusW, statusW)

	local cs, ci, cf = GC.Scale(CHROME.cornerSize), GC.Scale(CHROME.cornerInset), GC.Scale(CHROME.cornerInsetFar)
	surface.SetDrawColor(C_CORNER)
	surface.DrawRect(ci, ci, cs, cs)
	surface.DrawRect(w - cf, ci, cs, cs)
	surface.DrawRect(ci, h - cf, cs, cs)
	surface.DrawRect(w - cf, h - cf, cs, cs)
end

function PANEL:PaintScreen(w, h)
	local p = self.pal
	local notch = GC.Notch(GC.Scale(CHROME.screenNotch), "tlbr")

	GC.DrawNotchedRect(0, 0, w, h, C_SCREEN_BG, notch)

	GC.DrawNotchedScanlinesOpts(0, 0, w, h, notch, self.scanOpts)
	GC.DrawInsetGlow(0, 0, w, h, C_INSET, GC.Scale(CHROME.insetGlow), notch)
	GC.DrawNotchedBorder(0, 0, w, h, p.line, GC.Scale(CHROME.border), notch)
end

function PANEL:PaintBar(w, h)
	local p = self.pal
	local cy = h * 0.5

	surface.SetDrawColor(p.main)
	draw.NoTexture()
	surface.DrawTexturedRectRotated(GC.Scale(5), cy, GC.Scale(8), GC.Scale(8), 45)
	GC.DrawText(self.barLeft, GC.GetFont("label", CHROME.barFont),
		GC.Scale(14), cy, p.main, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	GC.DrawText(self.barRight, GC.GetFont("label", CHROME.barFont),
		w, cy, GC.colors.txFaint, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

	surface.SetDrawColor(p.line)
	surface.DrawRect(0, h - 1, w, 1)
end

function PANEL:PaintFoot(w, h)
	local cc = self.cc

	GC.DrawChevronRow(
		0,
		h * 0.5 - GC.Scale(6),
		3,
		GC.Scale(6),
		GC.Scale(20),
		GC.Scale(12),
		cc.footChevron,
		ChevronGlyph
	)

	local railX = GC.Scale(CHROME.footRail)
	GC.DrawTickRail(railX, h * 0.5 - GC.Scale(3),
		w - railX - GC.Scale(CHROME.footRailGap), GC.Scale(6), cc.footRail)

	GC.DrawAurText(self.footRight, GC.GetFont("aur", CHROME.footAurFont),
		w, h * 0.5, cc.footAur, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end

function PANEL:PaintTimeBar(w, h)
	local p = self.pal
	local frac

	if (self.timeFrozen) then
		frac = self.frozenFrac or 0
	else
		frac = math.Clamp(1 - (CurTime() - self.startTime) / (self.mData.timeRestriction or 30), 0, 1)
		self.frozenFrac = frac
	end

	surface.SetDrawColor(0, 0, 0, 120)
	surface.DrawRect(0, 0, w, h)

	local col = (frac < 0.25) and GC.colors.amber or p.main
	surface.SetDrawColor(col)
	surface.DrawRect(0, 0, w * frac, h)
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(4, 6, 3, self.backdropAlpha or 220)
	surface.DrawRect(0, 0, w, h)

	local vig = self.vignette or 0
	if (vig > 0) then
		local a = math.Clamp(110 * vig, 0, 255)
		surface.SetDrawColor(0, 0, 0, a)
		surface.SetMaterial(gradL)
		surface.DrawTexturedRect(0, 0, w, h)
		surface.SetMaterial(gradR)
		surface.DrawTexturedRect(0, 0, w, h)
		surface.SetMaterial(gradU)
		surface.DrawTexturedRect(0, 0, w, h)
		surface.SetMaterial(gradD)
		surface.DrawTexturedRect(0, 0, w, h)
	end
end

function PANEL:ShowResult(data)
	if (IsValid(self.result)) then
		self.result:Remove()
	end

	local prevStatic = ix.gratua.static3D2D
	if (self.bHosted) then
		ix.gratua.static3D2D = true
	end

	local ctx = self.context
	local bQuiet = self.mg and self.mg.ResolveResultStyle and self.mg:ResolveResultStyle(ctx) == "quiet"

	if (bQuiet) then
		data.bigValue, data.bigLabel = nil, nil
	elseif (ctx and ctx.richness and self.resultQuality and ix.minigame.score) then
		data.bigValue = ix.minigame.score.Haul(self.resultQuality, tonumber(ctx.richness) or 0,
			tonumber(ctx.mult) or 1, tonumber(ctx.floor))
		data.bigLabel = L("mgRecyclables")
	end

	local p = self.pal
	local res = self.screen:Add("EditablePanel")
	self.result = res
	res:SetSize(self.screen:GetWide(), self.screen:GetTall())
	res:SetPos(0, 0)
	res:SetAlpha(0)
	res:AlphaTo(255, 0.4, 0)

	local pad = GC.Scale(30)
	res.Paint = function(_, w, h)
		surface.SetDrawColor(8, 12, 7, 240)
		surface.DrawRect(0, 0, w, h)

		local accent = data.fail and GC.colors.amber or (bQuiet and p.mid or p.main)
		local y = pad
		local hx = pad

		if (bQuiet) then
			GC.DrawText(data.title or "", GC.GetFont("disp", 28),
				hx, y, accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		else
			GC.DrawTally(pad, y, GC.Scale(46), GC.Scale(44), accent)
			hx = pad + GC.Scale(58)
			GC.DrawGlowText(data.title or "", GC.GetFont("disp", 34), GC.GetFont("disp", 34, 16),
				hx, y, accent, GC.WithAlpha(accent, 150), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		end

		GC.DrawAurText(data.sub or "", GC.GetFont("aur", 12),
			hx, y + GC.Scale(36), GC.WithAlpha(p.mid, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

		y = y + GC.Scale(58)
		surface.SetDrawColor(accent)
		surface.DrawRect(pad, y, w - pad * 2, GC.Scale(2))

		y = y + GC.Scale(24)
		if (data.bigValue) then
			GC.DrawGlowText(
				tostring(data.bigValue),
				GC.GetFont("disp", 96),
				GC.GetFont("disp", 96, 24),
				w * 0.5 - GC.Scale(14),
				y,
				GC.colors.amber,
				Color(244, 163, 42, 130),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_TOP
			)
			GC.DrawText(
				data.bigLabel or "",
				GC.GetFont("sub", 16),
				w * 0.5 + GC.Scale(60),
				y + GC.Scale(40),
				GC.colors.txDim,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
			y = y + GC.Scale(96)
		end

		if (data.cap) then
			GC.DrawText(
				data.cap,
				GC.GetFont("sub", 13),
				w * 0.5,
				y,
				GC.colors.txDim,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_TOP
			)
			y = y + GC.Scale(26)
		end

		for _, row in ipairs(data.rows or {}) do
			local rowH = GC.Scale(28)
			local rowY = y + rowH * 0.5
			local vcol = GC.colors.tx
			if (row.cls == "good") then
				vcol = p.main
			elseif (row.cls == "bad") then
				vcol = GC.colors.amber
			elseif (row.cls == "rank") then
				vcol = p.hot
			end

			GC.DrawText(row.k or "", GC.GetFont("cond", 17),
				pad, rowY, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			GC.DrawText(
				tostring(row.v or ""),
				GC.GetFont(row.cls == "rank" and "disp" or "val", row.cls == "rank" and 30 or 22),
				w - pad,
				rowY,
				vcol,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)

			surface.SetDrawColor(p.line.r, p.line.g, p.line.b, 50)
			surface.DrawRect(pad, y + rowH - 1, w - pad * 2, 1)
			y = y + rowH
		end
	end

	local btn = res:Add("ixGratuaButton")
	btn:SetActiveText(data.button and data.button.label or (bQuiet and L("mgDone") or L("mgTake")))
	btn:SetButtonStyle(bQuiet and "ghost" or "solid")
	btn:SetAccent(bQuiet and p.mid or p.main)
	btn:SetAccentHot(bQuiet and p.main or p.hot)
	btn:SetTextSizeRef(24)
	btn:SetNotchRef(16)
	btn:SetTall(GC.Scale(60))
	btn:Dock(BOTTOM)
	btn:DockMargin(pad, GC.Scale(10), pad, pad)
	btn.DoClick = function()
		if (data.button and data.button.onClick) then
			data.button.onClick()
		else
			self:Close()
		end
	end

	ix.gratua.static3D2D = prevStatic
end

function PANEL:Success(payload)
	if (self.resolved) then return end
	self.resolved = true
	self.timeFrozen = true

	self.resultQuality = payload and payload.quality

	if (self.soundSuccess and self.soundSuccess != "") then
		surface.PlaySound(self.soundSuccess)
	end

	netstream.Start("ixGC_MG_Success", payload)
end

function PANEL:Fail()
	if (self.resolved) then return end
	self.resolved = true
	self.bFailed = true
	self.timeFrozen = true

	self:SetKeyboardInputEnabled(false)

	if (self.soundFail and self.soundFail != "") then
		surface.PlaySound(self.soundFail)
	end

	netstream.Start("ixGC_MG_Fail")
	self:Close()
end

function PANEL:Close()
	if (self.closing) then return end
	self.closing = true

	if (self.bHosted) then
		if (IsValid(self.host) and self.host.EndMinigame) then
			self.host:EndMinigame()
		elseif (IsValid(self)) then
			self:Remove()
		end
		return
	end

	self:AlphaTo(0, 0.2, 0, function()
		if (IsValid(self)) then
			self:Remove()
		end
	end)
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		if (self.resolved) then
			self:Close()
		else
			self:Fail()
		end
		return
	end

	if (IsValid(self.game) and self.game.OnKeyCodePressed) then
		self.game:OnKeyCodePressed(key)
	end
end

function PANEL:OnKeyCodeReleased(key)
	if (IsValid(self.game) and self.game.OnKeyCodeReleased) then
		self.game:OnKeyCodeReleased(key)
	end
end

function PANEL:OnRemove()
	if (ix.gui.minigame == self) then
		ix.gui.minigame = nil
	end

	if (self.bHosted) then
		ix.gratua.static3D2D = nil
	end
end

vgui.Register("ixGCMGDevice", PANEL, "EditablePanel")
