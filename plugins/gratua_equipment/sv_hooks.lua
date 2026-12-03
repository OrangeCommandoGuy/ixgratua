local PLUGIN = PLUGIN

local REGEN_INTERVAL = 0.1
local REGEN_TIMER = "ixShieldRegen"

function PLUGIN:GetHookCallPriority(hookName)
	if (hookName == "CalculatePlayerDamage") then return 2000 end
	if (hookName == "EntityTakeDamage") then return 2000 end
end

local function Absorb(target, dmginfo, hitgroup)
	local remaining, bBroke, absorbed = target:TakeShieldDamage(dmginfo)

	if (ix.hitmarker and ix.hitmarker.Report) then
		ix.hitmarker.Report(dmginfo:GetAttacker(), target, absorbed,
			hitgroup == HITGROUP_HEAD, dmginfo:GetDamagePosition(), "shield", bBroke)
	end

	dmginfo:SetDamage(remaining)

	return remaining <= 0
end

local function Shielded(target, dmginfo)
	return IsValid(target) and target:HasShield() and target:GetShield() > 0
		and ix.shield.CanBlock(dmginfo) and dmginfo:GetDamage() > 0
end

function PLUGIN:CalculatePlayerDamage(client, dmginfo, hitgroup)
	if (ix.shield.SoakBubble and ix.shield.SoakBubble(client, dmginfo)) then
		return true
	end

	if (!Shielded(client, dmginfo)) then return end

	if (Absorb(client, dmginfo, hitgroup)) then return true end
end

function PLUGIN:EntityFireBullets(attacker, data)
	if (!ix.shield.BubbleIntercept) then return end

	if (ix.shield.BubbleIntercept(attacker, data)) then
		return true
	end
end

function PLUGIN:EntityTakeDamage(target, dmginfo)
	if (!IsValid(target) or target:IsPlayer()) then return end
	if (!Shielded(target, dmginfo)) then return end

	local blocked = Absorb(target, dmginfo, nil)
	if (blocked and target.isGratuaNextbot and target.OnAttacked) then
		target:OnAttacked(dmginfo)
	end
end

local function Reset(client)
	if (!IsValid(client)) then return end

	client.ixShieldRegenAt = nil

	if (!ix.shield.RefreshGenerator(client)) then
		client:SetShield(0)

		return
	end

	client:RestoreShield(true)
end

function PLUGIN:PlayerSpawn(client)
	timer.Simple(0, function()
		Reset(client)
	end)
end

function PLUGIN:PlayerLoadedCharacter(client)
	Reset(client)
end

function PLUGIN:PrePlayerLoadedCharacter(client)
	ix.shield.SetGenerator(client, false)
end

function PLUGIN:PlayerDisconnected(client)
	ix.shield.Untrack(client)
end

local function Alive(ent)
	if (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot()) then
		return ent.Alive and ent:Alive() or (ent.Health and ent:Health() > 0)
	end

	return true
end

local function Regen(ent)
	if (!ent:HasShield()) then return end

	local maximum = ent:GetMaxShield()
	local current = ent:GetShield()

	if (!Alive(ent) or !ent:CanShieldRegen() or !ix.shield.HasGenerator(ent)) then
		if (!ix.shield.IsExternallyCharged(ent)) then
			ix.shield.SetCharging(ent, false)
		end

		return
	end

	if (current >= maximum) then
		if (ix.shield.IsCharging(ent)) then
			ix.shield.SetCharging(ent, false)
			ix.shield.EmitCycle(ent, false)
		end

		return
	end

	ix.shield.SetCharging(ent, true)
	ent:AddShield(ix.shield.GetRegenRate(ent) * REGEN_INTERVAL, true)
end

timer.Create(REGEN_TIMER, REGEN_INTERVAL, 0, function()
	for _, client in ipairs(player.GetAll()) do
		Regen(client)
	end

	for ent in pairs(ix.shield.GetTracked()) do
		if (!IsValid(ent)) then
			ix.shield.Untrack(ent)
			continue
		end

		if (!ent:IsPlayer()) then
			Regen(ent)
		end
	end
end)
