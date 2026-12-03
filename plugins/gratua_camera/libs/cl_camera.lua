local ix = ix
local math = math
local Lerp = Lerp
local LerpVector = LerpVector
local LerpAngle = LerpAngle
local Vector = Vector
local Angle = Angle
local FrameTime = FrameTime
local FrameNumber = FrameNumber
local RealTime = RealTime
local Entity = Entity
local IsValid = IsValid
local setmetatable = setmetatable
local getmetatable = getmetatable
local ipairs = ipairs

ix.camera = ix.camera or {}
ix.camera.stages = ix.camera.stages or {}

local LN001 = math.log(0.01)

function ix.camera.DampFrac(settle, dt)
	if (settle <= 0 or dt <= 0) then return 1 end
	return 1 - math.exp(LN001 * dt / settle)
end

function ix.camera.Damp(cur, goal, settle, dt)
	return Lerp(ix.camera.DampFrac(settle, dt), cur, goal)
end

function ix.camera.DampVector(cur, goal, settle, dt)
	return LerpVector(ix.camera.DampFrac(settle, dt), cur, goal)
end

function ix.camera.DampAngle(cur, goal, settle, dt)
	return LerpAngle(ix.camera.DampFrac(settle, dt), cur, goal)
end

local function SmoothDampScalar(cur, goal, vel, smoothTime, maxSpeed, dt)
	smoothTime = math.max(0.0001, smoothTime)
	if (dt <= 0) then return cur, vel end

	local omega = 2 / smoothTime
	local x = omega * dt
	local expf = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)

	local maxChange = (maxSpeed or 1e9) * smoothTime
	local change = math.Clamp(cur - goal, -maxChange, maxChange)
	local retarget = cur - change

	local temp = (vel + omega * change) * dt
	vel = (vel - omega * temp) * expf
	local out = retarget + (change + temp) * expf

	if ((goal - cur > 0) == (out > goal)) then
		out = goal
		vel = (out - goal) / dt
	end

	return out, vel
end

function ix.camera.SmoothDampVector(cur, goal, vel, smoothTime, maxSpeed, dt)
	vel = vel or Vector(0, 0, 0)

	local x, vx = SmoothDampScalar(cur.x, goal.x, vel.x, smoothTime, maxSpeed, dt)
	local y, vy = SmoothDampScalar(cur.y, goal.y, vel.y, smoothTime, maxSpeed, dt)
	local z, vz = SmoothDampScalar(cur.z, goal.z, vel.z, smoothTime, maxSpeed, dt)

	return Vector(x, y, z), Vector(vx, vy, vz)
end

function ix.camera.SmoothDampAngle(cur, goal, vel, smoothTime, maxSpeed, dt)
	vel = vel or Angle(0, 0, 0)

	local gp = cur.p + math.NormalizeAngle(goal.p - cur.p)
	local gy = cur.y + math.NormalizeAngle(goal.y - cur.y)
	local gr = cur.r + math.NormalizeAngle(goal.r - cur.r)

	local p, vp = SmoothDampScalar(cur.p, gp, vel.p, smoothTime, maxSpeed, dt)
	local y, vy = SmoothDampScalar(cur.y, gy, vel.y, smoothTime, maxSpeed, dt)
	local r, vr = SmoothDampScalar(cur.r, gr, vel.r, smoothTime, maxSpeed, dt)

	return Angle(math.NormalizeAngle(p), math.NormalizeAngle(y), math.NormalizeAngle(r)), Angle(vp, vy, vr)
end

function ix.camera.Ease(t)
	t = math.Clamp(t, 0, 1)

	return -(math.cos(math.pi * t) - 1) * 0.5
end

local function Catmull(p0, p1, p2, p3, t, axis)
	local a, b, c, d = p0[axis], p1[axis], p2[axis], p3[axis]
	local t2 = t * t
	local t3 = t2 * t

	return 0.5 * ((2 * b)
		+ (-a + c) * t
		+ (2 * a - 5 * b + 4 * c - d) * t2
		+ (-a + 3 * b - 3 * c + d) * t3)
end

function ix.camera.SamplePath(points, u, bLoop)
	local n = #points
	if (n == 0) then return Vector(0, 0, 0) end
	if (n == 1) then return points[1] end

	local segCount = bLoop and n or (n - 1)
	local seg, t

	if (bLoop) then
		u = u % 1

		if (u < 0) then
			u = u + 1
		end

		local scaled = u * segCount
		seg = math.floor(scaled)
		t = scaled - seg
	else
		u = math.Clamp(u, 0, 1)
		local scaled = u * segCount
		seg = math.floor(scaled)

		if (seg >= segCount) then
			seg = segCount - 1
			t = 1
		else
			t = scaled - seg
		end
	end

	local function Idx(i)
		if (bLoop) then return (i % n + n) % n + 1 end

		return math.Clamp(i, 0, n - 1) + 1
	end

	local p0 = points[Idx(seg - 1)]
	local p1 = points[Idx(seg)]
	local p2 = points[Idx(seg + 1)]
	local p3 = points[Idx(seg + 2)]

	return Vector(
		Catmull(p0, p1, p2, p3, t, "x"),
		Catmull(p0, p1, p2, p3, t, "y"),
		Catmull(p0, p1, p2, p3, t, "z")
	)
end

function ix.camera.GetViewTarget(client)
	local fallover = Entity(client:GetLocalVar("ragdoll", 0))
	local death = client.GetRagdollEntity and client:GetRagdollEntity()
	local ragdoll = IsValid(death) and death or fallover

	if (!client:Alive() and IsValid(ragdoll)) then return ragdoll, true end
	if (IsValid(fallover)) then return fallover, true end

	return client, false
end

function ix.camera.IsMeleeWeapon(weapon)
	if (!IsValid(weapon)) then return false end

	return weapon.gratuaMelee == true or weapon.Melee == true
end

function ix.camera.RegisterStage(name, tbl)
	tbl = tbl or {}
	tbl.name = name
	setmetatable(tbl, ix.meta.cameraStage)

	local previous = ix.camera.stages[name]
	ix.camera.stages[name] = tbl

	local rig = ix.camera.activeRig

	if (previous and rig and rig.stages) then
		for i = 1, #rig.stages do
			if (rig.stages[i] == previous) then
				rig.stages[i] = tbl
			end
		end
	end

	return tbl
end

function ix.camera.GetStage(name)
	return ix.camera.stages[name]
end

local DEFAULTS = {
	baseFOV            = 75 * 0.9,
	shoulderUp         = 0,

	bonePelvis         = 0.75,
	boneSpine          = 0.15,
	boneHead           = 0.10,
	skeletonHeight     = 12,
	skeletonSway       = 1,
	skeletonRest       = 0.45,
	skeletonSmooth     = 0.06,
	skeletonLean       = 0.15,
	skeletonLeanYaw    = 0.08,
	skeletonLeanMax    = 4,

	followHeight       = 56,
	settleFollow       = 0.08,

	sprintAdditionalFOV = 8,
	settleSprint       = 0.28,

	adsDistance        = 45,
	adsScreenX         = 0.6,
	adsUp              = 6,
	settleADS          = 0.3,

	ragdollDistance    = 90,
	settleRagdoll      = 0.35,

	fpEnterDist        = 16,
	fpExitDist         = 30,
	fpHideAt           = 0.35,
	settleFP           = 0.18,

	settleShoulder     = 0.35,
	settleBoomOut      = 0.25,
	pitchUpLift        = 0.25,
	traceMins          = Vector(-8, -8, -8),
	traceMaxs          = Vector(8, 8, 8)
}

ix.camera.DEFAULT_SETTINGS = ix.camera.DEFAULT_SETTINGS or {}

for k, v in pairs(DEFAULTS) do
	ix.camera.DEFAULT_SETTINGS[k] = v
end

function ix.camera.BindSettings(rig)
	return rig:BindSettings()
end

function ix.camera.NewRig(stageNames, settings)
	return ix.meta.cameraRig:New(stageNames, settings)
end
