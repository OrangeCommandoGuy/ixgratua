local MODIFIER = MODIFIER

local ipairs = ipairs
local pairs = pairs
local Angle = Angle
local net = net
local CreateClientConVar = CreateClientConVar
local math = math

MODIFIER.priority = 12
MODIFIER.phase = "offset"
MODIFIER.maxLOD = 1

local TRACKED = {
	{bone = "spine", weight = 0.4},
	{bone = "spine2", weight = 0.6},
	{bone = "chest", weight = 0.8},
	{bone = "neck", weight = 0.7},
	{bone = "head", weight = 1}
}

local stiffness = CreateClientConVar("euphoria_hit_stiffness", "90", true, false)
local damping = CreateClientConVar("euphoria_hit_damping", "14", true, false)
local force = CreateClientConVar("euphoria_hit_force", "25", true, false)
local maxAngle = CreateClientConVar("euphoria_hit_max", "30", true, false)
local refDamage = CreateClientConVar("euphoria_hit_refdamage", "25", true, false)
local minForce = CreateClientConVar("euphoria_hit_min", "0.6", true, false)
local noise = CreateClientConVar("euphoria_hit_noise", "0.5", true, false)

function MODIFIER:ShouldRun(rig, entity)
	return ix.config.Get("euphoriaHitReactions", true)
end

function MODIFIER:Think(rig, entity, dt)
	local state = rig:State(self.id)
	local k, c = stiffness:GetFloat(), damping:GetFloat()
	local maxOff = maxAngle:GetFloat()
	local n = noise:GetFloat()

	for _, spring in pairs(state) do
		local off, vel = spring.off, spring.vel

		local fp = -off.p * k - vel.p * c
		local fy = -off.y * k - vel.y * c
		local fr = -off.r * k - vel.r * c

		if (n > 0) then
			local mag = math.abs(off.p) + math.abs(off.y) + math.abs(off.r)

			if (mag > 0.05) then
				local j = n * k * mag * 0.2

				fp = fp + math.Rand(-j, j)
				fy = fy + math.Rand(-j, j)
				fr = fr + math.Rand(-j, j)
			end
		end

		vel.p = vel.p + fp * dt
		vel.y = vel.y + fy * dt
		vel.r = vel.r + fr * dt

		rig:ClampSpring(spring, dt, maxOff)
	end
end

function MODIFIER:Apply(rig, entity, boneCount)
	local bones = ix.euphoria.ResolveBones(entity)
	if (!bones) then return end

	local state = rig:State(self.id)

	for _, info in ipairs(TRACKED) do
		local bone = bones[info.bone]
		local spring = bone and state[bone]

		if (spring) then
			rig:AddOffset(bone, spring.off)
		end
	end
end

function MODIFIER:Kick(rig, entity, worldDir, amount)
	local bones = ix.euphoria.ResolveBones(entity)
	if (!bones) then return end

	local state = rig:State(self.id)
	local angles = entity:GetRenderAngles()
	local pushBack = worldDir:Dot(angles:Forward())
	local pushSide = worldDir:Dot(angles:Right())

	local frac = math.Clamp(amount / refDamage:GetFloat(), minForce:GetFloat(), 1)
	local impulse = force:GetFloat() * frac * math.sqrt(stiffness:GetFloat())

	local n = noise:GetFloat()
	impulse = impulse * math.Rand(1 - n * 0.4, 1 + n * 0.4)

	for _, info in ipairs(TRACKED) do
		local bone = bones[info.bone]
		if (!bone) then continue end

		local spring = state[bone]

		if (!spring) then
			spring = {off = Angle(0, 0, 0), vel = Angle(0, 0, 0)}
			state[bone] = spring
		end

		local kick = impulse * info.weight

		spring.vel.p = spring.vel.p + (pushBack + math.Rand(-n, n)) * kick
		spring.vel.y = spring.vel.y + math.Rand(-n, n) * kick
		spring.vel.r = spring.vel.r + (pushSide + math.Rand(-n, n)) * kick
	end
end

netstream.Hook("ixEuphoriaHit", function(victim, direction, amount)

	if (!IsValid(victim)) then return end

	local rig = ix.euphoria.GetRig(victim) or ix.euphoria.AttachRig(victim)

	if (GetConVar("developer"):GetInt() > 0) then
		print(("[euphoria] hit recv: victim=%s rig=%s amount=%.0f"):format(tostring(victim), tostring(rig != nil), amount))
	end

	if (rig) then
		MODIFIER:Kick(rig, victim, direction, amount)
	end
end)
