ix.movement = ix.movement or {}

ix.movement.ACCEL = 760
ix.movement.BRAKE = 320
ix.movement.TURN = 7.5
ix.movement.AIR_TURN = 0.6
ix.movement.AIR_DRAG = 0.35
ix.movement.CAP = 2.1
ix.movement.DRAG = 1.1
ix.movement.BLEND = 32

function ix.movement.CapFor(client)
	return client:GetRunSpeed() * ix.movement.CAP
end

function ix.movement.Damp(current, target, rate, dt)
	if (rate <= 0 or dt <= 0) then
		return current
	end

	return target + (current - target) * math.exp(-rate * dt)
end

function ix.movement.DampVector(current, target, rate, dt)
	if (rate <= 0 or dt <= 0) then
		return current
	end

	return target + (current - target) * math.exp(-rate * dt)
end

function ix.movement.Steer(vel, wishDir, wishSpeed, accel, brake, turn, dt)
	local along = vel:Dot(wishDir)
	local lateral = vel - wishDir * along
	local rate

	if (along < 0) then
		rate = accel + brake
	elseif (along < wishSpeed) then
		rate = accel
	else
		rate = brake
	end

	along = math.Approach(along, wishSpeed, rate * dt)

	local lateralSpeed = lateral:Length()

	if (lateralSpeed > 0) then
		local bled = math.max(lateralSpeed * math.exp(-turn * dt), lateralSpeed - rate * dt)
		lateral = lateral * (math.max(bled, 0) / lateralSpeed)
	end

	return wishDir * along + lateral
end

function ix.movement.Impulse(vel, dir, add, floor, retain)
	local along = vel:Dot(dir)
	local lateral = vel - dir * along
	local target = math.max(along + add, floor or add)

	return dir * target + lateral * (retain or 0)
end

function ix.movement.SoftCap(vel, cap, drag, dt)
	local speed = vel:Length()

	if (speed <= cap or speed <= 0) then
		return vel
	end

	return vel * (ix.movement.Damp(speed, cap, drag, dt) / speed)
end

function ix.movement.Smoothstep(t)
	t = math.Clamp(t, 0, 1)

	return t * t * (3 - 2 * t)
end
