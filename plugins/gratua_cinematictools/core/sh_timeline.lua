ix.cinematic = ix.cinematic or {}

ix.cinematic.timeline = ix.cinematic.timeline or {}

ix.cinematic.timeline.VERSION = 2

ix.cinematic.timeline.TANGENT_MODES = {
	"auto",
	"flat",
	"linear",
	"hold",
	"broken",
	"ease"
}

ix.cinematic.timeline.TRACK_KINDS = {
	shots = "clips",
	xform = "keys",
	scalar = "keys",
	audio = "clips",
	focus = "clips",
	event = "clips",
	subtitle = "clips",
	fade = "clips",
	particle = "clips",
	marker = "clips",
	subscene = "clips",
	light = "clips"
}

ix.cinematic.timeline.PLAYED_KINDS = {
	shots = true,
	focus = true,
	audio = true,
	particle = true,
	subtitle = true,
	fade = true,
	event = true,
	subscene = true,
	light = true
}

ix.cinematic.timeline.EDITOR_ONLY_KINDS = {marker = true}

function ix.cinematic.timeline.IsPlayed(kind) return ix.cinematic.timeline.PLAYED_KINDS[kind] == true end

function ix.cinematic.timeline.IsAuthorable(kind)
	return ix.cinematic.timeline.IsPlayed(kind) or ix.cinematic.timeline.EDITOR_ONLY_KINDS[kind] == true
end

function ix.cinematic.timeline.UnimplementedKinds()
	local out = {}
	for kind, shape in pairs(ix.cinematic.timeline.TRACK_KINDS) do
		if (shape == "clips" and !ix.cinematic.timeline.IsAuthorable(kind)) then
			out[#out + 1] = kind
		end
	end

	table.sort(out)
	return out
end

local function Clamp01(n)
	return (n < 0) and 0 or ((n > 1) and 1 or n)
end

function ix.cinematic.timeline.IsClipKind(kind) return ix.cinematic.timeline.TRACK_KINDS[kind] == "clips" end
function ix.cinematic.timeline.IsKeyKind(kind) return ix.cinematic.timeline.TRACK_KINDS[kind] == "keys" end

function ix.cinematic.timeline.FindSegment(keys, t)
	local n = keys and #keys or 0
	if (n == 0) then return nil end
	if (n == 1 or t <= keys[1].t) then return 1, 1, 0 end
	if (t >= keys[n].t) then return n, n, 0 end

	for i = 1, n - 1 do
		local a, b = keys[i], keys[i + 1]

		if (t >= a.t and t <= b.t) then
			local span = b.t - a.t

			return i, i + 1, (span > 0) and ((t - a.t) / span) or 0
		end
	end

	return n, n, 0
end

function ix.cinematic.timeline.AutoTangent(keys, i, get)
	local key = keys[i]
	local prev, nxt = keys[i - 1], keys[i + 1]
	if (!prev and !nxt) then return 0 end
	if (!prev) then
		local span = nxt.t - key.t
		return (span > 0) and ((get(nxt) - get(key)) / span) or 0
	end
	if (!nxt) then
		local span = key.t - prev.t
		return (span > 0) and ((get(key) - get(prev)) / span) or 0
	end

	local span = nxt.t - prev.t

	return (span > 0) and ((get(nxt) - get(prev)) / span) or 0
end

local function HandTangent(keys, i, comp, dt)
	local key = keys[i]
	if (!comp or !key.tan or dt == nil or dt <= 1e-6) then return nil end

	local v = tonumber(key.tan[comp])
	if (!v) then return nil end
	return v / dt
end

function ix.cinematic.timeline.TangentOut(keys, i, get, comp)
	local key = keys[i]
	local mode = key.tm or "auto"

	if (mode == "flat") then return 0 end
	if (mode == "broken") then return tonumber(key.to) or 0 end

	local nxt = keys[i + 1]
	local hand = nxt and HandTangent(keys, i, comp, (nxt.t or 0) - (key.t or 0))
	if (hand) then return hand end

	return ix.cinematic.timeline.AutoTangent(keys, i, get)
end

function ix.cinematic.timeline.TangentIn(keys, i, get, comp)
	local key = keys[i]
	local mode = key.tm or "auto"

	if (mode == "flat") then return 0 end
	if (mode == "broken") then return tonumber(key.ti) or 0 end

	local prev = keys[i - 1]
	local hand = prev and HandTangent(keys, i, comp, (key.t or 0) - (prev.t or 0))
	if (hand) then return hand end

	return ix.cinematic.timeline.AutoTangent(keys, i, get)
end

function ix.cinematic.timeline.Hermite(p0, m0, p1, m1, s, dt)
	local s2 = s * s
	local s3 = s2 * s
	return (2 * s3 - 3 * s2 + 1) * p0
		+ (s3 - 2 * s2 + s) * dt * m0
		+ (-2 * s3 + 3 * s2) * p1
		+ (s3 - s2) * dt * m1
end

function ix.cinematic.timeline.SegmentMode(a, b)
	local ma = a.tm or "auto"
	if (ma == "hold") then return "hold" end
	if (ma == "ease" or (b.tm or "auto") == "ease") then return "ease" end
	if (ma == "linear" or (b.tm or "auto") == "linear") then return "linear" end
	return "cubic"
end

local CURVE_MODES = {linear = true, hold = true, smooth = true, easeIn = true, easeOut = true, bezier = true}
local BEZIER_ITERATIONS = 24
local HANDLE_STEP = 1 / 3
local SLOPE_SAMPLE = 0.0001

ix.cinematic.timeline.CURVE_OFFSET_LIMIT = 1000000

local function ValidNumber(value, low, high)
	return type(value) == "number" and value >= low and value <= high
end

local function ValidCurve(curve)
	if (type(curve) != "table" or !CURVE_MODES[curve.mode]) then return false end
	if (curve.mode != "bezier") then return true end

	local limit = ix.cinematic.timeline.CURVE_OFFSET_LIMIT
	return ValidNumber(curve.x1, 0, 1) and ValidNumber(curve.x2, curve.x1, 1)
		and ValidNumber(curve.y1, -limit, limit) and ValidNumber(curve.y2, -limit, limit)
end

function ix.cinematic.timeline.GetCurve(key, channel)
	local curves = key.curves
	local curve = type(curves) == "table" and curves[channel]
	if (ValidCurve(curve)) then return curve end
end

local function BezierAxis(a, b, c, d, t)
	local remaining = 1 - t
	return remaining ^ 3 * a + 3 * remaining ^ 2 * t * b + 3 * remaining * t ^ 2 * c + t ^ 3 * d
end

local TIMING_PRESETS = {
	linear = {HANDLE_STEP, 2 * HANDLE_STEP},
	smooth = {0, 1},
	easeIn = {0, HANDLE_STEP},
	easeOut = {2 * HANDLE_STEP, 1}
}
local TIMING_ITERATIONS = 32

local function TimingMode(curve)
	if (type(curve) != "table") then return end
	local mode = curve.mode
	if (TIMING_PRESETS[mode]) then return mode end
	if (mode != "bezier") then return end

	if (ValidNumber(curve.x1, 0, 1) and ValidNumber(curve.y1, 0, 1)
		and ValidNumber(curve.x2, 0, 1) and ValidNumber(curve.y2, 0, 1)) then
		return mode
	end
end

function ix.cinematic.timeline.NormalizeCurve(curve)
	local mode = TimingMode(curve)
	if (!mode) then return end
	if (mode != "bezier") then return {mode = mode} end

	return {mode = mode, x1 = curve.x1, y1 = curve.y1, x2 = curve.x2, y2 = curve.y2}
end

function ix.cinematic.timeline.CurveControlPoints(curve)
	local mode = TimingMode(curve)
	if (mode == "bezier") then return curve.x1, curve.y1, curve.x2, curve.y2 end

	local points = TIMING_PRESETS[mode] or TIMING_PRESETS.linear
	return HANDLE_STEP, points[1], 2 * HANDLE_STEP, points[2]
end

function ix.cinematic.timeline.CurveWeight(curve, fraction)
	if (type(fraction) != "number" or fraction != fraction) then return 0 end
	if (fraction <= 0) then return 0 end
	if (fraction >= 1) then return 1 end

	local mode = TimingMode(curve)
	if (!mode or mode == "linear") then return fraction end
	if (mode == "smooth") then return fraction * fraction * (3 - 2 * fraction) end
	if (mode == "easeIn") then return fraction * fraction end
	if (mode == "easeOut") then return 1 - (1 - fraction) ^ 2 end

	local low, high = 0, 1
	for _ = 1, TIMING_ITERATIONS do
		local at = (low + high) * 0.5
		local time = BezierAxis(0, curve.x1, curve.x2, 1, at)
		if (time == fraction) then
			return Clamp01(BezierAxis(0, curve.y1, curve.y2, 1, at))
		elseif (time < fraction) then
			low = at
		else
			high = at
		end
	end

	return Clamp01(BezierAxis(0, curve.y1, curve.y2, 1, (low + high) * 0.5))
end

local DEFAULT_BLEND_CURVE = {mode = "smooth"}

function ix.cinematic.timeline.BlendWeight(curve, fraction)
	return ix.cinematic.timeline.CurveWeight(TimingMode(curve) and curve or DEFAULT_BLEND_CURVE, fraction)
end

function ix.cinematic.timeline.EaseSegment(keys, index)
	local key = keys[index]
	if (!key) then return end

	local finish = index + 1
	while (keys[finish] and keys[finish].t == key.t) do
		finish = finish + 1
	end
	if (!keys[finish] or keys[finish].t <= key.t) then return end

	for start = finish - 1, 1, -1 do
		if (keys[start].t != key.t) then break end
		if (keys[start].segmentEase != nil) then return start, finish end
	end

	return finish - 1, finish
end

local function BezierValue(from, to, curve, frac)
	local low, high = 0, 1
	for _ = 1, BEZIER_ITERATIONS do
		local at = (low + high) * 0.5
		if (BezierAxis(0, curve.x1, curve.x2, 1, at) < frac) then
			low = at
		else
			high = at
		end
	end

	return BezierAxis(from, from + curve.y1, to + curve.y2, to, (low + high) * 0.5)
end

function ix.cinematic.timeline.EvalScalarSegment(keys, index, frac, get, comp, channel)
	local a, b = keys[index], keys[index + 1]
	local from, to = get(a), get(b)
	if (frac <= 0) then return from end
	if (frac >= 1) then return to end

	local curve = channel and ix.cinematic.timeline.GetCurve(a, channel)
	if (curve) then
		local mode = curve.mode
		if (mode == "bezier") then return BezierValue(from, to, curve, frac) end
		if (mode == "hold") then return from end
		if (mode == "linear") then return from + (to - from) * frac end
		if (mode == "smooth") then frac = frac * frac * (3 - 2 * frac) end
		if (mode == "easeIn") then frac = frac * frac end
		if (mode == "easeOut") then frac = 1 - (1 - frac) ^ 2 end

		return from + (to - from) * frac
	end

	local mode = ix.cinematic.timeline.SegmentMode(a, b)
	if (mode == "hold") then return from end
	if (mode == "linear") then return from + (to - from) * frac end
	if (mode == "ease") then
		local ease = b.ease or a.ease
		local fn = ease and math.ease and math.ease[ease]
		local eased = fn and fn(frac) or frac
		return from + (to - from) * eased
	end

	return ix.cinematic.timeline.Hermite(
		from,
		ix.cinematic.timeline.TangentOut(keys, index, get, comp),
		to,
		ix.cinematic.timeline.TangentIn(keys, index + 1, get, comp),
		frac,
		b.t - a.t
	)
end

function ix.cinematic.timeline.EvalScalarKeys(keys, t, get, comp, channel)
	local iA, iB, frac = ix.cinematic.timeline.FindSegment(keys, t)
	if (!iA) then return nil end

	if (iA == iB) then return get(keys[iA]) end

	return ix.cinematic.timeline.EvalScalarSegment(keys, iA, frac, get, comp, channel)
end

function ix.cinematic.timeline.CurveHandles(keys, index, get, comp, channel)
	local a, b = keys[index], keys[index + 1]
	local curve = ix.cinematic.timeline.GetCurve(a, channel)
	local mode = curve and curve.mode or ix.cinematic.timeline.SegmentMode(a, b)
	if (mode == "bezier") then return curve.x1, curve.y1, curve.x2, curve.y2 end

	local from, to = get(a), get(b)
	local rise = to - from
	local outgoing, incoming = rise, -rise
	if (mode == "cubic") then
		local span = b.t - a.t
		outgoing = ix.cinematic.timeline.TangentOut(keys, index, get, comp) * span
		incoming = -ix.cinematic.timeline.TangentIn(keys, index + 1, get, comp) * span
	elseif (mode == "smooth") then
		outgoing, incoming = 0, 0
	elseif (mode == "easeIn") then
		outgoing, incoming = 0, -2 * rise
	elseif (mode == "easeOut") then
		outgoing, incoming = 2 * rise, 0
	elseif (mode == "ease") then
		local left = ix.cinematic.timeline.EvalScalarSegment(keys, index, SLOPE_SAMPLE, get, comp, channel)
		local right = ix.cinematic.timeline.EvalScalarSegment(keys, index, 1 - SLOPE_SAMPLE, get, comp, channel)
		outgoing, incoming = (left - from) / SLOPE_SAMPLE, (right - to) / SLOPE_SAMPLE
	end

	local limit = ix.cinematic.timeline.CURVE_OFFSET_LIMIT
	return HANDLE_STEP, math.Clamp(outgoing * HANDLE_STEP, -limit, limit),
		1 - HANDLE_STEP, math.Clamp(incoming * HANDLE_STEP, -limit, limit)
end

local function ScalarGet(key)
	return tonumber(key.v) or 0
end

function ix.cinematic.timeline.EvalScalar(track, t)
	if (!track or !track.keys or #track.keys == 0) then return nil end

	return ix.cinematic.timeline.EvalScalarKeys(track.keys, t, ScalarGet, nil, "v")
end

function ix.cinematic.timeline.EvalEffect(track, t)
	local keys = track and track.keys
	if (!keys or #keys == 0) then return nil end
	if (t < keys[1].t) then return nil end

	return math.max(0, ix.cinematic.timeline.EvalScalar(track, t) or 0)
end

local COMPS = {"x", "y", "z"}
local ACOMPS = {"p", "y", "r"}

ix.cinematic.timeline.XFORM_FIELDS = {
	{key = "pos", label = "position"},
	{key = "ang", label = "rotation"},
	{key = "fov", label = "fov", cameraOnly = true}
}

function ix.cinematic.timeline.KeysWith(keys, field)
	local out = {}

	for _, key in ipairs(keys or {}) do
		if (key[field] != nil) then
			out[#out + 1] = key
		end
	end

	return out
end

local function PathOffset(value)
	local limit = ix.cinematic.timeline.CURVE_OFFSET_LIMIT
	if (type(value) != "table" or !ValidNumber(value.x, -limit, limit)
		or !ValidNumber(value.y, -limit, limit) or !ValidNumber(value.z, -limit, limit)) then return end

	return Vector(value.x, value.y, value.z)
end

local function Position(key, axis)
	return tonumber(key.pos[axis]) or 0
end

local function PathControl(keys, index, field, scale, tangent, other)
	local key = keys[index]
	local offset = PathOffset(key[field])
	local point = {}
	for _, axis in ipairs(COMPS) do
		local origin = Position(key, axis)
		local shift = offset and offset[axis] or (Position(other, axis) - origin) * HANDLE_STEP
		if (!offset and tangent) then
			shift = tangent(keys, index, function(sample) return Position(sample, axis) end, axis) * scale
		end
		point[axis] = origin + shift
	end

	return Vector(point.x, point.y, point.z), offset != nil
end

function ix.cinematic.timeline.PathHandles(keys, index)
	local from, to = keys[index], keys[index + 1]
	if (!from or !to or !from.pos or !to.pos) then return end

	local scale = (to.t - from.t) * HANDLE_STEP
	local cubic = scale > 0 and ix.cinematic.timeline.SegmentMode(from, to) == "cubic"
	local outwards = cubic and ix.cinematic.timeline.TangentOut
	local inwards = cubic and ix.cinematic.timeline.TangentIn
	local outgoing, hasOut = PathControl(keys, index, "pathOut", scale, outwards, to)
	local incoming, hasIn = PathControl(keys, index + 1, "pathIn", -scale, inwards, from)

	return outgoing, incoming, hasOut or hasIn
end

function ix.cinematic.timeline.PositionSegmentSteps(keys, index)
	local from, to = keys[index], keys[index + 1]
	if (!from or !to or PathOffset(from.pathOut) or PathOffset(to.pathIn)) then return false end

	local hold = ix.cinematic.timeline.SegmentMode(from, to) == "hold"
	for _, axis in ipairs(COMPS) do
		local curve = ix.cinematic.timeline.GetCurve(from, "pos."..axis)
		if ((curve and curve.mode == "hold") or (!curve and hold)) then return true end
	end

	return false
end

local function EvalSpatialPath(keys, time)
	local first, last, fraction = ix.cinematic.timeline.FindSegment(keys, time)
	if (first == last or fraction <= 0 or fraction >= 1) then return end

	local from, to = keys[first], keys[last]
	if (!from.pathOut and !to.pathIn) then return end

	local outgoing, incoming, authored = ix.cinematic.timeline.PathHandles(keys, first)
	if (!authored) then return end

	return Vector(
		BezierAxis(Position(from, "x"), outgoing.x, incoming.x, Position(to, "x"), fraction),
		BezierAxis(Position(from, "y"), outgoing.y, incoming.y, Position(to, "y"), fraction),
		BezierAxis(Position(from, "z"), outgoing.z, incoming.z, Position(to, "z"), fraction)
	)
end

function ix.cinematic.timeline.EvalVectorField(keys, t, field)
	keys = ix.cinematic.timeline.KeysWith(keys, field)
	if (#keys == 0) then return nil end
	if (field == "pos") then
		local path = EvalSpatialPath(keys, t)
		if (path) then return path end
	end

	local out = {}

	for _, c in ipairs(COMPS) do
		out[c] = ix.cinematic.timeline.EvalScalarKeys(keys, t, function(key)
			local v = key[field]
			return (v and tonumber(v[c])) or 0
		end, (field == "pos") and c or nil, field.."."..c) or 0
	end

	return Vector(out.x, out.y, out.z)
end

function ix.cinematic.timeline.Unwrap(keys, field, comp)
	local out, prev = {}, nil
	for i, key in ipairs(keys) do
		local raw = ((key[field] or {})[comp]) or 0
		local value = prev and (prev + math.AngleDifference(raw, prev)) or raw
		out[i] = {
			t = key.t,
			v = value,
			tm = key.tm,
			ti = key.ti,
			to = key.to,
			ease = key.ease,
			curves = key.curves
		}
		prev = value
	end

	return out
end

function ix.cinematic.timeline.EvalAngleField(keys, t, field)
	keys = ix.cinematic.timeline.KeysWith(keys, field)
	if (#keys == 0) then return nil end
	local out = {}
	for _, c in ipairs(ACOMPS) do
		local series = ix.cinematic.timeline.Unwrap(keys, field, c)
		local value = ix.cinematic.timeline.EvalScalarKeys(series, t, ScalarGet, nil, field.."."..c) or 0
		out[c] = math.NormalizeAngle(value)
	end

	return Angle(out.p, out.y, out.r)
end

local function EasedXformTime(keys, t)
	local start, finish, fraction = ix.cinematic.timeline.FindSegment(keys, t)
	if (start == finish or fraction <= 0 or fraction >= 1) then return t end

	local owner = ix.cinematic.timeline.EaseSegment(keys, start)
	local curve = owner and keys[owner].segmentEase
	if (!curve) then return t end

	local weight = ix.cinematic.timeline.CurveWeight(curve, fraction)
	if (weight == fraction) then return t end

	local from, to = keys[start].t, keys[finish].t
	return from + (to - from) * weight
end

function ix.cinematic.timeline.EvalXform(track, t)
	if (!track or !track.keys or #track.keys == 0) then return nil end
	local keys = track.keys
	t = EasedXformTime(keys, t)
	local pos = ix.cinematic.timeline.EvalVectorField(keys, t, "pos")
	local ang = ix.cinematic.timeline.EvalAngleField(keys, t, "ang")

	local lens = ix.cinematic.timeline.KeysWith(keys, "fov")
	local fov = (#lens > 0)
		and ix.cinematic.timeline.EvalScalarKeys(lens, t, function(key) return tonumber(key.fov) or 75 end, nil, "fov")
		or 75

	return pos, ang, fov
end

function ix.cinematic.timeline.GetTrack(tl, id)
	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.id == id) then return track end
	end
end

function ix.cinematic.timeline.GetTracks(tl, kind)
	local out = {}
	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.kind == kind) then
			out[#out + 1] = track
		end
	end

	return out
end

function ix.cinematic.timeline.RidingCameras(tl)
	local out = {}

	for _, obj in ipairs((tl and tl.objects) or {}) do
		if (obj.kind == "camera" and obj.parent and ix.cinematic.timeline.TrackTravel(tl, obj.parent) > 1) then
			out[#out + 1] = obj.id
		end
	end

	return out
end

function ix.cinematic.timeline.AuthoredAt(tl, objectID)
	local track = ix.cinematic.timeline.ObjectXform(tl, objectID)
	local keys = track and ix.cinematic.timeline.KeysWith(track.keys, "pos")
	if (keys and keys[1]) then return keys[1].t end
end

function ix.cinematic.timeline.TrackTravel(tl, objectID)
	local track = ix.cinematic.timeline.ObjectXform(tl, objectID)
	local keys = track and ix.cinematic.timeline.KeysWith(track.keys, "pos")
	if (!keys or #keys < 2) then return 0 end

	local total = 0
	for i = 2, #keys do
		local a, b = keys[i - 1].pos, keys[i].pos
		local dx, dy, dz = (b.x or 0) - (a.x or 0), (b.y or 0) - (a.y or 0), (b.z or 0) - (a.z or 0)
		total = total + math.sqrt(dx * dx + dy * dy + dz * dz)
	end

	return total
end

function ix.cinematic.timeline.ObjectXform(tl, objectID)
	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.kind == "xform" and track.object == objectID and !track.channel) then return track end
	end
end

function ix.cinematic.timeline.ShotsTrack(tl)
	return (ix.cinematic.timeline.GetTracks(tl, "shots"))[1]
end

function ix.cinematic.timeline.SortedShots(shotsTrack)
	local clips = {}

	for _, clip in ipairs((shotsTrack and shotsTrack.clips) or {}) do
		clips[#clips + 1] = clip
	end

	table.sort(clips, function(a, b) return (a.t or 0) < (b.t or 0) end)

	return clips
end

function ix.cinematic.timeline.ActiveShots(shotsTrack, t)
	local clips = ix.cinematic.timeline.SortedShots(shotsTrack)

	local index
	for i, clip in ipairs(clips) do
		local from = clip.t or 0
		if (t >= from and t <= from + (clip.dur or 0)) then
			index = i
		end
	end

	if (!index) then return {} end

	local cur = clips[index]
	local from, blendIn = cur.t or 0, cur.blendIn or 0
	local prev = clips[index - 1]

	if (prev and blendIn > 0 and t < from + blendIn) then
		return {
			{clip = prev, weight = 1},
			{clip = cur, weight = ix.cinematic.timeline.BlendWeight(cur.blendCurve, (t - from) / blendIn)}
		}
	end

	return {{clip = cur, weight = 1}}
end

function ix.cinematic.timeline.EvalCamera(tl, t, toWorld)
	local shots = ix.cinematic.timeline.ShotsTrack(tl)
	local active = ix.cinematic.timeline.ActiveShots(shots, t)

	if (#active == 0) then
		local first = ix.cinematic.timeline.GetTracks(tl, "xform")[1]
		local p, a, f = ix.cinematic.timeline.EvalXform(first, t)

		if (p and toWorld and first and first.object) then
			p, a = toWorld(first.object, p, a)
		end

		return p, a, f
	end

	local pos, ang, fov
	for _, entry in ipairs(active) do
		local track = ix.cinematic.timeline.ObjectXform(tl, entry.clip.camera)
		local p, a, f = ix.cinematic.timeline.EvalXform(track, t)
		if (!p) then continue end

		if (toWorld) then
			p, a = toWorld(entry.clip.camera, p, a)
		end

		if (!pos) then
			pos, ang, fov = p, a, f
		else
			local w = entry.weight
			pos = LerpVector(w, pos, p)
			if (a and ang) then
				ang = Angle(
					ang.p + math.AngleDifference(a.p, ang.p) * w,
					ang.y + math.AngleDifference(a.y, ang.y) * w,
					ang.r + math.AngleDifference(a.r, ang.r) * w
				)
			else
				ang = a or ang
			end
			fov = (fov and f) and (fov + (f - fov) * w) or (f or fov)
		end
	end

	return pos, ang, fov
end

function ix.cinematic.timeline.ComputeDuration(tl)
	local last = 0
	for _, track in ipairs((tl and tl.tracks) or {}) do
		for _, key in ipairs(track.keys or {}) do
			if ((key.t or 0) > last) then
				last = key.t or 0
			end
		end

		for _, clip in ipairs(track.clips or {}) do
			local duration = clip.dur or 0
			if (track.kind == "event" and !track.muted and ix.cinematic.event) then
				local action = ix.cinematic.event.Action(clip.action)
				if (action and action.GetDuration) then
					duration = math.max(duration, action.GetDuration(clip.params))
				end
			end

			local e = (clip.t or 0) + duration
			if (e > last) then
				last = e
			end
		end
	end

	return last
end

function ix.cinematic.timeline.CutEnd(tl)
	local shots = ix.cinematic.timeline.ShotsTrack(tl)
	if (!shots or shots.muted) then return 0 end

	local finish = 0
	for _, clip in ipairs(shots.clips or {}) do
		finish = math.max(finish, (clip.t or 0) + (clip.dur or 0))
	end

	return finish
end

local function ValidSceneLength(value)
	return isnumber(value) and value > 0 and value < math.huge
end

function ix.cinematic.timeline.SetSceneLength(tl, value)
	if (value != nil) then
		if (!ValidSceneLength(value)) then return false end

		local cutEnd = ix.cinematic.timeline.CutEnd(tl)
		if (cutEnd <= 0) then return false end

		value = math.min(value, cutEnd)
	end

	tl.sceneLength = value
	return true
end

function ix.cinematic.timeline.SceneDuration(tl)
	if (tl and ValidSceneLength(tl.sceneLength)) then
		return math.min(tl.sceneLength, ix.cinematic.timeline.CutEnd(tl))
	end

	return math.max(tonumber(tl and tl.duration) or 0, ix.cinematic.timeline.ComputeDuration(tl))
end

function ix.cinematic.timeline.NextTrackID(tl)
	local max = 0
	for _, track in ipairs((tl and tl.tracks) or {}) do
		local n = tonumber(string.match(tostring(track.id or ""), "^t(%d+)$"))
		if (n and n > max) then
			max = n
		end
	end

	return "t"..(max + 1)
end

function ix.cinematic.timeline.AddTrack(tl, def)
	tl.tracks = tl.tracks or {}
	def.id = def.id or ix.cinematic.timeline.NextTrackID(tl)

	if (ix.cinematic.timeline.IsClipKind(def.kind)) then
		def.clips = def.clips or {}
	else
		def.keys = def.keys or {}
	end
	tl.tracks[#tl.tracks + 1] = def
	return def
end

function ix.cinematic.timeline.FindChannel(tl, objectID, channel, name)
	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.object == objectID and track.channel == channel and track.name == name) then return track end
	end
end

function ix.cinematic.timeline.EnsureChannel(tl, objectID, channel, name)
	local track = ix.cinematic.timeline.FindChannel(tl, objectID, channel, name)
	if (track) then return track end
	return ix.cinematic.timeline.AddTrack(tl, {
		kind = (channel == "pose" or channel == "flex") and "scalar" or "xform",
		object = objectID,
		channel = channel,
		name = name
	})
end

function ix.cinematic.timeline.FirstCamera(tl)
	for _, obj in ipairs((tl and tl.objects) or {}) do
		if (obj.kind == "camera") then return obj end
	end
end

function ix.cinematic.timeline.FirstActor(tl)
	for _, obj in ipairs((tl and tl.objects) or {}) do
		if (obj.kind != "camera") then return obj end
	end
end

function ix.cinematic.timeline.FindGlobalTrack(tl, kind)
	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.kind == kind and !track.object) then return track end
	end
end

function ix.cinematic.timeline.EnsureGlobalTrack(tl, kind)
	local track = ix.cinematic.timeline.FindGlobalTrack(tl, kind)
	if (track) then return track, false end
	return ix.cinematic.timeline.AddTrack(tl, {kind = kind}), true
end

function ix.cinematic.timeline.AddClip(track, t, dur, fields)
	if (!track) then return nil end
	track.clips = track.clips or {}

	local clip = {t = math.max(0, tonumber(t) or 0), dur = math.max(0, tonumber(dur) or 0)}

	for k, v in pairs(fields or {}) do
		clip[k] = v
	end

	track.clips[#track.clips + 1] = clip
	table.sort(track.clips, function(a, b) return (a.t or 0) < (b.t or 0) end)
	return clip
end

ix.cinematic.timeline.DEFAULT_CLIP_DUR = 2

function ix.cinematic.timeline.RoomAfter(track, t, wanted)
	local room = wanted
	for _, clip in ipairs((track and track.clips) or {}) do
		local start = clip.t or 0
		if (start > t) then
			room = math.min(room, start - t)

			break
		end
	end

	return math.max(0.1, room)
end

function ix.cinematic.timeline.NewClipFor(tl, track, t, dur)
	if (!track) then return nil end

	local kind = track.kind
	dur = ix.cinematic.timeline.RoomAfter(track, t or 0, dur or ix.cinematic.timeline.DEFAULT_CLIP_DUR)

	local fields = {}
	if (kind == "shots") then
		local camObj = ix.cinematic.timeline.FirstCamera(tl)
		fields.camera = camObj and camObj.id
		fields.blendIn = 0
	elseif (kind == "focus") then
		local actor = ix.cinematic.timeline.FirstActor(tl)
		fields.target = actor and actor.id
		fields.screenX, fields.screenY = 0, 0
	elseif (kind == "marker" or kind == "subtitle") then
		fields.label = ""
	elseif (kind == "event" and track.object) then
		fields.params = {target = track.object}
	end

	return ix.cinematic.timeline.AddClip(track, t, dur, fields)
end

function ix.cinematic.timeline.GetObject(tl, id)
	for _, obj in ipairs((tl and tl.objects) or {}) do
		if (obj.id == id) then return obj end
	end
end

function ix.cinematic.timeline.NextObjectID(tl, prefix, reserved)
	prefix = prefix or "ent"

	local taken = {}

	for _, obj in ipairs((tl and tl.objects) or {}) do
		taken[tostring(obj.id)] = true
	end

	local n = 1

	while (taken[prefix..n] or (reserved and reserved[prefix..n])) do
		n = n + 1
	end

	return prefix..n
end

function ix.cinematic.timeline.CountObjects(tl, kind)
	local n = 0
	for _, obj in ipairs((tl and tl.objects) or {}) do
		if (obj.kind == kind) then
			n = n + 1
		end
	end

	return n
end

local function InsertObject(tl, def)
	tl.objects = tl.objects or {}

	def = def or {}
	def.kind = def.kind or "actor"

	local camera = (def.kind == "camera")
	def.id = def.id or ix.cinematic.timeline.NextObjectID(tl, camera and "cam" or "ent")

	if (!camera and !def.class and ix.cinematic.classes) then
		def.class = ix.cinematic.classes.DEFAULT_ACTOR
	end
	def.label = def.label or ((camera and "Camera " or "Actor ")..
		(ix.cinematic.timeline.CountObjects(tl, def.kind) + 1))

	tl.objects[#tl.objects + 1] = def

	return def
end

function ix.cinematic.timeline.AddObject(tl, def)
	local obj = InsertObject(tl, def)

	if (obj.kind == "camera") then
		ix.cinematic.timeline.AddTrack(tl, {kind = "xform", object = obj.id})
	end

	return obj
end

local function CopyAuthored(value)
	if (isvector(value)) then return Vector(value.x, value.y, value.z) end
	if (isangle(value)) then return Angle(value.p, value.y, value.r) end
	if (!istable(value)) then return value end

	local copy = {}
	for key, field in pairs(value) do
		copy[key] = CopyAuthored(field)
	end

	return copy
end

local function CopyObjectRecords(tl, obj)
	local tracks = {}
	for _, track in ipairs(tl.tracks or {}) do
		if (track.object == obj.id) then
			tracks[#tracks + 1] = track
		end
	end

	return CopyAuthored({object = obj, tracks = tracks})
end

function ix.cinematic.timeline.CopyObject(tl, id)
	local obj = ix.cinematic.timeline.GetObject(tl, id)
	if (obj) then return CopyObjectRecords(tl, obj) end
end

function ix.cinematic.timeline.CopyActor(tl, id)
	local obj = ix.cinematic.timeline.GetObject(tl, id)
	if (!obj or obj.kind != "actor") then return end

	local copy = CopyObjectRecords(tl, obj)

	return {actor = copy.object, tracks = copy.tracks}
end

local function VisitTargets(record, visit)
	visit(record, "target")

	if (!istable(record.targets)) then return end

	for _, target in ipairs(record.targets) do
		if (istable(target)) then
			visit(target, "object")
		end
	end
end

local function VisitClipObjectIDs(clip, visit)
	VisitTargets(clip, visit)
	visit(clip, "camera")

	local event = ix.cinematic.event
	local action = event and istable(clip.params) and event.Action(clip.action)
	if (!action) then return end

	for _, spec in ipairs(action.params or {}) do
		if (spec.type == "entity") then
			visit(clip.params, spec.key)
		end
	end
end

local function VisitTrackObjectIDs(track, visit)
	visit(track, "object")

	for _, clip in ipairs(track.clips or {}) do
		VisitClipObjectIDs(clip, visit)
	end
end

local function NextCopyID(tl, obj, tracks)
	local reserved = {}

	local function Reserve(owner, key)
		local id = owner[key]
		if (isstring(id)) then
			reserved[id] = true
		end
	end

	local function ReserveLinks(object)
		Reserve(object, "parent")

		if (istable(object.composer)) then
			VisitTargets(object.composer, Reserve)
		end
	end

	Reserve(obj, "id")
	ReserveLinks(obj)

	for _, object in ipairs(tl.objects or {}) do
		ReserveLinks(object)
	end

	for _, track in ipairs(tl.tracks or {}) do
		VisitTrackObjectIDs(track, Reserve)
	end

	for _, track in ipairs(tracks) do
		VisitTrackObjectIDs(track, Reserve)
	end

	return ix.cinematic.timeline.NextObjectID(tl, obj.kind == "camera" and "cam" or "ent", reserved)
end

local function PasteObjectRecords(tl, source, tracks, label, resolveObject, resolveGroup)
	local obj = CopyAuthored(source)
	local copiedTracks = CopyAuthored(tracks)
	local oldID = obj.id

	obj.id = NextCopyID(tl, obj, copiedTracks)
	obj.label = label

	local function Retarget(owner, key)
		local id = owner[key]
		if (id == oldID) then
			owner[key] = obj.id
		elseif (resolveObject and isstring(id) and id != "") then
			owner[key] = resolveObject(id)
		end
	end

	if (resolveObject and obj.parent and obj.parent != "") then
		obj.parent = obj.parent != oldID and resolveObject(obj.parent) or nil
	end

	if (resolveGroup) then
		obj.workspaceGroup = resolveGroup("scene", obj.workspaceGroup)
	end

	if (istable(obj.composer)) then
		VisitTargets(obj.composer, Retarget)
	end

	InsertObject(tl, obj)

	for _, track in ipairs(copiedTracks) do
		track.id = nil
		VisitTrackObjectIDs(track, Retarget)

		if (resolveGroup) then
			track.workspaceGroup = resolveGroup("timeline", track.workspaceGroup)
		end

		ix.cinematic.timeline.AddTrack(tl, track)
	end

	return obj
end

function ix.cinematic.timeline.PasteObject(tl, snapshot, label, resolveObject, resolveGroup)
	if (!tl or !snapshot) then return end

	return PasteObjectRecords(tl, snapshot.object, snapshot.tracks, label, resolveObject, resolveGroup)
end

function ix.cinematic.timeline.PasteActor(tl, snapshot, label)
	if (!tl or !snapshot) then return end

	return PasteObjectRecords(tl, snapshot.actor, snapshot.tracks, label)
end

function ix.cinematic.timeline.WouldCycle(tl, childID, parentID)
	if (!parentID or parentID == "") then return false end
	if (parentID == childID) then return true end

	local seen, at = {[childID] = true}, parentID
	for _ = 1, 32 do
		if (!at or at == "") then return false end
		if (seen[at]) then return true end
		seen[at] = true

		local obj = ix.cinematic.timeline.GetObject(tl, at)
		at = obj and obj.parent
	end

	return true
end

function ix.cinematic.timeline.Reparent(tl, objectID, parentID, worldAt)
	local obj = ix.cinematic.timeline.GetObject(tl, objectID)
	if (!obj) then return false, "No such object." end

	if (parentID == "") then
		parentID = nil
	end

	if (obj.parent == parentID) then return true end
	if (ix.cinematic.timeline.WouldCycle(tl, objectID, parentID)) then
		return false, "That would make a loop of parents."
	end

	local oldBase = obj.parent and worldAt and worldAt(obj.parent) or nil
	local newBase = parentID and worldAt and worldAt(parentID) or nil

	local function Convert(pos, ang)
		if (!pos) then return pos, ang end
		ang = ang or Angle()

		if (oldBase and oldBase.pos) then
			pos, ang = LocalToWorld(pos, ang, oldBase.pos, oldBase.ang or Angle())
		end

		if (newBase and newBase.pos) then
			pos, ang = WorldToLocal(pos, ang, newBase.pos, newBase.ang or Angle())
		end

		return pos, ang
	end

	if (obj.pos) then
		local p, a = Convert(ix.cinematic.util.ToVector(obj.pos),
			obj.ang and ix.cinematic.util.ToAngle(obj.ang) or Angle())
		obj.pos = {x = p.x, y = p.y, z = p.z}

		if (obj.ang) then
			obj.ang = {p = a.p, y = a.y, r = a.r}
		end
	end

	for _, track in ipairs(tl.tracks or {}) do
		if (track.object != objectID) then continue end

		local isXform = (track.kind == "xform" and !track.channel)
		local isMove = (track.channel == "motion" and track.name == "move")
		if (!isXform and !isMove) then continue end

		for _, key in ipairs(track.keys or {}) do
			if (key.pos) then
				local p, a = Convert(ix.cinematic.util.ToVector(key.pos),
					key.ang and ix.cinematic.util.ToAngle(key.ang) or Angle())
				key.pos = {x = p.x, y = p.y, z = p.z}

				if (key.ang) then
					key.ang = {p = a.p, y = a.y, r = a.r}
				end
			end
		end
	end

	obj.parent = parentID
	return true
end

function ix.cinematic.timeline.RemoveObject(tl, id)
	local obj = ix.cinematic.timeline.GetObject(tl, id)
	if (!obj) then return false, "No such object." end

	if (obj.kind == "camera" and ix.cinematic.timeline.CountObjects(tl, "camera") <= 1) then
		return false, "A scene needs at least one camera."
	end

	for i = #(tl.objects or {}), 1, -1 do
		if (tl.objects[i].id == id) then
			table.remove(tl.objects, i)
		end
	end

	local removed = 0
	for i = #(tl.tracks or {}), 1, -1 do
		local track = tl.tracks[i]
		if (track.object == id) then
			table.remove(tl.tracks, i)
			removed = removed + 1
		else
			for _, clip in ipairs(track.clips or {}) do
				if (clip.camera == id) then
					clip.camera = nil
				end

				if (clip.target == id) then
					clip.target = nil
				end
			end
		end
	end

	return true, removed
end

function ix.cinematic.timeline.RemoveTrack(tl, id)
	local track = ix.cinematic.timeline.GetTrack(tl, id)
	if (!track) then return false, "No such track." end

	if (track.kind == "shots" and #ix.cinematic.timeline.GetTracks(tl, "shots") <= 1) then
		return false, "A scene needs its shots track."
	end

	for i = #(tl.tracks or {}), 1, -1 do
		if (tl.tracks[i].id == id) then
			table.remove(tl.tracks, i)

			return true
		end
	end

	return false, "No such track."
end

function ix.cinematic.timeline.NewEmpty(uniqueID, map)
	local tl = {
		version = ix.cinematic.timeline.VERSION,
		uniqueID = uniqueID,
		name = uniqueID,
		map = map or (game and game.GetMap()) or "nomap",
		fps = 30,
		duration = 0,
		objects = {{id = "cam1", kind = "camera", label = "Camera 1"}},
		tracks = {}
	}
	ix.cinematic.timeline.AddTrack(tl, {id = "t1", kind = "shots"})
	ix.cinematic.timeline.AddTrack(tl, {id = "t2", kind = "xform", object = "cam1"})
	return tl
end

function ix.cinematic.timeline.Validate(tl)
	local errors, warnings = {}, {}

	local function Err(m)
		errors[#errors + 1] = m
	end

	local function Warn(m)
		warnings[#warnings + 1] = m
	end

	if (tostring(tl.version or "") != tostring(ix.cinematic.timeline.VERSION)) then
		Err("Timeline is not version "..ix.cinematic.timeline.VERSION.." (got "..tostring(tl.version)..").")
	end

	if (!tl.uniqueID or tl.uniqueID == "") then
		Err("Timeline has no uniqueID.")
	end

	if (tl.sceneLength != nil and !ValidSceneLength(tl.sceneLength)) then
		Err("Scene length cap must be a finite positive number.")
	end

	local objects, cameras = {}, 0
	for _, obj in ipairs(tl.objects or {}) do
		if (objects[obj.id]) then
			Warn("Two objects share the id '"..tostring(obj.id).."'.")
		end

		objects[obj.id] = obj

		if (obj.kind == "camera") then
			cameras = cameras + 1
		end
	end

	if (cameras == 0) then
		Err("Timeline has no camera object.")
	end

	local ids = {}
	for _, track in ipairs(tl.tracks or {}) do
		if (ids[track.id]) then
			Err("Two tracks share the id '"..tostring(track.id).."'.")
		end

		ids[track.id] = true

		if (!ix.cinematic.timeline.TRACK_KINDS[track.kind]) then
			Err("Track '"..tostring(track.id).."' has unknown kind '"..tostring(track.kind).."'.")
		end

		if (track.object and !objects[track.object]) then
			Warn("Track '"..tostring(track.id).."' targets missing object '"..tostring(track.object).."'.")
		end

		local last
		for _, key in ipairs(track.keys or {}) do
			if (last and (key.t or 0) < last) then
				Err("Track '"..tostring(track.id).."' has keyframes out of time order.")
				break
			end

			last = key.t or 0
		end

		for _, key in ipairs(track.keys or {}) do
			if (key.tm and !table.HasValue(ix.cinematic.timeline.TANGENT_MODES, key.tm)) then
				Warn("Track '"..tostring(track.id).."' uses unknown tangent mode '"..tostring(key.tm).."'.")
			end
		end
	end

	local shots = ix.cinematic.timeline.ShotsTrack(tl)
	if (!shots or #(shots.clips or {}) == 0) then
		Warn("No shots authored — nothing will be filmed.")
	else
		for i, clip in ipairs(shots.clips) do
			if (!clip.camera or !objects[clip.camera]) then
				Err("Shot "..i.." references missing camera '"..tostring(clip.camera).."'.")
			elseif (!ix.cinematic.timeline.ObjectXform(tl, clip.camera)) then
				Warn("Shot "..i.."'s camera '"..tostring(clip.camera).."' has no transform track.")
			end

			if ((clip.dur or 0) <= 0) then
				Warn("Shot "..i.." has zero length.")
			end

			if ((clip.blendIn or 0) > (clip.dur or 0)) then
				Warn("Shot "..i.."'s blend is longer than the shot.")
			end
		end
	end

	return {errors = errors, warnings = warnings, ok = (#errors == 0)}
end

function ix.cinematic.timeline.ToJSON(tl, bPretty)
	return util.TableToJSON(tl, bPretty or false)
end

function ix.cinematic.timeline.FromJSON(json)
	local data = util.JSONToTable(json or "")
	if (!istable(data)) then return end
	if (tostring(data.version or "") != tostring(ix.cinematic.timeline.VERSION)) then return nil, "version" end

	local objects = istable(data.objects) and data.objects or {}
	for _, obj in ipairs(objects) do
		if (!istable(obj) or !istable(obj.bodygroups)) then continue end

		local groups = {}
		for index, value in pairs(obj.bodygroups) do
			local key = tostring(index)
			groups[key] = obj.bodygroups[key] or value
		end
		obj.bodygroups = groups
	end

	return data
end

function ix.cinematic.timeline.KeyEpsilon(tl)
	local fps = (tl and tl.fps and tl.fps > 0) and tl.fps or 30
	return 0.5 / fps
end

function ix.cinematic.timeline.KeyAt(track, t, eps)
	eps = eps or 0.016
	for i, key in ipairs((track and track.keys) or {}) do
		if (math.abs((key.t or 0) - t) <= eps) then return key, i end
	end
end

function ix.cinematic.timeline.ChannelField(channel, name)
	if (channel == "bone") then return "ang" end
	if (channel == "motion") then return (name == "move") and "pos" or "ang" end
	if (channel == "xform") then return "xform" end
	return "v"
end

local function Plain(value)
	if (isvector(value)) then return {x = value.x, y = value.y, z = value.z} end
	if (isangle(value)) then return {p = value.p, y = value.y, r = value.r} end
	return value
end

function ix.cinematic.timeline.SetKeyAt(tl, track, t, value, field)
	if (!track) then return end

	if (ix.cinematic.timeline.IsClipKind(track.kind)) then return nil end
	track.keys = track.keys or {}

	local key = ix.cinematic.timeline.KeyAt(track.keys and track or {}, t, ix.cinematic.timeline.KeyEpsilon(tl))
	if (!key) then
		key = {t = t, tm = "auto"}
		track.keys[#track.keys + 1] = key
		table.sort(track.keys, function(a, b) return (a.t or 0) < (b.t or 0) end)
	end

	if (field == "v") then
		key.v = value
	else
		key[field] = Plain(value)
	end

	return key
end

function ix.cinematic.timeline.KeysHave(track, field)
	for _, key in ipairs((track and track.keys) or {}) do
		if (key[field]) then return true end
	end

	return false
end

function ix.cinematic.timeline.SetXformKey(tl, track, t, value, field)
	return ix.cinematic.timeline.SetKeyAt(tl, track, t, value, field)
end

function ix.cinematic.timeline.SetBoneKey(tl, track, t, value, field)
	return ix.cinematic.timeline.SetKeyAt(tl, track, t, value, field)
end

function ix.cinematic.timeline.EvalChannel(track, t, field)
	if (!track or !track.keys or #track.keys == 0) then return nil end
	if (field == "v") then return ix.cinematic.timeline.EvalScalar(track, t) end
	if (field == "pos") then return ix.cinematic.timeline.EvalVectorField(track.keys, t, "pos") end
	if (field == "ang") then return ix.cinematic.timeline.EvalAngleField(track.keys, t, "ang") end
end
