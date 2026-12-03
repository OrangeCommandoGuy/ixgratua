local PLUGIN = PLUGIN

PLUGIN.PostEntityTakeDamage = nil

function PLUGIN:OnEntityCreated(entity)
	if (ix.nbDangers) then
		ix.nbDangers.OnEntityCreated(entity)
	end

	if (ix.nbPatrol) then
		ix.nbPatrol.OnEntityCreated(entity)
	end
end

function PLUGIN:EntityRemoved(entity)
	if (ix.nbDangers) then
		ix.nbDangers.OnEntityRemoved(entity)
	end
end

function PLUGIN:InitPostEntity()
	timer.Simple(2, function()
		if (ix.nbIdleSpot) then
			ix.nbIdleSpot.Load()
		end

		if (ix.nbPatrol) then
			ix.nbPatrol.Load()
		end

		if (ix.nbZone) then
			ix.nbZone.Load()
		end
	end)
end

function PLUGIN:Think()
	if (ix.nextbotManager and ix.nextbotManager.DebugThink) then
		ix.nextbotManager.DebugThink()
	end
end

function PLUGIN:EntityEmitSound(data)
	if (ix.nbHints) then
		ix.nbHints.TranslateSound(data)
	end
end

function PLUGIN:EntityFireBullets(entity, data)
	if (ix.nbHints) then
		ix.nbHints.OnFireBullets(entity, data)
	end
end

function PLUGIN:OnNPCKilled(npc, attacker, inflictor)
	if (IsValid(npc) and ix.nbHints) then
		ix.nbHints.Emit("death", npc:GetPos(), npc)
	end
end

function PLUGIN:PlayerDeath(victim, inflictor, attacker)
	if (IsValid(victim) and ix.nbHints) then
		ix.nbHints.Emit("death", victim:GetPos(), victim)
	end
end

PLUGIN.meleeWindupRange = 220

function PLUGIN:ixMeleeWindup(attacker, windup, weapon)
	if (!IsValid(attacker) or !ix.nextbotManager) then return end

	for bot in pairs(ix.nextbotManager.bots or {}) do
		if (!IsValid(bot) or bot == attacker) then continue end
		if (!bot.mobility and !bot.guard) then continue end
		if (!bot:IsEnemyOf(attacker)) then continue end
		if (!bot:CanSee(attacker)) then continue end

		local observation = bot:GetCombatObservation(attacker)
		if (!observation or !observation.visible
			or bot:GetPos():DistToSqr(observation.position) > self.meleeWindupRange * self.meleeWindupRange) then
			continue
		end

		if (bot.ReactToMeleeGuard and bot:ReactToMeleeGuard(attacker, windup, weapon)) then continue end

		if (bot.ReactToMeleeWindup) then
			bot:ReactToMeleeWindup(attacker, windup)
		end
	end
end

function PLUGIN:MeleeParry(owner, attacker, weapon, reactionOwned)
	if (reactionOwned or !IsValid(attacker) or attacker == owner) then return end

	local active = attacker.GetCurrentWeapon and attacker:GetCurrentWeapon()
		or attacker.GetActiveWeapon and attacker:GetActiveWeapon()
	if (IsValid(active) and active.gratuaSaber) then return end

	if (attacker.CancelMelee) then
		attacker:CancelMelee()
	end
end

function PLUGIN:MeleeBlocked() end

PLUGIN.meleeDamageBits = bit.bor(DMG_CLUB, DMG_SLASH)

function PLUGIN:IsMeleeDamage(dmginfo)
	if (bit.band(dmginfo:GetDamageType(), self.meleeDamageBits) != 0) then return true end

	local weapon = dmginfo.GetWeapon and dmginfo:GetWeapon()

	return IsValid(weapon) and (weapon.isMelee == true or weapon.Base == "gc_melee_base")
end

function PLUGIN:EntityTakeDamage(target, dmginfo)
	local wp

	if (target.IsDodging and target:IsDodging()) then
		if (target.dodgeMeleeImmune and self:IsMeleeDamage(dmginfo)) then
			dmginfo:SetDamage(0)

			return
		end

		dmginfo:ScaleDamage(target.dodgeDamageScale or 0.5)
	end

	if (target.isGratuaNextbot and target.OnAttacked and dmginfo:GetDamage() > 0) then
		target:OnAttacked(dmginfo)
	end

	if (target.ResolveGuard and target:ResolveGuard(dmginfo)) then
		dmginfo:SetDamage(0)

		return true
	end

	if (target.weakpoints) then
		wp = ix.nbWeakpoint.Process(target, dmginfo)
	end

	if (target.isGratuaNextbot) then
		ix.nbArmor.Process(target, dmginfo, wp)
	end

	if (!target.isGratuaNextbot or !target.bHasHUD) then return end

	local attacker = dmginfo:GetAttacker()
	if (!IsValid(attacker) or !attacker:IsPlayer()) then return end

	if ((target.nextHudHitNotify or 0) > CurTime()) then return end
	target.nextHudHitNotify = CurTime() + 0.15

	netstream.Start(attacker, "ix.gratuaNB.HUDHit", target)
end

function PLUGIN:CanPlayerHoldObject(client, entity)
	if (entity.bNoPickup) then
		return false
	end
end
