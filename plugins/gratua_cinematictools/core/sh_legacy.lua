ix.cinematic = ix.cinematic or {}

ix.cinematic.legacy = ix.cinematic.legacy or {}

ix.cinematic.legacy.EASE_TO_TANGENT = {
	InOutSine = "ease",
	InSine = "ease",
	OutSine = "ease",
	InOutQuad = "ease",
	linear = "linear",
	Linear = "linear"
}

ix.cinematic.legacy.KNOWN_KEYS = {
	startPos = true,
	startAng = true,
	startFOV = true,
	endPos = true,
	endAng = true,
	endFOV = true,
	duration = true,
	hold = true,
	camEaseFunc = true,
	bFade = true,
	fadeType = true,
	fadeColor = true,
	fadeTime = true,
	fadeHoldTime = true,
	soundstreamSwitch = true,
	bSoundstreamFade = true,
	soundstreamFadeTime = true,
	subtitles = true,
	bFocusBased = true,
	focusBone = true,
	seamlessGroupID = true
}

ix.cinematic.legacy.UNCONVERTIBLE = {
	startFunc = "runs Lua at the shot start",
	endFunc = "runs Lua at the shot end",
	bBezier = "bezier control point (v2 uses hermite tangents)",
	bezierZeroPoint = "bezier control point (v2 uses hermite tangents)",
	bCameraShake = "camera shake has no track kind yet",
	cameraShakeMultiplier = "camera shake has no track kind yet"
}

local function Vec(v)
	if (v == nil) then return nil end

	local x, y, z = tonumber(v.x), tonumber(v.y), tonumber(v.z)
	if (!x and !y and !z) then return nil end
	return {x = x or 0, y = y or 0, z = z or 0}
end

local function Ang(a)
	if (a == nil) then return nil end
	if (a.p != nil or a.r != nil) then
		return {p = tonumber(a.p) or 0, y = tonumber(a.y) or 0, r = tonumber(a.r) or 0}
	end
	if (a.x != nil or a.z != nil) then
		return {p = tonumber(a.x) or 0, y = tonumber(a.y) or 0, r = tonumber(a.z) or 0}
	end
	return {p = 0, y = tonumber(a.y) or 0, r = 0}
end

function ix.cinematic.legacy.ShotLength(shot)
	return math.max(0, tonumber(shot.duration) or 0) + math.max(0, tonumber(shot.hold) or 0)
end

function ix.cinematic.legacy.ConvertShot(tl, shot, t, index)
	local TL = ix.cinematic.timeline
	local notes = {}

	local function Note(what)
		notes[#notes + 1] = "shot "..index..": "..what
	end

	for key, why in pairs(ix.cinematic.legacy.UNCONVERTIBLE) do
		if (shot[key] != nil and shot[key] != false) then
			Note(why)
		end
	end

	for key in pairs(shot) do
		if (!ix.cinematic.legacy.KNOWN_KEYS[key] and !ix.cinematic.legacy.UNCONVERTIBLE[key]) then
			Note("unrecognised key '"..tostring(key).."'")
		end
	end

	local length = ix.cinematic.legacy.ShotLength(shot)
	local camXform = TL.ObjectXform(tl, "cam1")
	local tangent = ix.cinematic.legacy.EASE_TO_TANGENT[shot.camEaseFunc] or "auto"

	local sp, sa = Vec(shot.startPos), Ang(shot.startAng)

	if (sp) then
		local k = TL.SetKeyAt(tl, camXform, t, sp, "pos")

		if (k) then
			k.tm = tangent

			if (shot.startFOV) then
				k.fov = tonumber(shot.startFOV)
			end
		end
	end

	if (sa) then
		TL.SetKeyAt(tl, camXform, t, sa, "ang")
	end

	local ep, ea = Vec(shot.endPos), Ang(shot.endAng)

	if (ep) then
		local k = TL.SetKeyAt(tl, camXform, t + length, ep, "pos")

		if (k) then
			k.tm = tangent

			if (shot.endFOV) then
				k.fov = tonumber(shot.endFOV)
			end
		end
	end

	if (ea) then
		TL.SetKeyAt(tl, camXform, t + length, ea, "ang")
	end

	local clip = TL.AddClip(TL.ShotsTrack(tl), t, length, {camera = "cam1", blendIn = 0})

	if (shot.seamlessGroupID) then
		clip.blendIn = 0
	end

	if (shot.bFade and (shot.bFade.start or shot.bFade.finish)) then
		local col = shot.fadeColor or {r = 0, g = 0, b = 0}
		local ft = tonumber(shot.fadeTime) or 0.5
		local hold = tonumber(shot.fadeHoldTime) or 0

		if (shot.bFade.start) then
			TL.AddClip(TL.EnsureGlobalTrack(tl, "fade"), t, ft + hold, {
				colour = {r = col.r or 0, g = col.g or 0, b = col.b or 0},
				fadeIn = 0,
				fadeOut = ft,
				opacity = 1
			})
		end

		if (shot.bFade.finish) then
			TL.AddClip(TL.EnsureGlobalTrack(tl, "fade"), t + length - ft, ft, {
				colour = {r = col.r or 0, g = col.g or 0, b = col.b or 0},
				fadeIn = ft,
				fadeOut = 0,
				opacity = 1
			})
		end
	end

	if (isstring(shot.soundstreamSwitch) and shot.soundstreamSwitch != "") then
		TL.AddClip(TL.EnsureGlobalTrack(tl, "audio"), t, length,
			{sound = shot.soundstreamSwitch, volume = 1})
	end

	if (istable(shot.subtitles)) then
		for _, line in ipairs(shot.subtitles) do
			local text = line.text
			if (isstring(text) and text != "") then
				TL.AddClip(TL.EnsureGlobalTrack(tl, "subtitle"),
					t + (tonumber(line.at) or 0), tonumber(line.dur) or 3,
					{
						text = text,
						speaker = line.speaker,
						fadeIn = 0.2,
						fadeOut = 0.2
					}
				)
			end
		end
	end

	if (shot.bFocusBased) then
		Note("focus-based aiming needs a look-at target picking after import")
	end

	return t + length, notes
end

function ix.cinematic.legacy.Convert(shots, uniqueID, map)
	local TL = ix.cinematic.timeline
	local tl = TL.NewEmpty(uniqueID or "converted", map)

	local t, notes = 0, {}
	for i, shot in ipairs(shots or {}) do
		local nextT, shotNotes = ix.cinematic.legacy.ConvertShot(tl, shot, t, i)

		t = nextT

		for _, n in ipairs(shotNotes) do
			notes[#notes + 1] = n
		end
	end

	tl.duration = t
	return tl, notes
end
