ix.nbWeakpoint = ix.nbWeakpoint or {}

local band = bit.band

local DEFAULT_MULTIPLIER = 2
local DEFAULT_ARC_DEGREES = 90

local warned = {}

local function Warn(ent, message)
	local key = ent:GetClass()..": "..message

	if (warned[key]) then return end

	warned[key] = true
	ErrorNoHalt("[nbWeakpoint] "..key.."\n")
end

local function WeakpointID(def)
	return def.id or (istable(def.bone) and def.bone[1] or def.bone)
end

local function ResolveBone(ent, bone)
	if (isstring(bone)) then
		return ent:LookupBone(bone)
	end

	if (istable(bone)) then
		for i = 1, #bone do
			local boneId = ent:LookupBone(bone[i])
			if (boneId) then return boneId end
		end
	end
end

function ix.nbWeakpoint.Compile(ent)
	local defs = ent.weakpoints
	if (!istable(defs)) then return end

	local scale = ent:GetModelScale() or 1
	local list, byId = {}, {}

	for i = 1, #defs do
		local def = defs[i]
		local id = WeakpointID(def) or i

		if (!isnumber(def.radius) or def.radius <= 0) then
			Warn(ent, "weakpoint '"..tostring(id).."' needs a positive radius")
			continue
		end

		local boneId = ResolveBone(ent, def.bone)

		if (!boneId) then
			Warn(ent, "weakpoint '"..tostring(id).."' matches no bone on "..(ent:GetModel() or "?"))
			continue
		end

		local radius = def.radius * scale

		local wp = {
			id = id,
			def = def,
			boneId = boneId,
			radiusSqr = radius * radius,
			multiplier = def.multiplier or DEFAULT_MULTIPLIER,
			bonus = def.bonus or 0,
			priority = def.priority or 0,
			types = def.damageTypes,
			ray = def.ray == true,
			cooldown = def.cooldown,
			maxHits = def.maxHits,
			canHit = def.CanHit,
			offset = def.offset and def.offset * scale or nil,
			hp = def.health,
			maxHp = def.health,
			enabled = def.enabled != false,
			destroyed = false,
			hits = 0,
			nextHit = 0
		}

		if (istable(def.arc) and def.arc.dir) then
			wp.arcDir = def.arc.dir:GetNormalized()
			wp.arcDotMax = -math.cos(math.rad((def.arc.degrees or DEFAULT_ARC_DEGREES) * 0.5))
		end

		list[#list + 1] = wp
		byId[id] = wp
	end

	local state = {list = list, byId = byId}
	ent.ixWeakpoints = state

	return state
end

function ix.nbWeakpoint.GetState(ent)
	return ent.ixWeakpoints or ix.nbWeakpoint.Compile(ent)
end

function ix.nbWeakpoint.Get(ent, id)
	local state = ix.nbWeakpoint.GetState(ent)

	return state and state.byId[id] or nil
end

function ix.nbWeakpoint.SetEnabled(ent, id, enabled)
	local wp = ix.nbWeakpoint.Get(ent, id)
	if (wp) then
		wp.enabled = enabled != false
	end

	return wp
end

function ix.nbWeakpoint.Restore(ent, id)
	local wp = ix.nbWeakpoint.Get(ent, id)
	if (!wp) then return end

	wp.hp = wp.maxHp
	wp.hits = 0
	wp.nextHit = 0
	wp.destroyed = false
	wp.enabled = wp.def.enabled != false

	return wp
end

function ix.nbWeakpoint.Invalidate(ent)
	ent.ixWeakpoints = nil
end

function ix.nbWeakpoint.Resolve(ent, hitPos, dir, damageType, dmginfo)
	local state = ix.nbWeakpoint.GetState(ent)
	if (!state) then return end

	local list = state.list
	local count = #list
	if (count == 0) then return end

	local now = CurTime()
	local best, bestPos, bestDistSqr

	for i = 1, count do
		local wp = list[i]

		if (!wp.enabled or wp.destroyed or now < wp.nextHit) then continue end
		if (wp.types and damageType and band(damageType, wp.types) == 0) then continue end

		local bonePos, boneAng = ent:GetBonePosition(wp.boneId)
		if (!bonePos) then continue end

		local forward, right, up

		if (wp.offset or wp.arcDir) then
			if (!boneAng) then continue end

			forward, right, up = boneAng:Forward(), boneAng:Right(), boneAng:Up()
		end

		local wpPos = bonePos

		if (wp.offset) then
			local off = wp.offset
			wpPos = bonePos + forward * off.x + right * off.y + up * off.z
		end

		local distSqr = hitPos:DistToSqr(wpPos)

		if (distSqr > wp.radiusSqr) then
			if (!wp.ray or !dir) then continue end

			local cx, cy, cz = wpPos.x - hitPos.x, wpPos.y - hitPos.y, wpPos.z - hitPos.z
			local along = cx * dir.x + cy * dir.y + cz * dir.z
			if (along <= 0) then continue end

			distSqr = cx * cx + cy * cy + cz * cz - along * along
			if (distSqr > wp.radiusSqr) then continue end
		end

		if (wp.arcDir) then
			if (!dir) then continue end

			local ad = wp.arcDir
			local wx = forward.x * ad.x + right.x * ad.y + up.x * ad.z
			local wy = forward.y * ad.x + right.y * ad.y + up.y * ad.z
			local wz = forward.z * ad.x + right.z * ad.y + up.z * ad.z

			if (dir.x * wx + dir.y * wy + dir.z * wz > wp.arcDotMax) then continue end
		end

		if (wp.canHit and wp.canHit(ent, wp, dmginfo) == false) then continue end

		if (!best or wp.priority > best.priority or (wp.priority == best.priority and distSqr < bestDistSqr)) then
			best, bestPos, bestDistSqr = wp, wpPos, distSqr
		end
	end

	return best, bestPos
end

function ix.nbWeakpoint.Process(ent, dmginfo)
	if (!SERVER) then return end
	if (!ent.weakpoints) then return end

	local hitPos = dmginfo:GetDamagePosition()
	if (!hitPos or hitPos:IsZero()) then return end

	local dir
	local force = dmginfo:GetDamageForce()

	if (force and !force:IsZero()) then
		dir = force:GetNormalized()
	end

	local wp, wpPos = ix.nbWeakpoint.Resolve(ent, hitPos, dir, dmginfo:GetDamageType(), dmginfo)
	if (!wp) then return end

	local def = wp.def
	local rawDamage = dmginfo:GetDamage()
	local damage = rawDamage * wp.multiplier + wp.bonus

	if (def.OnHit) then
		local override = def.OnHit(ent, wp, dmginfo, wpPos or hitPos, damage)
		if (isnumber(override)) then
			damage = override
		end
	end

	dmginfo:SetDamage(damage)

	wp.hits = wp.hits + 1
	wp.lastHit = CurTime()

	if (wp.cooldown) then
		wp.nextHit = wp.lastHit + wp.cooldown
	end

	if (wp.maxHits and wp.hits >= wp.maxHits) then
		wp.enabled = false
	end

	if (wp.hp) then
		wp.hp = wp.hp - rawDamage

		if (wp.hp <= 0 and !wp.destroyed) then
			wp.destroyed = true

			if (def.OnDestroyed) then
				def.OnDestroyed(ent, wp, dmginfo)
			end

			hook.Run("GratuaNextbotWeakpointDestroyed", ent, wp.id, dmginfo)
		end
	end

	if (def.hitSound) then
		ent:EmitSound(def.hitSound)
	end

	if (def.hitEffect) then
		local fx = EffectData()
		fx:SetOrigin(wpPos or hitPos)
		if (dir) then
			fx:SetNormal(dir * -1)
		end

		util.Effect(def.hitEffect, fx, true, true)
	end

	local attacker = dmginfo:GetAttacker()

	if (def.confirm != false and IsValid(attacker) and attacker:IsPlayer()) then
		netstream.Start(attacker, "ix.gratuaNB.WeakpointHit", ent, wp.id, wpPos or hitPos)
	end

	hook.Run("GratuaNextbotWeakpointHit", ent, wp.id, dmginfo, attacker)

	return wp
end
