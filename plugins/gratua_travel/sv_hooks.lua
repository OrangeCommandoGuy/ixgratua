local PLUGIN = PLUGIN

function PLUGIN:InitPostEntity()
	ix.spaceFlights.bWorldReady = true
	ix.spaceFlights.RestoreOnMapLoad()
end

function PLUGIN:SaveData()
	ix.spaceFlights.store.FlushState()
end

function PLUGIN:KeyPress(client, key)
	if (key != IN_USE or !client:GetCharacter()) then return end
	if ((client.ixTrUseAt or 0) > CurTime()) then return end
	client.ixTrUseAt = CurTime() + 0.4

	local zone, locationID = ix.transfer.GetZoneAt(client:GetPos())
	if (!zone) then return end

	ix.transfer.Use(client, locationID, zone)
end

local prohibited = {["hyper_off"] = true, ["hyper_on"] = true}

function PLUGIN:PlayerUse(client, entity)
	if (ix.spaceFlights.IsHubMap()) then
		if (entity:GetClass() == "func_button" and prohibited[entity:GetName()]) then
			return false
		end
	end
end

function PLUGIN:PhysgunPickup(client, ent)
	if (IsValid(ent) and ent.ixSpacePropEditable and CAMI.PlayerHasAccess(client, "Helix - Manage Galaxy Props")) then
		return true
	end
end

function PLUGIN:PhysgunDrop(client, ent)
	if (IsValid(ent) and ent.ixSpacePropEditable) then
		local phys = ent:GetPhysicsObject()
		if (IsValid(phys)) then
			phys:EnableMotion(false)
		end
	end
end
