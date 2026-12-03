local ix = ix
local math = math
local Angle = Angle
local IsValid = IsValid
local input = input
local bit = bit
local engine = engine
local RealTime = RealTime
local FindMetaTable = FindMetaTable

ix.camera = ix.camera or {}

local playerMeta = FindMetaTable("Player")

function playerMeta:IsScopeAiming()
	local weapon = self:GetActiveWeapon()

	return (IsValid(weapon) and weapon.scope and self:KeyDown(IN_ATTACK2)) or false
end

local INPUT = ix.meta.cameraInput or {}
INPUT.__index = INPUT

function INPUT:New()
	return setmetatable({
		bWasLocked = false,
		bWasHoldingMMB = false,
		bWasScoped = false,
		hipAimOffP = 0,
		hipAimOffY = 0,
		swayAng = Angle()
	}, self)
end

local FORCE_GIVE = 14
local FORCE_SETTLE = 0.22

local AIM_RANGE = 16384
local AIM_MIN_DIST = 32
local AIM_MIN_REACH = 200
local AIM_MAX_RIG = 512 * 512
local AIM_MAX_FIX = 45

function ix.camera.ConvergeDist(owner, target, dt)
	target = math.Clamp(target, AIM_MIN_DIST, AIM_RANGE)

	local smooth = ix.config.Get("aimConvergeTime", 0.09)
	local cur = owner.ixAimDist

	if (!cur or smooth <= 0) then
		owner.ixAimDist = target

		return target
	end

	if (dt <= 0) then return cur end

	local a, b = 1 / math.Clamp(cur, AIM_MIN_DIST, AIM_RANGE), 1 / target
	local out = 1 / (a + (b - a) * (1 - math.exp(-dt / smooth)))

	owner.ixAimDist = out

	return out
end

local RIG_STALE = 0.2

function ix.camera.ConvergeAim(owner, body, dt)
	local rig = ix.camera.GetActiveRig and ix.camera.GetActiveRig()
	local origin = rig and rig.lerpedOrigin
	if (!origin) then return body end

	local solved = rig.lastSolveTime

	if (!solved or RealTime() - solved > RIG_STALE) then
		owner.ixAimDist = nil

		return body
	end

	local eye = owner:EyePos()
	local rigOff = origin:DistToSqr(eye)
	if (rigOff < 1 or rigOff > AIM_MAX_RIG) then return body end

	local fwd = body:Forward()
	local tr = util.TraceLine({
		start = origin,
		endpos = origin + fwd * AIM_RANGE,
		filter = owner,
		mask = MASK_SHOT
	})
	local camReach = tr.Hit and origin:Distance(tr.HitPos) or AIM_RANGE

	local ahead = (eye - origin):Dot(fwd)
	local eyeTr = util.TraceLine({
		start = eye,
		endpos = eye + fwd * AIM_RANGE,
		filter = owner,
		mask = MASK_SHOT
	})
	local eyeReach = (eyeTr.Hit and eye:Distance(eyeTr.HitPos) or AIM_RANGE) + ahead

	local want = math.max(camReach, eyeReach, ahead + AIM_MIN_REACH)
	local reach = ix.camera.ConvergeDist(owner, want, dt or FrameTime())
	local dir = (origin + fwd * reach) - eye

	if (dir:Length() < AIM_MIN_DIST or dir:Dot(fwd) <= 0) then return body end

	local ang = dir:Angle()
	ang.p, ang.y = math.NormalizeAngle(ang.p), math.NormalizeAngle(ang.y)

	if (math.abs(math.NormalizeAngle(ang.p - body.p)) > AIM_MAX_FIX
		or math.abs(math.NormalizeAngle(ang.y - body.y)) > AIM_MAX_FIX) then
		return body
	end

	ang.p = math.Clamp(ang.p, -85, 85)
	ang.r = body.r

	return ang
end

function ix.camera.ScopeSway(owner)
	local wep = owner:GetActiveWeapon()
	if (!IsValid(wep) or !wep.scope or !owner:IsScopeAiming()) then
		owner.ixSwaySteady, owner.ixSwayAmp = 0, 0

		return 0, 0
	end

	local hasStm = (!owner.GetLocalVar) or owner:GetLocalVar("stm", 0) > 0
	local breath = owner:KeyDown(IN_SPEED) and hasStm
	owner.ixSwaySteady = math.Approach(owner.ixSwaySteady or 0, breath and 1 or 0, FrameTime() * 7)
	owner.ixSwayAmp    = math.Approach(owner.ixSwayAmp or 0, 1, FrameTime() * 4)

	local steady  = Lerp(owner.ixSwaySteady, 1, wep.scopeSwaySteady or 0.12)
	local moveMul = 1 + math.Clamp(owner:GetVelocity():Length2D() / 220, 0, 1.4)
	local stance  = (wep.GetStanceSwayMul and wep:GetStanceSwayMul()) or 1
	local scale   = owner.GetCharStat and owner:GetCharStat("swayScale", 1) or 1
	local amp     = (wep.scopeSway or 0.6) * steady * moveMul * stance * scale * owner.ixSwayAmp

	local t = CurTime()
	local yaw   = amp * (math.sin(t * 0.93) * 0.6 + math.sin(t * 2.27 + 1.7) * 0.4)
	local pitch = amp * (math.sin(t * 1.17 + 0.5) * 0.55 + math.cos(t * 1.97) * 0.45)

	return pitch, yaw
end

function ix.camera.ClampLook(owner)
	local ref = owner.ixClampCamAng
	if (!ref) then return end

	local camAng = owner.camAng
	if (!camAng) then return end

	local minY, maxY = owner.ixClampCamYawMin, owner.ixClampCamYawMax

	if (minY and maxY) then
		local off = math.NormalizeAngle(camAng.y - ref.y)
		local clamped = math.Clamp(off, minY, maxY)

		if (off != clamped) then
			camAng.y = math.NormalizeAngle(ref.y + clamped)
		end
	end

	local limitP = owner.ixClampCamPitch

	if (limitP) then
		local off = math.NormalizeAngle(camAng.p - ref.p)
		local clamped = math.Clamp(off, -limitP, limitP)

		if (off != clamped) then
			camAng.p = math.Clamp(math.NormalizeAngle(ref.p + clamped), -85, 85)
		end
	end
end

local ADS_PITCH_CONE = 40

function ix.camera.ClampAimPitch(owner, bAiming)
	if (!bAiming) then return end

	local camAng = owner.camAng
	if (!camAng) then return end

	local modelPitch = owner:EyeAngles().p
	camAng.p = math.Clamp(camAng.p, modelPitch - ADS_PITCH_CONE, modelPitch + ADS_PITCH_CONE)
end

function INPUT:Apply(owner, cmd, x, y)
	if (!IsValid(owner)) then return end

	owner.camAng = owner.camAng or owner:EyeAngles()

	if (!owner:CanOverrideView()) then
		owner.camAng = owner:EyeAngles()
		owner.ixLookAng = nil
		owner.ixAimAng = nil
		owner.ixAimDist = nil

		return
	end

	local forced = owner.ixForceCamAng

	if (forced) then
		local give = owner.ixForceCamGive or FORCE_GIVE
		local ease = 1 - math.exp(-engine.TickInterval() / FORCE_SETTLE)

		local offP = math.NormalizeAngle(owner.camAng.p + y * 0.02 - forced.p)
		local offY = math.NormalizeAngle(owner.camAng.y - x * 0.02 - forced.y)

		offP = math.Clamp(offP, -give, give) * (1 - ease)
		offY = math.Clamp(offY, -give, give) * (1 - ease)

		owner.camAng.p = math.Clamp(math.NormalizeAngle(forced.p + offP), -85, 85)
		owner.camAng.y = math.NormalizeAngle(forced.y + offY)
		owner.camAng.r = forced.r

		local look = owner.ixLookAng or Angle()
		look.p, look.y, look.r = owner.camAng.p, owner.camAng.y, owner.camAng.r
		owner.ixLookAng = look
		owner.ixLookVelY, owner.ixLookVelP = 0, 0

		cmd:SetViewAngles(look)

		return true
	end

	owner.camAng.p = math.Clamp(math.NormalizeAngle(owner.camAng.p + y * 0.02), -85, 85)
	owner.camAng.y = math.NormalizeAngle(owner.camAng.y - x * 0.02)

	ix.camera.ClampLook(owner)

	local bForceLock = owner:GetNetVar("ixLockCamera", false)

	if (bForceLock and hook.Run("CameraReleaseLock", owner) == true) then
		bForceLock = false
	end

	local bHoldingMMB = input.IsMouseDown(MOUSE_MIDDLE) and !ix.gratua.IsInputBlocked()
	local bAiming = owner:KeyDown(IN_ATTACK2)

	local _, bRagdolled = ix.camera.GetViewTarget(owner)

	ix.camera.ClampAimPitch(owner, !bRagdolled and (bAiming or hook.Run("CameraForceADS", owner) == true))

	local bScoped = owner:IsScopeAiming()

	if (bForceLock or bRagdolled or (bHoldingMMB and !bAiming)) then
		local e = owner:EyeAngles()
		owner.ixLookAng = owner.ixLookAng or Angle()
		owner.ixLookAng.p, owner.ixLookAng.y, owner.ixLookAng.r = e.p, e.y, e.r
		owner.ixLookVelY, owner.ixLookVelP = 0, 0
		self.bWasHoldingMMB = bHoldingMMB
		self.bWasLocked = true

		return true
	end

	if (self.bWasLocked) then
		self.bWasLocked = false

		if (self.bWasHoldingMMB) then
			self.bWasHoldingMMB = false
			owner.camAng = owner:EyeAngles()
			owner.ixLookAng = nil

			return
		end
	end

	local body

	if (bScoped and !self.bWasScoped) then
		self.scopeEntryOffP = self.hipAimOffP or 0
		self.scopeEntryOffY = self.hipAimOffY or 0

		owner.camAng.p = math.Clamp(owner.camAng.p + self.scopeEntryOffP, -85, 85)
		owner.camAng.y = math.NormalizeAngle(owner.camAng.y + self.scopeEntryOffY)
	end

	if (bScoped) then
		body = owner.ixLookAng or Angle()
		body.p, body.y, body.r = owner.camAng.p, owner.camAng.y, owner.camAng.r
		owner.ixLookAng = body
		owner.ixLookVelY, owner.ixLookVelP = 0, 0

		local sp, sy = ix.camera.ScopeSway(owner)
		local swayAng = self.swayAng
		swayAng.p = math.Clamp(body.p + sp, -89, 89)
		swayAng.y = math.NormalizeAngle(body.y + sy)
		swayAng.r = body.r
		cmd:SetViewAngles(swayAng)

		self.bWasScoped = true
		self.scopeSwayP, self.scopeSwayY = swayAng.p - body.p, math.NormalizeAngle(swayAng.y - body.y)

		return true
	end

	if (self.bWasScoped) then
		self.bWasScoped = false

		local offP = (self.scopeSwayP or 0) - (self.scopeEntryOffP or 0)
		local offY = (self.scopeSwayY or 0) - (self.scopeEntryOffY or 0)

		owner.camAng.p = math.Clamp(owner.camAng.p + offP, -85, 85)
		owner.camAng.y = math.NormalizeAngle(owner.camAng.y + offY)

		self.scopeSwayP, self.scopeSwayY = nil, nil
		self.scopeEntryOffP, self.scopeEntryOffY = nil, nil
	end

	body = owner:EaseLookAngle(owner.camAng, engine.TickInterval())

	local aim = body

	if (owner:IsWepRaised()) then
		aim = ix.camera.ConvergeAim(owner, body)
	else
		owner.ixAimDist = nil
	end

	self.hipAimOffP = aim.p - owner.camAng.p
	self.hipAimOffY = math.NormalizeAngle(aim.y - owner.camAng.y)

	local last = owner.ixAimAng

	if (x == 0 and y == 0 and !owner:KeyDown(IN_ATTACK)
		and body.p == owner.camAng.p and body.y == owner.camAng.y
		and last and last.p == aim.p and last.y == aim.y) then
		return true
	end

	owner.ixAimAng = last or Angle()
	owner.ixAimAng.p, owner.ixAimAng.y, owner.ixAimAng.r = aim.p, aim.y, aim.r

	cmd:SetViewAngles(aim)

	return true
end

ix.meta.cameraInput = INPUT
