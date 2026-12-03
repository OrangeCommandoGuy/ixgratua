ix.cinematic = ix.cinematic or {}
ix.cinematic.fx = ix.cinematic.fx or {}

ix.cinematic.FX_NAMES = {
	"bloom",
	"blur",
	"vignette",
	"contrast",
	"saturation",
	"motionblur",
	"filmgrain",
	"chromatic",
	"radialblur",
	"depthblur",
	"depthblur2",
	"fisheye",
	"grayscale",
	"vhs1",
	"videoglitch"
}

function ix.cinematic.PublishFX(sampler)
	local fxv = ix.cinematic.fx
	if (!fxv) then return end
	fxv.frame = FrameNumber()

	for _, n in ipairs(ix.cinematic.FX_NAMES) do
		fxv[n] = sampler(n)
	end
end

local matBlur = Material("pp/blurscreen")
local gradH   = Material("gui/gradient")
local gradU   = Material("gui/gradient_up")
local gradD   = Material("gui/gradient_down")

local function DrawVignette(amount)
	local w, h = ScrW(), ScrH()
	local a = math.Clamp(amount, 0, 1) * 210
	local ew, eh = w * 0.34, h * 0.40

	surface.SetDrawColor(0, 0, 0, a)
	surface.SetMaterial(gradD)
	surface.DrawTexturedRect(0, 0, w, eh)
	surface.SetMaterial(gradU)
	surface.DrawTexturedRect(0, h - eh, w, eh)
	surface.SetMaterial(gradH)
	surface.DrawTexturedRect(0, 0, ew, h)
	surface.SetMaterial(gradH)
	surface.DrawTexturedRectUV(w - ew, 0, ew, h, 1, 0, 0, 1)
end

hook.Add("RenderScreenspaceEffects", "ixCinematicFX", function()
	local fx = ix.cinematic.fx
	if (!fx or fx.frame != FrameNumber()) then return end

	if (fx.blur and fx.blur > 0.01) then
		matBlur:SetFloat("$blur", math.Clamp(fx.blur, 0, 1) * 5)
		matBlur:Recompute()
		render.UpdateScreenEffectTexture()
		render.SetMaterial(matBlur)
		render.DrawScreenQuad()
	end

	if (fx.bloom and fx.bloom > 0.01) then
		DrawBloom(0.5, fx.bloom * 2, 9, 9, 1, 1, 1, 1, 1)
	end

	if (fx.motionblur and fx.motionblur > 0.01) then
		DrawMotionBlur(0.4, math.Clamp(fx.motionblur, 0, 1), 0.05)
	end

	if (fx.radialblur and fx.radialblur > 0.01 and render.DrawMercRadialBlur) then
		render.DrawMercRadialBlur(0.5, 0.5, math.Clamp(fx.radialblur, 0, 1) * 0.1)
	end

	if (fx.depthblur and fx.depthblur > 0.01 and render.DrawMercDepthBlur) then
		render.DrawMercDepthBlur(0.1, 0.9, math.Clamp(fx.depthblur, 0, 1) * 4)
	end

	if (fx.depthblur2 and fx.depthblur2 > 0.01 and render.DrawMercDepthBlur2) then
		render.DrawMercDepthBlur2(0.1, 0.9, math.Clamp(fx.depthblur2, 0, 1) * 4)
	end

	if (fx.fisheye and fx.fisheye > 0.01 and render.DrawMercFisheye) then
		render.DrawMercFisheye(math.Clamp(fx.fisheye, 0, 1) * 0.5)
	end

	local con, sat = fx.contrast or 1, fx.saturation or 1
	if (math.abs(con - 1) > 0.001 or math.abs(sat - 1) > 0.001) then
		DrawColorModify({
			["$pp_colour_addr"] = 0,
			["$pp_colour_addg"] = 0,
			["$pp_colour_addb"] = 0,
			["$pp_colour_brightness"] = 0,
			["$pp_colour_contrast"] = con,
			["$pp_colour_colour"] = sat,
			["$pp_colour_mulr"] = 0,
			["$pp_colour_mulg"] = 0,
			["$pp_colour_mulb"] = 0
		})
	end

	if (fx.grayscale and fx.grayscale > 0.5 and render.DrawMercGrayscale) then
		render.DrawMercGrayscale()
	end

	if (fx.chromatic and fx.chromatic > 0.01 and render.DrawMercChromaticAberration) then
		render.DrawMercChromaticAberration(math.Clamp(fx.chromatic, 0, 1) * 0.6, true)
	end

	if (fx.filmgrain and fx.filmgrain > 0.01 and render.DrawMercFilmGrain) then
		render.DrawMercFilmGrain(3, 4, math.Clamp(fx.filmgrain, 0, 1) * 0.2, 0.5, 0.65)
	end

	if (fx.vhs1 and fx.vhs1 > 0.01 and render.DrawMercVHS1) then
		render.UpdateScreenEffectTexture()
		render.DrawMercVHS1(math.Clamp(fx.vhs1, 0, 1) * 0.02, math.Clamp(fx.vhs1, 0, 1) * 0.02)
	end

	if (fx.videoglitch and fx.videoglitch > 0.01 and render.DrawMercVideoGlitch) then
		render.DrawMercVideoGlitch(math.Clamp(fx.videoglitch, 0, 1) * 0.5)
	end

	if (fx.vignette and fx.vignette > 0.01) then
		DrawVignette(fx.vignette)
	end
end)
