local ix = ix
local math = math
local Lerp = Lerp
local LerpVector = LerpVector
local Vector = Vector
local Angle = Angle
local util = util
local IsValid = IsValid
local pairs = pairs
local vector_up = vector_up
local angle_zero = angle_zero
local WorldToLocal = WorldToLocal
local LocalToWorld = LocalToWorld

local BONE_SLOTS = {
	root   = {"ValveBiped.Bip01", "Bip01", "root"},
	pelvis = {"ValveBiped.Bip01_Pelvis", "Bip01_Pelvis", "pelvis"},
	spine  = {
		"ValveBiped.Bip01_Spine2",
		"ValveBiped.Bip01_Spine1",
		"ValveBiped.Bip01_Spine",
		"Bip01_Spine2",
		"spine_2"
	},
	head   = {"ValveBiped.Bip01_Head1", "ValveBiped.Bip01_Neck1", "Bip01_Head1", "head"}
}

ix.camera.boneCache = ix.camera.boneCache or {}

function ix.camera.ResolveBones(owner)
	local model = owner:GetModel()
	if (!model) then return end

	local cached = ix.camera.boneCache[model]
	if (cached) then return cached end

	local entry = {}

	for slot, candidates in pairs(BONE_SLOTS) do
		for i = 1, #candidates do
			local index = owner:LookupBone(candidates[i])

			if (index) then
				entry[slot] = index
				break
			end
		end
	end

	if (entry.pelvis) then
		ix.camera.boneCache[model] = entry
	end

	return entry
end

local function Finite3(a, b, c)
	return a == a and b == b and c == c
		and math.abs(a) < 1e9 and math.abs(b) < 1e9 and math.abs(c) < 1e9
end

local function BoneTransform(owner, index)
	if (!index) then return end

	local matrix = owner:GetBoneMatrix(index)
	if (!matrix) then return end

	local pos, ang = matrix:GetTranslation(), matrix:GetAngles()

	if (!Finite3(pos.x, pos.y, pos.z) or !Finite3(ang.p, ang.y, ang.r)) then return end

	return pos, ang
end

local function LocalBone(owner, index, rootPos, rootAng)
	local pos, ang = BoneTransform(owner, index)
	if (!pos) then return end

	return WorldToLocal(pos, ang or angle_zero, rootPos, rootAng)
end

ix.camera.RegisterStage("skeleton", {
	Apply = function(self, rig, state, frame)
		local owner = state.viewTarget or state.client
		local s = rig.settings

		state.bSkeletal = false

		local bones = ix.camera.ResolveBones(owner)
		if (!bones or !bones.pelvis) then return end

		local rootPos, rootAng = BoneTransform(owner, bones.root or bones.pelvis)
		if (!rootPos or !rootAng) then return end

		local pelvisPos, pelvisAng = LocalBone(owner, bones.pelvis, rootPos, rootAng)
		if (!pelvisPos or !pelvisAng) then return end

		local spinePos, spineAng = LocalBone(owner, bones.spine, rootPos, rootAng)
		local headPos, headAng = LocalBone(owner, bones.head, rootPos, rootAng)

		local wPelvis = s.bonePelvis
		local wSpine = spinePos and s.boneSpine or 0
		local wHead = headPos and s.boneHead or 0
		local total = wPelvis + wSpine + wHead

		if (total <= 0) then return end

		local fPelvis, fSpine, fHead = wPelvis / total, wSpine / total, wHead / total

		local px = pelvisPos.x * fPelvis
		local py = pelvisPos.y * fPelvis
		local pz = pelvisPos.z * fPelvis

		if (fSpine > 0) then
			px = px + spinePos.x * fSpine
			py = py + spinePos.y * fSpine
			pz = pz + spinePos.z * fSpine
		end

		if (fHead > 0) then
			px = px + headPos.x * fHead
			py = py + headPos.y * fHead
			pz = pz + headPos.z * fHead
		end

		local ap, ay, ar = pelvisAng.p, pelvisAng.y, pelvisAng.r

		if (fSpine > 0) then
			ap = ap + math.NormalizeAngle(spineAng.p - pelvisAng.p) * fSpine
			ay = ay + math.NormalizeAngle(spineAng.y - pelvisAng.y) * fSpine
			ar = ar + math.NormalizeAngle(spineAng.r - pelvisAng.r) * fSpine
		end

		if (fHead > 0) then
			ap = ap + math.NormalizeAngle(headAng.p - pelvisAng.p) * fHead
			ay = ay + math.NormalizeAngle(headAng.y - pelvisAng.y) * fHead
			ar = ar + math.NormalizeAngle(headAng.r - pelvisAng.r) * fHead
		end

		local bonePos = rig.boneLocal or Vector()
		bonePos.x, bonePos.y, bonePos.z = px, py, pz
		rig.boneLocal = bonePos

		local refAngles = owner.GetRenderAngles and owner:GetRenderAngles() or owner:GetAngles()
		local refAng = rig.boneRefAng or Angle()
		refAng.p, refAng.y, refAng.r = 0, refAngles.y, 0
		rig.boneRefAng = refAng

		local refPos = owner:GetPos()
		rig.boneRefPos = refPos

		local worldBlend = LocalToWorld(bonePos, angle_zero, rootPos, rootAng)
		local sanity = 256 * math.max(state.scale, 1)

		if (!Finite3(worldBlend.x, worldBlend.y, worldBlend.z)
			or worldBlend:DistToSqr(refPos) > sanity * sanity) then
			rig.boneRestOffset = nil
			rig.boneSmoothed = nil
			rig.boneSmoothVel = nil

			return
		end

		bonePos = WorldToLocal(worldBlend, angle_zero, refPos, refAng)
		px, py, pz = bonePos.x, bonePos.y, bonePos.z
		rig.boneOffset = bonePos

		local restPos = rig.boneRestOffset
		local bSnap = !restPos or restPos:DistToSqr(bonePos) > 128 * 128

		if (bSnap) then
			restPos = Vector(px, py, pz)
		else
			restPos = ix.camera.DampVector(restPos, bonePos, s.skeletonRest, state.ft)
		end

		rig.boneRestOffset = restPos

		local restAng = rig.boneRestAng

		if (!restAng) then
			restAng = Angle(ap, ay, ar)
		else
			local frac = ix.camera.DampFrac(s.skeletonRest, state.ft)
			restAng.p = math.NormalizeAngle(restAng.p + math.NormalizeAngle(ap - restAng.p) * frac)
			restAng.y = math.NormalizeAngle(restAng.y + math.NormalizeAngle(ay - restAng.y) * frac)
			restAng.r = math.NormalizeAngle(restAng.r + math.NormalizeAngle(ar - restAng.r) * frac)
		end

		rig.boneRestAng = restAng

		local localAnchor = rig.boneOffsetAnchor or Vector()
		localAnchor.x = restPos.x + (px - restPos.x) * s.skeletonSway
		localAnchor.y = restPos.y + (py - restPos.y) * s.skeletonSway
		localAnchor.z = restPos.z + (pz - restPos.z) * s.skeletonSway
		rig.boneOffsetAnchor = localAnchor

		local smoothed = rig.boneSmoothed
		local smoothTime = s.skeletonSmooth

		if (!smoothed or bSnap or smoothTime <= 0) then
			smoothed = Vector(localAnchor.x, localAnchor.y, localAnchor.z)
			rig.boneSmoothVel = nil
		else
			smoothed, rig.boneSmoothVel = ix.camera.SmoothDampVector(smoothed, localAnchor,
				rig.boneSmoothVel, smoothTime, nil, state.ft)
		end

		rig.boneSmoothed = smoothed
		rig.boneAnchor = LocalToWorld(smoothed, angle_zero, refPos, refAng)

		local cap = s.skeletonLeanMax
		local lean = rig.boneLean or Angle()
		lean.p = math.Clamp(math.NormalizeAngle(ap - restAng.p) * s.skeletonLean, -cap, cap)
		lean.y = math.Clamp(math.NormalizeAngle(ay - restAng.y) * s.skeletonLeanYaw, -cap, cap)
		lean.r = math.Clamp(math.NormalizeAngle(ar - restAng.r) * s.skeletonLean, -cap, cap)
		rig.boneLean = lean

		state.bSkeletal = true
		state.boneAnchor = rig.boneAnchor
		state.boneLean = lean
		state.boneRoot = rootPos
	end
})

ix.camera.RegisterStage("lens", {
	Apply = function(self, rig, state, frame)
		frame.fov = rig.baseFOV + rig.settings.sprintAdditionalFOV * rig.sprintFactor
	end
})

ix.camera.RegisterStage("anchor", {
	Apply = function(self, rig, state, frame)
		local s = rig.settings
		local owner = state.client
		local lift = (ix.option.Get("thirdpersonVerticalG", -55) + 55) * state.scale

		if (state.bSkeletal) then
			local anchor = state.boneAnchor
			local target = rig.smoothTarget or Vector()

			target.x = anchor.x
			target.y = anchor.y
			target.z = anchor.z + s.skeletonHeight * state.scale + lift

			rig.smoothTarget = target
			state.target = target

			return
		end

		local height = s.followHeight * state.scale + lift
		local target = (state.viewTarget or owner):GetPos() + vector_up * height

		local smooth = rig.smoothTarget

		if (!smooth or smooth:DistToSqr(target) > 128 * 128) then
			smooth = target
		else
			smooth = ix.camera.DampVector(smooth, target, s.settleFollow, state.ft)
		end

		rig.smoothTarget = smooth
		state.target = smooth
	end
})

ix.camera.RegisterStage("composer", {
	Apply = function(self, rig, state, frame)
		local s = rig.settings

		local horizG = ix.option.Get("thirdpersonHorizontalG", 11)

		local forced = state.client and state.client.ixCamShoulderSign

		if (forced) then
			horizG = math.abs(horizG) * forced
		end

		rig.shoulderSide = ix.camera.Damp(rig.shoulderSide, horizG, s.settleShoulder, state.ft)

		local adsShoulder = (horizG >= 0 and 1 or -1) * s.adsScreenX
			* math.tan(math.rad(frame.fov * 0.5)) * state.effDist
		local shoulder = Lerp(rig.adsFactor, rig.shoulderSide, adsShoulder)

		shoulder = Lerp(rig.ragdollFactor or 0, shoulder, 0)

		local up = Lerp(rig.adsFactor, s.shoulderUp, s.adsUp)

		local pivot = state.target
			+ state.yawAng:Right() * shoulder
			+ vector_up * up

		local pitch = state.camAng.p
		if (pitch < 0) then
			local dive = math.sin(math.rad(-pitch)) * state.effDist
			pivot = pivot + vector_up * (dive * s.pitchUpLift)
		end

		state.pivot = pivot
	end
})

ix.camera.RegisterStage("boom", {
	Apply = function(self, rig, state, frame)
		local s = rig.settings
		local owner = state.client
		local orbitFwd = state.camAng:Forward()

		local filter = rig.traceFilter or {}
		rig.traceFilter = filter
		filter[1] = owner
		filter[2] = IsValid(state.weapon) and state.weapon or nil
		filter[3] = (state.viewTarget != owner) and state.viewTarget or nil

		local trace = rig.traceData or {}
		rig.traceData = trace
		trace.filter = filter
		trace.ignoreworld = state.bNoclip
		trace.mins = s.traceMins
		trace.maxs = s.traceMaxs

		local pivot = state.pivot
		local root = state.boneRoot or state.eyePos or owner:EyePos()

		trace.start = root
		trace.endpos = pivot

		local trPivot = util.TraceHull(trace)

		if (trPivot.Hit and !trPivot.StartSolid) then
			pivot = trPivot.HitPos
		end

		state.pivotSafe = pivot

		local idealPos = pivot - orbitFwd * state.effDist

		trace.start = pivot
		trace.endpos = idealPos

		local tr = util.TraceHull(trace)

		local frac = (tr.Hit and !tr.StartSolid) and tr.Fraction or 1
		local allowed = state.effDist * frac

		if (allowed < rig.boomDist) then
			rig.boomDist = allowed
		else
			rig.boomDist = rig:DampNum(rig.boomDist, allowed, s.settleBoomOut)
		end

		rig.lerpedOrigin = pivot - orbitFwd * rig.boomDist
		frame.origin = rig.lerpedOrigin
	end
})

ix.camera.RegisterStage("firstperson", {
	Apply = function(self, rig, state, frame)
		local s = rig.settings
		local bTight = rig.bFirstPerson

		local bSqueezed = rig.boomDist < state.effDist - 1

		if (bSqueezed and rig.boomDist <= s.fpEnterDist) then
			bTight = true
		elseif (!bSqueezed or rig.boomDist >= s.fpExitDist) then
			bTight = false
		end

		rig.bFirstPerson = bTight
		rig.fpFactor = ix.camera.Damp(rig.fpFactor or 0, bTight and 1 or 0, s.settleFP, state.ft)

		state.fpFactor = rig.fpFactor
		state.bFirstPerson = rig.fpFactor >= s.fpHideAt

		if (rig.fpFactor <= 0.0001) then return end

		frame.origin = LerpVector(rig.fpFactor, frame.origin, state.eyePos or state.client:EyePos())
		rig.lerpedOrigin = frame.origin
	end
})

ix.camera.RegisterStage("aim", {
	Apply = function(self, rig, state, frame)
		local camAng = state.camAng
		local lerpAng = rig.lerpAng or Angle()

		lerpAng.p, lerpAng.y, lerpAng.r = camAng.p, camAng.y, camAng.r
		rig.lerpAng = lerpAng

		local lean = state.boneLean

		if (lean) then
			frame.angles = Angle(camAng.p + lean.p, camAng.y + lean.y, camAng.r + lean.r)
		else
			frame.angles = Angle(camAng.p, camAng.y, camAng.r)
		end
	end
})

ix.camera.RegisterStage("noise", {
	Apply = function(self, rig, state, frame)
		frame.angles = frame.angles + state.client:GetViewPunchAngles() + ix.camera.shake:Frame()
	end
})

ix.camera.THIRD_PERSON_STAGES = {
	"skeleton",
	"lens",
	"anchor",
	"composer",
	"boom",
	"firstperson",
	"aim",
	"noise"
}

ix.camera.stageEpoch = (ix.camera.stageEpoch or 0) + 1

function ix.camera.BuildThirdPersonRig(settings)
	local rig = ix.camera.NewRig(ix.camera.THIRD_PERSON_STAGES, settings)
	rig.stageEpoch = ix.camera.stageEpoch

	return rig
end

function ix.camera.IsFirstPerson()
	local rig = ix.camera.activeRig

	return (rig and rig.state and rig.state.bFirstPerson) == true
end

function ix.camera.GetActiveRig()
	local rig = ix.camera.activeRig

	if (!rig) then
		rig = ix.camera.BuildThirdPersonRig()
		ix.camera.activeRig = rig

		return rig
	end

	ix.camera.BindSettings(rig)

	if (rig.stageEpoch != ix.camera.stageEpoch) then
		rig:SyncStages(ix.camera.THIRD_PERSON_STAGES)
		rig.stageEpoch = ix.camera.stageEpoch
	end

	return rig
end
