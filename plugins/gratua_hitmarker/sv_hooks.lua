local PLUGIN = PLUGIN

ix.hitmarker = ix.hitmarker or {}

local HM_WINDOW = 0.045
local HEAD = HITGROUP_HEAD or 1

local IGNORE = {
	prop_ragdoll = true
}

local LAYER_RANK = {armor = 1, shield = 2}
local LAYER_ID = {armor = 1, shield = 2}

local function IsLabEvent(target, attacker, inflictor)
	return (IsValid(target) and target.nbLabRunID != nil)
		or (IsValid(attacker) and attacker.nbLabRunID != nil)
		or (IsValid(inflictor) and inflictor.nbLabRunID != nil)
end

PLUGIN.windows = PLUGIN.windows or {}

function PLUGIN:ScaleNPCDamage(npc, hitgroup, dmginfo)
	npc.ixHmHitGroup = hitgroup
	npc.ixHmHitGroupTime = CurTime()
end

function PLUGIN:ScalePlayerDamage(client, hitgroup, dmginfo)
	client.ixHmHitGroup = hitgroup
	client.ixHmHitGroupTime = CurTime()
end

local function WasHeadshot(ent)
	return ent.ixHmHitGroup == HEAD and (CurTime() - (ent.ixHmHitGroupTime or 0)) < 0.1
end

local function DisplayName(ent, client)
	if (ent:IsPlayer()) then
		local char = ent.GetCharacter and ent:GetCharacter()
		return (char and char:GetName()) or ent:Name()
	end

	local targetname = ent.GetName and ent:GetName() or ""
	if (targetname != "") then return targetname end

	if (ent.isCompanion and ent.nameKey) then
		return L(ent.nameKey, client)
	end

	return (ent.GetClass and ent:GetClass()) or "?"
end

local function HitPos(target, dmginfo)
	local pos = dmginfo:GetDamagePosition()
	if (pos == vector_origin) then
		return target:WorldSpaceCenter()
	end

	return pos
end

local function WeaponName(attacker, inflictor)
	local wep = attacker.GetActiveWeapon and attacker:GetActiveWeapon()
	if (IsValid(wep)) then
		return (wep.GetPrintName and wep:GetPrintName()) or wep:GetClass()
	end

	if (IsValid(inflictor)) then
		return inflictor:GetClass()
	end

	return "—"
end

function PLUGIN:FlushHitWindow(attacker)
	local w = self.windows[attacker]
	self.windows[attacker] = nil

	if (!w or !IsValid(attacker) or !attacker:IsPlayer()) then return end

	netstream.Start(
		attacker,
		"ixHmHit",
		math.min(w.dmg, 65535),
		w.head,
		w.pos or vector_origin,
		LAYER_ID[w.layer] or 0,
		w.broke or false
	)
end

function ix.hitmarker.Report(attacker, target, amount, bHead, pos, layer, bBroke)
	if (IsLabEvent(target, attacker)) then return end

	if (!IsValid(attacker) or !attacker:IsPlayer()) then return end
	if (!IsValid(target) or target == attacker) then return end
	if (IGNORE[target:GetClass()]) then return end

	amount = math.max(0, math.floor((amount or 0) + 0.5))

	local w = PLUGIN.windows[attacker]

	if (!w) then
		w = {dmg = 0, head = false}
		PLUGIN.windows[attacker] = w

		timer.Simple(HM_WINDOW, function()
			PLUGIN:FlushHitWindow(attacker)
		end)
	end

	w.dmg = w.dmg + amount
	w.pos = pos or w.pos

	if (bHead) then
		w.head = true
	end

	if (bBroke) then
		w.broke = true
	end

	if (layer and (LAYER_RANK[layer] or 0) > (LAYER_RANK[w.layer] or 0)) then
		w.layer = layer
	end
end

function PLUGIN:GetHookCallPriority(hookName)
	if (hookName == "CalculatePlayerDamage") then return 500 end
end

function PLUGIN:CalculatePlayerDamage(client, dmginfo, hitgroup)
	if (IsLabEvent(client, dmginfo:GetAttacker(), dmginfo:GetInflictor())) then return end

	local damage = dmginfo:GetDamage()
	if (damage <= 0) then return end

	ix.hitmarker.Report(
		dmginfo:GetAttacker(),
		client,
		damage,
		hitgroup == HEAD or WasHeadshot(client),
		HitPos(client, dmginfo),
		nil,
		false
	)
end

function PLUGIN:ReportEntityDamage(target, dmginfo, layer, bBroke)
	if (IsLabEvent(target, dmginfo:GetAttacker(), dmginfo:GetInflictor())) then return end

	if (!IsValid(target)) then return end
	if (target:IsPlayer()) then return end

	local attacker = dmginfo:GetAttacker()
	if (!IsValid(attacker) or !attacker:IsPlayer()) then return end
	if (target == attacker or target:IsWorld()) then return end
	if (IGNORE[target:GetClass()]) then return end

	local head = WasHeadshot(target)
	local creature = target:IsNPC() or target:IsNextBot() or target.isCompanion
	local dead = creature and target:Health() <= 0

	if (dead) then
		if (CurTime() - (target.ixHmKilledAt or -1) < 0.5) then return end
		target.ixHmKilledAt = CurTime()

		netstream.Start(
			attacker,
			"ixHmKill",
			math.min(math.floor(dmginfo:GetDamage() + 0.5), 65535),
			head,
			DisplayName(target, attacker),
			WeaponName(attacker, dmginfo:GetInflictor()),
			HitPos(target, dmginfo)
		)

		return
	end

	ix.hitmarker.Report(
		attacker,
		target,
		dmginfo:GetDamage(),
		head,
		HitPos(target, dmginfo),
		layer,
		bBroke
	)
end

function PLUGIN:PostEntityTakeDamage(target, dmginfo, took)
	if (!took or !IsValid(target) or target.isCompanion) then return end

	self:ReportEntityDamage(target, dmginfo)
end

function PLUGIN:CompanionDamaged(target, dmginfo, absorbed, bBroke)
	self:ReportEntityDamage(target, dmginfo, absorbed > 0 and "armor" or nil, bBroke)
end

function PLUGIN:PlayerDeath(victim, inflictor, attacker)
	if (IsLabEvent(victim, attacker, inflictor)) then return end

	if (!IsValid(attacker) or !attacker:IsPlayer() or attacker == victim) then return end
	if (CurTime() - (victim.ixHmKilledAt or -1) < 0.5) then return end

	victim.ixHmKilledAt = CurTime()

	netstream.Start(
		attacker,
		"ixHmKill",
		0,
		WasHeadshot(victim),
		DisplayName(victim, attacker),
		WeaponName(attacker, inflictor),
		victim:WorldSpaceCenter()
	)
end

function PLUGIN:PlayerDisconnected(client)
	self.windows[client] = nil
end
