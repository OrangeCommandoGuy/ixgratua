ix.cinematic = ix.cinematic or {}

ix.cinematic.vcam = ix.cinematic.vcam or {}

ix.cinematic.vcam.VFRAME = 0.8

local DAMP_NEGLIGIBLE = math.log(0.01)

function ix.cinematic.vcam.Damp(initial, dampTime, dt)
	if (!dampTime or dampTime < 0.0001) then return initial end
	if (!dt or dt <= 0) then return 0 end
	return initial * (1 - math.exp(DAMP_NEGLIGIBLE * dt / dampTime))
end

function ix.cinematic.vcam.ViewTangents(fov, aspect, mode)
	local th = math.tan(math.rad(fov) * 0.5)
	if (mode == "renderview") then return th, th / aspect end
	local tv = th * 0.75
	return tv * aspect, tv
end

function ix.cinematic.vcam.ZoneCorrect(d, dead, soft)
	local s, ad = (d >= 0) and 1 or -1, math.abs(d)
	if (ad <= dead) then return 0, 0 end

	soft = math.max(soft, dead)

	return (math.min(ad, soft) - dead) * s, (ad > soft) and (ad - soft) * s or 0
end

function ix.cinematic.vcam.ComposeAimAt(origin, subject, sx, sy, fov, aspect, mode)
	local aim = (subject - origin):Angle()
	if ((sx == 0 or !sx) and (sy == 0 or !sy)) then return aim end

	local tanH, tanV = ix.cinematic.vcam.ViewTangents(fov or 75, aspect, mode)

	return Angle(
		aim.p + math.deg(math.atan((sy or 0) * ix.cinematic.vcam.VFRAME * tanV)),
		aim.y + math.deg(math.atan((sx or 0) * tanH)),
		aim.r
	)
end

function ix.cinematic.vcam.FitFov(origin, subject, fov, aspect, fovFit, radius, mode)
	if (!fovFit or fovFit <= 0 or !radius or radius <= 0) then return fov or 75 end
	local dist = (subject - origin):Length()
	if (dist <= 1) then return fov or 75 end
	local wantTanV = (radius / dist) / math.max(0.05, fovFit) / ix.cinematic.vcam.VFRAME
	local th = (mode == "renderview") and (wantTanV * aspect) or (wantTanV / 0.75)
	return math.Clamp(math.deg(math.atan(math.min(th, math.tan(math.rad(85))))) * 2, 5, 140)
end

function ix.cinematic.vcam.OffsetBasis(targetAng, camAng, mode)
	if (mode == "world") then
		return Vector(1, 0, 0), Vector(0, 1, 0), Vector(0, 0, 1)
	end

	if (mode == "worldup") then
		local a = Angle(0, (targetAng or angle_zero).y, 0)

		return a:Forward(), a:Right(), a:Up()
	end

	if (mode == "simple") then
		local a = Angle(0, (camAng or targetAng or angle_zero).y, 0)

		return a:Forward(), a:Right(), a:Up()
	end

	targetAng = targetAng or angle_zero

	return targetAng:Forward(), targetAng:Right(), targetAng:Up()
end

function ix.cinematic.vcam.OffsetToWorld(base, offset, targetAng, camAng, mode)
	if (!offset) then return base end
	local o = Vector(offset.x or 0, offset.y or 0, offset.z or 0)
	if (o.x == 0 and o.y == 0 and o.z == 0) then return base end
	local f, r, u = ix.cinematic.vcam.OffsetBasis(targetAng, camAng, mode)
	return base + f * o.x + r * o.y + u * o.z
end

function ix.cinematic.vcam.EdgeBlend(dStart, dEnd, blend, profile)
	if (!blend or blend <= 0) then return 1 end
	local w = math.min(math.Clamp(dStart / blend, 0, 1), math.Clamp(dEnd / blend, 0, 1))
	if (profile) then return ix.cinematic.timeline.BlendWeight(profile, w) end

	local ez = math.ease and math.ease.InOutSine
	return ez and ez(w) or w
end

function ix.cinematic.vcam.Normalize(clip)
	local dz = clip.deadZone or 0
	local fdm = clip.followDamping or 0.3
	local targets = {}

	if (clip.target and clip.target != "") then
		targets[1] = {
			object = clip.target,
			bone = clip.bone,
			screenX = clip.screenX or 0,
			screenY = clip.screenY or 0
		}
	end

	for _, tg in ipairs(clip.targets or {}) do
		if (tg.object and tg.object != "") then
			targets[#targets + 1] = {
				object = tg.object,
				bone = (tg.bone != "" and tg.bone) or nil,
				screenX = tg.screenX or 0,
				screenY = tg.screenY or 0
			}
		end
	end

	return {
		targets = targets,
		offset = clip.offset,
		offsetMode = clip.offsetMode or "local",
		follow = clip.follow or false,
		followOffset = clip.followOffset,
		followMode = clip.followMode or "local",
		followDamp = clip.followDamp or {x = fdm, y = fdm, z = fdm},
		followMinDist = clip.followMinDist or 64,
		lookBlend = (clip.lookBlend or 100) / 100,
		screenX = clip.screenX or 0,
		screenY = clip.screenY or 0,
		deadZoneW = clip.deadZoneW or dz,
		deadZoneH = clip.deadZoneH or dz,
		softZoneW = clip.softZoneW or 0,
		softZoneH = clip.softZoneH or 0,
		aimDamp = clip.aimDamp or 0,
		lookahead = clip.lookahead or 0,
		lookaheadSmooth = clip.lookaheadSmooth or 0,
		fovFit = clip.fovFit or 0
	}
end

function ix.cinematic.vcam.ComposeSolve(st, pos, aimPoint, sx, sy, deadW, deadH, softW, softH, fov, aspect, mode, aimDamp, dt)
	local desired = ix.cinematic.vcam.ComposeAimAt(pos, aimPoint, sx, sy, fov, aspect, mode)
	if (!st.hold) then
		st.hold = desired
		return desired
	end

	local tanH, tanV = ix.cinematic.vcam.ViewTangents(fov, aspect, mode)
	local softSpanW = (softW and softW > 0) and softW or 1
	local softSpanH = (softH and softH > 0) and softH or 1

	local deadXa = math.deg(math.atan((deadW or 0) * tanH))
	local softXa = math.deg(math.atan(math.max(softSpanW, deadW or 0) * tanH))
	local deadYa = math.deg(math.atan((deadH or 0) * ix.cinematic.vcam.VFRAME * tanV))
	local softYa = math.deg(math.atan(math.max(softSpanH, deadH or 0) * ix.cinematic.vcam.VFRAME * tanV))

	local softY, hardY = ix.cinematic.vcam.ZoneCorrect(math.AngleDifference(desired.y, st.hold.y), deadXa, softXa)
	local softP, hardP = ix.cinematic.vcam.ZoneCorrect(math.AngleDifference(desired.p, st.hold.p), deadYa, softYa)

	st.hold = Angle(
		st.hold.p + ix.cinematic.vcam.Damp(softP, aimDamp, dt) + hardP,
		st.hold.y + ix.cinematic.vcam.Damp(softY, aimDamp, dt) + hardY,
		desired.r
	)

	return st.hold
end

function ix.cinematic.vcam.GroupAimPoint(camPos, targets, fov, aspect, mode)
	local sum, n = Vector(), 0

	for _, tg in ipairs(targets) do
		local a = ix.cinematic.vcam.ComposeAimAt(camPos, tg.point, tg.sx or 0, tg.sy or 0, fov, aspect, mode)
		local wgt = tg.weight or 1
		sum = sum + a:Forward() * wgt
		n = n + wgt
	end

	if (n <= 0 or sum:LengthSqr() < 1e-6) then return targets[1] and targets[1].point end

	return camPos + sum:GetNormalized() * 256
end

local FOCUS_POINT_LIMIT = 1000000

local function PointCoordinate(value)
	return isnumber(value) and math.abs(value) <= FOCUS_POINT_LIMIT
end

function ix.cinematic.vcam.ValidFocusPoint(point)
	return istable(point) and PointCoordinate(point.x) and PointCoordinate(point.y) and PointCoordinate(point.z)
end

function ix.cinematic.vcam.ResolveClipTargets(clip, lookup)
	local list, primaryPos, primaryAng = {}, nil, nil

	local function Add(point, pos, ang, radius, sx, sy)
		if (!point) then return end

		list[#list + 1] = {
			point = point,
			sx = sx or 0,
			sy = sy or 0,
			radius = radius or 0
		}

		if (!primaryPos) then
			primaryPos, primaryAng = pos or point, ang
		end
	end

	if (ix.cinematic.vcam.ValidFocusPoint(clip.worldPoint)) then
		local point = clip.worldPoint
		Add(Vector(point.x, point.y, point.z), nil, nil, 0, clip.screenX, clip.screenY)
	elseif (clip.target and clip.target != "") then
		local point, pos, ang, radius = lookup(clip.target, clip.bone)
		local localPoint = clip.targetPoint
		if (ix.cinematic.vcam.ValidFocusPoint(localPoint)) then
			point = pos and ang and LocalToWorld(Vector(localPoint.x, localPoint.y, localPoint.z), Angle(), pos, ang)
		end

		Add(point, pos, ang, radius, clip.screenX, clip.screenY)
	end

	for _, tg in ipairs(clip.targets or {}) do
		if (!tg.object or tg.object == "") then continue end

		local point, pos, ang, radius = lookup(tg.object, (tg.bone != "" and tg.bone) or nil)
		Add(point, pos, ang, radius, tg.screenX, tg.screenY)
	end

	if (#list == 0) then return nil end

	local sum = Vector()

	for _, entry in ipairs(list) do
		sum = sum + entry.point
	end

	local centre = sum / #list

	local radius = 0
	for _, entry in ipairs(list) do
		radius = math.max(radius, centre:Distance(entry.point) + (entry.radius or 0))
	end

	return {
		aimBase = (#list == 1) and list[1].point or centre,
		targets = list,
		targetPos = primaryPos or centre,
		targetAng = primaryAng,
		radius = radius,
		count = #list
	}
end

function ix.cinematic.vcam.SolveOne(p, st)
	local clip = p.clip
	local pos, ang, fov = p.pos, p.ang, p.fov
	local aspect = (p.aspect and p.aspect > 0) and p.aspect or 1.777777
	local mode, dt, w = p.mode or "engine", p.dt or 0, p.w or 1

	if (clip.follow) then
		local f, r, u = ix.cinematic.vcam.OffsetBasis(p.targetAng, ang, clip.followMode)
		local o = clip.followOffset or {}
		local worldOffset = f * (o.x or 0) + r * (o.y or 0) + u * (o.z or 0)

		if (p.targets and #p.targets > 1 and worldOffset:LengthSqr() > 1e-4) then
			local radius = 0

			for _, tg in ipairs(p.targets) do
				radius = math.max(radius, tg.point:Distance(p.targetPos))
			end

			if (radius > 1) then
				local _, tanV = ix.cinematic.vcam.ViewTangents(fov, aspect, mode)
				local offLen = worldOffset:Length()
				local need = radius / math.max(0.01, tanV * 0.8)
				if (need > offLen) then
					worldOffset = worldOffset * (need / offLen)
				end
			end
		end

		local goal = p.targetPos + worldOffset
		local fp = st.followPos

		if (fp and dt > 0) then
			local zA = worldOffset
			if (zA:LengthSqr() < 1e-4) then
				zA = (ang and ang:Forward()) or Vector(1, 0, 0)
			else
				zA = zA:GetNormalized()
			end
			local xA = Vector(0, 0, 1):Cross(zA)
			if (xA:LengthSqr() < 1e-6) then
				xA = Vector(1, 0, 0)
			else
				xA = xA:GetNormalized()
			end

			local yA = zA:Cross(xA)
			local delta, fd = goal - fp, clip.followDamp or {}
			fp = fp + xA * ix.cinematic.vcam.Damp(delta:Dot(xA), fd.x, dt) +
					yA * ix.cinematic.vcam.Damp(delta:Dot(yA), fd.y, dt) +
					zA * ix.cinematic.vcam.Damp(delta:Dot(zA), fd.z, dt)
		else
			fp = goal
		end

		local minDist = clip.followMinDist or 0
		if (minDist > 0) then
			local away = fp - p.targetPos
			local d = away:Length()
			if (d < minDist) then
				local dir
				if (d > 0.001) then
					dir = away / d
				elseif (worldOffset:LengthSqr() > 1e-4) then
					dir = worldOffset:GetNormalized()
				else
					dir = pos - p.targetPos
					local pl = dir:Length()
					dir = (pl > 0.001) and (dir / pl) or ((ang and -ang:Forward()) or Vector(1, 0, 0))
				end
				fp = p.targetPos + dir * minDist
			end
		end

		st.followPos = fp
		pos = LerpVector(w, pos, fp)
	else
		st.followPos = nil
	end

	local aimPoint, sx, sy
	if (p.targets and #p.targets > 1) then
		aimPoint = ix.cinematic.vcam.GroupAimPoint(pos, p.targets, fov, aspect, mode) or p.aimBase
		sx, sy = 0, 0
	else
		aimPoint = ix.cinematic.vcam.OffsetToWorld(p.aimBase, clip.offset, p.targetAng, ang, clip.offsetMode)
		sx, sy = clip.screenX or 0, clip.screenY or 0
	end

	local aimSmooth = p.aimSmooth or 0
	if (aimSmooth > 0 and dt > 0 and st.smoothAim) then
		aimPoint = LerpVector(ix.cinematic.vcam.Damp(1, aimSmooth, dt), st.smoothAim, aimPoint)
	end
	st.smoothAim = (dt > 0) and aimPoint or nil

	if (clip.lookahead and clip.lookahead > 0 and dt > 0 and st.lastAim) then
		local vel = (aimPoint - st.lastAim) / dt
		local sm = clip.lookaheadSmooth or 0
		if (sm > 0) then
			st.smoothVel = st.smoothVel and LerpVector(ix.cinematic.vcam.Damp(1, sm, dt), st.smoothVel, vel) or vel
			vel = st.smoothVel
		end
		st.lastAim = aimPoint
		aimPoint = aimPoint + vel * clip.lookahead
	else
		st.lastAim = aimPoint

		if (dt <= 0) then
			st.smoothVel = nil
		end
	end

	local outFov = fov
	if (clip.fovFit and clip.fovFit > 0 and p.radius and p.radius > 0) then
		outFov = Lerp(w, fov, ix.cinematic.vcam.FitFov(pos, aimPoint, fov, aspect, clip.fovFit, p.radius, mode))
	end

	if (dt <= 0) then
		st.hold = nil
	end

	local aimAng = ix.cinematic.vcam.ComposeSolve(st, pos, aimPoint, sx, sy,
		clip.deadZoneW or 0, clip.deadZoneH or 0, clip.softZoneW or 0, clip.softZoneH or 0,
		outFov, aspect, mode, clip.aimDamp or 0, dt)

	local bf = w * (clip.lookBlend or 1)
	local outAng = ang and Angle(
		ang.p + math.AngleDifference(aimAng.p, ang.p) * bf,
		ang.y + math.AngleDifference(aimAng.y, ang.y) * bf,
		ang.r + math.AngleDifference(aimAng.r, ang.r) * bf) or aimAng

	return pos, outAng, outFov
end

local DEFAULT_BLEND = 0.6
local MIN_AIM_RELEASE = 0.18
local AIM_RELEASE_RATE = 80
local CUT_EPSILON = 0.000001

local function ActiveClips(tl, t, hardCut)
	local out = {}

	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.kind != "focus" or track.muted) then continue end

		for _, clip in ipairs(track.clips or {}) do
			local from = clip.t or 0
			local duration = clip.dur or 0
			local remaining = from + duration - t
			if (t < from or remaining <= 0) then continue end

			local blend = clip.blend or DEFAULT_BLEND
			local release = math.min(duration, blend > 0 and blend or DEFAULT_BLEND)
			if (blend <= 0 and hardCut and math.abs(from + duration - hardCut) <= CUT_EPSILON) then
				release = 0
			end

			local incoming = ix.cinematic.vcam.EdgeBlend(t - from, math.huge, blend, clip.blendCurve)
			if (incoming > 0) then
				out[#out + 1] = {
					clip = clip,
					incoming = incoming,
					remaining = remaining,
					release = release,
					order = #out + 1
				}
			end
		end
	end

	return out
end

local function ReleaseWeight(remaining, duration, profile)
	if (remaining >= duration) then return 1 end

	return ix.cinematic.timeline.BlendWeight(profile, remaining / duration)
end

local function AimRelease(release, base, aim)
	if (!base or !aim) then return release end

	local pitch = math.AngleDifference(aim.p, base.p)
	local yaw = math.AngleDifference(aim.y, base.y)
	local span = math.sqrt(pitch * pitch + yaw * yaw)
	return math.min(release, MIN_AIM_RELEASE + span / AIM_RELEASE_RATE)
end

function ix.cinematic.vcam.BlendAngle(from, to, weight)
	if (!from or !to) then return to or from end

	return Angle(
		from.p + math.AngleDifference(to.p, from.p) * weight,
		from.y + math.AngleDifference(to.y, from.y) * weight,
		from.r + math.AngleDifference(to.r, from.r) * weight
	)
end

function ix.cinematic.vcam.SolveFocus(clip, t, pos, ang, fov, ctx, state)
	local resolved = ctx.Resolve(clip, t)
	if (!resolved) then return end

	return ix.cinematic.vcam.SolveOne({
		clip = ix.cinematic.vcam.Normalize(clip),
		pos = pos,
		ang = ang,
		fov = fov,
		aimBase = resolved.aimBase,
		targets = resolved.targets,
		targetPos = resolved.targetPos,
		targetAng = resolved.targetAng,
		radius = resolved.radius,
		aspect = ctx.aspect,
		mode = ctx.mode,
		dt = ctx.dt,
		aimSmooth = ctx.aimSmooth
	}, state)
end

function ix.cinematic.vcam.SolveAll(tl, t, pos, ang, fov, ctx, states, hardCut)
	local active = ActiveClips(tl, t, hardCut)
	local live = {}
	states = states or {}
	table.sort(active, function(a, b)
		local startA, startB = a.clip.t or 0, b.clip.t or 0
		if (startA == startB) then return a.order < b.order end
		return startA < startB
	end)

	local mixPos, mixAng, mixFov = pos, ang, fov
	local sumBody, sumAim = 0, 0
	for _, entry in ipairs(active) do
		local clip = entry.clip
		local state = states[clip] or {}
		local cp, ca, cf = ix.cinematic.vcam.SolveFocus(clip, t, pos, ang, fov, ctx, state)
		if (!cp) then continue end

		live[clip], states[clip] = true, state
		local body = math.min(
			entry.incoming,
			ix.cinematic.vcam.EdgeBlend(math.huge, entry.remaining, entry.release, clip.blendCurve)
		)
		local aim = math.min(
			entry.incoming,
			ReleaseWeight(entry.remaining, AimRelease(entry.release, ang, ca), clip.blendCurve)
		)
		if (body > 0) then
			sumBody = sumBody + body
			mixPos = LerpVector(body / sumBody, mixPos, cp)
			mixFov = Lerp(body / sumBody, mixFov, cf)
		end

		sumAim = sumAim + aim
		mixAng = ix.cinematic.vcam.BlendAngle(mixAng, ca, aim / sumAim)
	end

	for clip in pairs(states) do
		if (!live[clip]) then states[clip] = nil end
	end

	if (sumBody == 0 and sumAim == 0) then return pos, ang, fov end

	return LerpVector(math.min(1, sumBody), pos, mixPos),
		ix.cinematic.vcam.BlendAngle(ang, mixAng, math.min(1, sumAim)),
		Lerp(math.min(1, sumBody), fov, mixFov)
end

function ix.cinematic.vcam.EngineRenderFov(fov, aspect)
	local h = (ix.cinematic.vcam.ViewTangents(fov, aspect, "engine"))
	return math.Clamp(math.deg(math.atan(h)) * 2, 1, 170)
end
