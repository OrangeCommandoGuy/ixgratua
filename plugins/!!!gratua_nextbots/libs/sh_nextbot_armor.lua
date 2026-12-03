ix.nbArmor = ix.nbArmor or {}

local UNARMORED_TYPES = bit.bor(DMG_FALL, DMG_DROWN, DMG_DROWNRECOVER, DMG_POISON, DMG_NERVEGAS, DMG_RADIATION, DMG_ACID)

ix.nbArmor.unarmoredTypes = UNARMORED_TYPES

function ix.nbArmor.Soak(armor, damage)
	if ((armor or 0) <= 0 or damage <= 0) then
		return 0, damage, false
	end

	local absorbed = math.min(armor, damage)

	return absorbed, damage - absorbed, absorbed >= armor
end

function ix.nbArmor.Get(ent)
	if (ent.nbArmor == nil) then
		ent.nbArmor = ent.startArmor or 0
	end

	return ent.nbArmor
end

function ix.nbArmor.GetMax(ent)
	return ent.startArmor or 0
end

function ix.nbArmor.Set(ent, value)
	ent.nbArmor = math.max(0, value or 0)

	if (ent.SetNetVar) then
		ent:SetNetVar("nbArmor", ent.nbArmor > 0 and ent.nbArmor or nil)
	end

	return ent.nbArmor
end

function ix.nbArmor.Process(ent, dmginfo, wp)
	local armor = ix.nbArmor.Get(ent)
	if (armor <= 0) then return end

	local damage = dmginfo:GetDamage()
	if (damage <= 0) then return end
	if (dmginfo:IsDamageType(UNARMORED_TYPES)) then return end

	if (ix.statusEffect and ix.statusEffect.IgnoresArmor
		and ix.statusEffect.IgnoresArmor(ent)) then return end

	local attacker = dmginfo:GetAttacker()

	if (wp and wp.def.ignoreArmor) then
		hook.Run("GratuaNextbotArmorBypassed", ent, wp.id, dmginfo)

		return
	end

	local ammoMul = (ix.gcammo and ix.gcammo.LayerMul
		and ix.gcammo.LayerMul(ix.gcammo.KindFromDamage(dmginfo, ent), "armor")) or 1

	local absorbed, remaining, broke

	if (ammoMul == 1) then
		absorbed, remaining, broke = ix.nbArmor.Soak(armor, damage)
	else
		absorbed, remaining, broke = ix.gcammo.SoakLayer(armor, damage, ammoMul)
	end

	ix.nbArmor.Set(ent, armor - absorbed)
	dmginfo:SetDamage(remaining)

	if (ix.hitmarker and ix.hitmarker.Report) then
		ix.hitmarker.Report(attacker, ent, absorbed, false, dmginfo:GetDamagePosition(), "armor", broke)
	end

	hook.Run("GratuaNextbotArmorHit", ent, absorbed, dmginfo, attacker)

	if (broke) then
		hook.Run("GratuaNextbotArmorBroken", ent, dmginfo, attacker)
	end

	return absorbed, broke
end
