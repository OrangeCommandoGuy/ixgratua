local math_min = math.min
local ScrW = ScrW
local ScrH = ScrH
local math_max = math.max
local surface_SetDrawColor = surface.SetDrawColor
local surface_SetMaterial = surface.SetMaterial
local surface_DrawTexturedRect = surface.DrawTexturedRect
local CreateSound = CreateSound
local LocalPlayer = LocalPlayer
local Material = Material
local input_GetCursorPos = input.GetCursorPos
local Lerp = Lerp
local FrameTime = FrameTime
local type = type
local surface_SetFont = surface.SetFont
local surface_GetTextSize = surface.GetTextSize
local table_remove = table.remove
local table_IsEmpty = table.IsEmpty
local ix = ix
local IsValid = IsValid
local timer_Simple = timer.Simple
local table_insert = table.insert
local math_Rand = math.Rand
local math_random = math.random
local Color = Color
local ipairs = ipairs
local CurTime = CurTime
local math_sin = math.sin
local math_cos = math.cos
local render = render
local DrawBloom = DrawBloom
local vgui_Register = vgui.Register
local PANEL = {}

local GC = ix.gratua

local REF_HALF_W = 960
local BAND_ASPECT = 16 / 9
local CREDIT_WIDTH = 600
local CREDIT_HEIGHT = 75
local CREDIT_PAD = 5
local CREDIT_SHADOW = 2
local SMOKE_DRIFT = 15
local SMOKE_PARALLAX = 0.02

local function ContentBand()
	local width = math_min(ScrW(), ScrH() * BAND_ASPECT)
	return (ScrW() - width) * 0.5, width
end

local function BandX(frac)
	local x, width = ContentBand()
	return x + width * frac
end

local function DrawCover(mat, w, h, alpha)
	local mw, mh = mat:Width(), mat:Height()

	if (mw <= 0 or mh <= 0) then return end

	local scale = math_max(w / mw, h / mh)
	local dw, dh = mw * scale, mh * scale

	surface_SetDrawColor(255, 255, 255, alpha)
	surface_SetMaterial(mat)
	surface_DrawTexturedRect((w - dw) * 0.5, (h - dh) * 0.5, dw, dh)
end

function PANEL:StartMusic(snd)
	self.musicPatch = CreateSound(LocalPlayer(), snd.path)
	self.musicPatch:SetSoundLevel(0)
	self.musicPatch:Play()
end

PANEL.music = {
	path = "scenes/all shall love me and despair.wav",
	time = {m = 2, s = 16}
}

local backgroundMat = Material("gratua/ui_toolkit/credits/background.png", "smooth")
local fog = Material("gratua/ui_toolkit/credits/fog.png", "smooth")

local smokeMats = {
	"particle/smokesprites_0001",
	"particle/smokesprites_0002",
	"particle/smokesprites_0003",
	"particle/smokesprites_0004",
	"particle/smokesprites_0005",
	"particle/smokesprites_0006",
	"particle/smokesprites_0007",
	"particle/smokesprites_0008",
	"particle/smokesprites_0009",
	"particle/smokesprites_0010",
	"particle/smokesprites_0011",
	"particle/smokesprites_0012",
	"particle/smokesprites_0013",
	"particle/smokesprites_0014",
	"particle/smokesprites_0015",
	"particle/smokesprites_0016"
}

function PANEL:EmitParallax(panel, ftMultiplier, force)
	force = force or 0.05
	ftMultiplier = ftMultiplier or 1

	local mx, my = input_GetCursorPos()
	local centerX, centerY = ScrW() * 0.5, ScrH() * 0.5
	local reach = GC.Scale(REF_HALF_W) * force
	local offsetX, offsetY = (mx - centerX) / centerX * reach, (my - centerY) / centerY * reach

	local lerpX, lerpY = Lerp(FrameTime() * ftMultiplier, panel.pOldX or panel:GetX(), panel.baseX + offsetX),
	Lerp(FrameTime() * ftMultiplier, panel.pOldY or panel:GetY(), panel.baseY + offsetY)

	panel:SetPos(lerpX, lerpY)

	panel.pOldX = lerpX
	panel.pOldY = lerpY
end

local function IsMaterial(obj)
	return type(obj) == "IMaterial"
end

PANEL.pendingCredits = {}

function PANEL:SetCredit(name, description, time, x, y, align)
	local nameText, descText = name:utf8upper(), description:utf8upper()
	local pad = GC.Scale(CREDIT_PAD)

	surface_SetFont("GCSubTitleFont")
	local nameW, nameH = surface_GetTextSize(nameText)

	surface_SetFont("GCSubTitleFontSmall")
	local descW, descH = surface_GetTextSize(descText)

	local nominal = GC.Scale(CREDIT_WIDTH)
	local width = math_max(nominal, nameW + pad * 2, descW + pad * 3)
	local height = math_max(GC.Scale(CREDIT_HEIGHT), nameH + descH)

	local panel = self:Add("Panel")
	panel:SetSize(width, height)

	panel:SetPos(align == TEXT_ALIGN_RIGHT and x + nominal - width or x, y)
	panel:SetAlpha(0)
	panel:AlphaTo(255, 0.25, 0)
	panel:AlphaTo(0, 0.25, time - 0.35, function(_, s)
		table_remove(self.pendingCredits, 1)

		s:Remove()

		if (#self.pendingCredits == 0 and table_IsEmpty(self:GetChildren())) then
			self:Remove()
		end
	end)

	panel.Paint = function(s, w, h)
		local clr = GC.WithAlpha(GC.colors.red, s:GetAlpha())
		local shadow = math_max(1, GC.Scale(CREDIT_SHADOW))

		ix.gratuaDraw.TitleText(
			nameText,
			shadow,
			"GCSubTitleFont",
			align == TEXT_ALIGN_RIGHT and w - pad or pad,
			0,
			clr,
			color_black,
			align
		)

		ix.gratuaDraw.TitleText(
			descText,
			shadow,
			"GCSubTitleFontSmall",
			align == TEXT_ALIGN_RIGHT and w - pad * 2 or pad * 2,
			nameH,
			clr,
			color_black,
			align
		)
	end
end

function PANEL:RegisterLayer(id, stayFor, noLogo, noBackground, callback)
	self.creditLayers[#self.creditLayers + 1] = {
		id = id,
		stayFor = stayFor,
		noLogo = noLogo,
		noBackground = noBackground,
		callback = callback,
		logoTexture = noLogo and false or Material("gratua/ui_toolkit/credits/"..id.."_logo.png", "smooth"),
		characterTexture = Material("gratua/ui_toolkit/credits/"..id.."_figure.png", "smooth"),
		backgroundTexture = noBackground and false or Material("gratua/ui_toolkit/credits/"..id.."_background.png", "smooth")
	}

	return self.creditLayers[#self.creditLayers + 1]
end

function PANEL:CreateLayer(order)
	local layer = self.creditLayers[order]
	if (!layer) then
		self:Close()
		return false
	end

	self.backgroundLayer:AlphaTo(0, 3, 0)
	self.logoLayer:AlphaTo(0, 3, 0)
	self.characterLayer:AlphaTo(0, 3, 0, function()
		self.logoTexture = layer.logoTexture
		self.characterTexture = layer.characterTexture
		self.backgroundTexture = layer.backgroundTexture

		self.characterLayer:AlphaTo(255, 3, 0, function()
			if (!IsValid(self)) then return end

			if (layer.callback) then
				layer.callback()
			end

			timer_Simple(layer.stayFor, function()
				if (!IsValid(self)) then return end

				self:CreateLayer(order + 1)
			end)
		end)

		if (!layer.noLogo) then
			self.logoLayer:AlphaTo(255, 3, 0)
		end

		if (!layer.noBackground) then
			self.backgroundLayer:AlphaTo(255, 3, 0)
		end
	end)
end

function PANEL:StartCredits()
	self.currentOrder = 1
	self:StartMusic(self.music)
	self:CreateLayer(self.currentOrder)
end

function PANEL:Init()
	if (ix.gui.gCredits) then
		ix.gui.gCredits:Remove()
	end

	ix.gui.gCredits = self

	self.creditLayers = {}
	self.smokeParticles = {}
	for _ = 1, 30 do
		table_insert(self.smokeParticles, {
			fracX = math_Rand(0, 1),
			fracY = math_Rand(0, 1),
			size = math_Rand(500, 650),
			material = Material(smokeMats[math_random(1, #smokeMats)], "smooth"),
			speed = math_Rand(1, 2),
			alpha = math_random(1, 2),
			offsetX = math_Rand(0, 100),
			offsetY = math_Rand(0, 100),
			depth = math_Rand(0.03, 0.08)
		})
	end

	self:SetSize(ScrW(), ScrH())

	self.backgroundLayer = self:Add("Panel")
	self.backgroundLayer:SetSize(ScrW(), ScrH())
	self.backgroundLayer.baseX = - GC.Scale(10)
	self.backgroundLayer.baseY = 0
	self.backgroundLayer.Paint = function(s, w, h)
		if (self.backgroundTexture and IsMaterial(self.backgroundTexture)) then
			DrawCover(self.backgroundTexture, w, h, 180)
		end
	end

	self.fog = self:Add("Panel")
	self.fog:SetSize(ScrW(), ScrH())
	self.fog.baseX = 0
	self.fog.baseY = 0
	self.fog.Paint = function(s, w, h)
		DrawCover(fog, w, h, 150)
	end

	self.logoLayer = self:Add("Panel")
	self.logoLayer:SetSize(ScrW(), ScrH())
	self.logoLayer.baseX = 0
	self.logoLayer.baseY = 0
	self.logoLayer.Paint = function(s, w, h)
		if (self.logoTexture and IsMaterial(self.logoTexture)) then
			DrawCover(self.logoTexture, w, h, 150)
		end
	end

	self.characterLayer = self:Add("Panel")
	self.characterLayer:SetSize(ScrW(), ScrH())
	self.characterLayer.baseX = 0
	self.characterLayer.baseY = GC.Scale(16)
	self.characterLayer.Paint = function(s, w, h)
		if (self.characterTexture and IsMaterial(self.characterTexture)) then
			DrawCover(self.characterTexture, w, h, 255)
		end
	end

	self:SetAlpha(0)
	self:AlphaTo(255, 1, 0, function()
		self:StartCredits()
	end)

	local layerDuration = 80 / 8
	self:RegisterLayer("hunter", layerDuration, false, true, function()
		self:SetCredit("concept, story & development", "naast", layerDuration, BandX(0.01), ScrH() * 0.5)
	end)

	self:RegisterLayer("albekor", layerDuration, true, false, function()
		self:SetCredit("3d artist, playermodels", "fless", layerDuration, BandX(0.67), ScrH() * 0.5, TEXT_ALIGN_RIGHT)
	end)

	self:RegisterLayer("hideo", layerDuration, false, false, function()
		self:SetCredit("code support", "legaz", layerDuration, BandX(0.01), ScrH() * 0.5)
	end)

	self:RegisterLayer("reigeler", layerDuration, false, true, function()
		self:SetCredit("hub & event maps", "cena, z1kk0", layerDuration, BandX(0.5), ScrH() * 0.5)
	end)

	self:RegisterLayer("merso", layerDuration, false, true, function()
		self:SetCredit("story support", "the immortal", layerDuration, BandX(0.67), ScrH() * 0.5, TEXT_ALIGN_RIGHT)
	end)

	self:RegisterLayer("mando", layerDuration, true, false, function()
		self:SetCredit("story review", "zvezdach /eu/", layerDuration, BandX(0.01), ScrH() * 0.5)
	end)

	self:RegisterLayer("jane", layerDuration, true, false, function()
		self:SetCredit("community support", "aay'han", layerDuration, BandX(0.67), ScrH() * 0.5, TEXT_ALIGN_RIGHT)
	end)

	self:RegisterLayer("jinata", layerDuration, false, true, function()
		self:SetCredit("driven on the framework of", "willard networks", layerDuration, BandX(0.5), ScrH() * 0.5)
	end)

	self:MakePopup()
end

function PANEL:Paint(w, h)
	DrawCover(backgroundMat, w, h, 255)
end

function PANEL:Think()
	self:EmitParallax(self.fog, 2, -0.01)
	self:EmitParallax(self.characterLayer, 3, 0.01)
	self:EmitParallax(self.backgroundLayer, 2, -0.015)
	self:EmitParallax(self.logoLayer, 5, -0.02)
end

local blackClr = Color(8, 8, 8, 255)

function PANEL:Close()
	self:SetMouseInputEnabled(false)

	local musicPatch = self.musicPatch
	if (musicPatch) then
		musicPatch:ChangeVolume(0, 5)
		timer_Simple(5, function()
			if (musicPatch and IsValid(musicPatch)) then
				musicPatch:Stop()
				musicPatch = nil
			end
		end)
	end

	LocalPlayer():ScreenFade(SCREENFADE.IN, blackClr, 0.1, 2)
	self:AlphaTo(0, 1, 0, function()
		self:Remove()
	end)
end

function PANEL:OnRemove()
	if (self.musicPatch and IsValid(self.musicPatch) and self.musicPatch:GetVolume() == 1) then
		self.musicPatch:Stop()
		self.musicPatch = nil
	end
end

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.005

PANEL.curMul = 0
PANEL.wishMul = 3
PANEL.nextVarChange = 0

function PANEL:PaintOver(w, h)
	local mx, my = input_GetCursorPos()
	local centerX, centerY = ScrW() / 2, ScrH() / 2
	local reach = GC.Scale(REF_HALF_W) * SMOKE_PARALLAX
	local offsetX = -(mx - centerX) / centerX * reach
	local offsetY = -(my - centerY) / centerY * reach

	if (self.smokeParticles and #self.smokeParticles > 0) then
		local drift = GC.Scale(SMOKE_DRIFT)

		for _, p in ipairs(self.smokeParticles) do
			local time = CurTime() * p.speed
			local moveX = math_sin(time + p.offsetX) * drift
			local moveY = math_cos(time + p.offsetY) * drift

			local size = GC.Scale(p.size)
			local parallaxX = p.fracX * ScrW() + offsetX * p.depth
			local parallaxY = p.fracY * ScrH() + offsetY * p.depth

			surface_SetDrawColor(188, 188, 188, p.alpha)
			surface_SetMaterial(p.material)
			surface_DrawTexturedRect(parallaxX + moveX, parallaxY + moveY, size, size)
		end
	end

	local factor = (self:GetAlpha() / 255)

	render.DrawMercFilmGrain(3, 2, 0.075, 0, 0.7)
	render.DrawMercFisheye(-0.01 * factor)
	render.DrawMercChromaticAberration(0.03 * factor, true)
	render.DrawMercVHS1(self.vhsX * factor, self.vhsY * factor)

	if (self:GetAlpha() != 255) then return end

	if (self.nextVarChange < CurTime()) then
		self.wishMul = math_random(1, 3)
		self.nextVarChange = CurTime() + 0.2
	end

	self.curMul = Lerp(FrameTime() * 3, self.curMul, self.wishMul)

	DrawBloom(0.65, self.curMul, self.curMul, self.curMul, self.curMul, 1, 1, 1, 1)
end

vgui_Register("ixGCIntroCredits", PANEL, "Panel")
