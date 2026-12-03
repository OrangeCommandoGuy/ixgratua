local ZONE_FIELDS = {
	cap = {min = 1, max = 64, decimals = 0},
	spawnPerCycle = {min = 1, max = 32, decimals = 0},
	activationPad = {min = 0, max = 20000, decimals = 0},
	emptyGrace = {min = 0, max = 600, decimals = 1},
	guardRadius = {min = 0, max = 20000, decimals = 0},
	waveRespawnAt = {min = 0, max = 64, decimals = 0},
	policy = {policy = true}
}

local ZONE_FIELD_ORDER = {"cap", "spawnPerCycle", "activationPad", "emptyGrace", "guardRadius", "waveRespawnAt", "policy"}

ix.command.Add("NbSpawn", {
	description = "@cmdNbSpawn",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.number, ix.type.string},
	OnRun = function(self, client, class, count, faction)
		if (!ix.nbSpawner.IsNextbotClass(class)) then
			return "@nbUnknownClass", tostring(class)
		end

		count = math.Clamp(math.floor(count), 1, 32)

		local squad = ix.nbSpawner.SpawnSquad(class, client:GetEyeTrace().HitPos, count, faction)

		if (!navmesh.IsLoaded()) then
			client:NotifyLocalized("nbNoNavmesh")
		end

		return "@nbSpawned", #squad, class, faction
	end
})

ix.command.Add("NbSetFaction", {
	description = "@cmdNbSetFaction",
	adminOnly = true,
	arguments = {ix.type.string},
	OnRun = function(self, client, faction)
		local ent = client:GetEyeTrace().Entity

		if (!IsValid(ent) or !ent.isGratuaNextbot) then
			return "@nbNotLookingAtBot"
		end

		ent:SetFaction(faction)

		return "@nbFactionSet", ent:GetClass(), faction
	end
})

ix.command.Add("NbClear", {
	description = "@cmdNbClear",
	adminOnly = true,
	OnRun = function(self, client)
		return "@nbCleared", ix.nbSpawner.Clear()
	end
})

ix.command.Add("NbDirector", {
	description = "@cmdNbDirector",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.string, ix.type.number},
	OnRun = function(self, client, class, faction, cap)
		if (!ix.nbSpawner.IsNextbotClass(class)) then
			return "@nbUnknownClass", tostring(class)
		end

		cap = math.Clamp(math.floor(cap), 1, 64)
		ix.nbSpawner.StartDirector(class, faction, cap, client:GetPos())

		if (!navmesh.IsLoaded()) then
			client:NotifyLocalized("nbNoNavmesh")
		end

		return "@nbDirectorStarted", class, faction, cap
	end
})

ix.command.Add("NbDirectorStop", {
	description = "@cmdNbDirectorStop",
	adminOnly = true,
	OnRun = function(self, client)
		ix.nbSpawner.StopDirector()

		return "@nbDirectorStopped"
	end
})

ix.command.Add("NbIdleSpotSave", {
	description = "@cmdNbIdleSpotSave",
	adminOnly = true,
	OnRun = function(self, client)
		return "@nbIdleSpotsSaved", ix.nbIdleSpot.Save(), game.GetMap()
	end
})

ix.command.Add("NbIdleSpotTag", {
	description = "@cmdNbIdleSpotTag",
	adminOnly = true,
	arguments = {ix.type.string},
	OnRun = function(self, client, tag)
		local ent = client:GetEyeTrace().Entity

		if (!IsValid(ent) or !ent.isGratuaNextbotIdleSpot) then
			return "@nbNotLookingAtIdleSpot"
		end

		ent:SetSpotTag(tag)

		return "@nbIdleSpotTagSet", tag
	end
})

ix.command.Add("NbIdleSpotClear", {
	description = "@cmdNbIdleSpotClear",
	adminOnly = true,
	OnRun = function(self, client)
		local n = 0

		for spot in pairs(table.Copy(ix.nbIdleSpot.spots)) do
			if (IsValid(spot)) then
				spot:Remove()
				n = n + 1
			end
		end

		ix.nbIdleSpot.Save()

		return "@nbIdleSpotsRemoved", n
	end
})

ix.command.Add("NbPatrolClear", {
	description = "@cmdNbPatrolClear",
	adminOnly = true,
	OnRun = function(self, client)
		local n = #ix.nbPatrol.routes
		ix.nbPatrol.routes = {}
		ix.nbPatrol.Save()

		return "@nbPatrolCleared", n, game.GetMap()
	end
})

ix.command.Add("NbZoneAdd", {
	description = "@cmdNbZoneAdd",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.string, ix.type.string, ix.type.number, ix.type.number},
	OnRun = function(self, client, id, class, faction, radius, cap)
		if (!ix.nbSpawner.IsNextbotClass(class)) then
			return "@nbUnknownClass", tostring(class)
		end

		if (ix.nbZone.Get(id)) then
			return "@nbZoneExists", id
		end

		local zone = ix.nbZone.Register(id, {
			shape = {
				kind = "sphere",
				pos = client:GetEyeTrace().HitPos,
				radius = math.Clamp(radius, 100, 20000)
			},
			class = class,
			faction = faction,
			cap = math.Clamp(math.floor(cap), 1, 64)
		})
		ix.nbZone.Save()

		if (!navmesh.IsLoaded()) then
			client:NotifyLocalized("nbNoNavmesh")
		end

		return "@nbZoneAdded", id, class, faction, math.floor(zone.shape.radius), zone.cap
	end
})

ix.command.Add("NbZoneSet", {
	description = "@cmdNbZoneSet",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.string, ix.type.string},
	OnRun = function(self, client, id, field, value)
		local zone = ix.nbZone.Get(id)
		if (!zone) then return "@nbZoneUnknown", tostring(id) end

		local rule = ZONE_FIELDS[field]
		if (!rule) then
			return "@nbZoneUnknownField", tostring(field), table.concat(ZONE_FIELD_ORDER, ", ")
		end

		if (rule.policy) then
			if (!ix.nbZonePolicies[value]) then
				return "@nbZoneBadPolicy", tostring(value), table.concat(table.GetKeys(ix.nbZonePolicies), ", ")
			end

			zone.policy = value
		else
			local number = tonumber(value)
			if (!number) then
				return "@nbZoneUnknownField", tostring(field), table.concat(ZONE_FIELD_ORDER, ", ")
			end

			zone[field] = math.Round(math.Clamp(number, rule.min, rule.max), rule.decimals)
		end

		ix.nbZone.Save()

		return "@nbZoneFieldSet", id, field, tostring(zone[field])
	end
})

ix.command.Add("NbZoneList", {
	description = "@cmdNbZoneList",
	adminOnly = true,
	OnRun = function(self, client)
		local lines = {}

		for id, zone in pairs(ix.nbZone.list) do
			lines[#lines + 1] = L(
				"nbZoneListLine",
				client,
				id,
				tostring(zone.class),
				tostring(zone.faction),
				zone.cap,
				zone:CountLive(),
				zone.active and L("nbZoneListActive", client) or ""
			)
		end

		if (#lines == 0) then
			return "@nbZoneNone", game.GetMap()
		end

		return table.concat(lines, "\n")
	end
})

ix.command.Add("NbZoneRemove", {
	description = "@cmdNbZoneRemove",
	adminOnly = true,
	arguments = {ix.type.string},
	OnRun = function(self, client, id)
		if (!ix.nbZone.Get(id)) then
			return "@nbZoneUnknown", tostring(id)
		end

		ix.nbZone.Remove(id)
		ix.nbZone.Save()

		return "@nbZoneRemoved", id
	end
})

ix.command.Add("NbZoneClear", {
	description = "@cmdNbZoneClear",
	adminOnly = true,
	OnRun = function(self, client)
		local n = ix.nbZone.Count()
		ix.nbZone.Clear()
		ix.nbZone.Save()

		return "@nbZonesCleared", n, game.GetMap()
	end
})
