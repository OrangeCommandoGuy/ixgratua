local GC = ix.gratua

local function Sw(px) return GC.ScaleW(px) end
local function Sh(px) return GC.ScaleH(px) end
local function Ss(px) return GC.Scale(px) end

local NOTICE_IN = 0.3
local NOTICE_OUT = 0.4
local NOTICE_RISE = 22

local EYE_COLORS = Schema.genetics.eyeColors
local HAIR_COLORS = Schema.genetics.hairColors

local function ColorOptions(defs)
	local options = {}

	for _, def in ipairs(defs) do
		options[#options + 1] = {
			text = L(def.key),
			value = def.key,
			color = def.color
		}
	end

	return options
end

function ix.gratua.ReleaseCharacterMenu()
	if (IsValid(ix.gui.loading)) then
		ix.gui.loading:Remove()
	end

	if (IsValid(ix.gui.gratuaLoading)) then
		ix.gui.gratuaLoading:Remove()
	end

	if (IsValid(ix.gui.characterMenu)) then
		local menu = ix.gui.characterMenu
		menu:SetVisible(false)
		menu:SetMouseInputEnabled(false)
		menu:SetKeyboardInputEnabled(false)
		menu:Remove()
	end
end

local PANEL = {}

function PANEL:Init()
	GC.ReleaseCharacterMenu()
	if (hook.Run("ShouldShowGratuaCharacterMenu") == false) then
		self:SetVisible(false)
		timer.Simple(0, function()
			if (IsValid(self)) then self:Remove() end
		end)
		return
	end

	ix.gui.gratuaCharMenu = self
	ix.gui.characterMenu = self

	self.currentAlpha = 255
	self.mainPanel = {UpdateReturnButton = function() end}

	self:SetSize(ScrW(), ScrH())
	self:MakePopup()

	self.rails = {}

	for _, dock in ipairs({TOP, BOTTOM}) do
		local rail = self:Add("ixGratuaScanrail")
		rail:Dock(dock)
		rail:SetTall(Sh(26))
		rail:SetZPos(50)
		self.rails[#self.rails + 1] = rail
	end

	self.notice = self:Add("ixGratuaLabel")
	self.notice:SetPreset("label")
	self.notice:SetTextSize(20)
	self.notice:SetTextColor(GC.colors.amber)
	self.notice:SetAlignX(TEXT_ALIGN_CENTER)
	self.notice:SetZPos(120)
	self.notice:SetVisible(false)

	self:PlayMusic()
	self:ShowRoot()
end

function PANEL:PlayMusic()
	local path = "sound/"..ix.config.Get("music", "")
	local url = path:match("http[s]?://.+")
	local play = url and sound.PlayURL or sound.PlayFile

	play(url or path, "noplay", function(channel)
		if (!IsValid(channel)) then return end

		if (!IsValid(self)) then
			channel:Stop()
			return
		end

		self.channel = channel
		channel:SetVolume(0.35)
		channel:EnableLooping(true)
		self.musicWaiting = true
		self:RefreshMusicPlayback()
	end)
end

function PANEL:RefreshMusicPlayback()
	local channel = self.channel
	if (!IsValid(channel)) then return end

	if (hook.Run("ShouldPlayGratuaCharacterMenuMusic") == false) then
		local state = channel:GetState()
		if (state == GMOD_CHANNEL_PLAYING or state == GMOD_CHANNEL_STALLED) then
			channel:Pause()
			self.musicWaiting = true
		end

		return
	end

	if (!self.musicWaiting) then return end

	self.musicWaiting = nil
	channel:Play()
end

function PANEL:Close(bHasCharacter)
	self.bClosing = true

	if (self.sweepStart) then return end

	self:Remove()
end

local gradUp = Material("vgui/gradient-u")
local gradDown = Material("vgui/gradient-d")
local gradR = Material("vgui/gradient-r")
local gradL = Material("vgui/gradient-l")

function PANEL:Paint(w, h)
	ix.util.DrawBlur(self, 8)

	surface.SetDrawColor(10, 8, 7, 255)
	surface.DrawRect(0, 0, w, h)

	GC.DrawGlow(w * 0.66, h * 0.06, w * 0.24, h * 0.22, GC.WithAlpha(GC.colors.red, 22), Ss(360), Ss(220))

	GC.DrawGlow(w * 0.02, h * 0.86, w * 0.2, h * 0.16, GC.WithAlpha(GC.colors.red, 15), Ss(320), Ss(200))

	local spacing = Ss(54)
	local drift = (CurTime() * Ss(5)) % spacing
	GC.DrawDiagonalHatch(-spacing * 2 + drift, 0, w + spacing * 2, h, GC.WithAlpha(GC.colors.red, 6), spacing)

	surface.SetMaterial(gradUp)
	surface.SetDrawColor(8, 8, 8, 55)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradDown)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradR)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradL)
	surface.DrawTexturedRect(0, 0, w, h)
end

PANEL.curMul = 0
PANEL.wishMul = 3
PANEL.nextVarChange = 0

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.005

local redtint = {
	[ "$pp_colour_addr" ] = 0.01,
	[ "$pp_colour_addg" ] = 0,
	[ "$pp_colour_addb" ] = 0,
	[ "$pp_colour_brightness" ] = 0.01,
	[ "$pp_colour_contrast" ] = 0.95,
	[ "$pp_colour_colour" ] = 1,
	[ "$pp_colour_mulr" ] = 0,
	[ "$pp_colour_mulg" ] = 0,
	[ "$pp_colour_mulb" ] = 0
}

function PANEL:PaintOver(w, h)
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
	DrawColorModify(redtint)

	render.DrawMercFilmGrain(3, 2, 0.075 * factor, 0, 0.7)

	self:PaintSweep(w, h)
end

function PANEL:ShowNotice(seconds, text)
	if (!IsValid(self.notice)) then return end

	local notice = self.notice

	notice:SetText(tostring(text or ""))
	notice:SizeToContents()

	local padX, padY = Ss(28), Ss(12)
	notice:SetSize(notice:GetWide() + padX * 2, notice:GetTall() + padY * 2)
	notice:SetAlignX(TEXT_ALIGN_CENTER)
	notice:SetAlignY(TEXT_ALIGN_CENTER)

	notice.bornAt = CurTime()
	notice.total = math.max(tonumber(seconds) or 3, NOTICE_IN + NOTICE_OUT)
	notice.baseY = Sh(96)
	notice.enterFrom = notice:IsVisible() and (notice.anim or 0) or 0
	notice.anim = notice.enterFrom

	notice.Think = function(s)
		local age = CurTime() - s.bornAt
		local rise = Ss(NOTICE_RISE)

		local enter = math.Clamp(age / NOTICE_IN, 0, 1)
		enter = s.enterFrom + (1 - s.enterFrom) * (1 - (1 - enter) ^ 3)

		local leave = math.Clamp((age - (s.total - NOTICE_OUT)) / NOTICE_OUT, 0, 1) ^ 2

		s.anim = enter * (1 - leave)
		s:SetPos(ScrW() * 0.5 - s:GetWide() * 0.5, s.baseY - rise * (1 - enter) - rise * leave)
		s:SetTextColor(GC.WithAlpha(GC.colors.amber, 255 * s.anim))

		if (age >= s.total) then
			s.anim = 0
			s:SetVisible(false)
			s.Think = nil
		end
	end

	local basePaint = vgui.GetControlTable("ixGratuaLabel").Paint
	notice.Paint = function(s, w, h)
		local a = s.anim or 0
		if (a <= 0.004) then return end

		local pulse = 0.5 + 0.5 * math.sin(CurTime() * 4)
		local notch = GC.Notch(Ss(8), "trbl")

		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 242 * a), notch)
		GC.DrawGlow(0, 0, w, h, GC.WithAlpha(GC.colors.amber, (22 + 16 * pulse) * a), Ss(12), Ss(8))
		GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(GC.colors.amber, 210 * a), Ss(2), notch)

		if (basePaint) then
			basePaint(s, w, h)
		end
	end

	notice:SetVisible(true)
	notice:Think()

	timer.Remove("ixGratuaCharMenuNotice")
end

function PANEL:IsClosing()
	return self.bClosing == true
end

function PANEL:OnCharacterLoadFailed(message)
	self.awaitLoad = nil
	self.bClosing = false
	self:ShowNotice(4, message)
end

function PANEL:OnCharacterDeleted(character)
	if (self.currentView == "load") then
		self:ShowLoad()
	end
end

function PANEL:Think()
	if (self.awaitLoad and !self.sweepStart) then
		local client = LocalPlayer()
		if (IsValid(client) and client.GetCharacter and client:GetCharacter()) then
			self:Remove()
		end
	end

	if (self.awaitCreate and CurTime() > (self.createDeadline or 0)) then
		self.awaitCreate = nil
		self:ShowNotice(4, L("gcCreateTimeout"))
	end
end

function PANEL:OnRemove()
	if (self.channel and IsValid(self.channel)) then
		self.channel:Stop()
	end

	if (ix.gui.gratuaCharMenu == self) then
		ix.gui.gratuaCharMenu = nil
	end

	if (ix.gui.characterMenu == self) then
		ix.gui.characterMenu = nil
	end
end

function PANEL:OnCharacterAuthed(id)
	self.awaitCreate = nil
	self:ShowNotice(3, L("gcCreated"))

	local character = ix.char.loaded[id]
	if (character) then
		self:ChooseCharacter(character)
	else
		self:ShowLoad()
	end
end

function PANEL:GetCharacters()
	local characters = {}

	for _, id in ipairs(ix.characters or {}) do
		local character = ix.char and ix.char.loaded and ix.char.loaded[id]
		if (character) then
			characters[#characters + 1] = character
		end
	end

	return characters
end

function PANEL:SwapContent()
	if (IsValid(self.content)) then
		self.content:Remove()
	end

	if (IsValid(self.rootArt)) then
		self.rootArt:Remove()
		self.rootArt = nil
	end

	local content = self:Add("Panel")
	content:Dock(FILL)
	content:SetAlpha(0)
	content:AlphaTo(255, 0.25, 0)
	self.content = content

	return content
end

local function AddChrome(content, aurText, titleText)
	local frame = content:Add("ixGratuaHudFrame")
	frame:Dock(FILL)
	frame:SetZPos(-20)

	local head = content:Add("Panel")
	head:SetPos(Sw(120), Sh(64))
	head:SetSize(Sw(700), Sh(84))
	head:SetZPos(5)
	head.Paint = function(_, w, h)
		GC.DrawAurText(aurText, GC.GetFont("aur", 14), 0, 0, GC.WithAlpha(GC.colors.redMid, 200))

		GC.DrawText(titleText:utf8upper(), GC.GetFont("disp", 34), 0, Sh(22), GC.colors.red)
	end

	local ticks = content:Add("ixGratuaTicks")
	ticks:SetSize(Sw(360), Sh(20))
	ticks:SetPos(ScrW() - Sw(120) - Sw(360), Sh(58))
	ticks:SetZPos(5)

	local rail = content:Add("ixGratuaRailComb")
	rail:SetSize(ScrW() - Sw(84), Sh(46))
	rail:SetPos(Sw(42), ScrH() - Sh(74))
	rail:SetZPos(-10)

	return frame
end

local function ReadoutRow(parent, keyText, tallRef)
	local row = parent:Add("Panel")
	row:Dock(TOP)
	row:SetTall(Ss(tallRef or 44))
	GC.DockMargin(row, 0, 0, 0, 10)
	row.Paint = function(_, w, h)
		surface.SetDrawColor(GC.colors.redGhost)
		surface.DrawRect(0, h - math.max(1, Ss(1)), w, math.max(1, Ss(1)))
	end

	local key = row:Add("ixGratuaLabel")
	key:SetPreset("sub")
	key:SetTextSize(15)
	key:SetText(keyText)
	key:SetAlignY(TEXT_ALIGN_CENTER)
	key:Dock(LEFT)
	key:SetWide(Ss(200))

	local value = row:Add("ixGratuaLabel")
	value:SetPreset("disp")
	value:SetTextSize(26)
	value:SetText("—")
	value:SetAlignX(TEXT_ALIGN_RIGHT)
	value:SetAlignY(TEXT_ALIGN_CENTER)
	value:Dock(FILL)

	return row, value
end

local function TerminalPanel(parent, notchCorners, brackets, opts)
	opts = opts or {}

	local panel = parent:Add("EditablePanel")
	panel.Paint = function(s, w, h)
		local scoped = GC.MGFXBegin(s, w, h)
		local notch = GC.Notch(Ss(opts.notchRef or 26), notchCorners or "tr")

		GC.DrawSurfacePanel(0, 0, w, h, {
			notch = notch,
			alpha = opts.alpha or 244,
			worn = (scoped and opts.worn != false) or nil,
			border = opts.border or GC.colors.redLine,
			shadow = opts.shadow or "rest"
		})

		if (scoped) then
			GC.WornChamfer(0, 0, w, h, opts.notchRef or 26, notchCorners or "tr", {
				worn = false,
				fill = Color(0, 0, 0, 0),
				innerGlow = {
					color = GC.WithAlpha(GC.colors.red, 34),
					width = Ss(30),
					strength = 0.9,
					softness = 0.6
				}
			})
		end

		if (scoped) then
			GC.MGFXEnd()
		end

		if (brackets) then
			GC.DrawBrackets(0, 0, w, h, Ss(30), Ss(3), GC.colors.red, brackets)
		end
	end

	return panel
end

local function DashedPreviewPanel(parent)
	local panel = parent:Add("EditablePanel")
	panel.Paint = function(s, w, h)
		local scoped = GC.MGFXBegin(s, w, h)

		if (scoped) then
			GC.WornChamfer(0, 0, w, h, 0, nil, {
				cuts = {tl = 0, tr = 0, br = 0, bl = 0},
				fill = GC.WithAlpha(GC.colors.well, 140),
				worn = {color = Color(0, 0, 0, 26), edge = 0.3},
				innerGlow = {
					color = GC.WithAlpha(GC.colors.red, 26),
					width = Ss(34),
					strength = 0.8,
					softness = 0.65
				}
			})
		else
			surface.SetDrawColor(GC.WithAlpha(GC.colors.well, 140))
			surface.DrawRect(0, 0, w, h)
		end

		if (scoped) then
			GC.MGFXEnd()
		end
		GC.DrawDashedRect(0, 0, w, h, GC.WithAlpha(GC.colors.red, 100), Ss(2))
	end
	panel.PaintOver = function(s, w, h)
		GC.DrawBrackets(0, 0, w, h, Ss(30), Ss(3), GC.colors.red, "all")
	end

	return panel
end

local REVEAL_TIME = 0.6

local ccMat = Material("pp/colour")
ccMat:SetFloat("$pp_colour_addr", 0.018)
ccMat:SetFloat("$pp_colour_addg", 0)
ccMat:SetFloat("$pp_colour_addb", 0)
ccMat:SetFloat("$pp_colour_brightness", -0.09)
ccMat:SetFloat("$pp_colour_contrast", 1.12)
ccMat:SetFloat("$pp_colour_colour", 0.68)
ccMat:SetFloat("$pp_colour_mulr", 0.4)
ccMat:SetFloat("$pp_colour_mulg", 0)
ccMat:SetFloat("$pp_colour_mulb", 0)

local function ApplyCharacterAppearance(model, character)
	if (!IsValid(model) or !character or !character.GetData) then return end

	local ent = model.Entity
	if (!IsValid(ent)) then return end

	ent:SetSkin(tonumber(character:GetData("skin", 0)) or 0)

	for _, v in ipairs(ent:GetBodyGroups()) do
		ent:SetBodygroup(v.id, 0)
	end

	for k, v in pairs(character:GetData("groups", {})) do
		ent:SetBodygroup(tonumber(k) or 0, tonumber(v) or 0)
	end
end

local function ClipBounds(panel, x, y, w, h)
	local x1, y1, x2, y2 = x, y, x + w, y + h
	local parent = panel:GetParent()

	while (IsValid(parent)) do
		local px, py = parent:LocalToScreen(0, 0)

		x1, y1 = math.max(x1, px), math.max(y1, py)
		x2, y2 = math.min(x2, px + parent:GetWide()), math.min(y2, py + parent:GetTall())

		parent = parent:GetParent()
	end

	return x1, y1, x2, y2
end

local function StyleModelPanel(model)
	model.revealStart = SysTime()

	local baseSetModel = model.SetModel
	model.SetModel = function(s, ...)
		s.revealStart = SysTime()
		return baseSetModel(s, ...)
	end

	model.Paint = function(s, w, h)
		if (!IsValid(s.Entity)) then return end

		local frac = math.Clamp((SysTime() - (s.revealStart or 0)) / REVEAL_TIME, 0, 1)
		frac = 1 - (1 - frac) ^ 3

		local x, y = s:LocalToScreen(0, 0)
		local oldClip = DisableClipping(false)

		local cx1, cy1, cx2, cy2 = ClipBounds(s, x, y, w, h)

		if (frac < 1) then
			cy1 = math.max(cy1, y + h * (1 - frac))
		end

		if (cx2 <= cx1 or cy2 <= cy1) then
			DisableClipping(oldClip)
			return
		end

		render.SetScissorRect(cx1, cy1, cx2, cy2, true)

		s:LayoutEntity(s.Entity)

		cam.Start3D(s.vCamPos, (s.vLookatPos - s.vCamPos):Angle(), s.fFOV, x, y, w, h, 5, 4096)
		render.SuppressEngineLighting(true)
		render.SetLightingOrigin(s.Entity:GetPos())
		render.SetColorModulation(0.96, 0.82, 0.76)
		render.SetModelLighting(0, 1.3, 1.15, 1.1)
		render.SetModelLighting(1, 0.14, 0.05, 0.04)
		render.SetModelLighting(2, 0.34, 0.12, 0.1)
		render.SetModelLighting(3, 0.34, 0.12, 0.1)
		render.SetModelLighting(4, 0.5, 0.2, 0.15)

		s.Entity:DrawModel()

		render.SetColorModulation(1, 1, 1)
		render.SuppressEngineLighting(false)
		cam.End3D()

		if (cx1 > x or cy1 > y or cx2 < x + w or cy2 < y + h) then
			render.SetScissorRect(0, 0, 0, 0, false)
			DisableClipping(oldClip)
			return
		end

		render.UpdateScreenEffectTexture()
		ccMat:SetTexture("$fbtexture", render.GetScreenEffectTexture())

		render.ClearStencil()
		render.SetStencilEnable(true)
		render.SetStencilWriteMask(255)
		render.SetStencilTestMask(255)
		render.SetStencilReferenceValue(1)
		render.SetStencilCompareFunction(STENCIL_ALWAYS)
		render.SetStencilPassOperation(STENCIL_REPLACE)
		render.SetStencilFailOperation(STENCIL_KEEP)
		render.SetStencilZFailOperation(STENCIL_REPLACE)

		cam.Start3D(s.vCamPos, (s.vLookatPos - s.vCamPos):Angle(), s.fFOV, x, y, w, h, 5, 4096)
		render.OverrideColorWriteEnable(true, false)
		render.SuppressEngineLighting(true)

		s.Entity:DrawModel()

		render.SuppressEngineLighting(false)
		render.OverrideColorWriteEnable(false, false)
		cam.End3D()

		render.SetStencilCompareFunction(STENCIL_EQUAL)
		render.SetStencilPassOperation(STENCIL_KEEP)
		render.SetStencilZFailOperation(STENCIL_KEEP)

		render.SetMaterial(ccMat)
		render.DrawScreenQuad()

		render.SetStencilEnable(false)
		render.SetScissorRect(0, 0, 0, 0, false)

		if (frac < 1) then
			local edgeY = h * (1 - frac)
			local fade = 1 - frac

			GC.DrawGlow(0, edgeY - Ss(2), w, Ss(4), GC.WithAlpha(GC.colors.red, 60 + 140 * fade), Ss(12), Ss(3))

			surface.SetDrawColor(GC.WithAlpha(GC.colors.redHot, 90 + 165 * fade))
			surface.DrawRect(0, edgeY, w, math.max(1, Ss(2)))

			surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 90 * fade))
			local px = 0
			while (px < w) do
				surface.DrawRect(px, edgeY - Ss(7), Ss(2), Ss(5))
				px = px + Ss(22)
			end
		end

		DisableClipping(oldClip)
	end
end

local function AimHeadAtCursor(s, ent)
	local w, h = s:GetSize()
	if (w < 1 or h < 1) then return 0, 0 end

	local mx, my = s:ScreenToLocal(gui.MousePos())
	local nx = math.Clamp(mx / w - 0.5, -0.7, 0.7)
	local ny = math.Clamp(my / h - 0.5, -0.7, 0.7)

	s.headYaw = GC.Approach(s.headYaw or 0, nx * 55, 10)
	s.headPitch = GC.Approach(s.headPitch or 0, ny * 25, 10)

	ent:SetPoseParameter("head_yaw", s.headYaw)
	ent:SetPoseParameter("head_pitch", s.headPitch)

	return nx, ny
end

local function FitFullBody(model)
	model:SetFOV(15)
	model:SetCamPos(Vector(74, -6, 44))
	model:SetLookAt(Vector(0, 0, 55))
	model.LayoutEntity = function(s, ent)
		if (IsValid(ent)) then
			local nx = AimHeadAtCursor(s, ent)
			ent:SetAngles(Angle(0, -24 + math.Clamp(nx * 2, -24, 24), 0))
		end
	end
end

function PANEL:ShowRoot()
	self.currentView = "root"

	local content = self:SwapContent()
	local characters = self:GetCharacters()

	local rightW = math.floor(ScrW() * 0.62)

	local art = self:Add("Panel")
	art:SetSize(rightW, ScrH())
	art:SetPos(ScrW() - rightW, 0)
	art:SetZPos(-15)

	self.rootArt = art

	if (characters[1] and characters[1].GetModel) then
		local model = art:Add("DModelPanel")
		model:Dock(FILL)
		GC.DockMargin(model, 180, 40, 0, 0)

		model:SetModel(characters[1]:GetModel() or "")
		ApplyCharacterAppearance(model, characters[1])
		FitFullBody(model)
		model:SetFOV(22)
		model:SetCamPos(Vector(74, -6, 66))
		model:SetLookAt(Vector(0, 0, 61))
		StyleModelPanel(model)
	end

	local curves = art:Add("ixGratuaGravityWell")
	curves:Dock(FILL)

	art.PaintOver = function(_, w, h)
		GC.DrawGlow(-w * 0.55, -Ss(200), w * 0.52, h + Ss(400), Color(10, 8, 7, 252), w * 0.34, Ss(40))
	end

	local left = content:Add("Panel")
	left:Dock(LEFT)
	left:SetWide(Sw(840))
	left:DockMargin(Sw(96), Sh(70), Sw(40), Sh(18))
	left:SetZPos(10)

	local footer = left:Add("Panel")
	footer:Dock(BOTTOM)
	footer:SetTall(Sh(44))

	local build = footer:Add("ixGratuaLabel")
	build:SetPreset("sub")
	build:SetTextSize(16)
	build:SetText(L("gcBuild", Schema and Schema.ver or "dev", Schema and Schema.state or "-"))
	build:SetAlignY(TEXT_ALIGN_CENTER)
	build:Dock(FILL)

	local logo = left:Add("ixGratuaLogo")
	logo:Dock(TOP)
	logo:SetTall(Sh(150))
	logo:DockMargin(0, 0, Sw(280), Sh(14))

	local function Label(preset, size, text, glow, bottom)
		local lbl = left:Add("ixGratuaLabel")
		lbl:SetPreset(preset)
		lbl:SetTextSize(size)
		lbl:SetText(text)
		if (glow) then
			lbl:SetGlowColor(glow)
		end

		lbl:SizeToContents()
		lbl:Dock(TOP)
		lbl:DockMargin(0, 0, 0, Sh(bottom or 6))

		return lbl
	end

	Label("aur", 18, "CRY'ESH NAASADE · CHAPTER ONE")
	Label("dispGlow", 96, L("gcBrandName"), GC.colors.redGlow, 2)
	Label("label", 30, L("gcMenuAct"), nil, 18)

	local rule = left:Add("ixGratuaTitleRule")
	rule:Dock(TOP)
	rule:SetTall(Ss(16))
	rule:DockMargin(0, 0, Sw(240), Sh(24))

	local items = {
		{
			text = L("gcMenuNew"),
			OnClick = function() self:OnCreatePressed() end
		},
		{
			text = L("gcMenuContinue"),
			OnClick = function() self:ChooseCharacter(characters[1]) end,
			bNeedChars = true
		},
		{
			text = L("gcMenuLoad"),
			OnClick = function() self:ShowLoad() end,
			bNeedChars = true
		},
		{
			text = L("gcMenuExit"),
			OnClick = function() self:OnExitPressed() end
		}
	}

	for _, info in ipairs(items) do
		if (info.bNeedChars and #characters == 0) then continue end

		local item = left:Add("ixGratuaNavItem")
		item:SetActiveText(info.text)
		item:SetTextSizeRef(54)
		item:Dock(TOP)
		item:SetTall(Ss(64))
		item:DockMargin(0, 0, 0, Ss(6))
		item.DoClick = info.OnClick
	end

	local ruleBottom = left:Add("ixGratuaTitleRule")
	ruleBottom:Dock(TOP)
	ruleBottom:SetTall(Ss(16))
	ruleBottom:DockMargin(0, Sh(24), Sw(240), Sh(8))

	Label("aur", 15, "NU KYR'ADYC · NU KYRAMUD · NU TRACINYA")

	local pillW, pillH = Ss(330), Ss(46)
	local pill = content:Add("EditablePanel")
	pill:SetSize(pillW, pillH)
	pill:SetPos(ScrW() - pillW - Sw(64), ScrH() - pillH - Sh(74))
	pill:SetZPos(15)
	pill.Paint = function(s, w, h)
		local notch = GC.Notch(Ss(10), "trbl")

		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 216), notch)
		GC.DrawGlow(0, 0, w, h, GC.WithAlpha(GC.colors.cyan, 26), Ss(14), Ss(10))
		GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(GC.colors.cyan, 190), Ss(2), notch)

		GC.DrawText(
			s.serverText or L("gcServerOnline", 0, 0),
			GC.GetFont("label", 18),
			Ss(20),
			h * 0.5,
			GC.colors.cyan,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end
	pill.Think = function(s)
		if (player and player.GetAll) then
			s.serverText = L("gcServerOnline", #player.GetAll(), game.MaxPlayers())
		end
	end
end

function PANEL:OnCreatePressed()
	local maximum = hook.Run("GetMaxPlayerCharacter", LocalPlayer()) or ix.config.Get("maxCharacters", 5)

	if (#(ix.characters or {}) >= maximum) then
		self:ShowNotice(3, L("maxCharacters"))
		return
	end

	if (ix.config.Get("CharCreationDisabled", false)
	and !(CAMI and CAMI.PlayerHasAccess and CAMI.PlayerHasAccess(LocalPlayer(), "Helix - Character Creation Bypass"))) then
		self:ShowNotice(3, L("gcCreationDisabled"))
		return
	end

	self:ShowCreate()
end

function PANEL:OnExitPressed()
	Derma_Query(L("gcExitConfirm"), L("gcMenuExit"), L("gcYes"), function()
		RunConsoleCommand("disconnect")
	end, L("gcNo"))
end

local SWEEP_TIME = 0.75
local HOLD_TIME = 2.5

function PANEL:StartLoadSweep()
	if (self.sweepStart) then return end

	self.sweepStart = SysTime()
	self:SetKeyboardInputEnabled(false)
	self:SetMouseInputEnabled(false)

	if (IsValid(self.content)) then
		self.content:SetMouseInputEnabled(false)
	end
end

function PANEL:PaintSweep(w, h)
	if (!self.sweepStart) then return end

	local frac = math.Clamp((SysTime() - self.sweepStart) / SWEEP_TIME, 0, 1)
	frac = frac * frac * (3 - 2 * frac)

	local edgeY = h * (1 - frac)

	surface.SetDrawColor(6, 5, 4, 255)
	surface.DrawRect(0, edgeY, w, h - edgeY)

	if (frac < 1) then
		GC.DrawGlow(0, edgeY - Ss(3), w, Ss(6), GC.WithAlpha(GC.colors.redHot, 150), Ss(20), Ss(4))

		surface.SetDrawColor(GC.colors.redHot)
		surface.DrawRect(0, edgeY, w, math.max(1, Ss(2)))

		surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 120))
		local px = 0
		while (px < w) do
			surface.DrawRect(px, edgeY - Ss(9), Ss(2), Ss(7))
			px = px + Ss(26)
		end
	end

	if (frac >= 1 and !self.bHandedOff) then
		self.bHandedOff = true
		self:ShowLoadingScreen()
	end
end

function PANEL:ShowLoadingScreen()
	if (IsValid(ix.gui.gratuaLoading)) then
		ix.gui.gratuaLoading:Remove()
	end

	local screen = vgui.Create("ixGratuaLoadingScreen")
	screen:SetHoldTime(HOLD_TIME)
	screen.character = self.loadingCharacter

	self:SetVisible(false)
end

function PANEL:ChooseCharacter(character)
	if (!character or self.sweepStart) then return end

	self.awaitLoad = true
	self.bClosing = true
	self.loadingCharacter = character

	self:StartLoadSweep()

	net.Start("ixCharacterChoose")
	net.WriteUInt(character:GetID(), 32)
	net.SendToServer()
end

local function CharacterMeta(character)
	local factionTable = ix.faction and ix.faction.indices and ix.faction.indices[character:GetFaction()]
	local factionName = factionTable and L(factionTable.name) or "—"
	local classTable = character.GetClassTable and character:GetClassTable()
	local className = classTable and classTable:GetName() or L("gcNoClass")

	return factionName, className, factionTable
end

function PANEL:ShowLoad()
	self.currentView = "load"

	local content = self:SwapContent()
	AddChrome(content, "CRY'ESH GAI · DATA RETRIEVAL", L("gcLoadTitle"))

	local body = content:Add("Panel")
	body:Dock(FILL)
	body:DockMargin(Sw(120), Sh(140), Sw(120), Sh(96))

	local rosterCol = body:Add("Panel")
	rosterCol:Dock(LEFT)
	rosterCol:SetWide(Sw(520))

	local rosterLbl = rosterCol:Add("ixGratuaLabel")
	rosterLbl:SetPreset("label")
	rosterLbl:SetTextSize(30)
	rosterLbl:SetText(L("gcYourHeroes"))
	rosterLbl:SizeToContents()
	rosterLbl:Dock(TOP)
	rosterLbl:DockMargin(0, 0, 0, Sh(18))

	local rosterScroll = rosterCol:Add("ixGratuaScroll")
	rosterScroll:Dock(FILL)

	local detail = TerminalPanel(body, "tr", "bl", {notchRef = 0})
	detail:Dock(FILL)
	detail:DockMargin(Sw(56), 0, 0, 0)

	local detailLbl = detail:Add("ixGratuaLabel")
	detailLbl:SetPreset("label")
	detailLbl:SetTextSize(30)
	detailLbl:SetText(L("gcSelectedHero"))
	detailLbl:SetPos(Ss(40), Ss(30))
	detailLbl:SizeToContents()

	local nameLbl = detail:Add("ixGratuaLabel")
	nameLbl:SetPreset("dispGlow")
	nameLbl:SetTextSize(56)
	nameLbl:SetGlowColor(GC.colors.redGlow)
	nameLbl:SetText("—")
	nameLbl:SetPos(Ss(40), Ss(84))
	nameLbl:SizeToContents()

	local rows = {}
	local rowCol = detail:Add("Panel")
	rowCol:SetPos(Ss(40), Ss(170))
	rowCol:SetSize(Ss(520), Ss(240))

	for _, def in ipairs({
		{"gcPickGender", "gender"},
		{"gcFaction", "faction"},
		{"gcClass", "class"},
		{"gcCredits", "money"}
	}) do
		local _, value = ReadoutRow(rowCol, L(def[1]))
		rows[ def[2] ] = value
	end

	rows.money:SetTextColor(GC.colors.amber)

	local sigil = detail:Add("Panel")
	sigil:SetSize(Ss(300), Ss(84))
	sigil.PerformLayout = function(s)
		s:SetPos(Ss(40), detail:GetTall() - Ss(200))
	end
	sigil.Paint = function(_, w, h)
		GC.DrawTally(0, 0, Ss(78), h, GC.WithAlpha(GC.colors.red, 140))

		GC.DrawDotField(Ss(96), Ss(6), w - Ss(96), h - Ss(12), GC.WithAlpha(GC.colors.redMid, 90))
	end

	local preview = DashedPreviewPanel(detail)
	preview.PerformLayout = function(s)
		local dw = detail:GetWide()
		s:SetSize(Ss(400), detail:GetTall() - Ss(196))
		s:SetPos(dw - s:GetWide() - Ss(40), Ss(84))
	end

	local model = preview:Add("DModelPanel")
	model:Dock(FILL)
	model:DockMargin(Ss(6), Ss(6), Ss(6), Ss(6))
	FitFullBody(model)
	StyleModelPanel(model)

	local selected
	local cards = {}

	local function SelectCharacter(character, card)
		selected = character
		if (!character) then return end

		for _, other in ipairs(cards) do
			other.bSelected = (other.ixCharacter == character)
		end

		local factionName, className = CharacterMeta(character)

		nameLbl:SetText(string.utf8upper(character:GetName() or ""))
		nameLbl:SizeToContents()

		local gender = character.GetGender and character:GetGender() or (character.GetData and character:GetData("gender"))
		rows.gender:SetText(gender == "female" and L("gcGenderFemale") or L("gcGenderMale"))
		rows.faction:SetText(string.utf8upper(factionName))
		rows.class:SetText(string.utf8upper(className))

		local money = character.GetMoney and character:GetMoney() or 0
		rows.money:SetText(string.Comma(money or 0))

		local mdl = character.GetModel and character:GetModel()

		if (isstring(mdl)) then
			model:SetModel(mdl)
			ApplyCharacterAppearance(model, character)
		end
	end

	local function AddCard(character)
		local factionName, className, factionTable = CharacterMeta(character)

		local card = rosterScroll:Add("EditablePanel")
		card:Dock(TOP)
		card:SetTall(Ss(92))
		GC.DockMargin(card, 0, 0, 8, 12)
		card:SetCursor("hand")
		card.hot = 0
		card.sel = 0
		card.ixCharacter = character
		cards[#cards + 1] = card

		card.Paint = function(s, w, h)
			s.hot = GC.Approach(s.hot, s:IsHovered() and 1 or 0)
			s.sel = GC.Approach(s.sel, s.bSelected and 1 or 0, 14)

			local slide = Ss(8) * s.sel + Ss(4) * s.hot * (1 - s.sel)
			local scoped = GC.MGFXBegin(s, w, h)

			GC.DrawSurfacePanel(slide, 0, w - slide, h, {
				notch = GC.Notch(Ss(10), "tr"),
				alpha = 240,
				hot = s.hot,
				sel = s.sel,
				worn = scoped or nil,
				border = s.bSelected and GC.colors.red or GC.colors.redLine
			})

			local lit = math.max(s.hot * 0.5, s.sel)
			if (scoped and lit > 0.03) then
				GC.WornChamfer(slide, 0, w - slide, h, 10, "tr", {
					worn = false,
					fill = Color(0, 0, 0, 0),
					innerGlow = {
						color = GC.WithAlpha(GC.colors.redHot, 76 * lit),
						width = Ss(18),
						strength = 1,
						softness = 0.6
					}
				})
			end

			if (scoped) then
				GC.MGFXEnd()
			end

			if (s.sel > 0.01) then
				surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 255 * s.sel))
				surface.DrawRect(0, Ss(6), Ss(5), h - Ss(12))
			end
		end

		local thumb = card:Add("DModelPanel")
		thumb:Dock(LEFT)
		thumb:SetWide(Ss(72))
		GC.DockMargin(thumb, 16, 10, 0, 10)
		thumb:SetMouseInputEnabled(false)

		local mdl = character.GetModel and character:GetModel()
		if (isstring(mdl)) then
			thumb:SetModel(mdl)
			ApplyCharacterAppearance(thumb, character)

			local ent = thumb:GetEntity()
			local headPos = Vector(0, 0, 64)

			if (IsValid(ent)) then
				local headBone = ent:LookupBone("ValveBiped.Bip01_Head1")
				if (headBone) then
					local pos = ent:GetBonePosition(headBone)
					if (pos) then
						headPos = pos
					end
				end
			end

			thumb:SetFOV(24)
			thumb:SetCamPos(Vector(26, 5, headPos.z + 2))
			thumb:SetLookAt(Vector(0, 0, headPos.z + 1))
			thumb.LayoutEntity = function(_, modelEnt)
				if (IsValid(modelEnt)) then
					modelEnt:SetAngles(Angle(0, 18, 0))
				end
			end
			StyleModelPanel(thumb)
		end

		local disc = card:Add("ixGratuaIconDisc")
		disc:SetWide(Ss(52))
		disc:Dock(RIGHT)
		GC.DockMargin(disc, 0, 20, 16, 20)
		disc:SetMonogram(GC.Codeify(factionName, 2, "GC"))
		disc:SetAccent(factionTable and factionTable.color or GC.colors.red)
		disc.Think = function(s) s:SetActiveFrac(card.sel) end

		local nameRow = card:Add("ixGratuaLabel")
		nameRow:SetPreset("disp")
		nameRow:SetTextSize(28)
		nameRow:SetText(string.utf8upper(character:GetName() or ""))
		nameRow:Dock(TOP)
		GC.DockMargin(nameRow, 20, 14, 8, 0)
		nameRow:SetTall(Ss(32))
		nameRow.Think = function(s)
			s:SetTextColor(card.bSelected and GC.colors.redHot or GC.colors.red)
		end

		local meta = card:Add("ixGratuaLabel")
		meta:SetPreset("sub")
		meta:SetTextSize(14)
		meta:SetText(string.utf8upper(factionName.." · "..className))
		meta:Dock(TOP)
		GC.DockMargin(meta, 20, 2, 8, 0)
		meta:SetTall(Ss(18))

		card.OnCursorEntered = function() GC.PlayHover() end
		card.OnMousePressed = function() GC.PlayPress() end
		card.OnMouseReleased = function(s, code)
			if (code == MOUSE_LEFT) then
				SelectCharacter(character, s)
			end
		end

		return card
	end

	local characters = self:GetCharacters()

	for _, character in ipairs(characters) do
		AddCard(character)
	end

	local newCard = rosterScroll:Add("EditablePanel")
	newCard:Dock(TOP)
	newCard:SetTall(Ss(70))
	GC.DockMargin(newCard, 0, 0, 8, 0)
	newCard:SetCursor("hand")
	newCard.hot = 0
	newCard.Paint = function(s, w, h)
		s.hot = GC.Approach(s.hot, s:IsHovered() and 1 or 0)

		GC.DrawDashedRect(0, 0, w, h, GC.WithAlpha(GC.colors.red, 90 + 130 * s.hot), Ss(2))
		if (s.hot > 0.01) then
			GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.red, 16 * s.hot))
		end

		GC.DrawText(
			L("gcNewHero"),
			GC.GetFont("label", 24),
			w * 0.5,
			h * 0.5,
			GC.LerpColor(s.hot, GC.colors.redMid, GC.colors.redHot),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
	newCard.OnCursorEntered = function() GC.PlayHover() end
	newCard.OnMousePressed = function() GC.PlayPress() end
	newCard.OnMouseReleased = function(_, code)
		if (code == MOUSE_LEFT) then
			self:OnCreatePressed()
		end
	end

	if (cards[1]) then
		SelectCharacter(cards[1].ixCharacter, cards[1])
	end

	local back = detail:Add("ixGratuaButton")
	back:SetButtonStyle("ghost")
	back:SetActiveText(L("gcPrev"))
	back:SetTextSizeRef(20)
	back:SizeToContents()
	back.PerformLayout = function(s)
		s:SetPos(Ss(40), detail:GetTall() - Ss(84))
	end
	back.DoClick = function() self:ShowRoot() end

	local playButton = detail:Add("ixGratuaButton")
	playButton:SetButtonStyle("solid")
	playButton:SetActiveText(L("gcContinue"))
	playButton:SetTextSizeRef(20)
	playButton:SizeToContents()
	playButton.PerformLayout = function(s)
		s:SetPos(detail:GetWide() - s:GetWide() - Ss(40), detail:GetTall() - Ss(84))
	end
	playButton.DoClick = function()
		self:ChooseCharacter(selected)
	end

	local delete = detail:Add("ixGratuaButton")
	delete:SetActiveText(L("gcDelete"))
	delete:SetAccent(GC.colors.redMid)
	delete:SetTextSizeRef(20)
	delete:SizeToContents()
	delete.PerformLayout = function(s)
		s:SetPos(playButton:GetX() - s:GetWide() - Ss(12), detail:GetTall() - Ss(84))
	end
	delete.DoClick = function()
		if (!selected) then return end

		local id = selected:GetID()

		Derma_Query(L("gcDeleteConfirm", selected:GetName() or ""), L("gcDelete"), L("gcYes"), function()
			net.Start("ixCharacterDelete")
				net.WriteUInt(id, 32)
			net.SendToServer()
		end, L("gcNo"))
	end
end

local function DefaultCreation()
	return {
		name = "",
		description = "",
		faction = nil,
		gender = nil,
		model = nil,
		data = {skin = 0},
		charClass = nil,
		skillLevels = {},
		traits = {}
	}
end

function PANEL:GetSelectableFactions()
	local factions = {}

	for _, faction in ipairs(ix.faction.indices or {}) do
		local bAllowed = faction.isDefault

		if (!bAllowed and ix.faction.HasWhitelist) then
			bAllowed = ix.faction.HasWhitelist(faction.index)
		end

		if (bAllowed) then
			factions[#factions + 1] = faction
		end
	end

	return factions
end

function PANEL:CreationModels()
	local faction = ix.faction.indices[self.creation.faction or 0]
	if (!faction) then return {} end

	local armor = faction.armorModel

	if (armor) then
		return armor[(self.creation.gender == "female") and "female" or "male"] or {}
	end

	if (faction.GetNoGender and faction:GetNoGender(LocalPlayer())) then
		return faction:GetModels(LocalPlayer()) or {}
	end

	if (self.creation.gender == "female" and faction.GetModelsFemale) then
		return faction:GetModelsFemale(LocalPlayer()) or {}
	end

	if (faction.GetModelsMale) then
		return faction:GetModelsMale(LocalPlayer()) or {}
	end

	return faction:GetModels(LocalPlayer()) or {}
end

function PANEL:CreationTraitContext()
	local creation = self.creation
	local faction = ix.faction.indices[creation.faction or 0]

	return {
		bCreation = true,
		points = ix.config.Get("traitCreationPoints", 3),
		maxCount = ix.config.Get("traitCreationMax", 5),
		class = creation.charClass,
		faction = faction and faction.uniqueID or nil,
		have = {},
		GetSkillLevel = function(skillID)
			local level = creation.skillLevels[skillID]
			if (level != nil) then return level end

			local skill = ix.skill.Get(skillID)
			return skill and skill.startingLevel or 0
		end
	}
end

function PANEL:ShowCreate()
	self.currentView = "create"
	self.creation = DefaultCreation()
	self.creationStep = 1
	self.creationReached = 1

	local content = self:SwapContent()
	AddChrome(content, "CRY'ESH VERDA · BIOMETRIC INTAKE", L("gcCreateTitle"))

	local body = content:Add("Panel")
	body:Dock(FILL)
	body:DockMargin(Sw(120), Sh(140), Sw(120), Sh(96))

	local navCol = body:Add("Panel")
	navCol:Dock(LEFT)
	navCol:SetWide(Ss(400))

	local sigilRow = navCol:Add("Panel")
	sigilRow:Dock(TOP)
	sigilRow:SetTall(Ss(74))
	GC.DockMargin(sigilRow, 0, 0, 0, 20)
	sigilRow.Paint = function(_, w, h)
		GC.DrawTally(0, 0, Ss(78), h, GC.WithAlpha(GC.colors.red, 150))

		GC.DrawDotField(Ss(96), Ss(4), w - Ss(96), h - Ss(8), GC.WithAlpha(GC.colors.redMid, 80))
	end

	local nav = navCol:Add("ixGratuaStepNav")
	nav:Dock(FILL)
	self.creationNav = nav

	local previewCol = body:Add("Panel")
	previewCol:Dock(RIGHT)
	previewCol:SetWide(Ss(360))
	GC.DockMargin(previewCol, 44, 0, 0, 0)

	local previewFrame = DashedPreviewPanel(previewCol)
	previewFrame:Dock(FILL)

	local previewModel = previewFrame:Add("DModelPanel")
	previewModel:Dock(FILL)
	GC.DockMargin(previewModel, 6, 6, 6, 6)
	previewModel:SetVisible(false)
	FitFullBody(previewModel)
	StyleModelPanel(previewModel)
	self.previewModel = previewModel

	previewFrame.PaintOver = function(_, w, h)
		if (!previewModel:IsVisible()) then
			GC.DrawDotField(Ss(20), Ss(20), w - Ss(40), h - Ss(40), GC.WithAlpha(GC.colors.redMid, 50))

			GC.DrawAurText(
				"NO SIGNAL · AWAITING SUBJECT",
				GC.GetFont("aur", 15),
				w * 0.5,
				h * 0.5,
				GC.WithAlpha(GC.colors.redMid, 190),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
	end

	local readCol = previewCol:Add("Panel")
	readCol:Dock(BOTTOM)
	readCol:SetTall(Ss(212))
	GC.DockMargin(readCol, 0, 18, 0, 0)

	self.previewRows = {}

	for _, def in ipairs({
		{"gcFieldAge", "age"},
		{"gcFieldHeight", "height"},
		{"gcFieldEyeColor", "eye"},
		{"gcFieldHairColor", "hair"}
	}) do
		local _, value = ReadoutRow(readCol, L(def[1]), 42)
		value:SetTextSize(22)
		self.previewRows[ def[2] ] = value
	end

	local stage = TerminalPanel(body, "tr", "bl")
	stage:Dock(FILL)
	stage:DockMargin(Sw(44), 0, 0, 0)
	stage:DockPadding(Ss(36), Ss(30), Ss(36), Ss(92))
	self.creationStage = stage

	self.creationSteps = {
		{
			label = L("gcStepFaction"),
			Build = self.BuildStepFaction,
			Validate = self.ValidateStepFaction
		},
		{
			label = L("gcStepIdentity"),
			Build = self.BuildStepIdentity,
			Validate = self.ValidateStepIdentity
		},
		{
			label = L("gcStepAppearance"),
			Build = self.BuildStepAppearance,
			Validate = self.ValidateStepAppearance
		},
		{
			label = L("gcStepClass"),
			Build = self.BuildStepClass,
			Validate = self.ValidateStepClass
		},
		{
			label = L("gcStepSkills"),
			Build = self.BuildStepSkills
		},
		{
			label = L("gcStepTraits"),
			Build = self.BuildStepTraits,
			Validate = self.ValidateStepTraits
		},
		{
			label = L("gcStepConfirm"),
			Build = self.BuildStepConfirm
		}
	}

	for i, info in ipairs(self.creationSteps) do
		local step = nav:AddStep(string.format("%02d", i), info.label)
		step.DoClick = function()
			if (i <= self.creationReached) then
				self:SetCreationStep(i)
			end
		end
	end

	local nextButton = stage:Add("ixGratuaButton")
	nextButton:SetButtonStyle("solid")
	nextButton:SetActiveText(L("gcNext"))
	nextButton:SetTextSizeRef(20)
	nextButton:SizeToContents()
	nextButton.PerformLayout = function(s)
		s:SetPos(stage:GetWide() - s:GetWide() - Ss(36), stage:GetTall() - Ss(76))
	end
	nextButton.DoClick = function() self:CreationNext() end
	nextButton.PaintOver = function(s, w, h)
		if (self.creationStep == #self.creationSteps) then
			local pulse = 0.5 + 0.5 * math.sin(CurTime() * 3.2)
			GC.DrawGlow(0, 0, w, h, GC.WithAlpha(GC.colors.redHot, 36 + 54 * pulse), Ss(16), Ss(6))
		end
	end
	self.creationNextButton = nextButton

	local prevButton = stage:Add("ixGratuaButton")
	prevButton:SetButtonStyle("ghost")
	prevButton:SetActiveText(L("gcPrev"))
	prevButton:SetTextSizeRef(20)
	prevButton:SizeToContents()
	prevButton.PerformLayout = function(s)
		s:SetPos(Ss(36), stage:GetTall() - Ss(76))
	end
	prevButton.DoClick = function()
		if (self.creationStep <= 1) then
			self:ShowRoot()
		else
			self:CreationPrev()
		end
	end
	self.creationPrevButton = prevButton

	self:UpdatePreview()
	self:SetCreationStep(1)
end

function PANEL:UpdatePreview()
	if (!IsValid(self.previewModel)) then return end

	local creation = self.creation
	local models = self:CreationModels()
	local entry = creation.model and models[creation.model]
	local mdl = isstring(entry) and entry or (istable(entry) and entry[1])

	if (isstring(mdl)) then
		if (self.previewMdl != mdl) then
			self.previewMdl = mdl
			self.previewModel:SetModel(mdl, istable(entry) and entry[2] or 0)
		end

		self.previewModel:SetVisible(true)
	else
		self.previewMdl = nil
		self.previewModel:SetVisible(false)
	end

	if (self.previewRows) then
		local data = creation.data or {}
		self.previewRows.age:SetText(data.age and (tostring(data.age).." "..L("gcYearsSuffix")) or "—")
		self.previewRows.height:SetText(data.height and (tostring(data.height).." "..L("gcCmSuffix")) or "—")
		self.previewRows.eye:SetText(Schema.genetics.Name(EYE_COLORS, data["eye color"]) and
			string.utf8upper(Schema.genetics.Name(EYE_COLORS, data["eye color"])) or "—")
		self.previewRows.hair:SetText(Schema.genetics.Name(HAIR_COLORS, data["hair color"]) and
			string.utf8upper(Schema.genetics.Name(HAIR_COLORS, data["hair color"])) or "—")
	end
end

function PANEL:SetCreationStep(index)
	local info = self.creationSteps[index]
	if (!info) then return end

	self.creationStep = index
	self.creationReached = math.max(self.creationReached or 1, index)
	self.creationNav:SelectIndex(index)

	if (IsValid(self.creationCanvas)) then
		self.creationCanvas:Remove()
	end

	local canvas = self.creationStage:Add("ixGratuaScroll")
	canvas:Dock(FILL)
	canvas:SetAlpha(0)
	canvas:AlphaTo(255, 0.2, 0)
	self.creationCanvas = canvas

	info.Build(self, canvas)
	self:UpdatePreview()

	self.creationPrevButton:SetActiveText(index > 1 and L("gcPrev") or L("gcBackToMenu"))
	self.creationPrevButton:SizeToContents()
	self.creationNextButton:SetActiveText(index == #self.creationSteps and L("gcCreateGo") or L("gcNext"))
	self.creationNextButton:SizeToContents()
end

function PANEL:CreationPrev()
	if (self.creationStep > 1) then
		self:SetCreationStep(self.creationStep - 1)
	end
end

function PANEL:CreationNext()
	local info = self.creationSteps[self.creationStep]

	if (info.Validate) then
		local ok, errText = info.Validate(self)

		if (!ok) then
			self:ShowNotice(3, errText or L("unknownError"))
			return
		end
	end

	if (self.creationStep == #self.creationSteps) then
		self:SubmitCreation()
	else
		self:SetCreationStep(self.creationStep + 1)
	end
end

local function StageLabel(canvas, text, size, topMargin)
	local lbl = canvas:Add("ixGratuaLabel")
	lbl:SetPreset("label")
	lbl:SetTextSize(size or 24)
	lbl:SetText(text)
	lbl:SizeToContents()
	lbl:Dock(TOP)
	lbl:DockMargin(0, GC.Scale(topMargin or 0), 0, GC.Scale(10))

	return lbl
end

local function StageCard(parent, tall)
	local card = parent:Add("EditablePanel")
	card:Dock(TOP)
	card:SetTall(GC.Scale(tall))
	card:DockMargin(0, 0, GC.Scale(8), GC.Scale(10))
	card:SetCursor("hand")
	card.hot = 0
	card.sel = 0
	card.Paint = function(s, w, h)
		s.hot = GC.Approach(s.hot, s:IsHovered() and 1 or 0)
		s.sel = GC.Approach(s.sel, s.bSelected and 1 or 0)

		local scoped = GC.MGFXBegin(s, w, h)

		GC.DrawSurfacePanel(0, 0, w, h, {
			notch = GC.Notch(GC.Scale(10), "tr"),
			alpha = 244,
			hot = s.hot,
			sel = s.sel,
			worn = scoped or nil,
			border = s.bSelected and GC.colors.red or GC.colors.redLine
		})

		local lit = math.max(s.hot * 0.55, s.sel)
		if (scoped and lit > 0.03) then
			GC.WornChamfer(0, 0, w, h, 10, "tr", {
				worn = false,
				fill = Color(0, 0, 0, 0),
				innerGlow = {
					color = GC.WithAlpha(GC.colors.redHot, 80 * lit),
					width = Ss(20),
					strength = 1,
					softness = 0.6
				}
			})
		end

		if (scoped) then
			GC.MGFXEnd()
		end
	end
	card.OnCursorEntered = function() GC.PlayHover() end
	card.OnMouseReleased = function(s, code)
		if (code == MOUSE_LEFT and s.DoClick) then
			GC.PlayPress()
			s:DoClick()
		end
	end

	return card
end

local function CardDisc(card, monogram, accent)
	local disc = card:Add("ixGratuaIconDisc")
	disc:Dock(LEFT)
	disc:SetWide(GC.Scale(64))
	GC.DockMargin(disc, 16, 16, 4, 16)
	disc:SetMonogram(monogram)
	disc:SetAccent(accent or GC.colors.red)
	disc.Think = function(s) s:SetActiveFrac(card.sel or 0) end
	return disc
end

function PANEL:BuildStepFaction(canvas)
	local factions = self:GetSelectableFactions()
	if (#factions == 0) then return end

	local index = 1
	for i, f in ipairs(factions) do
		if (f.index == self.creation.faction) then
			index = i
			break
		end
	end

	local slide = canvas:Add("EditablePanel")
	slide:Dock(TOP)
	slide:SetTall(Ss(560))
	GC.DockMargin(slide, 0, 0, 8, 0)
	slide.flash = 0
	slide.Think = function(s)
		local target = math.max(Ss(420), canvas:GetTall())
		if (math.abs(s:GetTall() - target) > 2) then
			s:SetTall(target)
		end
	end

	local descScroll = slide:Add("ixGratuaScroll")
	descScroll.PerformLayout = function(s)
		local pad = Ss(44)
		s:SetPos(pad, Ss(166))
		s:SetSize(slide:GetWide() * 0.5 - pad * 0.5, math.max(Ss(60), slide:GetTall() - Ss(166) - Ss(64)))
	end

	local descText = descScroll:Add("Panel")
	descText:Dock(TOP)
	descText.Paint = function(s, w, h)
		local font = GC.GetFont("cond", 18)
		local text = slide.desc or ""

		if (s.cacheW != w or s.cacheText != text) then
			s.cacheW = w
			s.cacheText = text
			s.lines = GC.WrapText(text, font, w - Ss(16))
			s:SetTall(math.max(Ss(24), #s.lines * Ss(25) + Ss(6)))
		end

		for i, line in ipairs(s.lines or {}) do
			GC.DrawText(line, font, 0, (i - 1) * Ss(25), GC.WithAlpha(GC.colors.tx, 225))
		end
	end

	local silhouette

	local function Apply(i)
		index = (i - 1) % #factions + 1
		local faction = factions[index]

		if (self.creation.faction != faction.index) then
			self.creation.faction = faction.index
			self.creation.gender = nil
			self.creation.model = nil
			self:UpdatePreview()
		end

		slide.accent = faction.color or GC.colors.red
		slide.factionName = string.utf8upper(L(faction.name or ""))
		slide.monogram = GC.Codeify(L(faction.name or ""), 2, "GC")
		slide.code = slide.monogram.." · "..string.format("%03d", faction.index or 0)
		slide.desc = L(faction.description or "")
		slide.descLines = nil
		slide.flash = 1

		if (IsValid(silhouette)) then
			silhouette:Remove()
		end

		local armor = faction.armorModel
		local preview = faction:GetModels(LocalPlayer()) or {}

		if (armor) then
			preview = {}

			for _, list in pairs(armor) do
				for _, entry in ipairs(list) do
					preview[#preview + 1] = entry
				end
			end

			table.Shuffle(preview)
		end

		local first
		for _, entry in SortedPairs(preview) do
			local mdl = isstring(entry) and entry or (istable(entry) and entry[1])

			if (isstring(mdl) and (util.IsValidModel(mdl) or file.Exists(mdl, "GAME"))) then
				first = mdl
				break
			end
		end

		if (isstring(first)) then
			silhouette = slide:Add("DModelPanel")
			silhouette:SetMouseInputEnabled(false)
			silhouette:Dock(RIGHT)
			silhouette.PerformLayout = function(s)
				s:SetWide(slide:GetWide() * 0.42)
			end
			GC.DockMargin(silhouette, 0, 20, 20, 20)
			silhouette:SetModel(first)
			silhouette:SetFOV(12)
			silhouette:SetCamPos(Vector(74, -6, 44))
			silhouette:SetLookAt(Vector(0, 0, 55))
			silhouette.LayoutEntity = function(ss2, ent)
				if (IsValid(ent)) then
					local nx = AimHeadAtCursor(ss2, ent)
					ent:SetAngles(Angle(0, -18 + math.Clamp(nx * 26, -20, 20), 0))
				end
			end
			StyleModelPanel(silhouette)
			silhouette.PaintOver = function(s, w, h)
				surface.SetDrawColor(GC.WithAlpha(slide.accent, 155))
				surface.DrawOutlinedRect(0, 0, w, h, Ss(1))
			end
		end
	end

	slide.Paint = function(s, w, h)
		local accent = s.accent or GC.colors.red
		s.flash = GC.Approach(s.flash, 0, 5)

		local scoped = GC.MGFXBegin(s, w, h)

		GC.DrawSurfacePanel(0, 0, w, h, {
			notch = GC.Notch(Ss(18), "tr"),
			alpha = 246,
			worn = scoped or nil,
			border = GC.WithAlpha(accent, 200),
			shadow = "rest"
		})

		if (scoped) then
			GC.WornChamfer(0, 0, w, h, 18, "tr", {
				worn = false,
				fill = Color(0, 0, 0, 0),
				innerGlow = {
					color = GC.WithAlpha(accent, 46 + 60 * s.flash),
					width = Ss(34),
					strength = 1,
					softness = 0.62
				}
			})
		end

		if (scoped) then
			GC.MGFXEnd()
		end

		GC.DrawNotchedGradient(0, 0, w, h * 0.7, GC.WithAlpha(accent, 16), nil)
		GC.DrawGlow(w * 0.62, h * 0.08, w * 0.3, h * 0.3, GC.WithAlpha(accent, 22), Ss(200), Ss(140))

		if (s.flash > 0.01) then
			GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(accent, 18 * s.flash), GC.Notch(Ss(18), "tr"))
		end

		local pad = Ss(44)
		local ds = Ss(64)
		local poly = ix.gratua.HexPoly(pad, Ss(38), ds, ds)
		GC.DrawPoly(poly, GC.WithAlpha(accent, 34))
		GC.StrokeClosed(poly, accent, Ss(2))
		GC.DrawText(
			s.monogram or "?",
			GC.GetFontExact("disp", ds * 0.42),
			pad + ds * 0.5,
			Ss(38) + ds * 0.5,
			accent,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		GC.DrawAurText(s.code or "", GC.GetFont("aur", 14), pad + ds + Ss(18), Ss(48), GC.WithAlpha(accent, 170))
		GC.DrawGlowText(
			s.factionName or "",
			GC.GetFont("disp", 54),
			GC.GetFont("disp", 54, 4),
			pad + ds + Ss(16),
			Ss(64),
			accent,
			GC.WithAlpha(accent, 140)
		)

		GC.DrawTitleRule(pad, Ss(142), w * 0.42, GC.WithAlpha(accent, 220), Ss(3))

		local dotY = h - Ss(40)
		local dotSize = Ss(10)

		for i = 1, #factions do
			local x = pad + (i - 1) * (dotSize + Ss(10))

			if (i == index) then
				GC.DrawGlow(x, dotY, dotSize, dotSize, GC.WithAlpha(accent, 140), Ss(8), Ss(4))
				GC.DrawNotchedRect(x, dotY, dotSize, dotSize, accent)
			else
				GC.DrawNotchedBorder(x, dotY, dotSize, dotSize, GC.WithAlpha(accent, 120), math.max(1, Ss(1.5)))
			end
		end

		GC.DrawText(
			string.format("%02d / %02d", index, #factions),
			GC.GetFont("disp", 22),
			pad + #factions * (dotSize + Ss(10)) + Ss(16),
			dotY + dotSize * 0.5,
			GC.WithAlpha(accent, 200),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		GC.DrawBrackets(0, 0, w, h, Ss(28), Ss(3), GC.WithAlpha(accent, 235), "all", Ss(8))
	end

	local function Arrow(dir)
		local btn = slide:Add("EditablePanel")
		btn:SetCursor("hand")
		btn:SetSize(Ss(64), Ss(120))
		btn:SetZPos(20)
		btn.hot = 0
		btn.PerformLayout = function(b)
			local x = dir < 0 and Ss(6) or (slide:GetWide() - b:GetWide() - Ss(6))
			b:SetPos(x, slide:GetTall() * 0.5 - b:GetTall() * 0.5)
		end
		btn.Paint = function(b, w, h)
			b.hot = GC.Approach(b.hot, b:IsHovered() and 1 or 0)
			local accent = slide.accent or GC.colors.red

			if (b.hot > 0.02) then
				GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(accent, 22 * b.hot))
				GC.DrawGlow(0, 0, w, h, GC.WithAlpha(accent, 40 * b.hot), Ss(12), Ss(8))
			end

			local cx = w * 0.5 + dir * Ss(3) * b.hot
			local size = Ss(15 + 3 * b.hot)
			GC.DrawPoly({
				{x = cx - size * 0.5 * dir, y = h * 0.5 - size, u = 0, v = 0},
				{x = cx + size * 0.5 * dir, y = h * 0.5, u = 0, v = 0},
				{x = cx - size * 0.5 * dir, y = h * 0.5 + size, u = 0, v = 0}
			}, GC.LerpColor(b.hot, GC.WithAlpha(accent, 170), GC.colors.tx))
		end
		btn.OnCursorEntered = function() GC.PlayHover() end
		btn.OnMousePressed = function(_, code)
			if (code == MOUSE_LEFT) then
				GC.PlayPress()
				Apply(index + dir)
			end
		end

		return btn
	end

	Arrow(-1)
	Arrow(1)

	Apply(index)
end

function PANEL:ValidateStepFaction()
	if (!self.creation.faction) then
		return false, L("gcNeedFaction")
	end

	return true
end

local function StageEntry(canvas, labelText, value, onChange, tall)
	StageLabel(canvas, labelText, 18, 8)

	local entry = canvas:Add("ixGratuaEntry")
	entry:Dock(TOP)
	entry:DockMargin(0, 0, GC.Scale(8), GC.Scale(6))
	entry:SetTall(GC.Scale(tall or 46))
	entry:SetNotchRef(10)

	if (tall and tall > 60) then
		entry:SetMultiline(true)
	end

	entry:SetValue(value or "")
	entry.OnChange = function(s) onChange(s:GetValue()) end
	entry.OnValueChange = function(s, newValue) onChange(newValue) end

	return entry
end

local function SwatchRow(parent, defs, current, onPick)
	local sq, gap = GC.Scale(38), GC.Scale(9)

	local row = parent:Add("EditablePanel")
	row:SetCursor("hand")
	row.value = current

	row.Paint = function(s, w, h)
		local mx, my = s:CursorPos()
		local cy = h * 0.5 - sq * 0.5
		local label
		s.hoverIdx = nil

		for i, def in ipairs(defs) do
			local x = GC.Scale(3) + (i - 1) * (sq + gap)
			local hovered = s:IsHovered() and mx >= x and mx <= x + sq
				and my >= cy - GC.Scale(5) and my <= cy + sq + GC.Scale(5)
			local selected = (def.key == s.value)

			if (hovered) then
				s.hoverIdx = i
			end

			if (selected) then
				GC.DrawGlow(x, cy, sq, sq, GC.WithAlpha(def.color, 130), GC.Scale(11), GC.Scale(4))
			end

			GC.DrawNotchedRect(x, cy, sq, sq, def.color)
			GC.DrawNotchedBorder(x, cy, sq, sq, GC.WithAlpha(GC.colors.ink, 190), math.max(1, GC.Scale(1)))

			if (selected or hovered) then
				GC.DrawNotchedBorder(
					x - GC.Scale(3),
					cy - GC.Scale(3),
					sq + GC.Scale(6),
					sq + GC.Scale(6),
					selected and GC.colors.redHot or GC.WithAlpha(GC.colors.tx, 170),
					GC.Scale(2)
				)
				label = label or L(def.key)
			end
		end

		local tx = #defs * (sq + gap) + GC.Scale(12)
		GC.DrawText(
			string.utf8upper(tostring(label or s.value or "—")),
			GC.GetFont("disp", 21),
			tx,
			h * 0.5,
			(label or s.value) and GC.colors.tx or GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	row.OnCursorEntered = function() GC.PlayHover() end
	row.OnMousePressed = function(s, code)
		if (code == MOUSE_LEFT and s.hoverIdx) then
			GC.PlayPress()
			s.value = L(defs[s.hoverIdx].key)
			onPick(s.value)
		end
	end

	return row
end

function PANEL:BuildStepIdentity(canvas)
	local creation = self.creation
	local faction = ix.faction.indices[creation.faction or 0]

	local nameEntry = StageEntry(canvas, L("gcFieldName"), creation.name, function(v) creation.name = v end)
	nameEntry:SetPlaceholderText(L("gcTypeSomething"))

	local bBackground = faction and !(faction.GetNoBackground and faction:GetNoBackground(LocalPlayer()))

	local proseGrid = canvas:Add("Panel")
	proseGrid:Dock(TOP)
	proseGrid:SetTall(Ss(206))
	GC.DockMargin(proseGrid, 0, 4, 8, 0)

	local proseLeft = proseGrid:Add("Panel")
	proseLeft:Dock(LEFT)
	proseLeft.PerformLayout = function(s)
		s:SetWide(bBackground and (proseGrid:GetWide() - Ss(20)) * 0.5 or proseGrid:GetWide())
	end
	GC.DockMargin(proseLeft, 0, 0, bBackground and 20 or 0, 0)

	local function ProseField(parent, labelText, value, onChange)
		local lbl = parent:Add("ixGratuaLabel")
		lbl:SetPreset("label")
		lbl:SetTextSize(18)
		lbl:SetText(labelText)
		lbl:Dock(TOP)
		lbl:SetTall(Ss(24))
		GC.DockMargin(lbl, 0, 0, 0, 8)

		local entry = parent:Add("ixGratuaEntry")
		entry:Dock(FILL)
		entry:SetNotchRef(10)
		entry:SetMultiline(true)
		entry:SetPlaceholderText(L("gcTypeSomething"))
		entry:SetValue(value or "")
		entry.OnChange = function(s) onChange(s:GetValue()) end
		entry.OnValueChange = function(s, newValue) onChange(newValue) end

		return entry
	end

	ProseField(proseLeft, L("gcFieldDesc"), creation.description, function(v) creation.description = v end)

	if (bBackground) then
		local proseRight = proseGrid:Add("Panel")
		proseRight:Dock(FILL)
		ProseField(proseRight, L("gcFieldBackground"), creation.data.background, function(v) creation.data.background = v end)
	end

	if (faction and !(faction.GetNoGenetics and faction:GetNoGenetics(LocalPlayer()))) then
		StageLabel(canvas, L("gcBiometry"), 22, 18)

		local grid = canvas:Add("Panel")
		grid:Dock(TOP)
		grid:SetTall(Ss(84))
		GC.DockMargin(grid, 0, 0, 8, 0)

		local leftCol = grid:Add("Panel")
		leftCol:Dock(LEFT)
		leftCol.PerformLayout = function(s)
			s:SetWide((grid:GetWide() - Ss(20)) * 0.5)
		end
		GC.DockMargin(leftCol, 0, 0, 20, 0)

		local rightCol = grid:Add("Panel")
		rightCol:Dock(FILL)

		local function MiniLabel(parent, text)
			local lbl = parent:Add("ixGratuaLabel")
			lbl:SetPreset("label")
			lbl:SetTextSize(16)
			lbl:SetText(text)
			lbl:Dock(TOP)
			lbl:SetTall(Ss(22))
			GC.DockMargin(lbl, 0, 0, 0, 6)

			return lbl
		end

		MiniLabel(leftCol, L("gcFieldAge"))

		local age = leftCol:Add("ixGratuaCycler")
		age:Dock(TOP)
		age:SetTall(Ss(52))
		age:SetSuffix(L("gcYearsSuffix"))
		age:SetRange(18, 90, 1, tonumber(creation.data.age) or 27)
		creation.data.age = age:GetValue()
		age.OnChanged = function(_, v)
			creation.data.age = v
			self:UpdatePreview()
		end

		MiniLabel(rightCol, L("gcFieldHeight"))

		local height = rightCol:Add("ixGratuaCycler")
		height:Dock(TOP)
		height:SetTall(Ss(52))
		height:SetSuffix(L("gcCmSuffix"))
		height:SetRange(150, 220, 1, tonumber(creation.data.height) or 180)
		creation.data.height = height:GetValue()
		height.OnChanged = function(_, v)
			creation.data.height = v
			self:UpdatePreview()
		end

		StageLabel(canvas, L("gcFieldEyeColor"), 16, 16)

		local eye = SwatchRow(canvas, EYE_COLORS, creation.data["eye color"], function(v)
			creation.data["eye color"] = v
			self:UpdatePreview()
		end)
		eye:Dock(TOP)
		eye:SetTall(Ss(54))
		GC.DockMargin(eye, 0, 0, 8, 0)

		StageLabel(canvas, L("gcFieldHairColor"), 16, 12)

		local hair = SwatchRow(canvas, HAIR_COLORS, creation.data["hair color"], function(v)
			creation.data["hair color"] = v
			self:UpdatePreview()
		end)
		hair:Dock(TOP)
		hair:SetTall(Ss(54))
		GC.DockMargin(hair, 0, 0, 8, 0)
	end
end

function PANEL:ValidateStepIdentity()
	local minName = ix.config.Get("minNameLength", 4)
	local name = string.Trim(self.creation.name or "")

	if (#name < minName) then
		return false, L("gcNeedName", minName)
	end

	local minDesc = ix.config.Get("minDescriptionLength", 16)
	local desc = string.Trim(self.creation.description or "")

	if (#desc < minDesc) then
		return false, L("gcNeedDesc", minDesc)
	end

	return true
end

function PANEL:BuildAppearanceModels(grid)
	grid:Clear()

	local creation = self.creation
	local models = self:CreationModels()

	local total = 0
	for _ in SortedPairs(models) do
		total = total + 1
	end

	local cellW, cellH = Ss(172), Ss(306)

	if (total <= 2) then
		cellW, cellH = Ss(300), Ss(500)
	elseif (total <= 4) then
		cellW, cellH = Ss(224), Ss(392)
	end

	local gridW = grid:GetWide() > 0 and grid:GetWide() or Ss(760)
	local perRow = math.max(1, math.floor(gridW / (cellW + Ss(12))))
	local rowW = math.min(total, perRow) * (cellW + Ss(12)) - Ss(12)
	local offsetX = math.max(0, (gridW - rowW) * 0.5)
	local count = 0

	for key, entry in SortedPairs(models) do
		count = count + 1

		local index = count
		local cell = grid:Add("EditablePanel")
		cell:SetSize(cellW, cellH)
		cell:SetPos(
			offsetX + ((count - 1) % perRow) * (cellW + Ss(12)),
			math.floor((count - 1) / perRow) * (cellH + Ss(12))
		)
		cell:SetCursor("hand")
		cell.hot = 0
		cell.sel = 0

		cell.Paint = function(s, w, h)
			s.hot = GC.Approach(s.hot, s:IsHovered() and 1 or 0)
			s.sel = GC.Approach(s.sel, (creation.model == key) and 1 or 0, 14)

			GC.DrawSurfacePanel(0, 0, w, h, {
				notch = GC.Notch(Ss(10), "tr"),
				alpha = 235,
				hot = s.hot,
				sel = s.sel,
				glow = 10,
				border = (creation.model == key) and GC.colors.red or GC.colors.redLine
			})

			GC.DrawDotField(
				Ss(8),
				Ss(8),
				w - Ss(16),
				Ss(6),
				GC.WithAlpha(GC.colors.redMid, 40 + 60 * s.hot),
				Ss(10),
				math.max(1, Ss(2))
			)
		end

		local mdl = isstring(entry) and entry or (istable(entry) and entry[1])

		if (isstring(mdl)) then
			local view = cell:Add("DModelPanel")
			view:Dock(FILL)
			GC.DockMargin(view, 4, 14, 4, 38)
			view:SetMouseInputEnabled(false)
			view:SetModel(mdl, istable(entry) and entry[2] or 0)
			view:SetFOV(15)
			view:SetCamPos(Vector(74, -6, 44))
			view:SetLookAt(Vector(0, 0, 55))
			view.LayoutEntity = function(vs, ent)
				if (IsValid(ent)) then
					AimHeadAtCursor(vs, ent)
					ent:SetAngles(Angle(0, -20 - cell.hot * 18, 0))
				end
			end
			StyleModelPanel(view)
			view.Think = function(s)
				s:SetAlpha(205 + 50 * math.max(cell.hot, cell.sel))
			end
		end

		cell.PaintOver = function(s, w, h)
			local bandH = Ss(30)

			GC.DrawNotchedRect(0, h - bandH, w, bandH, GC.WithAlpha(GC.colors.ink, 225))

			surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 140 + 115 * s.sel))
			surface.DrawRect(0, h - bandH, w, math.max(1, Ss(1)))

			GC.DrawText(
				L("gcOptionOf", index),
				GC.GetFont("label", 15),
				w * 0.5,
				h - bandH * 0.5,
				GC.LerpColor(math.max(s.hot, s.sel), GC.colors.txDim, GC.colors.redHot),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)

			if (s.sel > 0.03) then
				GC.DrawBrackets(0, 0, w, h, Ss(22), Ss(3), GC.WithAlpha(GC.colors.redHot, 255 * s.sel), "all", Ss(4))
			end
		end

		cell.OnCursorEntered = function() GC.PlayHover() end
		cell.OnMousePressed = function() GC.PlayPress() end
		cell.OnMouseReleased = function(_, code)
			if (code == MOUSE_LEFT) then
				creation.model = key
				self:UpdatePreview()
			end
		end
	end

	grid:SetTall(math.ceil(count / perRow) * (cellH + Ss(12)))
end

function PANEL:BuildStepAppearance(canvas)
	local creation = self.creation
	local faction = ix.faction.indices[creation.faction or 0]
	if (!faction) then return end

	local bGendered = !(faction.GetNoGender and faction:GetNoGender(LocalPlayer()))
	local grid

	if (bGendered) then
		if (!creation.gender) then
			creation.gender = "male"
		end

		StageLabel(canvas, L("gcPickGender"))

		local chips = canvas:Add("ixGratuaChipGroup")
		chips:Dock(TOP)
		GC.DockMargin(chips, 0, 0, 8, 16)

		for _, info in ipairs({{"male", "gcGenderMale"}, {"female", "gcGenderFemale"}}) do
			local chip = chips:AddChip(L(info[2]), info[1])
			chip:SetSelected(creation.gender == info[1])
		end

		chips.OnChanged = function(_, _, value)
			if (creation.gender == value) then return end
			creation.gender = value
			creation.model = nil

			if (IsValid(grid)) then
				self:BuildAppearanceModels(grid)
			end

			self:UpdatePreview()
		end
	end

	StageLabel(canvas, L("gcPickModel"), 24, 6)

	grid = canvas:Add("Panel")
	grid:Dock(TOP)
	GC.DockMargin(grid, 0, 0, 8, 0)
	grid.Clear = function(s)
		for _, child in ipairs(s:GetChildren()) do
			child:Remove()
		end
	end
	grid.PerformLayout = function(s)
		if (s.builtW != s:GetWide() and s:GetWide() > 50) then
			s.builtW = s:GetWide()
			self:BuildAppearanceModels(s)
		end
	end
end

function PANEL:ValidateStepAppearance()
	local faction = ix.faction.indices[self.creation.faction or 0]
	local bGendered = faction and !(faction.GetNoGender and faction:GetNoGender(LocalPlayer()))

	if (bGendered and !self.creation.gender) then
		return false, L("gcNeedGender")
	end

	if (!self.creation.model or !self:CreationModels()[self.creation.model]) then
		return false, L("gcNeedModel")
	end

	return true
end

local function DescribeModifiers(classTable)
	local lines = {}
	local mods = classTable.modifiers or {}

	for key, mod in pairs(mods.stats or {}) do
		local parts = {}

		if (mod.flat and mod.flat != 0) then
			parts[#parts + 1] = string.format("%+d", mod.flat)
		end

		if (mod.mult and mod.mult != 0) then
			parts[#parts + 1] = string.format("%+d%%", math.Round(mod.mult * 100))
		end

		if (#parts > 0) then
			lines[#lines + 1] = string.utf8upper(key).." "..table.concat(parts, " ")
		end
	end

	for skillID, add in pairs(mods.skills or {}) do
		local skill = ix.skill.Get(skillID)

		if (skill and add != 0) then
			lines[#lines + 1] = string.format("%+d %s", add, skill:GetName())
		end
	end

	return lines
end

function PANEL:BuildStepClass(canvas)
	StageLabel(canvas, L("gcPickClass"))

	self.classCards = {}

	local function AddClassCard(classTable)
		local card = StageCard(canvas, 128)
		card.bSelected = (self.creation.charClass == classTable.uniqueID)
		self.classCards[#self.classCards + 1] = card

		local className = classTable:GetName()
		local iconMat = isstring(classTable.icon) and ix.util.GetMaterial(classTable.icon) or nil

		local icon = card:Add("Panel")
		icon:Dock(LEFT)
		icon:SetWide(Ss(96))
		GC.DockMargin(icon, 16, 16, 4, 16)
		icon:SetMouseInputEnabled(false)
		icon.Paint = function(_, w, h)
			local size = math.min(w, h)
			local x, y = (w - size) * 0.5, (h - size) * 0.5
			local lit = math.max(card.hot, card.sel)

			if (card.sel > 0.03) then
				GC.DrawGlow(x, y, size, size, GC.WithAlpha(GC.colors.redGlow, 90 * card.sel), Ss(14), Ss(8))
			end

			GC.DrawNotchedRect(x, y, size, size, GC.WithAlpha(GC.colors.well, 235), GC.Notch(Ss(8), "trbl"))

			if (iconMat and !iconMat:IsError()) then
				surface.SetDrawColor(255, 255, 255, 205 + 50 * lit)
				surface.SetMaterial(iconMat)
				surface.DrawTexturedRect(x + Ss(6), y + Ss(6), size - Ss(12), size - Ss(12))
			else
				GC.DrawText(
					GC.Codeify(className, 2, "??"),
					GC.GetFontExact("disp", size * 0.4),
					x + size * 0.5,
					y + size * 0.5,
					GC.colors.red,
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_CENTER
				)
			end

			GC.DrawNotchedBorder(x, y, size, size, GC.WithAlpha(GC.colors.red, 130 + 125 * lit), Ss(2), GC.Notch(Ss(8), "trbl"))
		end

		local name = card:Add("ixGratuaLabel")
		name:SetPreset("disp")
		name:SetTextSize(27)
		name:SetText(string.utf8upper(className))
		name:Dock(TOP)
		name:DockMargin(Ss(14), Ss(14), Ss(12), 0)
		name:SetTall(Ss(32))

		local desc = card:Add("ixGratuaLabel")
		desc:SetPreset("sub")
		desc:SetTextSize(14)
		desc:SetText(classTable:GetDescription())
		desc:SetTextColor(GC.colors.txDim)
		desc:Dock(TOP)
		desc:DockMargin(Ss(14), Ss(4), Ss(12), 0)
		desc:SetTall(Ss(20))

		local bonus = card:Add("ixGratuaLabel")
		bonus:SetPreset("sub")
		bonus:SetTextSize(14)
		bonus:SetText(table.concat(DescribeModifiers(classTable), " · "))
		bonus:SetTextColor(GC.colors.amber)
		bonus:Dock(TOP)
		bonus:DockMargin(Ss(14), Ss(6), Ss(12), 0)
		bonus:SetTall(Ss(20))

		local abilities = 0
		for _ in pairs(ix.charclass.abilityList and ix.charclass.abilityList[classTable.uniqueID] or {}) do
			abilities = abilities + 1
		end

		if (abilities > 0) then
			local abilityLbl = card:Add("ixGratuaLabel")
			abilityLbl:SetPreset("sub")
			abilityLbl:SetTextSize(13)
			abilityLbl:SetText(L("gcClassAbilities", abilities))
			abilityLbl:SetTextColor(GC.colors.cyan)
			abilityLbl:Dock(TOP)
			abilityLbl:DockMargin(Ss(14), Ss(4), Ss(12), 0)
			abilityLbl:SetTall(Ss(18))
		end

		card.DoClick = function()
			self.creation.charClass = classTable.uniqueID

			for _, other in ipairs(self.classCards) do
				other.bSelected = false
			end

			card.bSelected = true
		end
	end

	for _, classTable in SortedPairs(ix.charclass.list or {}) do
		AddClassCard(classTable)
	end
end

function PANEL:ValidateStepClass()
	if (!self.creation.charClass) then
		return false, L("gcNeedClass")
	end

	return true
end

function PANEL:CreationSkillSpent()
	local spent = 0

	for skillID, level in pairs(self.creation.skillLevels) do
		local skill = ix.skill.Get(skillID)

		if (skill) then
			spent = spent + math.max(0, level - skill.startingLevel)
		end
	end

	return spent
end

function PANEL:BuildStepSkills(canvas)
	local creation = self.creation
	local points = ix.config.Get("skillCreationPoints", 8)
	local cap = ix.config.Get("skillCreationCap", 4)

	local counter = StageLabel(canvas, "", 22)
	local pointsMeter = canvas:Add("ixGratuaMeter")
	pointsMeter:Dock(TOP)
	pointsMeter:SetTall(Ss(10))
	GC.DockMargin(pointsMeter, 0, 0, 8, 10)
	pointsMeter:SetTotal(points)
	pointsMeter:SetGlow(true)

	local function UpdateCounter()
		local spent = self:CreationSkillSpent()
		counter:SetText(L("gcSkillPoints", points - spent, points))
		counter:SizeToContents()
		pointsMeter:SetFraction(1 - spent / math.max(1, points))
	end
	UpdateCounter()

	for _, attr in ipairs(ix.skill.ATTR_ORDER or {}) do
		local attrData = ix.skill.ATTRIBUTES[attr]
		local accent = GC.colors[attrData.color] or GC.colors.red
		local attrSkills = ix.skill.GetByAttribute(attr)

		local header = canvas:Add("Panel")
		header:Dock(TOP)
		header:SetTall(Ss(46))
		GC.DockMargin(header, 0, 14, 8, 8)

		header.Paint = function(_, w, h)
			local ds = Ss(34)
			local poly = ix.gratua.HexPoly(0, h * 0.5 - ds * 0.5, ds, ds)

			GC.DrawPoly(poly, GC.WithAlpha(accent, 36))
			GC.StrokeClosed(poly, accent, Ss(2))
			GC.DrawText(
				GC.Codeify(L(attrData.ru), 1, "?"),
				GC.GetFontExact("disp", ds * 0.5),
				ds * 0.5,
				h * 0.5,
				accent,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)

			GC.DrawText(
				L(attrData.ru):utf8upper(),
				GC.GetFont("disp", 22),
				ds + Ss(14),
				h * 0.5,
				accent,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			surface.SetFont(GC.GetFont("disp", 22))
			local tw = surface.GetTextSize(L(attrData.ru):utf8upper())
			GC.DrawAurText(
				attrData.aur,
				GC.GetFont("aur", 13),
				ds + Ss(22) + tw,
				h * 0.5 + Ss(2),
				GC.WithAlpha(accent, 150),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			local spentHere = 0
			for skillID, skill in pairs(attrSkills) do
				local level = creation.skillLevels[skillID]
				if (level) then
					spentHere = spentHere + math.max(0, level - skill.startingLevel)
				end
			end

			if (spentHere > 0) then
				GC.DrawText(
					"+"..spentHere,
					GC.GetFont("disp", 20),
					w - Ss(6),
					h * 0.5,
					accent,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER
				)
			end

			surface.SetDrawColor(GC.WithAlpha(accent, 90))
			surface.DrawRect(0, h - Ss(2), w, Ss(2))
		end

		local zebra = 0

		for skillID, skill in SortedPairs(attrSkills) do
			zebra = zebra + 1
			local bAlt = (zebra % 2 == 0)

			local row = canvas:Add("Panel")
			row:Dock(TOP)
			row:SetTall(Ss(44))
			row:DockMargin(0, 0, Ss(8), Ss(3))
			row.hot = 0
			row.Paint = function(s, w, h)
				s.hot = GC.Approach(s.hot, s:IsHovered() and 1 or 0)

				if (bAlt or s.hot > 0.02) then
					GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(accent, (bAlt and 8 or 0) + 14 * s.hot))
				end

				surface.SetDrawColor(GC.WithAlpha(accent, 40))
				surface.DrawRect(0, h - 1, w, 1)

				surface.SetDrawColor(GC.WithAlpha(accent, 90 + 100 * s.hot))
				surface.DrawRect(0, Ss(8), Ss(3), h - Ss(16))
			end

			local nameLbl = row:Add("ixGratuaLabel")
			nameLbl:SetPreset("label")
			nameLbl:SetTextSize(17)
			nameLbl:SetText(skill:GetName())
			nameLbl:SetTextColor(GC.LerpColor(0.72, GC.colors.tx, accent))
			nameLbl:SetAlignY(TEXT_ALIGN_CENTER)
			nameLbl:Dock(LEFT)
			nameLbl:SetWide(Ss(250))
			GC.DockMargin(nameLbl, 14, 0, 0, 0)

			local capped = math.min(cap, skill.maxLevel)

			local function Level()
				local level = creation.skillLevels[skillID]
				if (level != nil) then return level end

				return skill.startingLevel
			end

			local pips = row:Add("ixGratuaMeter")
			pips:Dock(LEFT)
			pips:SetWide(Ss(180))
			GC.DockMargin(pips, 0, 15, 0, 15)
			pips:SetTotal(capped)
			pips:SetOnColor(accent)
			pips:SetOffColor(GC.WithAlpha(accent, 50))
			pips:SetGlow(true)
			pips:SetFraction(capped > 0 and Level() / capped or 0, true)

			local valueLbl

			local function Refresh()
				valueLbl:SetText(tostring(Level()))
				pips:SetFraction(capped > 0 and Level() / capped or 0)
				UpdateCounter()
			end

			local function Stepper(text, delta)
				local btn = row:Add("ixGratuaButton")
				btn:SetButtonStyle("ghost")
				btn:SetActiveText(text)
				btn:SetAccent(accent)
				btn:SetAccentHot(GC.colors.tx)
				btn:SetTextSizeRef(18)
				btn:Dock(RIGHT)
				btn:SetWide(Ss(34))
				btn:DockMargin(Ss(4), Ss(4), 0, Ss(4))
				btn.DoClick = function()
					local target = Level() + delta

					if (target < skill.startingLevel or target > capped) then return end
					if (delta > 0 and self:CreationSkillSpent() >= points) then
						self:ShowNotice(2, L("skillOverBudget", points))
						return
					end

					if (target == skill.startingLevel) then
						creation.skillLevels[skillID] = nil
					else
						creation.skillLevels[skillID] = target
					end

					Refresh()
				end
			end

			Stepper("+", 1)

			valueLbl = row:Add("ixGratuaLabel")
			valueLbl:SetPreset("disp")
			valueLbl:SetTextSize(22)
			valueLbl:SetText(tostring(Level()))
			valueLbl:SetTextColor(accent)
			valueLbl:SetAlignX(TEXT_ALIGN_CENTER)
			valueLbl:SetAlignY(TEXT_ALIGN_CENTER)
			valueLbl:Dock(RIGHT)
			valueLbl:SetWide(Ss(44))

			Stepper("−", -1)
		end
	end
end

function PANEL:BuildStepTraits(canvas)
	local creation = self.creation
	local points = ix.config.Get("traitCreationPoints", 3)

	local function SpentPoints()
		local spent = 0

		for _, traitID in ipairs(creation.traits) do
			local trait = ix.trait.Get(traitID)
			if (trait) then
				spent = spent + trait:GetCost()
			end
		end

		return spent
	end

	local head = canvas:Add("Panel")
	head:Dock(TOP)
	head:SetTall(Ss(52))
	GC.DockMargin(head, 0, 0, 8, 10)
	local maxCount = ix.config.Get("traitCreationMax", 5)

	head.Paint = function(_, w, h)
		local remaining = points - SpentPoints()
		local balCol = remaining < 0 and GC.colors.red or (remaining == 0 and GC.colors.amber or GC.colors.green)

		GC.DrawText(
			L("gcTraitPoints", remaining, points, #creation.traits),
			GC.GetFont("label", 22),
			0,
			Ss(2),
			GC.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		local meterW = math.min(w * 0.5, Ss(360))
		GC.DrawMeter(w - meterW, Ss(8), meterW, Ss(12), maxCount, #creation.traits, balCol, GC.WithAlpha(balCol, 55), true)
		GC.DrawText(
			#creation.traits.." / "..maxCount,
			GC.GetFont("sub", 13),
			w - meterW,
			Ss(26),
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		surface.SetDrawColor(GC.WithAlpha(GC.colors.redLine, 90))
		surface.DrawRect(0, h - Ss(2), w, Ss(2))
	end

	local cols = canvas:Add("Panel")
	cols:Dock(TOP)
	cols:SetTall(Ss(520))
	GC.DockMargin(cols, 0, 0, 8, 0)

	local leftCol = cols:Add("Panel")
	leftCol:Dock(LEFT)
	leftCol.PerformLayout = function(s)
		s:SetWide((cols:GetWide() - Ss(24)) * 0.5)
	end
	GC.DockMargin(leftCol, 0, 0, 24, 0)

	local rightCol = cols:Add("Panel")
	rightCol:Dock(FILL)

	local function ColHeader(parent, textKey, accent)
		local lbl = parent:Add("Panel")
		lbl:Dock(TOP)
		lbl:SetTall(Ss(30))
		GC.DockMargin(lbl, 0, 0, 0, 8)
		lbl.Paint = function(_, w, h)
			GC.DrawText(L(textKey), GC.GetFont("label", 18), 0, h * 0.5, accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

			surface.SetDrawColor(GC.WithAlpha(accent, 120))
			surface.DrawRect(0, h - Ss(2), w, Ss(2))
		end

		return lbl
	end

	ColHeader(leftCol, "gcTraitsAvail", GC.colors.red)
	ColHeader(rightCol, "gcTraitsChosen", GC.colors.green)

	local leftScroll = leftCol:Add("ixGratuaScroll")
	leftScroll:Dock(FILL)

	local rightScroll = rightCol:Add("ixGratuaScroll")
	rightScroll:Dock(FILL)

	local RebuildLists

	local function TraitRow(parent, trait, traitID, bChosen)
		local cost = trait:GetCost()
		local accent = cost < 0 and GC.colors.green or GC.colors.amber

		local row = parent:Add("EditablePanel")
		row:Dock(TOP)
		row:SetTall(Ss(66))
		GC.DockMargin(row, 0, 0, 8, 6)
		row:SetCursor("hand")
		if (row.SetHelixTooltip) then
			row:SetHelixTooltip(function(tooltip)
				local title = tooltip:AddRow("name")
				title:SetImportant()
				title:SetText(string.utf8upper(trait:GetName()))
				title:SizeToContents()

				local body = tooltip:AddRow("description")
				body:SetText(trait:GetDescription())
				body:SizeToContents()
			end)
		end
		row.hot = 0

		row.Paint = function(s, w, h)
			s.hot = GC.Approach(s.hot, s:IsHovered() and 1 or 0)

			GC.DrawSurfacePanel(0, 0, w, h, {
				notch = GC.Notch(Ss(8), "tr"),
				alpha = 240,
				hot = s.hot,
				border = GC.WithAlpha(bChosen and GC.colors.green or GC.colors.redLine, 150 + 105 * s.hot)
			})

			local ds = Ss(34)
			local poly = ix.gratua.HexPoly(Ss(12), h * 0.5 - ds * 0.5, ds, ds)
			GC.DrawPoly(poly, GC.WithAlpha(accent, 30 + 40 * s.hot))
			GC.StrokeClosed(poly, accent, Ss(2))
			GC.DrawText(
				cost < 0 and "▼" or "▲",
				GC.GetFontExact("disp", ds * 0.44),
				Ss(12) + ds * 0.5,
				h * 0.5,
				accent,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)

			GC.DrawText(
				string.utf8upper(trait:GetName()),
				GC.GetFont("disp", 20),
				Ss(12) + ds + Ss(12),
				Ss(8),
				GC.LerpColor(s.hot, GC.colors.tx, GC.colors.redHot),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)

			local descFont = GC.GetFont("cond", 13)
			local descLine = GC.WrapText(trait:GetDescription(), descFont, w - ds - Ss(110))[1] or ""
			GC.DrawText(
				descLine,
				descFont,
				Ss(12) + ds + Ss(12),
				h - Ss(8),
				GC.WithAlpha(GC.colors.txDim, 220),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_BOTTOM
			)

			GC.DrawText(
				string.format("%+d", -cost),
				GC.GetFont("disp", 22),
				w - Ss(38),
				h * 0.5,
				accent,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)

			local ax = w - Ss(14)
			local arrowDir = bChosen and -1 or 1
			GC.DrawPoly({
				{x = ax - Ss(5) * arrowDir, y = h * 0.5 - Ss(6), u = 0, v = 0},
				{x = ax + Ss(5) * arrowDir, y = h * 0.5, u = 0, v = 0},
				{x = ax - Ss(5) * arrowDir, y = h * 0.5 + Ss(6), u = 0, v = 0}
			}, GC.WithAlpha(bChosen and GC.colors.red or GC.colors.green, 140 + 115 * s.hot))
		end

		row.OnCursorEntered = function() GC.PlayHover() end
		row.OnMousePressed = function() GC.PlayPress() end
		row.OnMouseReleased = function(_, code)
			if (code != MOUSE_LEFT) then return end

			if (bChosen) then
				for i, id in ipairs(creation.traits) do
					if (id == traitID) then
						table.remove(creation.traits, i)
						break
					end
				end

				RebuildLists()
				return
			end

			local attempt = {}
			for _, id in ipairs(creation.traits) do
				attempt[#attempt + 1] = id
			end
			attempt[#attempt + 1] = traitID

			local ok, errKey, errArg = ix.trait.ValidateSelection(attempt, self:CreationTraitContext())

			if (!ok) then
				self:ShowNotice(3, L(errKey, errArg))
				return
			end

			creation.traits = attempt
			RebuildLists()
		end

		return row
	end

	RebuildLists = function()
		leftScroll:Clear()
		rightScroll:Clear()

		for category, traits in SortedPairs(ix.trait.byCategory or {}) do
			local anyAvailable = false

			for traitID, trait in SortedPairs(traits) do
				if (trait.bCreation and !table.HasValue(creation.traits, traitID)) then
					anyAvailable = true
					break
				end
			end

			if (anyAvailable) then
				local header = leftScroll:Add("ixGratuaLabel")
				header:SetPreset("sub")
				header:SetTextSize(14)
				header:SetText(string.utf8upper(L("gcTraitCategory", category)))
				header:Dock(TOP)
				header:SetTall(Ss(24))
				GC.DockMargin(header, 0, 6, 0, 4)

				for traitID, trait in SortedPairs(traits) do
					if (trait.bCreation and !table.HasValue(creation.traits, traitID)) then
						TraitRow(leftScroll, trait, traitID, false)
					end
				end
			end
		end

		if (#creation.traits == 0) then
			local empty = rightScroll:Add("Panel")
			empty:Dock(TOP)
			empty:SetTall(Ss(90))
			empty.Paint = function(_, w, h)
				GC.DrawDashedRect(0, 0, w - Ss(8), h, GC.WithAlpha(GC.colors.redLine, 70), Ss(2))

				GC.DrawText(
					L("gcTraitsNone"),
					GC.GetFont("cond", 16),
					(w - Ss(8)) * 0.5,
					h * 0.5,
					GC.colors.txFaint,
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_CENTER
				)
			end
		else
			for _, traitID in ipairs(creation.traits) do
				local trait = ix.trait.Get(traitID)

				if (trait) then
					TraitRow(rightScroll, trait, traitID, true)
				end
			end
		end
	end

	RebuildLists()
end

function PANEL:ValidateStepTraits()
	local ok, errKey, errArg = ix.trait.ValidateSelection(self.creation.traits, self:CreationTraitContext())

	if (!ok) then
		return false, L(errKey, errArg)
	end

	return true
end

local function SwatchFor(defs, value)
	for _, def in ipairs(defs) do
		if (def.key == value) then return def.color end
	end
end

function PANEL:BuildStepConfirm(canvas)
	local creation = self.creation
	local faction = ix.faction.indices[creation.faction or 0]
	local classTable = creation.charClass and ix.charclass.list[creation.charClass]
	local accent = faction and faction.color or GC.colors.red
	local data = creation.data or {}

	local banner = canvas:Add("Panel")
	banner:Dock(TOP)
	banner:SetTall(Ss(110))
	GC.DockMargin(banner, 0, 0, 8, 14)
	banner.Paint = function(_, w, h)
		local name = string.Trim(creation.name or "")
		name = name != "" and string.utf8upper(name) or "—"

		GC.DrawAurText("CRY'ESH BESKAR · FINAL CHECK", GC.GetFont("aur", 13), 0, 0, GC.WithAlpha(GC.colors.redMid, 200))
		GC.DrawGlowText(name, GC.GetFont("disp", 52), GC.GetFont("disp", 52, 4), 0, Ss(18), GC.colors.red, GC.colors.redGlow)
		GC.DrawAurText(
			GC.Codeify(name, 12, "unknown").." · "..string.format("%03d", faction and faction.index or 0),
			GC.GetFont("aur", 13),
			Ss(4),
			h - Ss(34),
			GC.WithAlpha(accent, 170)
		)
		GC.DrawTitleRule(0, h - Ss(6), w * 0.55, GC.colors.red, Ss(3))
	end

	local grid = canvas:Add("Panel")
	grid:Dock(TOP)
	grid:SetTall(Ss(214))
	GC.DockMargin(grid, 0, 0, 8, 6)

	local leftCol = grid:Add("Panel")
	leftCol:Dock(LEFT)
	leftCol.PerformLayout = function(s)
		s:SetWide((grid:GetWide() - Ss(28)) * 0.5)
	end
	GC.DockMargin(leftCol, 0, 0, 28, 0)

	local rightCol = grid:Add("Panel")
	rightCol:Dock(FILL)

	local function DossierRow(parent, keyText, valueText, opts)
		opts = opts or {}

		local row = parent:Add("Panel")
		row:Dock(TOP)
		row:SetTall(Ss(48))
		GC.DockMargin(row, 0, 0, 0, 5)
		row.Paint = function(_, w, h)
			local rowAccent = opts.accent or GC.colors.red
			local notch = GC.Notch(Ss(6), "tr")

			GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 216), notch)
			GC.DrawNotchedGradient(0, 0, w, h, GC.WithAlpha(rowAccent, 7), notch)

			surface.SetDrawColor(GC.WithAlpha(rowAccent, 60))
			surface.DrawRect(0, h - 1, w, 1)

			local tx = Ss(12)

			if (opts.iconMat and !opts.iconMat:IsError()) then
				local sq = h - Ss(14)
				surface.SetDrawColor(255, 255, 255, 235)
				surface.SetMaterial(opts.iconMat)
				surface.DrawTexturedRect(tx, Ss(7), sq, sq)
				tx = tx + sq + Ss(10)
			elseif (opts.monogram) then
				local ds = h - Ss(18)
				local poly = ix.gratua.HexPoly(tx, Ss(9), ds, ds)
				GC.StrokeClosed(poly, opts.accent or GC.colors.red, math.max(1, Ss(1.6)))
				GC.DrawText(
					opts.monogram,
					GC.GetFontExact("disp", ds * 0.44),
					tx + ds * 0.5,
					h * 0.5,
					opts.accent or GC.colors.red,
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_CENTER
				)
				tx = tx + ds + Ss(10)
			end

			GC.DrawText(keyText, GC.GetFont("sub", 14), tx, h * 0.5, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

			local vx = w - Ss(12)

			if (opts.swatch) then
				local sq = h * 0.38
				GC.DrawNotchedRect(vx - sq, h * 0.5 - sq * 0.5, sq, sq, opts.swatch)
				GC.DrawNotchedBorder(vx - sq, h * 0.5 - sq * 0.5, sq, sq, GC.WithAlpha(GC.colors.tx, 140), math.max(1, Ss(1)))
				vx = vx - sq - Ss(10)
			end

			GC.DrawText(
				string.utf8upper(tostring(valueText or "—")),
				GC.GetFont("disp", 22),
				vx,
				h * 0.5,
				GC.colors.tx,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end

		return row
	end

	DossierRow(leftCol, L("gcFaction"), faction and L(faction.name) or "—", {
		accent = accent,
		monogram = GC.Codeify(faction and L(faction.name) or "", 2, "GC")
	})
	DossierRow(leftCol, L("gcClass"), classTable and classTable:GetName() or "—", {
		iconMat = classTable and isstring(classTable.icon) and ix.util.GetMaterial(classTable.icon) or nil
	})
	DossierRow(leftCol, L("gcPickGender"), creation.gender == "female" and L("gcGenderFemale") or L("gcGenderMale"), {})
	DossierRow(leftCol, L("gcStepSkills"), L("gcConfirmSkills", self:CreationSkillSpent()), {})

	DossierRow(rightCol, L("gcFieldAge"), data.age and (tostring(data.age).." "..L("gcYearsSuffix")) or "—", {})
	DossierRow(rightCol, L("gcFieldHeight"), data.height and (tostring(data.height).." "..L("gcCmSuffix")) or "—", {})
	DossierRow(rightCol, L("gcFieldEyeColor"), Schema.genetics.Name(EYE_COLORS, data["eye color"]) or "—", {
		swatch = SwatchFor(EYE_COLORS, data["eye color"])
	})
	DossierRow(rightCol, L("gcFieldHairColor"), Schema.genetics.Name(HAIR_COLORS, data["hair color"]) or "—", {
		swatch = SwatchFor(HAIR_COLORS, data["hair color"])
	})

	local descText = string.Trim(creation.description or "")

	if (descText != "") then
		local descHeader = canvas:Add("ixGratuaLabel")
		descHeader:SetPreset("label")
		descHeader:SetTextSize(18)
		descHeader:SetText(L("gcFieldDesc"))
		descHeader:Dock(TOP)
		descHeader:SetTall(Ss(26))
		GC.DockMargin(descHeader, 0, 8, 0, 6)

		local descBlock = canvas:Add("Panel")
		descBlock:Dock(TOP)
		GC.DockMargin(descBlock, 0, 0, 8, 4)
		descBlock:SetTall(Ss(30))
		descBlock.Paint = function(s, w, h)
			local font = GC.GetFont("cond", 16)

			if (s.cacheW != w) then
				s.cacheW = w

				local lines = GC.WrapText(descText, font, w - Ss(24))

				if (#lines > 4) then
					local cut = {}
					for i = 1, 4 do
						cut[i] = lines[i]
					end
					cut[4] = cut[4].."…"
					lines = cut
				end

				s.lines = lines
				s:SetTall(math.max(Ss(30), #lines * Ss(22) + Ss(14)))
			end

			GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 160), GC.Notch(Ss(6), "tr"))

			surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 90))
			surface.DrawRect(0, Ss(4), Ss(3), h - Ss(8))

			for i, line in ipairs(s.lines or {}) do
				GC.DrawText(line, font, Ss(14), Ss(7) + (i - 1) * Ss(22), GC.WithAlpha(GC.colors.txDim, 235))
			end
		end
	end

	local lower = canvas:Add("Panel")
	lower:Dock(TOP)
	lower:SetTall(Ss(190))
	GC.DockMargin(lower, 0, 10, 8, 0)

	local lowerLeft = lower:Add("Panel")
	lowerLeft:Dock(LEFT)
	lowerLeft.PerformLayout = function(s)
		s:SetWide((lower:GetWide() - Ss(28)) * 0.5)
	end
	GC.DockMargin(lowerLeft, 0, 0, 28, 0)

	local lowerRight = lower:Add("Panel")
	lowerRight:Dock(FILL)

	local function LowerHeader(parent, textKey)
		local lbl = parent:Add("ixGratuaLabel")
		lbl:SetPreset("label")
		lbl:SetTextSize(18)
		lbl:SetText(L(textKey))
		lbl:Dock(TOP)
		lbl:SetTall(Ss(26))
		GC.DockMargin(lbl, 0, 0, 0, 6)
	end

	LowerHeader(lowerLeft, "gcStepTraits")

	local traitChips = {}
	for _, traitID in ipairs(creation.traits) do
		local trait = ix.trait.Get(traitID)
		if (trait) then
			traitChips[#traitChips + 1] = {
				text = string.utf8upper(trait:GetName()),
				cost = trait:GetCost()
			}
		end
	end

	local traitWrap = lowerLeft:Add("Panel")
	traitWrap:Dock(FILL)
	traitWrap.Paint = function(_, w, h)
		if (#traitChips == 0) then
			GC.DrawText("—", GC.GetFont("disp", 20), 0, Ss(4), GC.colors.txFaint)
			return
		end

		local font = GC.GetFont("label", 16)
		surface.SetFont(font)

		local x, y = 0, 0
		local chipH = Ss(34)

		for _, chip in ipairs(traitChips) do
			local accentC = chip.cost < 0 and GC.colors.green or GC.colors.amber
			local tw = surface.GetTextSize(chip.text)
			local cw = tw + Ss(52)

			if (x + cw > w and x > 0) then
				x = 0
				y = y + chipH + Ss(8)
			end

			GC.DrawNotchedRect(x, y, cw, chipH, GC.WithAlpha(accentC, 22), GC.Notch(Ss(6), "tr"))
			GC.DrawNotchedBorder(x, y, cw, chipH, GC.WithAlpha(accentC, 190), math.max(1, Ss(1.6)), GC.Notch(Ss(6), "tr"))
			GC.DrawText(
				chip.cost < 0 and "▼" or "▲",
				GC.GetFont("disp", 15),
				x + Ss(12),
				y + chipH * 0.5,
				accentC,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
			GC.DrawText(chip.text, font, x + Ss(30), y + chipH * 0.5, GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

			x = x + cw + Ss(8)
		end
	end

	LowerHeader(lowerRight, "gcStepSkills")

	local raisedSkills = {}
	for skillID, level in pairs(creation.skillLevels) do
		local skill = ix.skill.Get(skillID)
		if (skill and level > skill.startingLevel) then
			raisedSkills[#raisedSkills + 1] = {skill = skill, level = level}
		end
	end

	if (#raisedSkills == 0) then
		local none = lowerRight:Add("Panel")
		none:Dock(TOP)
		none:SetTall(Ss(34))
		none.Paint = function(_, w, h)
			GC.DrawText("—", GC.GetFont("disp", 20), 0, h * 0.5, GC.colors.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	else
		table.sort(raisedSkills, function(a, b) return a.skill:GetName() < b.skill:GetName() end)

		for _, info in ipairs(raisedSkills) do
			local row = lowerRight:Add("Panel")
			row:Dock(TOP)
			row:SetTall(Ss(34))
			GC.DockMargin(row, 0, 0, 0, 4)
			row.Paint = function(_, w, h)
				surface.SetDrawColor(GC.WithAlpha(GC.colors.redLine, 50))
				surface.DrawRect(0, h - 1, w, 1)

				GC.DrawText(
					info.skill:GetName(),
					GC.GetFont("label", 16),
					0,
					h * 0.5,
					GC.colors.tx,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)

				local meterW = Ss(140)
				GC.DrawMeter(
					w - meterW - Ss(44),
					h * 0.5 - Ss(5),
					meterW,
					Ss(10),
					info.skill.maxLevel,
					info.level,
					GC.colors.red,
					GC.WithAlpha(GC.colors.red, 50)
				)
				GC.DrawText(
					tostring(info.level),
					GC.GetFont("disp", 20),
					w - Ss(10),
					h * 0.5,
					GC.colors.redHot,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER
				)
			end
		end
	end

	local footer = canvas:Add("Panel")
	footer:Dock(TOP)
	footer:SetTall(Ss(64))
	GC.DockMargin(footer, 0, 14, 8, 0)
	footer.Paint = function(_, w, h)
		GC.DrawTally(0, 0, Ss(60), h, GC.WithAlpha(GC.colors.red, 120))

		GC.DrawDotField(Ss(76), Ss(10), w * 0.45, h - Ss(20), GC.WithAlpha(GC.colors.redMid, 70))

		GC.DrawAurText(
			"NU KYR'ADYC · NU KYRAMUD · NU TRACINYA",
			GC.GetFont("aur", 13),
			w - Ss(4),
			h * 0.5,
			GC.WithAlpha(GC.colors.redMid, 170),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:SubmitCreation()
	if (self.awaitCreate) then return end

	local creation = self.creation
	local data = {}

	for key, value in pairs(creation.data or {}) do
		data[key] = isnumber(value) and tostring(value) or value
	end

	local payload = {
		name = string.Trim(creation.name or ""),
		description = string.Trim(creation.description or ""),
		faction = creation.faction,
		model = creation.model,
		data = data
	}

	local faction = ix.faction.indices[creation.faction or 0]

	if (faction and !(faction.GetNoGender and faction:GetNoGender(LocalPlayer()))) then
		payload.gender = creation.gender
	end

	if (creation.charClass) then
		payload.charClass = creation.charClass
	end

	if (next(creation.skillLevels) != nil) then
		payload.skillLevels = creation.skillLevels
	end

	if (#creation.traits > 0) then
		payload.traitData = creation.traits
	end

	self.awaitCreate = true
	self.createDeadline = CurTime() + 12

	net.Start("ixCharacterCreate")
	net.WriteUInt(table.Count(payload), 8)

	for key, value in pairs(payload) do
		net.WriteString(key)
		net.WriteType(value)
	end

	net.SendToServer()

	self:ShowNotice(6, L("gcCreating"))
end

vgui.Register("ixCharMenu", PANEL, "EditablePanel")
vgui.Register("ixGratuaCharMenu", PANEL, "EditablePanel")
vgui.Register("ixGCMainMenu", PANEL, "EditablePanel")

net.Receive("ixCharacterAuthed", function()
	local id = net.ReadUInt(32)
	local count = net.ReadUInt(6)
	local charList = {}

	for _ = 1, count do
		charList[#charList + 1] = net.ReadUInt(32)
	end

	ix.characters = charList

	local menu = ix.gui.characterMenu

	if (IsValid(menu) and menu.OnCharacterAuthed) then
		menu:OnCharacterAuthed(id)
	end
end)

net.Receive("ixCharacterAuthFailed", function()
	local fault = net.ReadString()
	local args = net.ReadTable()

	local menu = ix.gui.characterMenu

	if (IsValid(menu) and menu.ShowNotice) then
		menu:ShowNotice(4, L(fault, unpack(args)))
	end
end)
