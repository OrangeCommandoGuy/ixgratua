ix.actor = ix.actor or {}

local FILL_ALPHA = 20
local WIRE_ALPHA = 150
local CENTRE_SIZE = 10

local preview = nil

netstream.Hook("ixActorSelection", function(origin, radius, points)
	if (!isvector(origin)) then return end

	preview = {
		origin = origin,
		radius = math.max(0, tonumber(radius) or 0),
		points = istable(points) and points or {},
		expires = CurTime() + ix.actor.PREVIEW_TIME
	}
end)

local function Alpha(base, fade)
	return math.floor(base * fade)
end

local function Fade()
	if (!preview) then return nil end

	local left = preview.expires - CurTime()

	if (left <= 0) then
		preview = nil

		return nil
	end

	return math.min(1, left / ix.actor.PREVIEW_FADE)
end

hook.Add("PostDrawTranslucentRenderables", "ixActorSelection", function(bDepth, _, bSkybox3D)
	if (bDepth or bSkybox3D) then return end

	local fade = Fade()
	if (!fade) then return end

	local tone = ix.gratua.Accent(ix.actor.ACCENT)

	render.SetColorMaterial()

	if (preview.radius > 0) then
		local fill = ColorAlpha(tone.main, Alpha(FILL_ALPHA, fade))

		render.DrawSphere(preview.origin, preview.radius, 30, 30, fill)
		render.DrawSphere(preview.origin, -preview.radius, 30, 30, fill)
		render.DrawWireframeSphere(preview.origin, preview.radius, 20, 20,
			ColorAlpha(tone.main, Alpha(WIRE_ALPHA, fade)))
		render.DrawSphere(preview.origin, CENTRE_SIZE, 20, 20,
			ColorAlpha(ix.gratua.colors.tx, Alpha(200, fade)))
	end

	for _, point in ipairs(preview.points) do
		render.DrawWireframeBox(point, angle_zero, Vector(-16, -16, 0), Vector(16, 16, 72),
			ColorAlpha(tone.main, Alpha(230, fade)), true)
	end
end)

hook.Add("HUDPaint", "ixActorSelection", function()
	local fade = Fade()
	if (!fade) then return end

	local GC = ix.gratua
	local tone = GC.Accent(ix.actor.ACCENT)

	for _, point in ipairs(preview.points) do
		local screen = (point + Vector(0, 0, 78)):ToScreen()

		if (screen.visible) then
			GC.DrawText(L("actorSelected"):utf8upper(), GC.GetFont("sub", 11),
				screen.x, screen.y, GC.WithAlpha(tone.main, Alpha(235, fade)),
				TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
	end
end)
