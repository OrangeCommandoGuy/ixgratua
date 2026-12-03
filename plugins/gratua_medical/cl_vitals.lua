local PLUGIN = PLUGIN

local GC = ix.gratua

local VIGNETTE_BANDS = 16
local MIN_BAND_ALPHA = 1

ix.medical.vitalsState = ix.medical.vitalsState or ix.medical.NewVitalsState()

local context = {}
local resolved = {}
local weights = {}
local lastFrame = -1
local lastDrawFrame = -1

local grade = {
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

local function GetScale()
	return math.Clamp((ix.option.Get("medFXScale", 100) or 100) / 100, 0, 1)
end

local function Sample(client)
	local character = client:GetCharacter()
	local maxHealth = math.max(client:GetMaxHealth(), 1)
	local maxStamina = 100

	if (character and character.GetMaxStamina) then
		maxStamina = math.max(character:GetMaxStamina() or 100, 1)
	end

	local bSuppressed = !client:Alive()

	if (character) then
		bSuppressed = bSuppressed or character:GetDowned() > ix.medical.DOWN_NONE
			or character:GetBleedout() > 0
	end

	context.dt = FrameTime()
	context.healthFraction = math.Clamp(math.max(client:Health(), 0) / maxHealth, 0, 1)
	context.staminaFraction = math.Clamp(client:GetLocalVar("stm", maxStamina) / maxStamina, 0, 1)
	context.bSuppressed = bSuppressed

	return context
end

local function GetVitalsFX()
	local client = LocalPlayer()
	if (!IsValid(client)) then
		return
	end

	local frame = FrameNumber()
	if (lastFrame == frame) then
		return resolved
	end

	lastFrame = frame

	ix.medical.AdvanceVitals(ix.medical.vitalsState, Sample(client))

	return ix.medical.ResolveVitalsFX(ix.medical.vitalsState, resolved, GetScale())
end

ix.medical.GetVitalsFX = GetVitalsFX

local function DrawEdge(edge, w, h, depth, r, g, b, alpha)
	if (alpha < MIN_BAND_ALPHA) then
		return
	end

	local bandW, bandH = w * depth / VIGNETTE_BANDS, h * depth / VIGNETTE_BANDS

	for i = 0, VIGNETTE_BANDS - 1 do
		local t = 1 - i / VIGNETTE_BANDS
		local bandAlpha = alpha * t * t

		if (bandAlpha < MIN_BAND_ALPHA) then
			break
		end

		surface.SetDrawColor(r, g, b, bandAlpha)
		if (edge == "top") then
			surface.DrawRect(0, i * bandH, w, bandH + 1)
		elseif (edge == "bottom") then
			surface.DrawRect(0, h - (i + 1) * bandH, w, bandH + 1)
		elseif (edge == "left") then
			surface.DrawRect(i * bandW, 0, bandW + 1, h)
		else
			surface.DrawRect(w - (i + 1) * bandW, 0, bandW + 1, h)
		end
	end
end

function ix.medical.DrawVitalsVignette(w, h, color, depth, alpha)
	local r, g, b = color.r, color.g, color.b

	DrawEdge("top", w, h, depth, r, g, b, alpha)
	DrawEdge("bottom", w, h, depth, r, g, b, alpha)
	DrawEdge("left", w, h, depth, r, g, b, alpha)
	DrawEdge("right", w, h, depth, r, g, b, alpha)
end

function PLUGIN:HUDPaintBackground()
	local fx = GetVitalsFX()
	if (!fx) then
		return
	end

	local w, h = ScrW(), ScrH()
	local vignette = fx.vignette
	local directional = fx.directional

	if (vignette > ix.medical.FX_EPSILON) then
		local alpha = vignette * ix.medical.VIGNETTE_ALPHA
		local depth = ix.medical.VIGNETTE_DEPTH * (0.75 + 0.25 * vignette)
		ix.medical.DrawVitalsVignette(w, h, color_black, depth, alpha)
		ix.medical.DrawVitalsVignette(w, h, GC.colors.redMid, depth * 0.6, alpha * 0.14)
	end

	if (directional > ix.medical.FX_EPSILON) then
		local hot = GC.colors.redHot
		local base = directional * ix.medical.DIRECTIONAL_ALPHA

		ix.medical.GetEdgeWeights(fx.dirX, fx.dirY, weights)

		DrawEdge("top", w, h, ix.medical.DIRECTIONAL_DEPTH, hot.r, hot.g, hot.b, base * weights.top)
		DrawEdge("bottom", w, h, ix.medical.DIRECTIONAL_DEPTH, hot.r, hot.g, hot.b, base * weights.bottom)
		DrawEdge("left", w, h, ix.medical.DIRECTIONAL_DEPTH, hot.r, hot.g, hot.b, base * weights.left)
		DrawEdge("right", w, h, ix.medical.DIRECTIONAL_DEPTH, hot.r, hot.g, hot.b, base * weights.right)
	end
end

function PLUGIN:RenderScreenspaceEffects()
	local fx = GetVitalsFX()
	if (!fx or ix.medical.IsVitalsFXIdle(fx)) then
		return
	end

	local frame = FrameNumber()
	if (lastDrawFrame == frame) then
		return
	end

	lastDrawFrame = frame

	local epsilon = ix.medical.FX_EPSILON

	if (fx.desaturation > epsilon or fx.darkness > epsilon or fx.warmth > epsilon) then
		grade["$pp_colour_colour"] = 1 - fx.desaturation
		grade["$pp_colour_brightness"] = -fx.darkness * 0.35
		grade["$pp_colour_contrast"] = 1 + fx.darkness * 0.5
		grade["$pp_colour_addr"] = fx.warmth * 0.4
		grade["$pp_colour_addg"] = -fx.warmth * 0.08
		grade["$pp_colour_addb"] = -fx.warmth * 0.12

		DrawColorModify(grade)
	end

	if (fx.aberration > epsilon and render.DrawMercChromaticAberration) then
		render.DrawMercChromaticAberration(fx.aberration * ix.medical.ABERRATION_GAIN, true)
	end

	if (fx.blur > epsilon and ix.option.Get("medFXBlur", true)) then
		DrawMotionBlur(ix.medical.BLUR_ADD * fx.blur, ix.medical.BLUR_DRAW * fx.blur, ix.medical.BLUR_DELAY)
	end
end

netstream.Hook("ixMedicalImpact", function(fraction, bCamera, dirX, dirY)
	local shock = ix.medical.AddVitalsShock(ix.medical.vitalsState, fraction, dirX, dirY)

	if (bCamera and shock > 0 and ix.camera and ix.camera.AddTrauma) then
		ix.camera.AddTrauma(shock * ix.medical.TRAUMA_GAIN * GetScale())
	end
end)
