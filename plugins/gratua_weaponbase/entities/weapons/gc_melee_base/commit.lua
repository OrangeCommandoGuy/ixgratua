function SWEP:BeginCommit(move)
	local owner = self:GetOwner()
	if (!IsValid(owner)) then return end

	owner.ixMeleeCommit = true
	owner.ixMeleeCommitEnd = CurTime() + move.windup + move.active

	self:DoLunge(move.lunge)
end

function SWEP:GetLungeSpeedCap()
	return self.lungeSpeedCap or ix.melee.LUNGE_SPEED_CAP
end

function SWEP:DoLunge(power)
	if (!power or power <= 0) then return end

	local owner = self:GetOwner()
	if (!IsValid(owner) or !owner:IsOnGround()) then return end

	local cmd = owner.GetCurrentCommand and owner:GetCurrentCommand()
	local dir = (cmd and cmd:GetViewAngles() or owner:EyeAngles()):Forward()

	dir.z = 0
	dir:Normalize()

	if (!owner:IsPlayer()) then
		if (SERVER) then
			owner:SetVelocity(dir * power)
		end

		return
	end

	owner.ixMeleeLungeDir = dir
	owner.ixMeleeLungePower = power
	owner.ixMeleeLungeTime = CurTime()
	owner.ixMeleeLungeCap = self:GetLungeSpeedCap()
end

function SWEP:EndCommit()
	local owner = self:GetOwner()
	if (!IsValid(owner)) then return end

	owner.ixMeleeCommit = nil
	owner.ixMeleeCommitEnd = nil
end

ix.melee = ix.melee or {}

function ix.melee.IsCommitting(client)
	return client.ixMeleeCommit and (client.ixMeleeCommitEnd or 0) >= CurTime()
end

function ix.melee.CommitMove(client, mv)
	if (!ix.melee.IsCommitting(client)) then return end

	mv:SetForwardSpeed(0)
	mv:SetSideSpeed(0)
end

local LUNGE_WINDOW = 1.5

ix.melee.LUNGE_SPEED_CAP = 680

function ix.melee.LungeMove(client, mv)
	local at = client.ixMeleeLungeTime
	local power = client.ixMeleeLungePower
	local dir = client.ixMeleeLungeDir

	if (!at or !power or !isvector(dir)) then return end

	local elapsed = CurTime() - at
	if (elapsed <= 0 or elapsed > engine.TickInterval() * LUNGE_WINDOW) then return end

	if (!client:IsOnGround()) then return end

	local vel = mv:GetVelocity()
	local x, y = vel.x + dir.x * power, vel.y + dir.y * power

	local cap = client.ixMeleeLungeCap or ix.melee.LUNGE_SPEED_CAP
	local speed = math.sqrt(x * x + y * y)

	if (speed > cap) then
		local scale = cap / speed

		x, y = x * scale, y * scale
	end

	mv:SetVelocity(Vector(x, y, vel.z))
end
