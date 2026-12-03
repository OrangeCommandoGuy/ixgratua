local PANEL = {}

AccessorFunc(PANEL, "chapter", "Chapter")
AccessorFunc(PANEL, "chapterName", "ChapterName")
AccessorFunc(PANEL, "creditsDuration", "CreditsDuration")
AccessorFunc(PANEL, "chapterDuration", "ChapterDuration")

local GC = ix.gratua
local acc = "red"
local hTitle = 0.68

local function Ss(px) return GC.Scale(px) end
local function Sh(px) return GC.ScaleH(px) end

PANEL.credit = {
	{name = "NAAST", text = "CONCEPT  STORY 	DEVELOPMENT 	DESIGN 	MUSIC"},
	{name = "LEGAZ", text = "CODE SUPPORT 	GAMEPLAY REVIEW"},
	{name = "FLESS", text = "MANDALORIAN PLAYERMODELS"},
	{name = "CENA, Z1KK0", text = "HUB MAP 	EVENT MAPS"},
	{name = "THE IMMORTAL", text = "STORY REVIEW 	GAMEPLAY REVIEW 	STORY SUPPORT"},
	{name = "ZVEZDACH /EU/", text = "MASSIVE STORY REVIEW 	STORY SUPPORT"},
	{name = "DEVU", text = "FINANCIAL SUPPORT"},
	{name = "WILLARD NETWORKS", text = "GENERAL SUPPORT"}
}

function PANEL:StartMusic(snd)
	self.music = CreateSound(game.GetWorld(), snd)
	self.music:SetSoundLevel(0)
	self.music:Play()
	self.music:ChangeVolume(0.75)
end

function PANEL:StopMusic()
	if (self.music) then
		self.music:Stop()
		self.music = nil
	end
end

function PANEL:Init()
	if (IsValid(ix.gui.chapterAnnounce)) then
		ix.gui.chapterAnnounce:Remove()
	end

	ix.gui.chapterAnnounce = self

	self:SetSize(ScrW(), ScrH())
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(true)

	self.logoLayer = self:Add("Panel")
	self.logoLayer:SetSize(SScaleMin(624 / 3), SScaleMin(624 / 3))
	self.logoLayer:Center()
	self.logoLayer:CenterVertical(0.4)
	self.logoLayer.baseX = self.logoLayer:GetX()
	self.logoLayer.baseY = self.logoLayer:GetY()
	self.logoLayer:SetAlpha(0)
	self.logoLayer.Paint = function(s, w, h)
		surface.SetDrawColor(GC.Accent(acc).main)
		surface.SetMaterial(ix.util.GetMaterial("gratua/gratua_transparent.png"))
		surface.DrawTexturedRect(0, 0, w, h)
	end

	self.textLayer = self:Add("Panel")
	self.textLayer:SetSize(ScrW() * 0.5, ScrH() * 0.25)
	self.textLayer:CenterVertical(0.85)
	self.textLayer:CenterHorizontal(0.5)
	self.textLayer.baseX = self.textLayer:GetX()
	self.textLayer.baseY = self.textLayer:GetY()
	self.textLayer:SetAlpha(0)
	self.textLayer.Paint = function(s, w, h)
		local chapterName = self:GetChapterName() or L("gcAbsent")
		local chapter = self:GetChapter() or "I"

		draw.SimpleText(
			L("cineActS", chapter),
			"GCTitleFont",
			w * 0.5 - 3,
			h * 0.25 - 3,
			GC.Accent(acc).glow,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		draw.SimpleText(
			L("cineActS", chapter),
			"GCTitleFont",
			w * 0.5,
			h * 0.25,
			GC.Accent(acc).main,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		draw.SimpleText(
			chapterName,
			"GCSubTitleFont",
			w * 0.5 - 2,
			h * 0.5 - 2,
			GC.Accent(acc).glow,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		draw.SimpleText(
			chapterName,
			"GCSubTitleFont",
			w * 0.5,
			h * 0.5,
			GC.Accent(acc).main,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	self.credits = self:Add("Panel")
	self.credits:SetSize(ScrW(), ScrH())
	self.credits:Center()
	self.credits.baseX = 0
	self.credits.baseY = 0
	self.credits.currentText = nil
	self.credits:SetAlpha(0)
	self.credits.Paint = function(s, w, h)
		local entry = s.currentText
		if (!entry) then return end

		local a = s:GetAlpha()

		GC.DrawText(
			entry.name,
			GC.GetFont("label", 200),
			w * 0.5 - GC.Scale(4),
			h * 0.5 * hTitle + GC.Scale(2),
			GC.WithAlpha(GC.colors.red, a),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)

		GC.DrawText(
			entry.name,
			GC.GetFont("label", 200),
			w * 0.5,
			h * 0.5 * hTitle,
			GC.WithAlpha(GC.colors.redHot, a),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)

		GC.DrawText(
			entry.text,
			GC.GetFont("label", 64),
			w * 0.5,
			h * 0.5,
			GC.WithAlpha(GC.colors.redHot, a),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)
	end

	self.creditIndex = 0
	self.creditFadeIn = 0.35
	self.creditFadeOut = 0.35

	self:MakePopup()
end

function PANEL:Start()
	local creditsDuration = self:GetCreditsDuration() or 20
	local chapterDuration = self:GetChapterDuration() or 6

	self.logoLayer:SetAlpha(0)
	self.textLayer:SetAlpha(0)

	self:StartCredits(creditsDuration, chapterDuration)
end

function PANEL:StartCredits(creditsDuration, chapterDuration)
	local entries = self.credit or {}
	local count = #entries

	if (count <= 0) then
		self:ShowChapterHold(chapterDuration)
		return
	end

	local fadeTime = self.creditFadeIn + self.creditFadeOut
	local totalFadeTime = count * fadeTime
	local remaining = math.max(creditsDuration - totalFadeTime, 0)
	self.creditHold = remaining / count

	self.creditIndex = 0
	self.credits:SetAlpha(0)
	self:NextCredit(chapterDuration)
end

function PANEL:NextCredit(chapterDuration)
	if (!IsValid(self)) then return end

	self.creditIndex = self.creditIndex + 1
	local entry = self.credit[self.creditIndex]

	if (!entry) then
		self:ShowChapterHold(chapterDuration)
		return
	end

	self.credits.currentText = entry
	self.credits:SetAlpha(0)

	self.credits:AlphaTo(255, self.creditFadeIn, 0, function()
		if (!IsValid(self)) then return end

		timer.Simple(self.creditHold or 0, function()
			if (!IsValid(self)) then return end

			self.credits:AlphaTo(0, self.creditFadeOut, 0, function()
				if (!IsValid(self)) then return end
				self:NextCredit(chapterDuration)
			end)
		end)
	end)
end

function PANEL:ShowChapterHold(chapterDuration)
	chapterDuration = chapterDuration or 3

	self.logoLayer:AlphaTo(255, 0.8, 0)
	self.textLayer:AlphaTo(255, 0.8, 0)

	timer.Simple(chapterDuration, function()
		if (!IsValid(self)) then return end
		self:FinishSequence()
	end)
end

function PANEL:FinishSequence()
	if (!IsValid(self)) then return end

	self.logoLayer:AlphaTo(0, 0.75, 0)
	self.textLayer:AlphaTo(0, 0.75, 0)
	self.credits:AlphaTo(0, 0.75, 0, function()
		if (!IsValid(self)) then return end
		self:Close()
	end)
end

function PANEL:EmitParallax(panel, ftMultiplier, force)
	if (!IsValid(panel)) then return end

	force = force or 0.05
	ftMultiplier = ftMultiplier or 1

	local mx, my = input.GetCursorPos()
	local centerX, centerY = ScrW() * 0.5, ScrH() * 0.5
	local offsetX, offsetY = (mx - centerX) * force, (my - centerY) * force

	local lerpX = Lerp(FrameTime() * ftMultiplier, panel.pOldX or panel:GetX(), panel.baseX + offsetX)
	local lerpY = Lerp(FrameTime() * ftMultiplier, panel.pOldY or panel:GetY(), panel.baseY + offsetY)

	panel:SetPos(lerpX, lerpY)

	panel.pOldX = lerpX
	panel.pOldY = lerpY
end

function PANEL:Think()
	self:EmitParallax(self.textLayer, 5, 0.03)
	self:EmitParallax(self.logoLayer, 5, 0.03)
	self:EmitParallax(self.credits, 5, 0.03)
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(GC.colors.bg2)
	surface.DrawRect(0, 0, w, h)
end

function PANEL:PaintOver(w, h)
	if (GC.DrawNotchedScanlinesOpts) then
		GC.DrawNotchedScanlinesOpts(0, 0, w, h, false, {
			color = Color(22, 21, 21, 90),
			gap = Ss(4),
			sweepColor = GC.WithAlpha(GC.colors.red, 6)
		})
	end

	render.DrawMercFilmGrain(3, 2, 0.05, 0, 0.7)
end

function PANEL:OnRemove()
	self:StopMusic()
end

function PANEL:Close()
	self:AlphaTo(0, 1, 0, function()
		if (!IsValid(self)) then return end
		self:Remove()
	end)
end

vgui.Register("ixGCChapterAnnounce", PANEL, "Panel")
