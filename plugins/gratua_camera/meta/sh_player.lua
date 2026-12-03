local ix = ix
local math = math
local Angle = Angle
local SERVER = SERVER
local FindMetaTable = FindMetaTable

local playerMeta = FindMetaTable("Player")

function playerMeta:GetLookYawRate()
	return self.ixLookYawRate or self:GetNetVar("ixLookYawRate") or ix.config.Get("lookYawRate", 270)
end

function playerMeta:GetLookPitchRate()
	return self.ixLookPitchRate or self:GetNetVar("ixLookPitchRate") or ix.config.Get("lookPitchRate", 0)
end

function playerMeta:SetLookYawRate(rate)
	if (SERVER) then
		self:SetNetVar("ixLookYawRate", rate)
	else
		self.ixLookYawRate = rate
	end
end

function playerMeta:SetLookPitchRate(rate)
	if (SERVER) then
		self:SetNetVar("ixLookPitchRate", rate)
	else
		self.ixLookPitchRate = rate
	end
end

local LOOK_SETTLE = 0.5

local function SmoothDampAngle(current, target, vel, smoothTime, maxSpeed, dt)
	smoothTime = math.max(0.0001, smoothTime)

	target = current + math.NormalizeAngle(target - current)

	local omega = 2 / smoothTime
	local x = omega * dt
	local expf = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)

	local change = math.Clamp(current - target, -maxSpeed * smoothTime, maxSpeed * smoothTime)
	local retarget = current - change
	local temp = (vel + omega * change) * dt
	vel = (vel - omega * temp) * expf

	local output = retarget + (change + temp) * expf

	if ((target - current > 0) == (output > target)) then
		output = target
		vel = (output - target) / dt
	end

	return math.NormalizeAngle(output), vel
end

function playerMeta:EaseLookAngle(target, dt)
	local body = self.ixLookAng

	if (!body) then
		body = Angle(target.p, target.y, target.r)
		self.ixLookAng = body
		self.ixLookVelY, self.ixLookVelP = 0, 0
		return body
	end

	local yawRate = self:GetLookYawRate()

	if (yawRate <= 0 or dt <= 0) then
		body.p, body.y, body.r = target.p, target.y, target.r
		self.ixLookVelY, self.ixLookVelP = 0, 0
		return body
	end

	local smoothTime = ix.config.Get("lookSmoothTime", 0.12)

	if (math.abs(math.NormalizeAngle(target.y - body.y)) <= LOOK_SETTLE) then
		body.y = target.y
		self.ixLookVelY = 0
	else
		body.y, self.ixLookVelY = SmoothDampAngle(body.y, target.y, self.ixLookVelY or 0, smoothTime, yawRate, dt)
	end

	local pitchRate = self:GetLookPitchRate()

	if (pitchRate <= 0) then
		body.p = target.p
		self.ixLookVelP = 0
	elseif (math.abs(target.p - body.p) <= LOOK_SETTLE) then
		body.p = target.p
		self.ixLookVelP = 0
	else
		body.p, self.ixLookVelP = SmoothDampAngle(body.p, target.p, self.ixLookVelP or 0, smoothTime, pitchRate, dt)
	end

	body.r = target.r

	return body
end

function playerMeta:AddLookPunch(pitch, yaw)
	local body, cam = self.ixLookAng, self.camAng

	if (cam and body) then
		cam.p = math.Clamp(cam.p + pitch, -85, 85)
		cam.y = math.NormalizeAngle(cam.y + yaw)
		body.p = math.Clamp(body.p + pitch, -85, 85)
		body.y = math.NormalizeAngle(body.y + yaw)
	else
		local e = self:EyeAngles()
		self:SetEyeAngles(Angle(math.Clamp(e.p + pitch, -85, 85), math.NormalizeAngle(e.y + yaw), e.r))
	end
end
