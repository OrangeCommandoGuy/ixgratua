local IsValid = IsValid
local Vector = Vector
local Angle = Angle
local LerpVector = LerpVector
local LerpAngle = LerpAngle
local util_TraceHull = util.TraceHull
local math_Clamp = math.Clamp
local math_deg = math.deg
local math_asin = math.asin
local math_max = math.max
local math_exp = math.exp
local FrameTime = FrameTime
local FrameNumber = FrameNumber

local HIP_HEIGHT = 30
local CALF_LEN = 17
local TOE_OFFSET = 8

local MINS = Vector(-3, -3, 0)
local MAXS = Vector(3, 3, 5)
local ZERO = Angle(0, 0, 0)
local ZERO_POS = Vector(0, 0, 0)

local ground = CreateClientConVar(
	"euphoria_footik_ground",
	"45",
	true,
	false,
	"Foot IK: how far (units) a foot reaches for the ground beneath it."
)
local smoothing = CreateClientConVar(
	"euphoria_footik_smoothing",
	"17",
	true,
	false,
	"Foot IK: response rate (higher = snappier, lower = smoother)."
)
local lean = CreateClientConVar(
	"euphoria_footik_lean",
	"0",
	true,
	false,
	"Foot IK: lean the body a little into lateral movement."
)

local LEG_BONES = {
	"ValveBiped.Bip01_L_Thigh",
	"ValveBiped.Bip01_L_Calf",
	"ValveBiped.Bip01_L_Foot",
	"ValveBiped.Bip01_R_Thigh",
	"ValveBiped.Bip01_R_Calf",
	"ValveBiped.Bip01_R_Foot"
}

local function LegBones(ply)
	local cache = ply.ixFootIKBones

	if (cache and cache.model == ply:GetModel()) then
		return cache.valid and cache or nil
	end

	cache = {model = ply:GetModel(), valid = true}

	for i = 1, 6 do
		local idx = ply:LookupBone(LEG_BONES[i])

		if (!idx) then
			cache.valid = false
			break
		end

		cache[i] = idx
	end

	ply.ixFootIKBones = cache

	return cache.valid and cache or nil
end

local function CanIK(ply)
	return !ply:InVehicle()
end

function ix.euphoria.SolveFootIK(bOnGround, lHit, lFrac, rHit, rFrac, dist)
	local lDist = (bOnGround and lHit) and lFrac * dist or HIP_HEIGHT
	local rDist = (bOnGround and rHit) and rFrac * dist or HIP_HEIGHT

	local maxDist = math_max(math_max(rDist, lDist) - HIP_HEIGHT, 0)

	local lAlpha = -math_deg(math_asin(math_Clamp((lDist - maxDist - HIP_HEIGHT) / CALF_LEN, -1, 1)))
	local rAlpha = -math_deg(math_asin(math_Clamp((rDist - maxDist - HIP_HEIGHT) / CALF_LEN, -1, 1)))

	return maxDist, lAlpha, rAlpha
end

local function Reset(ply, b)
	if (ply.ixFootIKReset) then return end

	ply:ManipulateBonePosition(0, ZERO_POS)
	ply:ManipulateBoneAngles(0, ZERO)

	for i = 1, 6 do
		ply:ManipulateBoneAngles(b[i], ZERO)
	end

	ply.ixFootIKReset = true
end

hook.Add("PostPlayerDraw", "ixEuphoriaFootIK", function(ply)
	if (!IsValid(ply)) then return end

	local frame = FrameNumber()
	if (ply.ixFootIKFrame == frame) then return end
	ply.ixFootIKFrame = frame

	local b = LegBones(ply)
	if (!b) then return end

	local lThigh, lCalf, lFoot, rThigh, rCalf, rFoot = b[1], b[2], b[3], b[4], b[5], b[6]

	if (!(ix.config.Get("euphoriaEnabled", true) and ix.config.Get("euphoriaFootIK", true) and CanIK(ply))) then
		Reset(ply, b)
		return
	end

	ply.ixFootIKReset = false

	local r = ply.ixFootIK

	if (!r) then
		r = {
			basePos = Vector(),
			baseAng = Angle(),
			lThigh = Angle(),
			rThigh = Angle(),
			lCalf = Angle(),
			rCalf = Angle(),
			lFoot = Angle(),
			rFoot = Angle()
		}
		ply.ixFootIK = r
	end

	local tBasePos, tBaseAng = ZERO_POS, ZERO
	local tLThigh, tRThigh, tLCalf, tRCalf, tLFoot, tRFoot = ZERO, ZERO, ZERO, ZERO, ZERO, ZERO

	local lFootPos, lFootAng = ply:GetBonePosition(lFoot)
	local rFootPos, rFootAng = ply:GetBonePosition(rFoot)

	if (lFootPos and rFootPos and lFootAng and rFootAng) then
		local dist = ground:GetFloat()
		local drop = Vector(0, 0, dist)
		local top = ply:GetPos().z + HIP_HEIGHT

		local lFwd = lFootAng:Forward()
		lFwd.z = 0
		lFwd:Normalize()
		local rFwd = rFootAng:Forward()
		rFwd.z = 0
		rFwd:Normalize()

		local function Trace(x, y)
			local s = Vector(x, y, top)

			return util_TraceHull({
				start = s,
				endpos = s - drop,
				mins = MINS,
				maxs = MAXS,
				filter = ply
			})
		end

		local lLeg = Trace(lFootPos.x, lFootPos.y)
		local rLeg = Trace(rFootPos.x, rFootPos.y)
		local lToe = Trace(lFootPos.x + lFwd.x * TOE_OFFSET, lFootPos.y + lFwd.y * TOE_OFFSET)
		local rToe = Trace(rFootPos.x + rFwd.x * TOE_OFFSET, rFootPos.y + rFwd.y * TOE_OFFSET)

		if (lLeg.Hit or rLeg.Hit) then
			local maxDist, lAlpha, rAlpha = ix.euphoria.SolveFootIK(
				ply:OnGround(),
				lLeg.Hit,
				lLeg.Fraction,
				rLeg.Hit,
				rLeg.Fraction,
				dist
			)

			tBasePos = Vector(0, 0, -maxDist)

			tLCalf = Angle(0, lAlpha, 0)
			tLThigh = Angle(0, -lAlpha, 0)
			tRCalf = Angle(0, rAlpha, 0)
			tRThigh = Angle(0, -rAlpha, 0)

			if (lLeg.Hit and lToe.Hit) then
				tLFoot = Angle(0, (lToe.HitPos - lLeg.HitPos):Angle().p, 0)
			end

			if (rLeg.Hit and rToe.Hit) then
				tRFoot = Angle(0, (rToe.HitPos - rLeg.HitPos):Angle().p, 0)
			end
		end

		if (lean:GetBool()) then
			local side = ply:GetVelocity():Dot(ply:GetAimVector():Angle():Right())
			tBaseAng = Angle(0, math_Clamp(side / 20, -4, 4), 0)
		end
	end

	local t = 1 - math_exp(-FrameTime() * smoothing:GetFloat())
	r.basePos = LerpVector(t, r.basePos, tBasePos)
	r.baseAng = LerpAngle(t, r.baseAng, tBaseAng)
	r.lThigh = LerpAngle(t, r.lThigh, tLThigh)
	r.rThigh = LerpAngle(t, r.rThigh, tRThigh)
	r.lCalf = LerpAngle(t, r.lCalf, tLCalf)
	r.rCalf = LerpAngle(t, r.rCalf, tRCalf)
	r.lFoot = LerpAngle(t, r.lFoot, tLFoot)
	r.rFoot = LerpAngle(t, r.rFoot, tRFoot)

	ply:ManipulateBonePosition(0, r.basePos)
	ply:ManipulateBoneAngles(0, r.baseAng)
	ply:ManipulateBoneAngles(lThigh, r.lThigh)
	ply:ManipulateBoneAngles(rThigh, r.rThigh)
	ply:ManipulateBoneAngles(lCalf, r.lCalf)
	ply:ManipulateBoneAngles(rCalf, r.rCalf)
	ply:ManipulateBoneAngles(lFoot, r.lFoot)
	ply:ManipulateBoneAngles(rFoot, r.rFoot)
end)
