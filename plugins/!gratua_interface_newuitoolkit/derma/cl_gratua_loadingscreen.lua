local GC = ix.gratua

local function Ss(px) return GC.Scale(px) end
local function Sh(px) return GC.ScaleH(px) end

local background = Material("gratua/ui_toolkit/terminal/background_noised.png")

local PANEL = {}

AccessorFunc(PANEL, "holdTime", "HoldTime")

function PANEL:Init()
	if (IsValid(ix.gui.gratuaLoading)) then
		ix.gui.gratuaLoading:Remove()
	end

	ix.gui.gratuaLoading = self

	self:SetHoldTime(2.5)
	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:SetZPos(30000)
	self:MakePopup()
	self:SetKeyboardInputEnabled(false)

	self.startTime = SysTime()
end

function PANEL:Elapsed()
	return SysTime() - (self.startTime or SysTime())
end

function PANEL:IsReady()
	local client = LocalPlayer()

	return IsValid(client) and client.GetCharacter and client:GetCharacter() != nil
end

function PANEL:Think()
	if (self:Elapsed() < self:GetHoldTime() or !self:IsReady()) then return end

	if (IsValid(ix.gui.gratuaCharMenu)) then
		ix.gui.gratuaCharMenu:Remove()
	end

	self:AlphaTo(0, 0.45, 0, function()
		if (IsValid(self)) then
			self:Remove()
		end
	end)

	self.Think = function() end
end

function PANEL:OnRemove()
	if (ix.gui.gratuaLoading == self) then
		ix.gui.gratuaLoading = nil
	end
end

local function Stagger(elapsed, delay, duration)
	local t = math.Clamp((elapsed - delay) / (duration or 0.4), 0, 1)

	return t * t * (3 - 2 * t)
end

function PANEL:Paint(w, h)
	local elapsed = self:Elapsed()

	surface.SetDrawColor(255, 255, 255, 255)
	surface.SetMaterial(background)
	surface.DrawTexturedRect(0, 0, w, h)

	GC.DrawGlow(
		w * 0.5 - Ss(300),
		h * 0.42,
		Ss(600),
		Ss(120),
		GC.WithAlpha(GC.colors.red, 16 * Stagger(elapsed, 0, 0.6)),
		Ss(260),
		Ss(120)
	)

	local cx = w * 0.5

	local tallyFade = Stagger(elapsed, 0.1, 0.45)
	GC.DrawTally(
		cx - Ss(46),
		h * 0.30 - Ss(10) * (1 - tallyFade),
		Ss(92),
		Ss(92),
		GC.WithAlpha(GC.colors.red, 150 * tallyFade)
	)

	local aurFade = Stagger(elapsed, 0.25, 0.4)
	GC.DrawAurText(
		"CRY'ESH GAI · LINK ESTABLISHED",
		GC.GetFont("aur", 15),
		cx,
		h * 0.30 + Ss(112),
		GC.WithAlpha(GC.colors.redMid, 200 * aurFade),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)

	local name = self.character and self.character.GetName and self.character:GetName() or ""
	name = name != "" and string.utf8upper(name) or L("gcBrandName")
	local nameFade = Stagger(elapsed, 0.4, 0.5)
	GC.DrawGlowText(
		name,
		GC.GetFont("disp", 54),
		GC.GetFont("disp", 54, 4),
		cx,
		h * 0.30 + Ss(140) + Ss(8) * (1 - nameFade),
		GC.WithAlpha(GC.colors.red, 255 * nameFade),
		GC.WithAlpha(GC.colors.redGlow, 140 * nameFade),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)

	local ruleFade = Stagger(elapsed, 0.6, 0.4)
	local ruleW = math.min(w * 0.34, Ss(620)) * ruleFade
	if (ruleW > 1) then
		GC.DrawTitleRule(cx - ruleW * 0.5, h * 0.30 + Ss(212), ruleW, GC.WithAlpha(GC.colors.red, 255 * ruleFade), Ss(3))
	end

	local barFade = Stagger(elapsed, 0.75, 0.4)
	local frac = math.Clamp(elapsed / math.max(0.1, self:GetHoldTime()), 0, 1)
	local barW = math.min(w * 0.3, Ss(560))
	if (barFade > 0.01) then
		GC.DrawMeter(
			cx - barW * 0.5,
			h * 0.30 + Ss(240),
			barW,
			Ss(12),
			32,
			math.Round(32 * frac),
			GC.WithAlpha(GC.colors.red, 255 * barFade),
			GC.WithAlpha(GC.colors.red, 45 * barFade),
			true
		)
	end

	local bracketFade = Stagger(elapsed, 0.15, 0.55)
	local inset = Ss(40) + Ss(24) * (1 - bracketFade)
	GC.DrawBrackets(
		inset,
		inset,
		w - inset * 2,
		h - inset * 2,
		Ss(40),
		Ss(3),
		GC.WithAlpha(GC.colors.red, 190 * bracketFade),
		"all"
	)
end

function PANEL:PaintOver()
	render.DrawMercFilmGrain(3, 2, 0.05, 0, 0.7)
end

vgui.Register("ixGratuaLoadingScreen", PANEL, "EditablePanel")
