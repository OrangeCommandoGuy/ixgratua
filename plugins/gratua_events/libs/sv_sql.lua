ix.event = ix.event or {}
ix.event.dbIDs = ix.event.dbIDs or {}

function ix.event.Save(event)
	local id = event.id
	local json = util.TableToJSON(event:GetSaveData())

	if (ix.event.dbIDs[id]) then
		local query = mysql:Update("ix_events")
			query:Update("name", event.name or "")
			query:Update("map", event.map or "")
			query:Update("active", event.active and 1 or 0)
			query:Update("data", json)
			query:Where("id", id)
		query:Execute()
	else
		ix.event.dbIDs[id] = true

		local query = mysql:Insert("ix_events")
			query:Insert("id", id)
			query:Insert("name", event.name or "")
			query:Insert("map", event.map or "")
			query:Insert("active", event.active and 1 or 0)
			query:Insert("author", event.author or "")
			query:Insert("created", os.time())
			query:Insert("data", json)
		query:Execute()
	end
end

function ix.event.MarkDirty(event)
	timer.Create("ixEventDirty:"..event.id, 0.6, 1, function()
		if (rawequal(ix.event.stored[event.id], event)) then
			ix.event.Save(event)
		end
	end)
end

function ix.event.Delete(id)
	ix.event.stored[id] = nil

	if (ix.event.dbIDs[id]) then
		ix.event.dbIDs[id] = nil
		local query = mysql:Delete("ix_events")
			query:Where("id", id)
		query:Execute()
	end
end

function ix.event.LoadFromDB()
	local query = mysql:Select("ix_events")
		query:Callback(function(result)
			if (istable(result)) then
				for _, row in ipairs(result) do
					local data = row.data and util.JSONToTable(row.data)
					if (istable(data)) then
						ix.event.dbIDs[row.id] = true
						local ev = ix.meta.event:New(ix.event.Sanitize(data))
						ev._pendingRestore = ev.active or nil
						ix.event.stored[ev.id] = ev
					end
				end
			end
			hook.Run("ixEventsLoaded")
		end)
	query:Execute()
end

function ix.event.SetupDatabase()
	local query = mysql:Create("ix_events")
		query:Create("id", "VARCHAR(255) NOT NULL")
		query:Create("name", "VARCHAR(255)")
		query:Create("map", "VARCHAR(64)")
		query:Create("active", "INT(1)")
		query:Create("author", "VARCHAR(32)")
		query:Create("created", "INT(11)")
		query:Create("data", "LONGTEXT")
		query:PrimaryKey("id")
		query:Callback(function() ix.event.LoadFromDB() end)
	query:Execute()
end
