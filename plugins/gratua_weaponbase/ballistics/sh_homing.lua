ix.homing = ix.homing or {}

ix.homing.DEFAULTS = {
	range = 2200,
	cone = 14,
	holdCone = 34,
	turnRate = 6,
	switchMargin = 2
}

function ix.homing.Option(opts, key)
	local value = opts and opts[key]

	if (value != nil) then return value end

	return ix.homing.DEFAULTS[key]
end

function ix.homing.AimFrom(attacker)
	if (!IsValid(attacker)) then return nil end

	if (attacker:IsPlayer()) then
		return attacker:EyePos(), attacker:EyeAngles():Forward()
	end

	return attacker:GetShootPos(), attacker:GetAimVector()
end

function ix.homing.OffAngle(aimPos, aimDir, targetPos)
	local to = targetPos - aimPos
	local dist = to:Length()

	if (dist < 0.001) then return 0, 0 end

	local dot = math.Clamp(aimDir:Dot(to / dist), -1, 1)

	return math.deg(math.acos(dot)), dist
end

function ix.homing.Best(candidates)
	local best

	for i = 1, #candidates do
		local c = candidates[i]

		if (!best
			or c.angle < best.angle - 0.001
			or (math.abs(c.angle - best.angle) <= 0.001 and c.dist < best.dist)) then
			best = c
		end
	end

	return best and best.ent or nil, best
end

function ix.homing.CanLock(attacker, ent)
	if (!IsValid(ent) or ent == attacker) then return false end
	if (!ent:IsPlayer() and !ent:IsNPC() and !ent:IsNextBot()) then return false end
	if (ent.Health and ent:Health() <= 0) then return false end
	if (ent.Alive and ent:IsPlayer() and !ent:Alive()) then return false end
	if (ix.projectile and ix.projectile.AreAllies(attacker, ent)) then return false end

	return true
end

function ix.homing.SightPoints(ent)
	local centre = ent:WorldSpaceCenter()
	local head = ent.EyePos and ent:EyePos()

	if (!head or head == vector_origin) then
		head = ent:GetPos() + Vector(0, 0, ent:OBBMaxs().z * 0.85)
	end

	return centre, head
end

function ix.homing.Visible(attacker, aimPos, ent)
	local filter = {attacker, ent}
	local centre, head = ix.homing.SightPoints(ent)

	for _, point in ipairs({centre, head}) do
		local tr = util.TraceLine({
			start = aimPos,
			endpos = point,
			filter = filter,
			mask = MASK_SHOT
		})

		if (!tr.Hit) then return true end
	end

	return false
end

function ix.homing.Candidates(attacker, aimPos, aimDir, opts, cone)
	local range = ix.homing.Option(opts, "range")
	local limit = cone or ix.homing.Option(opts, "cone")
	local out = {}

	for _, ent in ipairs(ents.FindInSphere(aimPos, range)) do
		if (!ix.homing.CanLock(attacker, ent)) then continue end

		local angle, dist = ix.homing.OffAngle(aimPos, aimDir, ent:WorldSpaceCenter())

		if (angle > limit) then continue end
		if (!ix.homing.Visible(attacker, aimPos, ent)) then continue end

		out[#out + 1] = {ent = ent, angle = angle, dist = dist}
	end

	return out
end

function ix.homing.Resolve(attacker, aimPos, aimDir, opts, current)
	local ent, entry = ix.homing.Best(ix.homing.Candidates(attacker, aimPos, aimDir, opts))

	if (IsValid(current) and ix.homing.CanLock(attacker, current)) then
		local angle, dist = ix.homing.OffAngle(aimPos, aimDir, current:WorldSpaceCenter())

		if (angle <= ix.homing.Option(opts, "holdCone")
			and dist <= ix.homing.Option(opts, "range")
			and ix.homing.Visible(attacker, aimPos, current)) then
			if (!ent or ent == current) then return current, angle, dist end

			if (angle - entry.angle < ix.homing.Option(opts, "switchMargin")) then
				return current, angle, dist
			end
		end
	end

	return ent, entry and entry.angle, entry and entry.dist
end

function ix.homing.Reachable(from, dir, speed, target, opts, life)
	if (!IsValid(target) or !speed or speed <= 0) then return false end

	local dt = engine and engine.TickInterval() or (1 / 66)
	local steps = math.floor(math.min(life or 6, 12) / dt)
	local points, reached = ix.homing.Trajectory(from, dir, speed, target, opts, steps)

	return reached == true, points
end

function ix.homing.Tick(client, opts)
	if (!IsValid(client)) then return nil end

	local aimPos, aimDir = ix.homing.AimFrom(client)

	if (!aimPos) then return nil end

	local held = client.ixHomingLock
	local found = ix.homing.Resolve(client, aimPos, aimDir, opts, IsValid(held) and held or nil)

	client.ixHomingLock = found

	if (found != held) then
		client.ixHomingLockAt = CurTime()
	end

	return found
end

function ix.homing.Held(client)
	local held = IsValid(client) and client.ixHomingLock

	return IsValid(held) and held or nil
end

function ix.homing.Trajectory(from, dir, speed, target, opts, steps)
	local points = {from}

	if (!speed or speed <= 0) then return points end

	local turnRate = ix.homing.Option(opts, "turnRate")
	local dt = engine and engine.TickInterval() or (1 / 66)
	local pos = from
	local vel = dir:GetNormalized() * speed
	local hasTarget = IsValid(target)

	steps = steps or 90

	for _ = 1, steps do
		if (hasTarget) then
			local to = target:WorldSpaceCenter() - pos
			local dist = to:Length()

			if (dist < speed * dt) then
				points[#points + 1] = target:WorldSpaceCenter()

				return points, true
			end

			local want = to / dist
			local blend = math.Clamp(turnRate * dt, 0, 1)

			vel = LerpVector(blend, vel:GetNormalized(), want):GetNormalized() * speed
		end

		pos = pos + vel * dt
		points[#points + 1] = pos
	end

	return points, false
end
