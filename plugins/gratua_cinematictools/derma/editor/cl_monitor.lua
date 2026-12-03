ix.cinematic.monitor = ix.cinematic.monitor or {}

local function GC() return ix.gratua end

function ix.cinematic.monitor.Frame(ed)
	if (!IsValid(ed.viewport)) then return end

	local inset = GC().Scale(10)
	local pw, ph = ed.viewport:GetSize()
	pw, ph = pw - inset * 2, ph - inset * 2
	if (pw < 32 or ph < 32) then return end

	local aspect = ScrW() / ScrH()
	local w, h = pw, pw / aspect
	if (h > ph) then
		h = ph
		w = ph * aspect
	end

	local x, y = inset + (pw - w) * 0.5, inset + (ph - h) * 0.5
	local bar = h * 0.1
	return x, y, w, h, y + bar, h - bar * 2
end

function ix.cinematic.monitor.ActiveFocus(ed)
	local t = ed.play.playhead
	for _, track in ipairs((ed.timeline and ed.timeline.tracks) or {}) do
		if (track.kind == "focus" and !track.muted) then
			for _, clip in ipairs(track.clips or {}) do
				if (t >= (clip.t or 0) and t <= (clip.t or 0) + (clip.dur or 0)) then return clip end
			end
		end
	end
end

function ix.cinematic.monitor.AimSmooth()
	local cv = GetConVar("ix_cine_aimsmooth")
	return cv and cv:GetFloat() or 0
end

function ix.cinematic.monitor.Context(ed)
	return {
		aspect = ScrW() / ScrH(),
		mode = "engine",
		dt = (ed.play and ed.play.playing) and FrameTime() or 1,
		aimSmooth = ix.cinematic.monitor.AimSmooth(),
		ObjectTransform = function() return nil end,
		DrawnTransform = function(id)
			local model = ed.previewSet and ed.previewSet.models[id]
			if (!IsValid(model)) then return nil end
			return model:GetPos(), model:GetAngles()
		end,
		Resolve = function(clip, t)
			return ix.cinematic.vcam.ResolveClipTargets(clip, function(objectID, bone)
				local model = ed.previewSet and ed.previewSet.models[objectID]

				if (IsValid(model)) then
					local point = ix.cinematic.util.ResolveAimBase(model, bone, model:GetPos())
					local radius = model.BoundingRadius and model:BoundingRadius() or 0
					return point, model:GetPos(), model:GetAngles(), radius
				end

				local states = ix.cinematic.runtime.EvalAllActors(ed.timeline, t, nil)
				local data = states and states[objectID]
				local pos = data and data.pos

				if (!pos) then
					local obj = ix.cinematic.timeline.GetObject(ed.timeline, objectID)
					pos = obj and obj.pos and ix.cinematic.util.ToVector(obj.pos)
				end
				if (!pos) then return nil end

				return pos, pos, (data and data.ang) or Angle(), 0
			end)
		end
	}
end

local function TargetPx(x, w, fy, fh, sx, sy)
	return x + w * (0.5 + (sx or 0) * 0.5), fy + fh * (0.5 - (sy or 0) * 0.5)
end

ix.cinematic.monitor.TargetPx = TargetPx

function ix.cinematic.monitor.Press(ed)
	if (!ed.showMonitor) then return end

	local clip = ix.cinematic.monitor.ActiveFocus(ed)
	if (!clip) then return end

	local x, _, w, _, fy, fh = ix.cinematic.monitor.Frame(ed)
	if (!x) then return end

	local mx, my = ed.viewport:CursorPos()
	local cx, cy = TargetPx(x, w, fy, fh, clip.screenX, clip.screenY)
	local tol = GC().Scale(10)

	local softW = math.max(clip.softZoneW or 0, clip.deadZoneW or 0)
	local softH = math.max(clip.softZoneH or 0, clip.deadZoneH or 0)

	local function Grip(zw, zh)
		return cx + zw * w * 0.5, cy - zh * fh * 0.5
	end

	if (softW > 0.02 or softH > 0.02) then
		local hx, hy = Grip(softW, softH)
		if (math.abs(mx - hx) < tol and math.abs(my - hy) < tol) then
			ed.monitorDrag = {kind = "soft", clip = clip}

			return true
		end
	end

	if ((clip.deadZoneW or 0) > 0.02 or (clip.deadZoneH or 0) > 0.02) then
		local hx, hy = Grip(clip.deadZoneW or 0, clip.deadZoneH or 0)
		if (math.abs(mx - hx) < tol and math.abs(my - hy) < tol) then
			ed.monitorDrag = {kind = "dead", clip = clip}

			return true
		end
	end

	if (math.abs(mx - cx) < GC().Scale(14) and math.abs(my - cy) < GC().Scale(14)) then
		ed.monitorDrag = {kind = "screen", clip = clip}
		return true
	end
end

function ix.cinematic.monitor.Think(ed)
	local drag = ed.monitorDrag
	if (!drag) then return end

	if (!input.IsMouseDown(MOUSE_LEFT)) then
		ed.monitorDrag = nil
		if (drag.moved) then
			ed:Refresh()
		end

		return
	end

	local x, _, w, _, fy, fh = ix.cinematic.monitor.Frame(ed)
	if (!x) then return end

	local mx, my = ed.viewport:CursorPos()
	local clip = drag.clip
	drag.moved = true

	if (drag.kind == "screen") then
		clip.screenX = math.Clamp(((mx - x) / w - 0.5) * 2, -1, 1)
		clip.screenY = math.Clamp((0.5 - (my - fy) / fh) * 2, -1, 1)
		ed:SetStatus(string.format("screen target  %.2f  %.2f", clip.screenX, clip.screenY))
		return
	end

	local cx, cy = TargetPx(x, w, fy, fh, clip.screenX, clip.screenY)
	local zw = math.Clamp(math.abs(mx - cx) / (w * 0.5), 0, 0.98)
	local zh = math.Clamp((cy - my) / (fh * 0.5), 0, 0.98)

	if (drag.kind == "dead") then
		clip.deadZoneW, clip.deadZoneH = zw, zh
		ed:SetStatus(string.format("dead zone  %.0f%%  %.0f%%", zw * 100, zh * 100))
	else
		clip.softZoneW = math.max(zw, clip.deadZoneW or 0)
		clip.softZoneH = math.max(zh, clip.deadZoneH or 0)
		ed:SetStatus(string.format("soft zone  %.0f%%  %.0f%%", clip.softZoneW * 100, clip.softZoneH * 100))
	end
end

function ix.cinematic.monitor.Paint(ed, w, h)
	local gc, c = GC(), GC().colors

	if (!ed.showMonitor or !ed.timeline) then
		gc.DrawText(ed.showMonitor and "NO TIMELINE" or "CAM OFF", gc.GetFont("cond", 14),
			w * 0.5, h - gc.Scale(26), c.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		return
	end

	local x, y, vw, vh, fy, fh = ix.cinematic.monitor.Frame(ed)
	if (!x) then return end

	ed._monState = ed._monState or {}
	local pos, ang, fov = ix.cinematic.runtime.EvalView(ed.timeline, ed.play.playhead,
		ix.cinematic.monitor.Context(ed), ed._monState)

	if (!pos) then
		gc.DrawText("NO CAMERA KEYS \xE2\x80\x94 KEY ONE TO SEE THE SHOT", gc.GetFont("cond", 14),
			w * 0.5, h * 0.5, c.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		return
	end

	local aspect = ScrW() / ScrH()
	local sx, sy = ed.viewport:LocalToScreen(x, y)

	DisableClipping(true)
	pcall(render.RenderView, {
		origin = pos,
		angles = ang or Angle(),
		fov = ix.cinematic.vcam.EngineRenderFov(fov or 60, aspect),
		x = math.floor(sx),
		y = math.floor(sy),
		w = math.floor(vw),
		h = math.floor(vh),
		aspect = aspect,
		drawviewer = true,
		dopostprocess = true,
		drawhud = false
	})
	DisableClipping(false)

	surface.SetDrawColor(0, 0, 0, 235)
	surface.DrawRect(x, y, vw, fy - y)
	surface.DrawRect(x, fy + fh, vw, (y + vh) - (fy + fh))

	surface.SetDrawColor(255, 255, 255, 45)
	for i = 1, 2 do
		surface.DrawRect(math.Round(x + vw * (i / 3)), fy, 1, fh)
		surface.DrawRect(x, math.Round(fy + fh * (i / 3)), vw, 1)
	end

	local clip = ix.cinematic.monitor.ActiveFocus(ed)
	if (clip) then
		local cx, cy = TargetPx(x, vw, fy, fh, clip.screenX, clip.screenY)
		local dragKind = ed.monitorDrag and ed.monitorDrag.clip == clip and ed.monitorDrag.kind

		local function Zone(zw, zh, col, alpha, hot)
			if (zw < 0.005 and zh < 0.005) then return end
			local hw, hh = zw * vw * 0.5, zh * fh * 0.5
			surface.SetDrawColor(col.r, col.g, col.b, alpha)
			surface.DrawOutlinedRect(math.Round(cx - hw), math.Round(cy - hh),
				math.Round(hw * 2), math.Round(hh * 2), 1)

			local g = gc.Scale(hot and 4 or 3)
			surface.SetDrawColor(hot and c.tx or col)
			surface.DrawRect(cx + hw - g, cy - hh - g, g * 2, g * 2)
		end

		Zone(math.max(clip.softZoneW or 0, clip.deadZoneW or 0),
			math.max(clip.softZoneH or 0, clip.deadZoneH or 0), c.tx, 120, dragKind == "soft")
		Zone(clip.deadZoneW or 0, clip.deadZoneH or 0, c.redHot, 235, dragKind == "dead")

		surface.SetDrawColor((dragKind == "screen") and c.redHot or c.tx)
		surface.DrawRect(cx - gc.Scale(1), cy - gc.Scale(7), gc.Scale(2), gc.Scale(14))
		surface.DrawRect(cx - gc.Scale(7), cy - gc.Scale(1), gc.Scale(14), gc.Scale(2))
	end

	local OD = ix.cinematic.overlaydraw
	if (OD) then
		OD.Fade(ed.timeline, ed.play.playhead, x, fy, vw, fh)
		OD.Subtitles(ed.timeline, ed.play.playhead, x, fy, vw, fh)
	end

	gc.DrawText("\xE2\x97\x8F SHOT", gc.GetFont("label", 13), x + gc.Scale(12), fy + gc.Scale(8),
		c.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	gc.DrawText(string.format("%.2fs  \xC2\xB7  FOV %d", ed.play.playhead, math.Round(fov or 0)),
		gc.GetFont("cond", 12), x + vw - gc.Scale(12), fy + gc.Scale(8), c.redHot,
		TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
end
