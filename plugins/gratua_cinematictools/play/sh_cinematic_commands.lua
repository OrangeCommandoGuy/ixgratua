CAMI.RegisterPrivilege({
	Name = "Helix - Manage Cinematics",
	MinAccess = "admin"
})

function ix.cinematic.CanManage(client)
	return IsValid(client) and CAMI.PlayerHasAccess(client, "Helix - Manage Cinematics")
end

ix.command.Add("CinematicEditor", {
	description = "Open the cinematic scene editor.",
	adminOnly = true,
	privilege = "Manage Cinematics",
	OnRun = function(self, client)
		netstream.Start(client, "ixCineOpen", "")
	end
})

ix.command.Add("CinematicStop", {
	description = "Stop the cinematic you are viewing.",
	adminOnly = true,
	privilege = "Manage Cinematics",
	OnRun = function(self, client)
		ix.cinematic.session.StopAll()
	end
})

ix.command.Add("CinematicIntro", {
	description = "Start the introduction scene.",
	adminOnly = true,
	privilege = "Manage Cinematics",
	OnRun = function(self, client)
		for _, v in ipairs(player.GetAll()) do
			ix.cinematic.SendChapter(v, "I", L("cineStairwayToTheCelestials"), 30, 15)
		end
		ix.cinematic.StartFor(client, "narshadda_crashlanding", player.GetAll(), "everyone")
	end
})

if (SERVER) then
	function ix.cinematic.StartFor(client, id, viewers, label)
		local tl = ix.cinematic.store and ix.cinematic.store.Get(id)
		if (!tl) then
			client:ChatPrint(L("cineNoSceneCalled", client, tostring(id)))
			return
		end

		local map = tostring(tl.map or "")
		if (map != "" and map != "nomap" and map != game.GetMap()) then
			client:ChatPrint(L("cineWrongMap", client, id, map, game.GetMap()))
		end

		local live = {}

		for _, viewer in ipairs(viewers) do
			if (IsValid(viewer) and viewer:IsPlayer()) then
				live[#live + 1] = viewer
			end
		end

		if (#live == 0) then
			client:ChatPrint(L("cineNobodyInRange", client))
			return
		end

		if (ix.gmwait and ix.gmwait.active and #live >= #player.GetAll()) then
			ix.gmwait:Stop()
		end

		local session, err = ix.cinematic.session.Start(tl, live, {
			anchor = ix.cinematic.runtime.NewAnchor(client:GetPos(), client:EyeAngles()),
			ObjectTransform = function(name)
				local ent = ents.FindByName(name)[1]
				if (IsValid(ent)) then return ent:GetPos(), ent:GetAngles() end
			end
		})

		if (!session) then
			client:ChatPrint(L("cineRefused", client, id, tostring(err)))
			return
		end

		client:ChatPrint(string.format("[cinematic] playing '%s' for %d %s (%s)",
			id, #live, #live == 1 and "viewer" or "viewers", label))
		return session
	end
end

ix.command.Add("CinematicPlay", {
	description = "Play a stored cinematic for everyone within a radius (omit the radius for yourself only).",
	adminOnly = true,
	privilege = "Manage Cinematics",
	arguments = {ix.type.string, bit.bor(ix.type.number, ix.type.optional)},
	OnRun = function(self, client, id, radius)
		radius = tonumber(radius) or 0

		local viewers = {}
		if (radius <= 0) then
			viewers[1] = client
		else
			local origin = client:GetPos()
			for _, ply in ipairs(player.GetAll()) do
				if (IsValid(ply) and ply:GetPos():Distance(origin) <= radius) then
					viewers[#viewers + 1] = ply
				end
			end
		end

		ix.cinematic.StartFor(client, id, viewers,
			radius > 0 and string.format("within %d units", radius) or "you only")
	end
})

ix.command.Add("CinematicPlayGlobal", {
	description = "Play a stored cinematic for every player on the server.",
	adminOnly = true,
	privilege = "Manage Cinematics",
	arguments = {ix.type.string},
	OnRun = function(self, client, id)
		ix.cinematic.StartFor(client, id, player.GetAll(), "everyone")
	end
})

ix.command.Add("CinematicList", {
	description = "List the stored cinematics and whether they belong to this map.",
	adminOnly = true,
	privilege = "Manage Cinematics",
	OnRun = function(self, client)
		local ids = {}

		for id in pairs((ix.cinematic.store and ix.cinematic.store.list) or {}) do
			ids[#ids + 1] = id
		end

		table.sort(ids)

		if (#ids == 0) then
			client:ChatPrint(L("cineNoScenesStored", client))
			return
		end

		for _, id in ipairs(ids) do
			local tl = ix.cinematic.store.Get(id)
			local map = tostring((tl and tl.map) or "?")
			local here = (map == "" or map == "nomap" or map == game.GetMap())

			client:ChatPrint(string.format(
				"  %-28s %6.1fs   %s%s",
				id,
				(tl and tl.duration) or 0,
				map,
				here and "" or "   (other map)"
			))
		end
	end
})
