ix.cinematic = ix.cinematic or {}

ix.cinematic.runtime = ix.cinematic.runtime or {}

local function Hash1(n)
	return (math.sin(n * 12.9898) * 43758.5453) % 1
end

local function Vnoise(x)
	local i = math.floor(x)
	local f = x - i
	local u = f * f * (3 - 2 * f)

	return (Hash1(i) + (Hash1(i + 1) - Hash1(i)) * u) * 2 - 1
end

local function Fbm(x)
	return Vnoise(x) * 0.533 + Vnoise(x * 2.17 + 19.3) * 0.267 + Vnoise(x * 4.39 + 47.1) * 0.133
end

function ix.cinematic.runtime.Shake(t, amount)
	if (!amount or amount <= 0) then return Vector(), Angle() end

	local f = t * 6

	return Vector(Fbm(f + 101.1), Fbm(f + 131.7), Fbm(f + 167.3)) * amount * 0.5,
		Angle(Fbm(f + 11.5) * amount, Fbm(f + 37.7) * amount, Fbm(f + 71.3) * amount * 0.5)
end

function ix.cinematic.runtime.GlobalChannel(tl, channel)
	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (!track.object and track.channel == channel and !track.muted) then return track end
	end
end

function ix.cinematic.runtime.ParentSpaceOf(tl, obj, t, ctx)
	if (!obj or !obj.parent) then return nil end

	local parent = ix.cinematic.timeline.GetObject(tl, obj.parent)
	return parent and ix.cinematic.runtime.ParentSpace(tl, parent, t, ctx) or nil
end

function ix.cinematic.runtime.ToParentLocal(tl, obj, t, ctx, pos, ang)
	local space = pos and ix.cinematic.runtime.ParentSpaceOf(tl, obj, t, ctx)
	if (!space) then return pos, ang end

	return WorldToLocal(pos, ang or Angle(), space.pos, space.ang)
end

function ix.cinematic.runtime.ToParentWorld(tl, obj, t, ctx, pos, ang)
	local space = pos and ix.cinematic.runtime.ParentSpaceOf(tl, obj, t, ctx)
	if (!space) then return pos, ang end

	return LocalToWorld(pos, ang or Angle(), space.pos, space.ang)
end

function ix.cinematic.runtime.CameraToWorld(tl, t, ctx)
	return function(cameraID, pos, ang)
		local camObj = ix.cinematic.timeline.GetObject(tl, cameraID)
		return ix.cinematic.runtime.ToParentWorld(tl, camObj, t, ctx, pos, ang)
	end
end

local MAX_VIEW_STEP = 0.25
local VIEW_STEP_TOLERANCE = 3

local function ViewSampleContext(tl, t, ctx, state)
	local dt = (ctx and ctx.dt) or 0
	local continuous = dt > 0 and dt <= MAX_VIEW_STEP and ctx.Resolve != nil
	local elapsed = state.time and t - state.time
	local stepLimit = math.min(MAX_VIEW_STEP, dt * VIEW_STEP_TOLERANCE)
	if (!continuous or !state.continuous or state.timeline != tl or !elapsed or elapsed < 0 or elapsed > stepLimit) then
		state.cameras = {}
		state.pos, state.ang, state.fov = nil, nil, nil
	elseif (elapsed == 0 and state.pos) then
		return nil, true
	else
		ctx = setmetatable({dt = elapsed}, {__index = ctx})
	end

	state.timeline, state.time, state.continuous = tl, t, continuous
	return ctx
end

local function EndingCut(shots, shot)
	for index, entry in ipairs(shots) do
		if (entry != shot) then continue end

		local nextShot = shots[index + 1]
		if (nextShot and (nextShot.blendIn or 0) <= 0) then
			return nextShot.t or 0
		end

		return
	end
end

local function ComposeCamera(tl, t, track, cameraID, cut, anchor, ctx, state)
	local TL, vcam = ix.cinematic.timeline, ix.cinematic.vcam
	local pos, ang, fov = TL.EvalXform(track, t)
	if (!pos) then return end

	local camera = cameraID and TL.GetObject(tl, cameraID)
	pos, ang = ix.cinematic.runtime.ToParentWorld(tl, camera, t, ctx, pos, ang)
	if (anchor) then
		pos, ang = ix.cinematic.runtime.ToWorld(anchor, pos, ang)
	end

	if (!ctx or !ctx.Resolve) then return pos, ang, fov end

	local composer = camera and camera.kind == "camera" and camera.composer
	if (istable(composer) and composer.enabled != false) then
		local memory = state.composer == composer and state.aim or {}
		local cp, ca, cf = vcam.SolveFocus(composer, t, pos, ang, fov, ctx, memory)
		state.composer = composer
		state.aim = cp and memory or nil
		if (cp) then pos, ang, fov = cp, ca, cf end
	else
		state.composer, state.aim = nil, nil
	end

	state.focus = state.focus or {}
	return vcam.SolveAll(tl, t, pos, ang, fov, ctx, state.focus, cut)
end

function ix.cinematic.runtime.EvalView(tl, t, ctx, states)
	local TL = ix.cinematic.timeline
	local state = states or {}
	local sample, duplicate = ViewSampleContext(tl, t, ctx, state)
	if (duplicate) then return state.pos, state.ang, state.fov end

	local anchor = ix.cinematic.runtime.AnchorFor(tl, sample)
	local shots = TL.ShotsTrack(tl)
	local active = TL.ActiveShots(shots, t)
	local cameras = {}
	local pos, ang, fov
	if (#active == 0) then
		local first = TL.GetTracks(tl, "xform")[1]
		if (first) then
			local memory = state.cameras[first] or {}
			pos, ang, fov = ComposeCamera(tl, t, first, first.object, nil, anchor, sample, memory)
			if (pos) then cameras[first] = memory end
		end
	else
		local sorted = TL.SortedShots(shots)
		for _, entry in ipairs(active) do
			local shot = entry.clip
			local memory = state.cameras[shot] or {}
			local cut = EndingCut(sorted, shot)
			local track = TL.ObjectXform(tl, shot.camera)
			local p, a, f = ComposeCamera(tl, t, track, shot.camera, cut, anchor, sample, memory)
			if (!p) then continue end

			cameras[shot] = memory
			if (!pos) then
				pos, ang, fov = p, a, f
			else
				pos = LerpVector(entry.weight, pos, p)
				ang = ix.cinematic.vcam.BlendAngle(ang, a, entry.weight)
				fov = Lerp(entry.weight, fov, f)
			end
		end
	end

	state.cameras = cameras
	if (!pos) then
		state.pos, state.ang, state.fov = nil, nil, nil
		return nil
	end

	local shakeTrack = ix.cinematic.runtime.GlobalChannel(tl, "shake")
	if (shakeTrack) then
		local amount = TL.EvalEffect(shakeTrack, t)
		if (amount and amount > 0) then
			local sp, sa = ix.cinematic.runtime.Shake(t, amount)
			pos = pos + sp
			ang = (ang or Angle()) + sa
		end
	end

	state.pos, state.ang, state.fov = pos, ang, fov
	return pos, ang, fov
end

function ix.cinematic.runtime.ObjectChannels(tl, objectID)
	local out = {}

	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.object == objectID and track.channel and !track.muted) then
			out[#out + 1] = track
		end
	end

	return out
end

function ix.cinematic.runtime.EvalActor(tl, objectID, t)
	local TL = ix.cinematic.timeline
	local motion = ix.cinematic.motion

	local out = {pose = {}, bonerot = {}, bonepos = {}, flex = {}}
	local moveTrack, faceTrack

	for _, track in ipairs(ix.cinematic.runtime.ObjectChannels(tl, objectID)) do
		local channel, name = track.channel, track.name

		if (channel == "motion" and name == "move") then
			moveTrack = track
		elseif (channel == "motion" and name == "moveang") then
			faceTrack = track
		elseif (channel == "pose") then
			out.pose[name] = TL.EvalScalar(track, t)
		elseif (channel == "flex") then
			out.flex[name] = TL.EvalScalar(track, t)
		elseif (channel == "bone") then
			if (TL.KeysHave(track, "pos")) then
				out.bonepos[name] = TL.EvalVectorField(track.keys, t, "pos")
			end

			if (TL.KeysHave(track, "ang")) then
				out.bonerot[name] = TL.EvalAngleField(track.keys, t, "ang")
			end
		end
	end

	if (moveTrack and moveTrack.keys and #moveTrack.keys > 0) then
		local posSample = motion.PosSampler(moveTrack, "pos")
		local angSample = (faceTrack and faceTrack.keys and #faceTrack.keys > 0)
			and motion.AngSampler(faceTrack, "ang") or nil
		out.pos, out.ang, out.vel, out.locomotion = motion.Solve(posSample, angSample, t)
	end

	return out
end

local function FiniteNumber(value, fallback)
	value = tonumber(value)
	if (!value or value != value or math.abs(value) == math.huge) then return fallback end
	return value
end

ix.cinematic.runtime.SEQUENCE_ACTIONS = {
	char_sequence = "sequence",
	char_gesture = "gesture",
	char_freeze_pose = "sequence",
	char_pose_hold = "sequence"
}

local function FindActorSequence(tl, objectID, t, skipGestures, ent)
	local anim = ix.cinematic.anim
	local best, index, name
	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.kind != "event" or track.muted) then continue end

		for _, clip in ipairs(track.clips or {}) do
			local key = ix.cinematic.runtime.SEQUENCE_ACTIONS[clip.action]
			local params = clip.params
			local start = clip.t or 0
			if (!key or (skipGestures and key == "gesture") or !params or params.target != objectID
				or start > t or (best and start < (best.t or 0))) then continue end

			local candidate = params[key]
			if (!isstring(candidate) or candidate == "") then continue end

			local resolved = ent and anim.Resolve(ent, candidate)
			if (!ent or resolved) then
				best, index, name = clip, resolved, candidate
			end
		end
	end

	return best, index, name
end

local function IsPoseHold(action)
	return action == "char_freeze_pose" or action == "char_pose_hold"
end

function ix.cinematic.runtime.EvalActorSequence(tl, objectID, t, skipGestures)
	local clip, _, name = FindActorSequence(tl, objectID, t, skipGestures)
	if (!clip) then return end

	return {
		name = name,
		start = clip.t or 0,
		speed = tonumber(clip.params.speed) or 1,
		hold = IsPoseHold(clip.action),
		cycle = tonumber(clip.params.cycle),
		gesture = clip.action == "char_gesture"
	}
end

function ix.cinematic.runtime.SampleActorSequence(tl, obj, t, ent)
	local anim = ix.cinematic.anim
	local best, index = FindActorSequence(tl, obj.id, t, true, ent)
	if (!best) then
		local default = anim.DefaultSequence(ent, tl.uniqueID, obj)
		local speed = default.duration and 1 or 0
		local elapsed = default.driven and 0 or t
		local cycle = anim.CycleAt(default.duration, elapsed, speed, default.loops == true, default.phase)
		if (!default.loops and cycle == 1) then speed = 0 end

		return default, default.index, cycle, speed, default.duration, default.loops, false
	end

	if (IsPoseHold(best.action)) then
		local cycle = math.Clamp(FiniteNumber(best.params.cycle, 0), 0, 1)
		return best, index, cycle, 0, nil, false, true
	end

	local duration, loops, driven = anim.Timing(ent, index)
	local speed = FiniteNumber(best.params.speed, 1)
	local elapsed = driven and 0 or t - (best.t or 0)
	local cycle = anim.CycleAt(duration, elapsed, speed, loops)
	if (!loops and cycle == 1) then speed = 0 end

	return best, index, cycle, speed, duration, loops, true
end

ix.cinematic.runtime.MIN_ACTOR_SCALE = 0.05
ix.cinematic.runtime.MAX_ACTOR_SCALE = 8

local COLOR_MAX = 255
local SCALE_EPSILON = 0.000001
local VISUAL_ACTIONS = {
	char_skin = true,
	char_bodygroup = true,
	char_scale = true,
	char_color = true,
	char_setpose = true,
	char_poseparam = true,
	char_flex = true
}

local function Number(value, fallback)
	value = tonumber(value)
	return (value and value == value) and value or fallback
end

function ix.cinematic.runtime.ClampActorScale(value, fallback)
	return math.Clamp(Number(value, fallback or 1), ix.cinematic.runtime.MIN_ACTOR_SCALE,
		ix.cinematic.runtime.MAX_ACTOR_SCALE)
end

function ix.cinematic.runtime.IsVisualAction(action)
	return VISUAL_ACTIONS[action] == true
end

function ix.cinematic.runtime.ActorVisualEvents(tl, t, preview)
	local byTarget, removed = {}, {}
	local order = 0
	for _, track in ipairs(tl.tracks or {}) do
		if (track.kind != "event" or track.muted) then continue end

		for _, clip in ipairs(track.clips or {}) do
			local start = clip.t or 0
			local removal = preview and clip.action == "char_remove"
			if (start > t or (!VISUAL_ACTIONS[clip.action] and !removal)) then continue end

			local params = ix.cinematic.event.CleanParams(clip.action, clip.params)
			if (!params.target or params.target == "") then continue end
			if (removal) then
				removed[params.target] = true
				continue
			end

			local events = byTarget[params.target] or {}
			byTarget[params.target] = events
			order = order + 1
			events[#events + 1] = {action = clip.action, params = params, start = start, order = order}
		end
	end

	for _, events in pairs(byTarget) do
		table.sort(events, function(a, b)
			if (a.start == b.start) then return a.order < b.order end
			return a.start < b.start
		end)
	end

	return byTarget, removed
end

local function ReadAppearance(ent)
	local groups = {}
	for index = 0, ent:GetNumBodyGroups() - 1 do
		groups[index] = ent:GetBodygroup(index)
	end

	return {
		skin = ent:GetSkin(),
		bodygroups = groups,
		color = ent:GetColor(),
		scale = ent:GetModelScale()
	}
end

function ix.cinematic.runtime.SeedActorAppearance(ent, donor)
	ent.ixCineAppearanceBase = ReadAppearance(IsValid(donor) and donor or ent)
end

local function ColorChannel(value, fallback)
	return math.floor(math.Clamp(Number(value, fallback), 0, COLOR_MAX))
end

local function ActorColor(value, fallback)
	if (!istable(value)) then return fallback end
	return Color(ColorChannel(value.r, fallback.r), ColorChannel(value.g, fallback.g),
		ColorChannel(value.b, fallback.b), ColorChannel(value.a, fallback.a))
end

local function ScaleAt(from, to, duration, start, t)
	if (duration <= 0) then return to end
	local fraction = math.Clamp((t - start) / duration, 0, 1)
	return from + (to - from) * fraction
end

local function PoseAt(cue, t)
	if (!cue) then return 0 end
	if (!cue.start) then return cue.value end

	local elapsed = t - cue.start
	if (cue.duration == 0) then
		return elapsed <= cue.hold and cue.value or cue.from
	end

	if (elapsed >= cue.duration + cue.hold) then
		elapsed = cue.duration * 2 + cue.hold - elapsed
	end

	local fraction = math.Clamp(elapsed / cue.duration, 0, 1)
	if (cue.ease) then
		fraction = cue.ease(fraction)
	end

	return cue.from + (cue.value - cue.from) * fraction
end

local function EvalActorVisual(ent, obj, events, t)
	local base = ent.ixCineAppearanceBase
	local clampScale = ix.cinematic.runtime.ClampActorScale
	local scale = clampScale(obj.scale, base.scale)
	local fromScale, toScale, scaleTime, scaleStart = scale, scale, 0, 0
	local skin = Number(obj.skin, base.skin)
	local color = ActorColor(obj.color, base.color)
	local groups, poses, flexes = {}, {}, {}
	local authoredGroups = istable(obj.bodygroups) and obj.bodygroups or {}
	for index = 0, ent:GetNumBodyGroups() - 1 do
		local value = authoredGroups[tostring(index)] or authoredGroups[index]
		groups[index] = Number(value, base.bodygroups[index] or 0)
	end

	for _, event in ipairs(events or {}) do
		local action, p = event.action, event.params
		if (action == "char_scale") then
			fromScale = ScaleAt(fromScale, toScale, scaleTime, scaleStart, event.start)
			toScale = clampScale(p.scale)
			scaleTime = math.max(0, FiniteNumber(p.time, 0))
			scaleStart = event.start
		elseif (action == "char_skin") then
			skin = Number(p.skin, 0)
		elseif (action == "char_bodygroup") then
			local index = math.floor(Number(p.group, -1))
			if (groups[index] != nil) then
				groups[index] = Number(p.value, 0)
			end
		elseif (action == "char_color") then
			color = ActorColor(p, color_white)
		elseif (action == "char_setpose" and p.param != "") then
			poses[p.param] = {value = FiniteNumber(p.value, 0)}
		elseif (action == "char_poseparam" and p.param != "") then
			poses[p.param] = {
				from = PoseAt(poses[p.param], event.start),
				value = FiniteNumber(p.value, 0),
				start = event.start,
				duration = math.max(0, FiniteNumber(p.time, 1)),
				hold = math.max(0, FiniteNumber(p.hold, 0)),
				ease = math.ease and math.ease[p.ease != "" and p.ease or "InOutSine"]
			}
		elseif (action == "char_flex" and p.flex != "") then
			flexes[p.flex] = math.Clamp(Number(p.weight, 1), 0, 1)
		end
	end

	return ScaleAt(fromScale, toScale, scaleTime, scaleStart, t), skin, color, groups, poses, flexes
end

local function SetFlex(ent, name, weight)
	local id = ent:GetFlexIDByName(name)
	if (id and id >= 0) then
		ent:SetFlexWeight(id, weight)
	end
end

function ix.cinematic.runtime.ApplyActorVisual(ent, obj, events, t)
	if (!IsValid(ent)) then return end
	if (!ent.ixCineAppearanceBase) then
		ix.cinematic.runtime.SeedActorAppearance(ent)
	end

	local scale, skin, color, groups, poses, flexes = EvalActorVisual(ent, obj, events, t)
	if (math.abs(ent:GetModelScale() - scale) > SCALE_EPSILON) then
		ent:SetModelScale(scale, 0)
	end

	skin = math.floor(math.Clamp(skin, 0, math.max(0, ent:SkinCount() - 1)))
	if (ent:GetSkin() != skin) then
		ent:SetSkin(skin)
	end

	for index, value in pairs(groups) do
		value = math.floor(math.Clamp(value, 0, math.max(0, ent:GetBodygroupCount(index) - 1)))
		if (ent:GetBodygroup(index) != value) then
			ent:SetBodygroup(index, value)
		end
	end

	local mode = color.a < COLOR_MAX and RENDERMODE_TRANSALPHA or RENDERMODE_NORMAL
	if (ent:GetRenderMode() != mode) then
		ent:SetRenderMode(mode)
	end

	local current = ent:GetColor()
	if (current.r != color.r or current.g != color.g or current.b != color.b or current.a != color.a) then
		ent:SetColor(color)
	end

	for name in pairs(ent.ixCineVisualPoses or {}) do
		if (poses[name] == nil) then
			ent:SetPoseParameter(name, 0)
		end
	end

	for name, cue in pairs(poses) do
		ent:SetPoseParameter(name, PoseAt(cue, t))
	end

	for name in pairs(ent.ixCineVisualFlexes or {}) do
		if (flexes[name] == nil) then
			SetFlex(ent, name, 0)
		end
	end

	for name, value in pairs(flexes) do
		SetFlex(ent, name, value)
	end

	ent.ixCineVisualPoses = poses
	ent.ixCineVisualFlexes = flexes
end

ix.cinematic.runtime.ROOT_BONE_HINTS = {
	static_prop = true,
	root = true,
	origin = true,
	["valvebiped.bip01"] = true,
	["bip01"] = true
}

function ix.cinematic.runtime.RootBoneName(tl, obj, ctx)
	if (ctx and ctx.RootBone) then
		local named = ctx.RootBone(obj.id)
		if (named) then return named end
	end

	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.object == obj.id and track.channel == "bone" and track.name) then
			if (ix.cinematic.runtime.ROOT_BONE_HINTS[string.lower(track.name)]) then return track.name end
		end
	end
end

function ix.cinematic.runtime.EvalLocal(tl, obj, t, ctx)
	local data = ix.cinematic.runtime.EvalActor(tl, obj.id, t)

	local root = ix.cinematic.runtime.RootBoneName(tl, obj, ctx)
	if (root) then
		data.rootBone = root
		data.rootPos = data.bonepos and data.bonepos[root] or nil
		data.rootAng = data.bonerot and data.bonerot[root] or nil
	end

	local xform = ix.cinematic.timeline.ObjectXform(tl, obj.id)
	if (xform and !xform.muted and xform.keys and #xform.keys > 0) then
		local xpos, xang = ix.cinematic.timeline.EvalXform(xform, t)
		if (!data.pos) then
			data.pos = xpos
		end

		if (!data.ang) then
			data.ang = xang
		end
	end

	if (!data.pos and obj.pos) then
		data.pos = ix.cinematic.util.ToVector(obj.pos)
	end

	if (!data.ang and obj.ang) then
		data.ang = ix.cinematic.util.ToAngle(obj.ang)
	end

	return data
end

ix.cinematic.runtime.MAX_PARENT_DEPTH = 8

function ix.cinematic.runtime.ParentFrame(data)
	if (!data or !data.pos) then return nil end
	if (!data.rootPos and !data.rootAng) then return data.pos, data.ang or Angle() end

	return LocalToWorld(data.rootPos or Vector(), data.rootAng or Angle(),
		data.pos, data.ang or Angle())
end

function ix.cinematic.runtime.ResolveParented(tl, obj, t, ctx, seen, depth)
	local data = ix.cinematic.runtime.EvalLocal(tl, obj, t, ctx)
	if (!obj.parent or obj.parent == obj.id) then return data end

	seen = seen or {[obj.id] = true}
	depth = (depth or 0) + 1

	if (depth > ix.cinematic.runtime.MAX_PARENT_DEPTH or seen[obj.parent]) then return data end
	seen[obj.parent] = true

	local parent = ix.cinematic.timeline.GetObject(tl, obj.parent)
	if (!parent) then return data end

	local pdata = ix.cinematic.runtime.ResolveParented(tl, parent, t, ctx, seen, depth)
	local basePos, baseAng = ix.cinematic.runtime.ParentFrame(pdata)
	if (!basePos) then return data end

	local pos, ang = LocalToWorld(data.pos or Vector(), data.ang or Angle(), basePos, baseAng)
	data.pos, data.ang = pos, ang

	return data
end

function ix.cinematic.runtime.DrawnFrame(tl, obj, t, ctx)
	if (!ctx or !ctx.DrawnTransform or !obj) then return nil end

	local pos, ang = ctx.DrawnTransform(obj.id)
	if (!pos) then return nil end
	ang = ang or Angle()

	local data = ix.cinematic.runtime.EvalLocal(tl, obj, t, ctx)
	if (data and (data.rootPos or data.rootAng)) then
		pos, ang = LocalToWorld(data.rootPos or Vector(), data.rootAng or Angle(), pos, ang)
	end

	return pos, ang
end

function ix.cinematic.runtime.ParentSpace(tl, obj, t, ctx)
	if (!obj) then return nil end

	local drawnPos, drawnAng = ix.cinematic.runtime.DrawnFrame(tl, obj, t, ctx)
	if (drawnPos) then return {pos = drawnPos, ang = drawnAng} end

	local data = ix.cinematic.runtime.ResolveParented(tl, obj, t, ctx)
	local pos, ang = ix.cinematic.runtime.ParentFrame(data)
	if (!pos) then return nil end

	return {pos = pos, ang = ang or Angle()}
end

function ix.cinematic.runtime.EvalAllActors(tl, t, ctx)
	local anchor = ix.cinematic.runtime.AnchorFor(tl, ctx)
	local out = {}

	for _, obj in ipairs((tl and tl.objects) or {}) do
		if (obj.kind == "camera") then continue end

		local data = ix.cinematic.runtime.ResolveParented(tl, obj, t, ctx)

		if (anchor and data.pos) then
			data.pos, data.ang = ix.cinematic.runtime.ToWorld(anchor, data.pos, data.ang)
		end

		out[obj.id] = data
	end

	return out
end

function ix.cinematic.runtime.ApplyActor(ent, data)
	if (!IsValid(ent) or !data) then return end

	if (data.pos) then
		ent:SetPos(data.pos)
	end

	if (data.ang) then
		ent:SetAngles(data.ang)
	end

	if (ent.SetPoseParameter) then
		for name, value in pairs(data.pose) do
			ent:SetPoseParameter(name, value or 0)
		end

		for name, value in pairs(data.locomotion or {}) do
			ent:SetPoseParameter(name, value)
		end
	end

	if (ent.LookupBone) then
		for name, value in pairs(data.bonerot) do
			local b = ent:LookupBone(name)
			if (b and b >= 0) then
				ent:ManipulateBoneAngles(b, value)
			end
		end

		for name, value in pairs(data.bonepos) do
			local b = ent:LookupBone(name)
			if (b and b >= 0) then
				ent:ManipulateBonePosition(b, value)
			end
		end
	end

	if (ent.SetFlexWeight and ent.GetFlexIDByName) then
		for name, value in pairs(data.flex) do
			local id = ent:GetFlexIDByName(name)
			if (id) then
				ent:SetFlexWeight(id, value or 0)
			end
		end
	end
end

function ix.cinematic.runtime.Fingerprint(tl, t, ctx, states)
	local pos, ang, fov = ix.cinematic.runtime.EvalView(tl, t, ctx, states)
	local parts = {}

	if (pos) then
		parts[#parts + 1] = string.format("v %.4f %.4f %.4f %.4f %.4f %.4f %.4f",
			pos.x, pos.y, pos.z, ang and ang.p or 0, ang and ang.y or 0, ang and ang.r or 0, fov or 0)
	end

	local ids = {}
	for _, obj in ipairs((tl and tl.objects) or {}) do
		if (obj.kind != "camera") then
			ids[#ids + 1] = obj.id
		end
	end

	table.sort(ids)

	for _, id in ipairs(ids) do
		local a = ix.cinematic.runtime.EvalActor(tl, id, t)
		local names = {}

		for name in pairs(a.pose) do
			names[#names + 1] = "p:"..name
		end

		for name in pairs(a.bonerot) do
			names[#names + 1] = "r:"..name
		end

		for name in pairs(a.bonepos) do
			names[#names + 1] = "b:"..name
		end

		for name in pairs(a.flex) do
			names[#names + 1] = "f:"..name
		end

		table.sort(names)

		local chunk = {id}

		if (a.pos) then
			chunk[#chunk + 1] = string.format("%.4f %.4f %.4f", a.pos.x, a.pos.y, a.pos.z)
		end

		if (a.ang) then
			chunk[#chunk + 1] = string.format("%.4f %.4f %.4f", a.ang.p, a.ang.y, a.ang.r)
		end

		for _, key in ipairs(names) do
			local kind, name = key:sub(1, 1), key:sub(3)
			local value

			if (kind == "p") then
				value = string.format("%.4f", a.pose[name] or 0)
			elseif (kind == "f") then
				value = string.format("%.4f", a.flex[name] or 0)
			elseif (kind == "r") then
				local v = a.bonerot[name]
				value = string.format("%.4f %.4f %.4f", v.p, v.y, v.r)
			else
				local v = a.bonepos[name]
				value = string.format("%.4f %.4f %.4f", v.x, v.y, v.z)
			end
			chunk[#chunk + 1] = key.."="..value
		end
		parts[#parts + 1] = table.concat(chunk, " ")
	end

	return table.concat(parts, " | ")
end

ix.cinematic.runtime.ANCHOR_MODES = {"world", "player", "object"}

function ix.cinematic.runtime.NewAnchor(origin, angles)
	return {origin = origin or Vector(), angles = Angle(0, (angles and angles.y) or 0, 0)}
end

function ix.cinematic.runtime.AnchorFor(tl, ctx)
	local mode = (tl and tl.anchor) or "world"

	if (mode == "world") then return nil end

	if (mode == "object" and tl.anchorObject and ctx and ctx.ObjectTransform) then
		local pos, ang = ctx.ObjectTransform(tl.anchorObject)
		if (pos) then return ix.cinematic.runtime.NewAnchor(pos, ang) end

		return nil
	end

	return (ctx and ctx.anchor) or nil
end

function ix.cinematic.runtime.ToWorld(anchor, pos, ang)
	if (!anchor or !pos) then return pos, ang end

	local wp, wa = LocalToWorld(pos, ang or Angle(), anchor.origin, anchor.angles)

	return wp, (ang and wa or nil)
end

function ix.cinematic.runtime.ToLocal(anchor, pos, ang)
	if (!anchor or !pos) then return pos, ang end

	local lp, la = WorldToLocal(pos, ang or Angle(), anchor.origin, anchor.angles)

	return lp, (ang and la or nil)
end
