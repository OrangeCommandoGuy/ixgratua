local TRIP = TRIP

TRIP.nameKey = "tripE1"
TRIP.descriptionKey = "tripE1Desc"
TRIP.duration = 25
TRIP.thinkRate = 1
TRIP.startSound = "trips/gc_trip1.wav"

TRIP.camera = {
	mode = "path",
	target = "self",
	bone = "ValveBiped.Bip01_Head1",
	pathLocal = true,
	loop = true,
	pathTime = 16,
	fov = 62,
	blendIn = 0,
	blendOut = 2,
	priority = 2,
	posSettle = 0.5,
	aimSettle = 0.4,
	parallax = 0.4,
	path = {
		Vector(64, 42, 58),
		Vector(-58, 66, 66),
		Vector(-78, -46, 50),
		Vector(52, -70, 72)
	}
}

function TRIP:OnThink(client, info)
	if (!IsValid(client) or !client:Alive()) then return end

end

local FADE = 5

local function FadeAlpha(trip, info)
	local fadeIn = math.Clamp(trip:GetElapsed(info) / FADE, 0, 1)

	if (!info.endTime) then
		return fadeIn
	end

	local fadeOut = math.Clamp((info.endTime - CurTime()) / FADE, 0, 1)

	return math.min(fadeIn, fadeOut)
end

local warp = {
	["$pp_colour_addr"] = 0,
	["$pp_colour_addg"] = 0,
	["$pp_colour_addb"] = 0,
	["$pp_colour_brightness"] = 0,
	["$pp_colour_contrast"] = 1,
	["$pp_colour_colour"] = 1,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0
}

function TRIP:RenderScreenspaceEffects(info)
	local a = FadeAlpha(self, info)
	if (a <= 0) then return end

	local t = CurTime()

	warp["$pp_colour_addr"] = 0.3 * a * (0.6 + math.sin(t * 0.7) * 0.4)
	warp["$pp_colour_contrast"] = 1 - 0.18 * a
	warp["$pp_colour_colour"] = 1 + 0.1 * a

	DrawColorModify(warp)
	render.DrawMercRadialBlur(0.5, 0.5, 0.25 * a)
end

local PANEL = {}

function PANEL:Init()
	if (ix.gui.esequence1 and IsValid(ix.gui.esequence1)) then
		ix.gui.esequence1:Remove()
	end

	ix.gui.esequence1 = self

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)

	self:SetAlpha(0)
	timer.Simple(1, function()
		if (IsValid(self)) then
			self:SetAlpha(255)

			timer.Simple(13.1, function()
				if (IsValid(self)) then
					self:AlphaTo(0, 0.1, 0, function()
						self:Remove()
					end)
				end
			end)
		end
	end)

	self.textIterator = 1
end

function PANEL:SetTrip(def, info)
	self.def = def
	self.info = info
end

local words = {
	"the witch",
	"alienated",
	"void",
	"death",
	"fear",
	"despair",
	"don't you feel unwell?",
	"cycle repeats itself",
	"clarity, meaning?",
	"worthless",
	"empty",
	"forgotten",
	"no way back",
	"echoes",
	"no one heard",
	"keep looking",
	"you're too late",
	"it already happened",
	"no escape",
	"the silence grows",
	"you've been here before",
	"do you remember?",
	"look closer",
	"why are you still here?",
	"the mirror lied",
	"there is no cure",
	"the end is familiar",
	"it hurts to remember",
	"no witnesses",
	"no forgiveness",
	"entropy",
	"decay",
	"collapse",
	"inevitable",
	"abandoned",
	"forgot your face",
	"lost forever",
	"accept it",
	"let go",
	"false hope",
	"all is consumed"
}

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local acc = GC.Accent(self.accentKey or "red")
	local acMain = acc.main

	surface.SetDrawColor(acMain)
	surface.DrawRect(0, 0, w, h)

	GC.DrawText(
		words[self.textIterator]:utf8upper(),
		GC.GetFont("disp", 144),
		w * 0.5,
		h * 0.5,
		GC.colors.ink,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	if (!self.nextUpd or CurTime() >= self.nextUpd) then
		self.nextUpd = CurTime() + 0.1
		self.textIterator = self.textIterator % #words + 1
	end
end

PANEL.vhsX = 0.01
PANEL.vhsY = 0.008
PANEL.videoGlitch = 0.02

function PANEL:PaintOver(w, h)
	local GC = ix.gratua
	local factor = (self:GetAlpha() / 255)

	render.DrawMercFisheye(0.05 * factor)
	render.DrawMercChromaticAberration(0.02 * factor, true)
	render.DrawMercVHS1(self.vhsX * factor, self.vhsY * factor)
	render.DrawMercVideoGlitch(self.videoGlitch)

	render.DrawMercFilmGrain(3, 2, 0.3 * factor, 0, 0.7)
end

TRIP:RegisterPanel("ixESequence1", PANEL)
