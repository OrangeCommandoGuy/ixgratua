ix.transfer = ix.transfer or {}
ix.transfer.session = ix.transfer.session or nil

local TICK = 0.5

local function RosterPlayers()
	local out = {}
	for _, client in ipairs(player.GetAll()) do
		if (client:GetCharacter() and client:Alive()) then
			out[#out + 1] = client
		end
	end
	return out
end

local function RoleOf(client)
	local char = client:GetCharacter()
	if (!char) then return "" end

	local class = char:GetClass()
	local classData = class and ix.class and ix.class.list[class]
	if (classData and classData.name) then
		return classData.name
	end

	local factionData = ix.faction and ix.faction.indices[char:GetFaction()]

	return factionData and "@"..factionData.name or ""
end

local function InZone(client, zone)
	if (!zone) then return true end
	if (!client:Alive()) then return false end

	if (zone.min) then
		return ix.transfer.ZoneContains(zone, client:GetPos())
	end

	return client:GetPos():DistToSqr(zone.pos) <= (zone.radius * zone.radius)
end

local function LeadsOnline()
	for _, client in ipairs(player.GetAll()) do
		if (ix.transfer.CanManage(client)) then return true end
	end
	return false
end

function ix.transfer.BuildState()
	local session = ix.transfer.session
	if (!session) then return end

	local roster = {}
	local total, zoneCount, agreeCount = 0, 0, 0

	for _, client in ipairs(RosterPlayers()) do
		total = total + 1

		local zone = InZone(client, session.zone)
		local agreed = session.votes[client:SteamID64()] == true

		if (zone) then
			zoneCount = zoneCount + 1
		end

		if (agreed) then
			agreeCount = agreeCount + 1
		end

		roster[#roster + 1] = {
			uid = client:UserID(),
			name = client:GetCharacter():GetName(),
			role = RoleOf(client),
			lead = session.gm and ix.transfer.CanManage(client) or nil,
			zone = zone,
			agreed = agreed
		}
	end

	local majority = ix.transfer.Majority(total)
	local armed = total > 0 and zoneCount == total and agreeCount >= majority

	return {
		roster = roster,
		armed = armed,
		gm = session.gm == true,
		leadsOnline = session.gm and LeadsOnline() or false,
		hasZone = session.zone != nil,
		spool = session.spoolEnd and math.max(0, session.spoolEnd - CurTime()) or -1
	}, armed
end

function ix.transfer.Broadcast()
	local state = ix.transfer.BuildState()
	if (state) then
		netstream.Start(player.GetAll(), "ixTrState", state)
	end
end

local function OpenFor(client)
	local session = ix.transfer.session
	if (!session or !IsValid(client)) then return end

	netstream.Start(client, "ixTrOpen", session.payload)
	netstream.Start(client, "ixTrState", (ix.transfer.BuildState()))
end

local function AbortSpool(reason)
	local session = ix.transfer.session
	if (!session or !session.spoolEnd) then return end

	session.spoolEnd = nil
	netstream.Start(player.GetAll(), "ixTrAbort", reason or "")
	ix.transfer.Broadcast()
end

local function CompleteSpool()
	local session = ix.transfer.session
	if (!session or session.jumped) then return end

	local location = ix.spaceFlights.GetLocation(session.locationID)
	if (!location) then return ix.transfer.Stop() end

	local ok, err = ix.spaceFlights:TravelToLocation(location, {delay = 1.2, zone = session.zone})

	if (ok) then
		session.jumped = true
		timer.Remove("ixTransferTick")

		netstream.Start(player.GetAll(), "ixTrJump")

		if (ix.loading) then
			for _, client in ipairs(player.GetAll()) do
				ix.loading.Start(client)
			end
		end

		hook.Run("OnLocationTransferJump", location)
	else
		session.votes = {}
		AbortSpool(err)
	end
end

local function StartSpool()
	local session = ix.transfer.session
	if (!session or session.spoolEnd) then return end

	session.spoolEnd = CurTime() + ix.transfer.SPOOL_TIME
	ix.transfer.Broadcast()
end

local function BuildPayload(session)
	local location = ix.spaceFlights.GetLocation(session.locationID)
	local origin = ix.spaceFlights.GetLocationByMap(game.GetMap())
	local planet = location and location:GetPlanet()

	local stats = {
		{k = "trStatType", v = location and string.upper(location:GetType()) or "—"},
		{k = "trStatMap", v = location and location:GetMap() or "—"}
	}

	if (planet) then
		local faction = planet:GetStat("faction")
		if (faction) then
			stats[#stats + 1] = {k = "trStatFaction", v = faction}
		end

		local threat = planet:GetStat("threat")
		if (threat) then
			stats[#stats + 1] = {k = "trStatThreat", v = threat, warn = true}
		end
	end

	return {
		id = session.locationID,
		name = location and location.displayName or session.locationID,
		subtitle = location and location:GetSubtitle() or "",
		origin = origin and origin.displayName or game.GetMap(),
		render = location and location:GetRender() or nil,
		stats = stats,
		hasZone = session.zone != nil
	}
end

function ix.transfer.Start(location, opts)
	opts = opts or {}

	if (isstring(location)) then
		location = ix.spaceFlights.GetLocation(location)
	end

	if (!location) then
		return false, "sfUnknownLocation"
	end

	local map = location:GetMap()
	if (map == "" or string.lower(map) == string.lower(game.GetMap())) then
		return false, "sfAtLocation"
	end

	if (!location:IsMultiDimensional()) then
		local planet = location:GetPlanet()
		local current = ix.spaceFlights.GetCurrentPlanet()
		if (planet and current and planet != current) then
			return false, "sfWrongPlanet"
		end
	end

	local session = {
		locationID = location:GetID(),
		votes = {},
		zone = opts.zone or ix.transfer.GetZoneFor(location:GetID()) or location:GetLandingZone(),
		gm = opts.gm == true,
		wasInZone = {}
	}
	session.payload = BuildPayload(session)
	ix.transfer.session = session

	if (session.zone) then
		for _, client in ipairs(RosterPlayers()) do
			if (InZone(client, session.zone)) then
				session.wasInZone[client:SteamID64()] = true
				OpenFor(client)
			end
		end
	else
		netstream.Start(player.GetAll(), "ixTrOpen", session.payload)
		ix.transfer.Broadcast()
	end

	if (opts.initiator and IsValid(opts.initiator)) then
		OpenFor(opts.initiator)
	end

	timer.Create("ixTransferTick", TICK, 0, function()
		local active = ix.transfer.session
		if (!active) then
			timer.Remove("ixTransferTick")

			return
		end

		if (active.zone) then
			for _, client in ipairs(RosterPlayers()) do
				local key = client:SteamID64()
				local inside = InZone(client, active.zone)

				if (inside and !active.wasInZone[key]) then
					OpenFor(client)
				end
				active.wasInZone[key] = inside or nil
			end
		end

		local state, armed = ix.transfer.BuildState()

		if (active.spoolEnd) then
			if (!armed) then
				AbortSpool("trBrokeMuster")
			elseif (CurTime() >= active.spoolEnd) then
				CompleteSpool()
			end
		elseif (armed and !active.gm) then
			StartSpool()
		end

		ix.transfer.Broadcast()
	end)

	hook.Run("OnLocationTransferStarted", location)
	return true
end

function ix.transfer.Stop()
	if (!ix.transfer.session) then return end

	ix.transfer.session = nil
	timer.Remove("ixTransferTick")
	netstream.Start(player.GetAll(), "ixTrClose")
end

function ix.transfer.Use(client, locationID, zone)
	local location = ix.transfer.ZoneDestination(locationID)

	if (!location) then
		if (ix.transfer.IsMainZone(locationID)) then
			client:NotifyLocalized("trMainNoTarget")
		end
		return
	end

	local session = ix.transfer.session

	if (session) then
		if (session.locationID == location:GetID()) then
			OpenFor(client)
		else
			client:NotifyLocalized("trBusy")
		end
		return
	end

	if (!ix.config.Get("allowLocationTransfer", true) or location:IsGMOnly()) then
		client:NotifyLocalized("trGMOnly")
		return
	end

	local ok, err = ix.transfer.Start(location, {
		initiator = client,
		zone = zone or ix.transfer.GetZoneFor(locationID)
	})

	if (!ok) then
		client:NotifyLocalized(err)
	end
end

netstream.Hook("ixTrAgree", function(client)
	local session = ix.transfer.session
	if (!session or !client:GetCharacter()) then return end

	local key = client:SteamID64()
	session.votes[key] = !session.votes[key] or nil
	ix.transfer.Broadcast()
end)

netstream.Hook("ixTrEngage", function(client)
	local session = ix.transfer.session
	if (!session or !client:GetCharacter()) then return end

	if (session.spoolEnd) then
		if (session.gm and !ix.transfer.CanManage(client)) then return end
		AbortSpool("trAborted")
		return
	end

	if (!session.gm or !ix.transfer.CanManage(client)) then return end

	local _, armed = ix.transfer.BuildState()
	if (armed) then
		StartSpool()
	end
end)

netstream.Hook("ixTrCancel", function(client)
	if (!ix.transfer.session or !client:GetCharacter()) then return end
	ix.transfer.Stop()
end)

hook.Add("PlayerDisconnected", "ixTransferVotes", function(client)
	local session = ix.transfer.session
	if (session) then
		session.votes[client:SteamID64()] = nil
		session.wasInZone[client:SteamID64()] = nil
	end
end)
