ix.cinematic = ix.cinematic or {}

ix.cinematic.motion = ix.cinematic.motion or {}

ix.cinematic.motion.EPS = 1 / 32
ix.cinematic.motion.MIN_SPEED = 1
ix.cinematic.motion.SCAN_STEPS = 24

function ix.cinematic.motion.Velocity(sample, t)
	local e = ix.cinematic.motion.EPS
	local a, b = sample(t - e), sample(t + e)
	if (!a or !b) then return Vector() end

	return (b - a) / (2 * e)
end

ix.cinematic.motion.SCAN_GROWTH = 1.6
ix.cinematic.motion.REFINE_STEPS = 12

local function Moving(sample, t)
	return ix.cinematic.motion.Velocity(sample, t):Length2D() > ix.cinematic.motion.MIN_SPEED
end

local function Refine(sample, t, dir, hi)
	local lo = 0
	for _ = 1, ix.cinematic.motion.REFINE_STEPS do
		local mid = (lo + hi) * 0.5
		if (Moving(sample, t + dir * mid)) then
			hi = mid
		else
			lo = mid
		end
	end

	return ix.cinematic.motion.Velocity(sample, t + dir * hi)
end

function ix.cinematic.motion.Heading(sample, t)
	local vel = ix.cinematic.motion.Velocity(sample, t)
	if (vel:Length2D() > ix.cinematic.motion.MIN_SPEED) then return Angle(0, vel:Angle().y, 0), vel end

	local step = ix.cinematic.motion.EPS
	for _ = 1, ix.cinematic.motion.SCAN_STEPS do
		if (Moving(sample, t - step)) then
			return Angle(0, Refine(sample, t, -1, step):Angle().y, 0), vel
		end

		if (Moving(sample, t + step)) then
			return Angle(0, Refine(sample, t, 1, step):Angle().y, 0), vel
		end

		step = step * ix.cinematic.motion.SCAN_GROWTH
	end

	return nil, vel
end

function ix.cinematic.motion.Locomotion(vel, facing)
	facing = facing or Angle()
	local fwd, right = facing:Forward(), facing:Right()
	local speed = vel:Length2D()

	return {
		move_x = fwd:Dot(vel),
		move_y = right:Dot(vel),
		move_yaw = (speed > ix.cinematic.motion.MIN_SPEED) and math.NormalizeAngle(vel:Angle().y - facing.y) or 0,
		move_scale = math.Clamp(speed / 100, 0, 1)
	}
end

function ix.cinematic.motion.Solve(posSample, angSample, t)
	local pos = posSample and posSample(t) or nil
	if (!pos) then return nil end

	local ang = angSample and angSample(t) or nil
	local vel = ix.cinematic.motion.Velocity(posSample, t)
	if (!ang) then
		ang = (ix.cinematic.motion.Heading(posSample, t))
	end

	return pos, ang, vel, ix.cinematic.motion.Locomotion(vel, ang)
end

function ix.cinematic.motion.Apply(ent, pos, ang, pose)
	if (!IsValid(ent) or !pos) then return end

	ent:SetPos(pos)

	if (ang) then
		ent:SetAngles(ang)
	end

	if (pose and ent.SetPoseParameter) then
		for name, value in pairs(pose) do
			ent:SetPoseParameter(name, value)
		end
	end
end

function ix.cinematic.motion.PosSampler(track, field)
	if (!track or !track.keys or #track.keys == 0) then return nil end
	field = field or "pos"
	return function(t) return ix.cinematic.timeline.EvalVectorField(track.keys, t, field) end
end

function ix.cinematic.motion.AngSampler(track, field)
	if (!track or !track.keys or #track.keys == 0) then return nil end
	field = field or "ang"
	return function(t) return ix.cinematic.timeline.EvalAngleField(track.keys, t, field) end
end

function ix.cinematic.motion.SolveTrack(posTrack, angTrack, t)
	return ix.cinematic.motion.Solve(
		ix.cinematic.motion.PosSampler(posTrack, "pos"),
		ix.cinematic.motion.AngSampler(angTrack, "ang"),
		t
	)
end
