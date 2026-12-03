CAMI.RegisterPrivilege({
	Name = "Helix - Manage Events",
	MinAccess = "admin"
})

ix.command.Add("EventEditor", {
	description = "Open the world-event editor.",
	adminOnly = true,
	privilege = "Manage Events",
	OnRun = function(self, client)
		if (SERVER) then
			ix.event:GrantEditor(client)
		end
	end
})

ix.command.Add("EventToggle", {
	description = "Toggle a world event on or off.",
	adminOnly = true,
	privilege = "Manage Events",
	arguments = {
		ix.type.string,
		bit.bor(ix.type.bool, ix.type.optional)
	},
	OnRun = function(self, client, id, bOn)
		if (!ix.event:Get(id)) then return "Unknown event: "..tostring(id) end
		ix.event:Toggle(id, bOn)
		return "Event '"..id.."' -> "..(ix.event:IsActive(id) and "ON" or "OFF")
	end
})

ix.command.Add("EventList", {
	description = "List registered world events.",
	adminOnly = true,
	privilege = "Manage Events",
	OnRun = function(self, client)
		local lines = {}
		for id, ev in SortedPairs(ix.event:GetAll()) do
			lines[#lines + 1] = string.format("%s [%s] map=%s nodes=%d",
				id, ev.active and "ON" or "off",
				ev.map != "" and ev.map or "*",
				table.Count((ev.graph and ev.graph.nodes) or {}))
		end
		return #lines > 0 and table.concat(lines, "\n") or "no events registered"
	end
})
