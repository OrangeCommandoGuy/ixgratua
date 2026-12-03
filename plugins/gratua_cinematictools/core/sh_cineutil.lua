ix.cinematic = ix.cinematic or {}

ix.cinematic.util = ix.cinematic.util or {}

function ix.cinematic.util.ToVector(v)
	if (isvector(v)) then return v end
	if (istable(v)) then return Vector(v.x or v[1] or 0, v.y or v[2] or 0, v.z or v[3] or 0) end
	return Vector(0, 0, 0)
end

function ix.cinematic.util.ToAngle(a)
	if (isangle(a)) then return a end
	if (istable(a)) then return Angle(a.p or a[1] or 0, a.y or a[2] or 0, a.r or a[3] or 0) end
	return Angle(0, 0, 0)
end

function ix.cinematic.util.ToColor(c)
	if (IsColor(c)) then return c end
	if (istable(c)) then return Color(c.r or c[1] or 0, c.g or c[2] or 0, c.b or c[3] or 0, c.a or c[4] or 255) end
	return Color(0, 0, 0, 255)
end

function ix.cinematic.util.FromVector(vec) return {x = vec.x, y = vec.y, z = vec.z} end
function ix.cinematic.util.FromAngle(ang) return {p = ang.p, y = ang.y, r = ang.r} end

function ix.cinematic.util.LerpAngleShort(frac, a, b)
	return Angle(
		a.p + math.AngleDifference(b.p, a.p) * frac,
		a.y + math.AngleDifference(b.y, a.y) * frac,
		a.r + math.AngleDifference(b.r, a.r) * frac
	)
end

function ix.cinematic.util.ResolveAimBase(ent, bone, fallback)
	if (IsValid(ent) and bone and bone != "" and ent.LookupBone) then
		if (ent.SetupBones) then
			ent:SetupBones()
		end

		local index = ent:LookupBone(bone)
		if (index and index >= 0) then
			local matrix = ent:GetBoneMatrix(index)
			local point = (matrix and matrix:GetTranslation()) or ent:GetBonePosition(index)
			if (point and !point:IsZero()) then return point end
		end
	end

	if (IsValid(ent)) then
		local mn, mx = ent:GetRenderBounds()
		return ent:LocalToWorld((mn + mx) * 0.5)
	end

	return fallback
end

function ix.cinematic.util.ApplyEase(easeName, frac)
	if (!easeName) then return frac end

	local fn = math.ease and math.ease[easeName]
	return fn and fn(frac) or frac
end

function ix.cinematic.util.FindSegment(keys, t)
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

local function InterpValue(kind, av, bv, frac)
	if (kind == "vector") then
		return LerpVector(frac, ix.cinematic.util.ToVector(av), ix.cinematic.util.ToVector(bv))
	elseif (kind == "angle") then
		return ix.cinematic.util.LerpAngleShort(frac, ix.cinematic.util.ToAngle(av), ix.cinematic.util.ToAngle(bv))
	end

	return Lerp(frac, tonumber(av) or 0, tonumber(bv) or 0)
end

function ix.cinematic.util.SampleTrack(track, t)
	local keys = track and track.keys
	if (!keys or #keys == 0) then return nil end

	local iA, iB, frac = ix.cinematic.util.FindSegment(keys, t)
	if (!iA) then return nil end

	local a, b = keys[iA], keys[iB]
	if (iA == iB) then return InterpValue(track.kind, a.v, a.v, 0) end

	return InterpValue(track.kind, a.v, b.v, ix.cinematic.util.ApplyEase(b.ease, frac))
end

function ix.cinematic.util.ApplyActorTrack(ent, channel, name, kind, value)
	if (!IsValid(ent) or value == nil) then return end

	if (channel == "pose") then
		if (ent.SetPoseParameter) then
			ent:SetPoseParameter(name, tonumber(value) or 0)
		end
	elseif (channel == "bonerot" and ent.LookupBone) then
		local b = ent:LookupBone(name)
		if (b and b >= 0) then
			ent:ManipulateBoneAngles(b, ix.cinematic.util.ToAngle(value))
		end
	elseif (channel == "bonepos" and ent.LookupBone) then
		local b = ent:LookupBone(name)
		if (b and b >= 0) then
			ent:ManipulateBonePosition(b, ix.cinematic.util.ToVector(value))
		end
	end
end

function ix.cinematic.util.ResolveTargets(targets, fallback, resolve, getPoint, getPos)
	local out, sum = {}, Vector()

	for _, tg in ipairs(targets or {}) do
		local ref = resolve(tg.entityRef)
		if (ref) then
			out[#out + 1] = {
				point = getPoint(ref, tg.bone),
				sx = tg.screenX,
				sy = tg.screenY,
				ref = ref
			}
			sum = sum + getPos(ref)
		end
	end

	if (#out == 0 and fallback) then
		local ref = resolve(fallback.entityRef)
		if (ref) then
			out[1] = {
				point = getPoint(ref, fallback.bone),
				sx = fallback.screenX,
				sy = fallback.screenY,
				ref = ref
			}
			sum = getPos(ref)
		end
	end

	return out, sum
end
