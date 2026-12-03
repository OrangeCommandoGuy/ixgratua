ix.event = ix.event or {}

local TICK = 0.5
local DMG_MAP = {
	burn = DMG_BURN,
	shock = DMG_SHOCK,
	poison = DMG_POISON,
	radiation = DMG_RADIATION
}

function ix.event.HazardTick()
	if (!ix.region) then return end

	for _, ev in pairs(ix.event:GetAll()) do
		if (ev.active) then
			for _, z in ipairs(ev:GetZones()) do
				local dps = istable(z.hazard) and tonumber(z.hazard.dps)
				if (dps and dps > 0) then
					local region = ix.region.Get(ev:RegionID(z.id))
					if (region) then
						for _, client in pairs(region:GetMembers()) do
							if (IsValid(client) and client:Alive()) then
								local dmg = DamageInfo()
								dmg:SetDamage(dps * TICK)
								dmg:SetDamageType(DMG_MAP[z.hazard.type] or DMG_GENERIC)
								dmg:SetAttacker(game.GetWorld())
								dmg:SetInflictor(game.GetWorld())
								client:TakeDamageInfo(dmg)
							end
						end
					end
				end
			end
		end
	end
end

timer.Create("ixEventHazard", TICK, 0, ix.event.HazardTick)
