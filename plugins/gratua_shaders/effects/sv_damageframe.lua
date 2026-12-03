local PLUGIN = PLUGIN

--[[
	Tells a player where they were just hit, so the L17 impact frame can point
	at it. Nothing else in the schema sends the VICTIM a direction - the
	hitmarker plugin reports to the attacker - so this is the one message.

	CalculatePlayerDamage is the all-damage seam. ScalePlayerDamage is
	bullet-only, and projectile damage bypasses it entirely, which would have
	left explosions and thrown weapons with no wedge at all.

	The source is the ATTACKER, not the inflictor: for projectile damage the
	inflictor is the rocket/grenade rather than whoever fired it, so pointing
	at the inflictor would aim the wedge at the shell instead of the shooter.
	The inflictor is only a fallback for damage with no living attacker.
]]

-- damage that maps to a full-strength wedge; anything above just saturates
local SEVERITY_SCALE = 60

function PLUGIN:CalculatePlayerDamage(client, dmginfo, hitgroup)
	if (!IsValid(client) or !client:IsPlayer()) then return end

	local damage = dmginfo:GetDamage()
	if (damage <= 0) then return end

	-- IsValid() already rejects the world entity, so falling and drowning fall
	-- through to a nil source on their own - but say it out loud, because
	-- relying on that quirk would point a wedge at the map origin the moment
	-- it changed
	local function Sourced(ent)
		return IsValid(ent) and ent != client and !ent:IsWorld()
	end

	local attacker = dmginfo:GetAttacker()
	local source

	if (Sourced(attacker)) then
		source = attacker:GetPos()
	else
		local inflictor = dmginfo:GetInflictor()

		if (Sourced(inflictor)) then
			source = inflictor:GetPos()
		end
	end

	-- source stays nil for world damage (falling, drowning, burning): the
	-- client then flashes and drains without pointing anywhere, which is
	-- correct - there is no direction to point at
	netstream.Start(client, "ixDamageFrame", {
		s = math.Clamp(damage / SEVERITY_SCALE, 0.15, 1),
		p = source
	})
end
