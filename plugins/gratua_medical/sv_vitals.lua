local IsValid = IsValid
local math = math
local timer = timer
local netstream = netstream

local function IsStatusDamage(client)
	return (ix.statusEffect and ix.statusEffect.IsStatusDamage
		and ix.statusEffect.IsStatusDamage(client)) == true
end

local function Flush(client)
	if (!IsValid(client)) then
		return
	end

	local pending = client.ixMedicalImpact

	client.ixMedicalImpact = nil

	if (!pending) then
		return
	end

	netstream.Start(client, "ixMedicalImpact", pending.fraction, pending.bCamera,
		pending.dirX, pending.dirY)
end

function ix.medical.SendShock(client, attacker, damageTaken)
	if (!IsValid(client) or !client:IsPlayer() or damageTaken <= 0) then
		return
	end

	local maxHealth = math.max(client:GetMaxHealth(), 1)
	local fraction = math.Clamp(damageTaken / maxHealth, 0, 1)
	local bCamera = !IsStatusDamage(client)
	local dirX, dirY

	if (IsValid(attacker) and attacker != client
	and (attacker:IsPlayer() or attacker:IsNPC() or attacker:IsNextBot())) then
		local origin = attacker:GetPos()
		local target = client:GetPos()

		dirX, dirY = ix.medical.GetVitalsBearing(client:EyeAngles().y,
			origin.x - target.x, origin.y - target.y)
	end

	local pending = client.ixMedicalImpact

	if (pending) then
		pending.fraction = math.min(pending.fraction + fraction, 1)
		pending.bCamera = pending.bCamera or bCamera

		if (dirX and fraction >= pending.strongest) then
			pending.dirX, pending.dirY, pending.strongest = dirX, dirY, fraction
		end

		return
	end

	client.ixMedicalImpact = {
		fraction = fraction,
		dirX = dirX,
		dirY = dirY,
		strongest = dirX and fraction or -1,
		bCamera = bCamera
	}

	timer.Simple(ix.medical.IMPACT_WINDOW, function()
		Flush(client)
	end)
end
