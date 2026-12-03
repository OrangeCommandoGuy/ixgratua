local matTop = Material("vgui/gradient-u")
local matBottom = Material("vgui/gradient-d")

local VIGNETTE_EDGE = 0.17
local VIGNETTE_CORNER = 0.3
local VIGNETTE_ALPHA = 235
local VIGNETTE_GROW = 0.45

ix.suppress.shown = ix.suppress.shown or 0

function ix.suppress.Paint()
	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local target = ix.suppress.Factor(client)

	ix.suppress.shown = Lerp(FrameTime() * 9, ix.suppress.shown, target)

	local f = ix.suppress.shown
	if (f <= 0.01) then return end

	local w, h = ScrW(), ScrH()
	local band = h * (0.16 + 0.08 * f)

	surface.SetDrawColor(10, 7, 12, 30 + 150 * f)
	surface.SetMaterial(matTop)
	surface.DrawTexturedRect(0, 0, w, band)

	surface.SetMaterial(matBottom)
	surface.DrawTexturedRect(0, h - band, w, band)

	local gc = ix.gratua
	if (gc and gc.DrawVignette) then
		local grow = (1 - VIGNETTE_GROW) + VIGNETTE_GROW * f

		gc.DrawVignette(0, 0, w, h, w * VIGNETTE_EDGE * grow, h * VIGNETTE_CORNER * grow, VIGNETTE_ALPHA * f)
	end
end
