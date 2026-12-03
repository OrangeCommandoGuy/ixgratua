local GC = ix.gratua

local function Up(s) return tostring(s or ""):utf8upper() end

local BLACK = Color(0, 0, 0, 255)

local function DarkHalo(text, blurFont, x, y, ax, ay)
	if (!blurFont) then return end

	for _ = 1, 4 do
		draw.SimpleText(text, blurFont, x, y, BLACK, ax, ay)
	end
end

local CRISP_OFFSETS = {{1, 1}, {-1, 1}, {1, -1}, {-1, -1}, {0, 1}, {0, -1}, {1, 0}, {-1, 0}}

local function CrispShadow(text, font, x, y, ax, ay)
	local o = GC.Scale(2)

	for _, d in ipairs(CRISP_OFFSETS) do
		GC.DrawText(text, font, x + d[1] * o, y + d[2] * o, BLACK, ax, ay)
	end
end

local PORTRAIT = {}

function PORTRAIT:Init()
	self.name = ""
	self.material = nil
	self.alpha = 0
	self.accent = GC.colors.purple
end

function PORTRAIT:SetAccent(c) self.accent = c or GC.colors.purple end

function PORTRAIT:SetSpeaker(name, portraitPath, frame, sound, startedAt)
	self.name = name or ""
	self.frame = istable(frame) and frame or nil
	self.sound = (isstring(sound) and sound != "" and sound != "false") and sound or nil
	self.soundAt = startedAt or CurTime()
	self.energy = self.energy or 0

	if (self.sound and ix.subtitles and ix.subtitles.Prefetch) then
		ix.subtitles.Prefetch(self.sound)
	end

	if (isstring(portraitPath) and portraitPath != "" and portraitPath != "false") then
		local mat = ix.util.GetMaterial(portraitPath)
		if (mat != self.material) then
			self.material = mat
			self.alpha = 0
		end
	end
end

function PORTRAIT:SetRevealSource(fn)
	self.revealSource = fn

	return self
end

function PORTRAIT:Think()
	self.alpha = GC.Approach(self.alpha, self.material and 1 or 0, 4)

	local target = ix.dialogues.SpeechEnergy(
		self.sound,
		self.soundAt,
		self.revealSource and self.revealSource() or nil
	)

	self.energy = GC.Approach(self.energy or 0, target, target > (self.energy or 0) and 26 or 9)
end

function PORTRAIT:Paint(w, h)
	local vio = self.accent or GC.colors.purple
	local n = GC.Notch(GC.Scale(30), "trbl")

	GC.DrawNotchedPanel(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 250), nil, 0, n)

	if (self.material) then
		local u0, v0, u1, v1 = ix.dialogues.PortraitUV(
			self.material:Width(),
			self.material:Height(),
			w,
			h,
			self.frame
		)
		local verts = GC.NotchedPoly(0, 0, w, h, n)

		for i = 1, #verts do
			local p = verts[i]
			p.u = u0 + (u1 - u0) * (p.x / w)
			p.v = v0 + (v1 - v0) * (p.y / h)
		end

		surface.SetMaterial(self.material)
		surface.SetDrawColor(255, 255, 255, 255 * self.alpha)
		surface.DrawPoly(verts)
	end

	local pulse = 0.06 + 0.16 * (0.5 + 0.5 * math.sin(CurTime() * (math.pi * 2 / 7)))
	GC.DrawGlowCircle(w * 0.62, h * 0.24, w * 0.3, GC.WithAlpha(vio, 255 * pulse), GC.Scale(30))

	GC.DrawNotchedGradient(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 250), n, true)
	GC.DrawNotchedScanlinesOpts(0, 0, w, h, n, {gap = GC.Scale(4), color = Color(0, 0, 0, 50), sweep = false})

	GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(GC.colors.red, 150), GC.Scale(2), n)
	GC.DrawBracket(GC.Scale(2), GC.Scale(2), GC.Scale(40), GC.Scale(4), vio, "tl")
	GC.DrawBracket(w - GC.Scale(2), h - GC.Scale(2), GC.Scale(40), GC.Scale(4), vio, "br")

	local px = GC.Scale(28)
	local py = h - GC.Scale(96)
	local capFont = GC.GetFont("cond", 13)
	local nameFont = GC.GetFont("disp", 56)
	local nameBlur = GC.GetFont("disp", 56, 8)

	local energy = self.energy or 0
	local ds = GC.Scale(8)
	local tagPulse = math.Clamp(energy * 1.35, 0, 1)
	local dcx, dcy = px + ds * 0.5, py + GC.Scale(8)
	GC.DrawGlowCircle(dcx, dcy, ds * 1.8, GC.WithAlpha(vio, 60 + 80 * tagPulse), GC.Scale(5))
	GC.DrawPoly({
		{x = dcx, y = dcy - ds * 0.5},
		{x = dcx + ds * 0.5, y = dcy},
		{x = dcx, y = dcy + ds * 0.5},
		{x = dcx - ds * 0.5, y = dcy}
	}, vio)

	local capX = px + ds + GC.Scale(9)
	CrispShadow(L("dlgpSubject"), capFont, capX, py, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawText(L("dlgpSubject"), capFont, capX, py, vio, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local nameY = py + GC.Scale(18) - GC.Scale(1) * energy
	local nameGlow = GC.WithAlpha(vio, 90 + 130 * energy)

	DarkHalo(Up(self.name), nameBlur, px, nameY, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawGlowText(
		Up(self.name),
		nameFont,
		GC.GetFont("disp", 56, 6),
		px,
		nameY,
		vio,
		nameGlow,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local liveY = py + GC.Scale(74)
	local liveTone = GC.LerpColor(math.Clamp(energy * 1.2, 0, 1), GC.colors.txDim, vio)

	CrispShadow(L("dlgpLiveContact"), capFont, px, liveY, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawText(L("dlgpLiveContact"), capFont, px, liveY, liveTone, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
end

vgui.Register("ixParleyPortrait", PORTRAIT, "Panel")

local MATE = {}

function MATE:Init()
	self.mate = {}
	self.transferable = false
	self.hoverFrac = 0
	self:Dock(TOP)
	self:DockMargin(GC.Scale(5), 0, 0, GC.Scale(10))
	self:SetTall(GC.Scale(72))
end

function MATE:SetMate(mate, transferable)
	self.mate = mate or {}
	self.transferable = transferable and true or false
	self:SetCursor(self.transferable and "hand" or "arrow")
end

function MATE:Think()
	self.hoverFrac = GC.Approach(self.hoverFrac, (self.transferable and self:IsHovered()) and 1 or 0)
end

function MATE:OnMousePressed()
	if (!self.transferable) then return end
	GC.PlayPress()

	local roster = self.rosterPanel
	if (IsValid(roster) and isfunction(roster.onTransfer)) then
		roster.onTransfer(self.mate.steamID)
	end
end

function MATE:Paint(w, h)
	local m = self.mate
	local accent = ix.dialogues.RosterAttrColor(m.attr)
	local floor = m.floor

	local border = floor and GC.colors.red or GC.WithAlpha(GC.colors.redLine, Lerp(self.hoverFrac, 87, 200))
	local n = GC.Notch(GC.Scale(12), "tr")
	GC.DrawGlow(
		0,
		0,
		w,
		h,
		GC.WithAlpha(floor and GC.colors.red or accent, floor and 22 or 13),
		GC.Scale(8),
		n
	)
	GC.DrawSurfacePanel(0, 0, w, h, {
		notch = n,
		alpha = 235,
		ghost = floor and GC.colors.redGhost or nil,
		border = border,
		borderT = GC.Scale(2)
	})

	if (floor) then
		surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 255)
		surface.DrawRect(-GC.Scale(5), 0, GC.Scale(5), h)
	end

	local s = GC.Scale(50)
	local sx, sy = GC.Scale(12), (h - s) * 0.5
	local sigCol = floor and GC.colors.redHot or accent
	local hexN = GC.Notch(GC.Scale(11), "all")
	GC.DrawNotchedRect(sx, sy, s, s, GC.WithAlpha(GC.colors.bg2, 235), hexN)
	if (floor) then
		GC.DrawGlow(sx, sy, s, s, GC.WithAlpha(GC.colors.red, 26), GC.Scale(7), hexN)
		GC.DrawNotchedRect(sx, sy, s, s, GC.colors.redGhost, hexN)
	end

	GC.DrawNotchedBorder(sx, sy, s, s, GC.WithAlpha(sigCol, floor and 255 or 200), GC.Scale(1), hexN)
	GC.DrawText(
		m.sig or "?",
		GC.GetFont("disp", 24),
		sx + s * 0.5,
		h * 0.5,
		sigCol,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	local tx = sx + s + GC.Scale(14)
	GC.DrawText(
		Up(m.name),
		GC.GetFont("disp", 23),
		tx,
		h * 0.5 - GC.Scale(12),
		floor and GC.colors.redHot or GC.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	local roleText = L(floor and "dlgpSpeaksFor" or (m.role == "observer" and "dlgpObserver" or "dlgpLinked"))
	GC.DrawText(
		roleText,
		GC.GetFont("cond", 13),
		tx,
		h * 0.5 + GC.Scale(6),
		GC.WithAlpha(accent, 220),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	if (m.voted) then
		GC.DrawText(
			"✓",
			GC.GetFont("disp", 18),
			w - GC.Scale(14),
			h * 0.5,
			GC.colors.green,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	elseif (self.transferable) then
		GC.DrawText(
			"→",
			GC.GetFont("disp", 18),
			w - GC.Scale(14),
			h * 0.5,
			GC.WithAlpha(GC.colors.red, Lerp(self.hoverFrac, 90, 255)),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end
end

vgui.Register("ixParleyMate", MATE, "EditablePanel")

local ROSTER = {}

function ROSTER:Init()
	self.cards = {}
	self.onTransfer = nil

	self.scroll = self:Add("ixGratuaScroll")
	self.scroll:Dock(FILL)
end

function ROSTER:SetData(dialogue)
	local localSID = LocalPlayer():SteamID64()
	local localHoldsFloor = dialogue.floorHolder == localSID

	for _, card in ipairs(self.cards) do
		if (IsValid(card)) then
			card:Remove()
		end
	end

	self.cards = {}

	for _, p in ipairs(dialogue.participants or {}) do
		local card = self.scroll:Add("ixParleyMate")
		card.rosterPanel = self
		local transferable = localHoldsFloor and !p.floor and p.role != "observer" and p.steamID != localSID
		card:SetMate(p, transferable)
		self.cards[#self.cards + 1] = card
	end

	self.scroll:InvalidateLayout(true)
end

vgui.Register("ixParleyRoster", ROSTER, "EditablePanel")

local REGARD = {}

function REGARD:Init()
	self.value = 50
	self.shown = 50
	self.accent = GC.colors.purple
end

function REGARD:SetValue(v) self.value = math.Clamp(tonumber(v) or 50, 0, 100) end

function REGARD:SetAccent(c) self.accent = c or GC.colors.purple end

function REGARD:Think()
	self.shown = GC.Approach(self.shown, self.value, 6)
end

function REGARD:Paint(w, h)
	local vio = self.accent or GC.colors.purple
	local band = select(1, ix.dialogues.RegardBand(self.value))

	GC.DrawText(
		L("dlgpRegard"),
		GC.GetFont("cond", 13),
		0,
		0,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(Up(band), GC.GetFont("disp", 18), w, -GC.Scale(2), vio, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	local by = GC.Scale(24)
	local bh = GC.Scale(12)
	local fw = w * (self.shown / 100)
	GC.DrawNotchedBorder(0, by, w, bh, GC.WithAlpha(vio, 90), GC.Scale(1))
	surface.SetDrawColor(vio.r, vio.g, vio.b, 20)
	surface.DrawRect(0, by, w, bh)
	if (fw > 0) then
		GC.DrawGlow(0, by, fw, bh, GC.WithAlpha(vio, 77), GC.Scale(6))
		surface.SetDrawColor(vio.r, vio.g, vio.b, 255)
		surface.DrawRect(0, by, fw, bh)
	end

	GC.DrawText(
		L("dlgpRegardLow"),
		GC.GetFont("cond", 11),
		0,
		by + bh + GC.Scale(5),
		GC.colors.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		L("dlgpRegardHigh"),
		GC.GetFont("cond", 11),
		w,
		by + bh + GC.Scale(5),
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
end

vgui.Register("ixParleyRegard", REGARD, "Panel")

local RT_W, RT_H = 1024, 576
local worldRT, worldMat

local function EnsureRT()
	if (worldMat) then return end

	worldRT = GetRenderTarget("ixParleyWorldRT", RT_W, RT_H)
	worldMat = CreateMaterial("ixParleyWorldRTMat", "UnlitGeneric", {
		["$basetexture"] = worldRT:GetName(),
		["$nolod"] = 1,
		["$ignorez"] = 1,
		["$vertexcolor"] = 1,
		["$vertexalpha"] = 1
	})
	worldMat:SetTexture("$basetexture", worldRT)
end

local WORLD = {}

function WORLD:RenderWorld()
	if (self.rendering) then return end

	if (!ix.dialogues:GetCameraView()) then
		self.hasFrame = false

		return
	end

	EnsureRT()

	self.rendering = true
	render.PushRenderTarget(worldRT)
	render.Clear(8, 6, 5, 255, true, true)

	render.SetColorModulation(1, 1, 1)
	render.SetBlend(1)
	render.SetStencilEnable(false)

	self.hasFrame = ix.dialogues:RenderCameraInset(RT_W, RT_H)

	render.PopRenderTarget()

	self.rendering = false
end

function WORLD:Init()
	self.hookID = "ixParleyWorldRT_"..tostring(self)
	hook.Add("PreDrawHUD", self.hookID, function()
		if (IsValid(self) and self:IsVisible()) then
			self:RenderWorld()
		end
	end)
end

function WORLD:OnRemove()
	if (self.hookID) then
		hook.Remove("PreDrawHUD", self.hookID)
	end
end

function WORLD:Paint(w, h)
	local n = GC.Notch(GC.Scale(20), "trbl")
	local cy = GC.Scale(34)

	if (self.hasFrame) then
		surface.SetMaterial(worldMat)
		surface.SetDrawColor(255, 255, 255, 255)
		surface.DrawTexturedRect(0, cy, w, h - cy)
	else
		surface.SetDrawColor(GC.colors.bg2)
		surface.DrawRect(0, cy, w, h - cy)
		surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 13))
		local step = GC.Scale(27)
		local gy = cy + step

		while (gy < h) do
			surface.DrawRect(0, gy, w, 1)
			gy = gy + step
		end

		local gx = step

		while (gx < w) do
			surface.DrawRect(gx, cy, 1, h - cy)
			gx = gx + step
		end

		GC.DrawText(
			L("dlgpSignalLost"),
			GC.GetFont("cond", 13),
			w * 0.5,
			(h + cy) * 0.5,
			GC.colors.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	GC.DrawNotchedScanlinesOpts(0, cy, w, h - cy, nil,
		{
			gap = GC.Scale(4),
			color = Color(0, 0, 0, 30),
			sweepColor = GC.WithAlpha(GC.colors.red, 36)
		})
	GC.DrawGradient(0, h - GC.Scale(40), w, GC.Scale(40), GC.WithAlpha(GC.colors.ink, 150), true)

	GC.DrawGlow(0, 0, w, h, GC.WithAlpha(GC.colors.red, 16), GC.Scale(10), n)
	GC.DrawNotchedBorder(0, 0, w, h, GC.colors.redLine, GC.Scale(2), n)
	GC.DrawBrackets(0, 0, w, h, GC.Scale(24), GC.Scale(3), GC.colors.red, "all")

	GC.DrawGradient(0, 0, w, cy + GC.Scale(12), GC.WithAlpha(GC.colors.well, 245))
	GC.DrawText(
		L("dlgpWorldView"),
		GC.GetFont("cond", 13),
		GC.Scale(12),
		GC.Scale(17),
		GC.colors.red,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		"WORLD VIEW · LIVE",
		GC.GetFont("aur", 11),
		w - GC.Scale(12),
		GC.Scale(17),
		GC.WithAlpha(GC.colors.redMid, 200),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixParleyWorld", WORLD, "Panel")
