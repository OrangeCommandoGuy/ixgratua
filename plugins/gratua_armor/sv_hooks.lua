local Color = Color
local timer = timer
local IsValid = IsValid
local math = math
local Angle = Angle
local CurTime = CurTime
local bit = bit
local isnumber = isnumber

local STUN_TIME = 5
local THRESHOLD_TIME = 3
local HITGROUP_FRESH_WINDOW = 0.15
local TRACE_OVERSHOOT = 16
local UNHELMETED_HEAD_MUL = 2
local DEFAULT_RESIST = 1

local UNARMORED_TYPES = bit.bor(DMG_FALL, DMG_DROWN, DMG_DROWNRECOVER, DMG_POISON,
	DMG_NERVEGAS, DMG_RADIATION, DMG_ACID)

function PLUGIN:StunPlayer(client)
	client.ixStun = true
	client:ScreenFade(SCREENFADE.IN, Color(255, 255, 255, 200), 0.3, STUN_TIME)
	client:AddFlags(FL_FROZEN)
	timer.Create("ixStunHandle"..client:SteamID(), STUN_TIME, 1, function()
		if (IsValid(client)) then
			client:RemoveFlags(FL_FROZEN)
			client.ixStun = nil
		end
	end)
end

function PLUGIN:CharacterLoaded(character)
	local client = character:GetPlayer()
	if (client.ixArmor) then
		client.ixArmor = nil
	end
end

function PLUGIN:ResolveHitGroupFromPosition(client, dmginfo)
	if (!ix.projectile or !ix.projectile.ResolveHitGroup) then return HITGROUP_CHEST end

	local origin = dmginfo:GetDamagePosition()

	if (origin == vector_origin) then
		local inflictor = dmginfo:GetInflictor()
		origin = IsValid(inflictor) and inflictor:GetPos() or vector_origin
	end

	if (origin == vector_origin) then return HITGROUP_CHEST end

	local center = client:WorldSpaceCenter()
	local dir = center - origin

	if (dir:LengthSqr() < 1) then return HITGROUP_CHEST end

	dir:Normalize()

	local group = ix.projectile.ResolveHitGroup(client, origin, center + dir * TRACE_OVERSHOOT)

	if (group == HITGROUP_GENERIC or group == HITGROUP_GEAR) then return HITGROUP_CHEST end

	return group
end

function PLUGIN:ResolveHitGroup(client, dmginfo, hitgroup)
	if (client.ixHmHitGroup and (CurTime() - (client.ixHmHitGroupTime or 0)) <= HITGROUP_FRESH_WINDOW) then
		return client.ixHmHitGroup
	end

	if (isnumber(hitgroup) and hitgroup != HITGROUP_GENERIC and hitgroup != HITGROUP_GEAR) then
		return hitgroup
	end

	return self:ResolveHitGroupFromPosition(client, dmginfo)
end

function PLUGIN:ApplyPainResponse(client, armorType, dmginfo)
	local stun = armorType.stun
	local fallover = armorType.fallover

	if (!stun and !fallover) then return end

	if (!client.ixThresholdTimer or client.ixThresholdTimer < CurTime()) then
		client.ixThresholdTimer = CurTime() + THRESHOLD_TIME
		client.ixPainThreshold = 0
	end

	client.ixPainThreshold = (client.ixPainThreshold or 0) + dmginfo:GetDamage()

	local chance = math.random(0, 100)

	if (fallover and client.ixPainThreshold > fallover.threshold) then
		if (chance < fallover.chance) then
			client:SetRagdolled(true)
		end

		return
	end

	if (stun and client.ixPainThreshold > stun.threshold and chance < stun.chance and !client.ixStun) then
		self:StunPlayer(client)
	end
end

function PLUGIN:CalculatePlayerDamage(client, dmginfo, hitgroup)
	local armor = client.ixArmor
	if (!armor) then return end

	if (dmginfo:IsDamageType(UNARMORED_TYPES)) then return end

	if (ix.statusEffect and ix.statusEffect.IgnoresArmor
		and ix.statusEffect.IgnoresArmor(client)) then return end

	local armorType = ix.armortypes:Get(armor:GetData("armorType", armor.armorType))
	if (!armorType) then return end

	local group = self:ResolveHitGroup(client, dmginfo, hitgroup)
	local durability = armor:GetDurability()

	if (!durability or !durability[group]) then return end

	if (group == HITGROUP_HEAD and !armor:HasHelmet(client)) then
		dmginfo:ScaleDamage(UNHELMETED_HEAD_MUL)

		return
	end

	if (armor:IsBroken(group)) then return end

	client:EmitSound(armor.impactSounds[math.random(1, #armor.impactSounds)], 75, 100, 1, CHAN_VOICE)
	client:ViewPunch(Angle(math.random(-4, 4), math.random(-4, 4), math.random(-4, 4)))

	local incoming = dmginfo:GetDamage()
	local ammoMul = (ix.gcammo and ix.gcammo.LayerMul
		and ix.gcammo.LayerMul(ix.gcammo.KindFromDamage(dmginfo, client), "armor")) or 1

	if (ammoMul != 1) then
		dmginfo:SetDamage(incoming * ammoMul)
	end

	local spent = armor:Damage(dmginfo, group) or 0

	if (ammoMul != 1 and ammoMul > 0) then
		dmginfo:SetDamage(dmginfo:GetDamage() / ammoMul)
	end

	self:ApplyPainResponse(client, armorType, dmginfo)

	if (math.random(0, 100) < armorType.chanceToBreakThrough) then
		dmginfo:SetDamage(dmginfo:GetDamage() / armor:GetData("resist", DEFAULT_RESIST))
	else
		dmginfo:ScaleDamage(0)
	end

	if (ix.hitmarker and ix.hitmarker.Report) then
		ix.hitmarker.Report(dmginfo:GetAttacker(), client, spent,
			group == HITGROUP_HEAD, dmginfo:GetDamagePosition(), "armor", armor:IsBroken(group))
	end
end
