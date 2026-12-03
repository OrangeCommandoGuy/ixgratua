local DATA_KEY = "data"

local function Decode(raw)
	if (!isstring(raw) or raw == "" or raw == "NULL") then
		return {}
	end

	local decoded = util.JSONToTable(raw)
	return istable(decoded) and decoded or {}
end

function ix.storyadmin.ResolveKey(tbl, key)
	if (!istable(tbl)) then
		return key
	end

	if (tbl[key] != nil) then
		return key
	end

	local number = tonumber(key)

	if (number and tbl[number] != nil) then
		return number
	end

	return key
end

function ix.storyadmin.WithDetached(charID, callback, done)
	charID = tonumber(charID)

	if (!charID) then
		return
	end

	local stored = ix.storyadmin.roster.byChar[charID]

	local query = mysql:Select("ix_characters_data")
	query:Select("data")
	query:Where("id", charID)
	query:Where("key", DATA_KEY)
	query:Callback(function(result)
		local row = result and result[1]

		local character = setmetatable({
			id = charID,
			detached = true,
			vars = {
				data = Decode(row and row.data),
				name = stored and stored.name or ("#"..charID),
				steamid = stored and stored.steamID or nil
			}
		}, ix.meta.character)

		character.GetPlayer = function() return nil end
		character.Save = function() end

		callback(character)

		local blob = util.TableToJSON(character.vars.data or {})

		local write

		if (row) then
			write = mysql:Update("ix_characters_data")
			write:Update("data", blob)
			write:Where("id", charID)
			write:Where("key", DATA_KEY)
		else
			write = mysql:Insert("ix_characters_data")
			write:Insert("id", charID)
			write:Insert("key", DATA_KEY)
			write:Insert("data", blob)
		end

		write:Callback(function()
			ix.storyadmin.InvalidateRoster()

			if (done) then
				done()
			end
		end)

		write:Execute()
	end)
	query:Execute()
end

function ix.storyadmin.WithCharacter(client, charID, fn)
	if (!ix.storyadmin.CanManage(client)) then
		return false
	end

	charID = tonumber(charID)

	if (!charID) then
		return false
	end

	local loaded = ix.char.loaded[charID]

	if (loaded) then
		fn(loaded, false)
		return true
	end

	ix.storyadmin.WithDetached(charID, function(character)
		fn(character, true)
	end, function()
		ix.storyadmin.RefreshRoster(function()
			if (IsValid(client)) then
				netstream.Start(client, "ixStoryAdminSnapshot", ix.storyadmin.BuildSnapshot())
			end
		end)
	end)

	return true
end
