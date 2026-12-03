ix.wepStatus = ix.wepStatus or {}

ix.wepStatus.Decay = 14
ix.wepStatus.tracked = ix.wepStatus.tracked or {}

function ix.wepStatus.Roll(weapon)
	local low = weapon.statusChargeMin or 55
	local high = weapon.statusChargeMax or 110

	return math.random(math.min(low, high), math.max(low, high))
end

function ix.wepStatus.AmmoStatus(ammoKind)
	local def = ammoKind and ix.gcammo and ix.gcammo.Get(ammoKind)

	return def and def.status or nil
end

function ix.wepStatus.Resolve(weapon, ammoKind, pick)
	local pool = weapon and weapon.chargeStatusEffects
	local out = {}

	if (pool and #pool > 0) then
		local entry = pool[math.Clamp(pick or 1, 1, #pool)]

		out[#out + 1] = istable(entry) and entry.id or entry
	end

	local ammo = ix.wepStatus.AmmoStatus(ammoKind)
	if (ammo) then
		out[#out + 1] = ammo
	end

	return out
end

function ix.wepStatus.Charge(victim, amount, weapon, ammoKind)
	if (!IsValid(victim) or !amount or amount <= 0 or !weapon) then return end

	local pool = weapon.chargeStatusEffects
	local hasPool = pool and #pool > 0

	if (!hasPool and !ix.wepStatus.AmmoStatus(ammoKind)) then return end

	local now = CurTime()
	local decay = weapon.statusChargeDecay or ix.wepStatus.Decay

	local charge = math.max(0, (victim.ixStatusCharge or 0)
		- decay * (now - (victim.ixStatusChargeAt or now)))

	if (charge <= 0 or !victim.ixStatusThreshold) then
		victim.ixStatusThreshold = ix.wepStatus.Roll(weapon)
	end

	charge = charge + amount
	victim.ixStatusChargeAt = now
	victim.ixStatusDecay = decay
	ix.wepStatus.tracked[victim] = true

	if (charge < victim.ixStatusThreshold) then
		victim.ixStatusCharge = charge

		if (victim.SetNetVar) then
			victim:SetNetVar("ixStatusFrac", charge / victim.ixStatusThreshold)
		end

		return false
	end

	victim.ixStatusCharge = 0
	victim.ixStatusThreshold = nil
	ix.wepStatus.tracked[victim] = nil

	if (victim.SetNetVar) then
		victim:SetNetVar("ixStatusFrac", 0)
	end

	return true
end

function ix.wepStatus.ChargeThink()
	if (table.IsEmpty(ix.wepStatus.tracked)) then return end

	local now = CurTime()
	local ft = FrameTime()

	for victim in pairs(ix.wepStatus.tracked) do
		if (!IsValid(victim) or !victim.ixStatusThreshold) then
			ix.wepStatus.tracked[victim] = nil
			continue
		end

		victim.ixStatusCharge = math.max(0, (victim.ixStatusCharge or 0)
			- (victim.ixStatusDecay or ix.wepStatus.Decay) * ft)
		victim.ixStatusChargeAt = now

		if (victim.ixStatusCharge <= 0) then
			victim.ixStatusThreshold = nil
			ix.wepStatus.tracked[victim] = nil

			if (victim.SetNetVar) then
				victim:SetNetVar("ixStatusFrac", 0)
			end
		elseif ((victim.ixStatusNetAt or 0) <= now) then
			victim.ixStatusNetAt = now + 0.1

			if (victim.SetNetVar) then
				victim:SetNetVar("ixStatusFrac", victim.ixStatusCharge / victim.ixStatusThreshold)
			end
		end
	end
end

function ix.wepStatus.ResolveWeapon(weapon, inflictor)
	if (IsValid(weapon) and weapon.gratuaBase) then return weapon end

	if (!IsValid(inflictor)) then return end

	local fromInflictor = inflictor.gratuaBase and inflictor or inflictor.weapon

	if (IsValid(fromInflictor) and fromInflictor.gratuaBase) then return fromInflictor end
end

if (CLIENT) then
	local BAR_W, BAR_H = 46, 4
	local FADE = 0.2
	local HOLD = 3
	local CHASE = 9

	local SND_LANDED = "hm/killmarker.ogg"
	local SND_FILLED = "hm/hitmarkfail.ogg"

	local function Muted()
		return GetNetVar("muteSound", false) or !ix.option.Get("hmSound", true)
	end

	netstream.Hook("ixGcStatusMark", function(landed)
		if (Muted()) then return end

		surface.PlaySound(landed and SND_LANDED or SND_FILLED)
	end)

	local held, heldAt, shown, shownAlpha = nil, 0, 0, 0

	function ix.wepStatus.DrawTargetBar()
		local client = LocalPlayer()
		if (!IsValid(client) or !client:Alive()) then return end

		local wep = client:GetActiveWeapon()
		if (!IsValid(wep) or !wep.gratuaBase) then return end

		local trace = client:GetEyeTraceNoCursor()
		local ent = trace and trace.Entity
		local now = CurTime()

		if (IsValid(ent) and ent:GetNetVar("ixStatusFrac", 0) > 0) then
			if (ent != held) then
				shown, shownAlpha = 0, 0
			end

			held, heldAt = ent, now
		elseif (!IsValid(held) or (now - heldAt) > HOLD) then
			held = nil

			return
		end

		local frac = math.Clamp(held:GetNetVar("ixStatusFrac", 0), 0, 1)
		local top = held:WorldSpaceCenter() + Vector(0, 0, held:OBBMaxs().z * 0.5 + 20)
		local screen = top:ToScreen()
		if (!screen.visible) then return end

		local rate = math.Clamp(FrameTime() * CHASE, 0, 1)

		shown = Lerp(rate, shown, frac)
		shownAlpha = Lerp(rate, shownAlpha, math.Clamp(frac / FADE, 0, 1)
			* math.Clamp((HOLD - (now - heldAt)) / (HOLD * 0.5), 0, 1))

		if (shownAlpha <= 0.004) then return end

		local GC = ix.gratua
		local w = GC and GC.Scale(BAR_W) or BAR_W
		local h = GC and GC.Scale(BAR_H) or BAR_H
		local x, y = screen.x - w * 0.5, screen.y

		surface.SetDrawColor(0, 0, 0, 200 * shownAlpha)
		surface.DrawRect(x - 1, y - 1, w + 2, h + 2)

		surface.SetDrawColor(20, 25, 30, 220 * shownAlpha)
		surface.DrawRect(x, y, w, h)

		surface.SetDrawColor(Lerp(shown, 220, 255), Lerp(shown, 220, 150), Lerp(shown, 235, 70),
			235 * shownAlpha)
		surface.DrawRect(x, y, w * shown, h)
	end

	return
end

function ix.wepStatus.Mark(attacker, landed)
	if (!IsValid(attacker) or !attacker:IsPlayer()) then return end

	netstream.Start(attacker, "ixGcStatusMark", landed)
end

function ix.wepStatus.Soak(victim, absorbed, remaining)
	if (!IsValid(victim)) then return 0 end

	local amount = math.max(0, tonumber(absorbed) or 0)

	if (amount <= 0) then return 0 end

	if ((remaining or 0) > 0) then
		victim.ixStatusSoaked = (victim.ixStatusSoaked or 0) + amount

		return 0
	end

	return amount
end

function ix.wepStatus.TakeSoaked(victim)
	if (!IsValid(victim)) then return 0 end

	local soaked = victim.ixStatusSoaked or 0
	victim.ixStatusSoaked = nil

	return soaked
end

function ix.wepStatus.Apply(victim, attacker, weapon, amount, ammoKind)
	if (!victim.ApplyStatusEffect) then return end
	if (!victim:IsPlayer() and !victim:IsNPC() and !victim:IsNextBot()) then return end

	local filled = ix.wepStatus.Charge(victim, amount, weapon, ammoKind)
	if (filled == nil) then return end

	if (!filled) then return ix.wepStatus.Mark(attacker, false) end

	local pool = weapon.chargeStatusEffects
	local pick = (pool and #pool > 0) and math.random(#pool) or 1
	local applied = 0

	for _, id in ipairs(ix.wepStatus.Resolve(weapon, ammoKind, pick)) do
		victim:ApplyStatusEffect(id, attacker)
		applied = applied + 1
	end

	ix.wepStatus.Mark(attacker, applied > 0)
end
