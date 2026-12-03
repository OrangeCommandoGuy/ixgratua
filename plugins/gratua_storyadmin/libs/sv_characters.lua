ix.storyadmin.CHAR_FIELD_KINDS = {string = true, number = true, faction = true}

ix.storyadmin.CHAR_FIELDS = ix.storyadmin.CHAR_FIELDS or {}

function ix.storyadmin.ValidateCharField(spec)
	if (!istable(spec)) then
		return false, "field must be a table"
	end

	if (!isstring(spec.column) or spec.column == "") then
		return false, "column must be a non-empty string"
	end

	if (!isstring(spec.setter) or spec.setter == "") then
		return false, "setter must be a non-empty string"
	end

	if (spec.kind != nil and !ix.storyadmin.CHAR_FIELD_KINDS[spec.kind]) then
		return false, "unknown kind: "..tostring(spec.kind)
	end

	if (spec.min != nil and !isnumber(spec.min)) then
		return false, "min must be a number"
	end

	if (spec.max != nil and !isnumber(spec.max)) then
		return false, "max must be a number"
	end

	return true
end

function ix.storyadmin.RegisterCharField(key, spec)
	local bValid, err = ix.storyadmin.ValidateCharField(spec)

	if (!bValid) then
		ErrorNoHalt("[gratua] story char field '"..tostring(key).."' rejected: "..tostring(err).."\n")
		return false
	end

	local stored = table.Copy(spec)
	stored.key = key

	setmetatable(stored, ix.meta.storyField)
	ix.storyadmin.CHAR_FIELDS[key] = stored

	return stored
end

function ix.storyadmin.GetCharField(key)
	return isstring(key) and ix.storyadmin.CHAR_FIELDS[key] or nil
end

function ix.storyadmin.EachCharField(callback)
	for key, spec in pairs(ix.storyadmin.CHAR_FIELDS) do
		callback(key, spec)
	end
end

ix.log.AddType("storyAdminCharEdit", function(client, name, field, value)
	return string.format("%s set %s's %s to '%s'.",
		client:Name(), tostring(name), tostring(field), tostring(value))
end)

ix.log.AddType("storyAdminCharData", function(client, name, key, value)
	return string.format("%s set %s's data key '%s' to '%s'.",
		client:Name(), tostring(name), tostring(key), tostring(value))
end)

ix.log.AddType("storyAdminCharDelete", function(client, name, id)
	return string.format("%s DELETED character '%s' (#%s) and everything it owned.",
		client:Name(), tostring(name), tostring(id))
end)

ix.log.AddType("storyAdminWipeAccount", function(client, nick, steamID, count)
	return string.format("%s WIPED the account '%s' (%s): %s character(s) and the profile row.",
		client:Name(), tostring(nick), tostring(steamID), tostring(count))
end)

ix.log.AddType("storyAdminCrewMember", function(client, crewID, name, action, value)
	return string.format("%s ran '%s' on %s in crew '%s' (%s).",
		client:Name(), tostring(action), tostring(name), tostring(crewID), tostring(value))
end)

local function Refresh(client)
	ix.storyadmin.InvalidateRoster()

	if (IsValid(client)) then
		netstream.Start(client, "ixStoryAdminSnapshot", ix.storyadmin.BuildSnapshot())
	end
end

local function Gate(client)
	return ix.storyadmin.CanManage(client)
end

local function Describe(charID)
	local character = ix.char.loaded[charID]

	if (character) then
		return character:GetName(), character
	end

	local stored = ix.storyadmin.roster.byChar[charID]
	return stored and stored.name or ("#"..tostring(charID)), nil
end

netstream.Hook("ixStoryAdminCharSet", function(client, charID, field, value)
	if (!Gate(client)) then
		return
	end

	charID = tonumber(charID)

	local spec = ix.storyadmin.GetCharField(field)

	if (!charID or !spec) then
		return
	end

	local clean, reason = spec:Coerce(value)

	if (clean == nil) then
		return client:NotifyLocalized("storyAdminActionFailed", tostring(field), tostring(reason))
	end

	local name, character = Describe(charID)

	if (character) then
		if (!spec:ApplyLive(character, clean)) then
			return
		end

		Refresh(client)
	else
		spec:ApplyStored(charID, clean, function()
			ix.storyadmin.InvalidateRoster()
			Refresh(client)
		end)
	end

	ix.log.Add(client, "storyAdminCharEdit", name, field, clean)
end)

netstream.Hook("ixStoryAdminCharData", function(client, charID, key, value)
	if (!isstring(key) or key == "" or key:len() > 64) then
		return
	end

	local stored = value

	if (value == "" or value == nil) then
		stored = nil
	elseif (value == "true") then
		stored = true
	elseif (value == "false") then
		stored = false
	elseif (tonumber(value)) then
		stored = tonumber(value)
	end

	ix.storyadmin.WithCharacter(client, charID, function(character, bDetached)
		local real = ix.storyadmin.ResolveKey(character:GetData(), key)

		character:SetData(real, stored)
		ix.log.Add(client, "storyAdminCharData", character:GetName(), key, tostring(stored))

		if (!bDetached) then
			Refresh(client)
		end
	end)
end)

local function SafeHook(name, ...)
	local ok, err = pcall(hook.Run, name, ...)

	if (!ok) then
		ErrorNoHalt(string.format(
			"[Story Ops] a '%s' listener errored during a character delete. The delete "..
			"continued so nothing is left half-removed.\n%s\n", name, tostring(err)))
	end
end

function ix.storyadmin.DeleteCharacter(charID, actor)
	local character = ix.char.loaded[charID]
	local owner = character and character:GetPlayer()

	local wasCurrent = character and IsValid(owner) and owner:GetCharacter() == character

	if (character) then
		local responsible = IsValid(owner) and owner or actor

		if (IsValid(responsible)) then
			SafeHook("PreCharacterDeleted", responsible, character)
		end

		ix.char.loaded[charID] = nil
	end

	for _, target in player.Iterator() do
		for index, id in ipairs(target.ixCharList or {}) do
			if (id == charID) then
				table.remove(target.ixCharList, index)
				break
			end
		end
	end

	net.Start("ixCharacterDelete")
	net.WriteUInt(charID, 32)
	net.Broadcast()

	local invQuery = mysql:Select("ix_inventories")
	invQuery:Select("inventory_id")
	invQuery:Where("character_id", charID)
	invQuery:Callback(function(result)
		for _, row in ipairs(result or {}) do
			local inventoryID = tonumber(row.inventory_id)

			local itemQuery = mysql:Delete("ix_items")
			itemQuery:Where("inventory_id", inventoryID)
			itemQuery:Execute()

			ix.item.inventories[inventoryID] = nil
		end

		local dropQuery = mysql:Delete("ix_inventories")
		dropQuery:Where("character_id", charID)
		dropQuery:Execute()
	end)
	invQuery:Execute()

	local charQuery = mysql:Delete("ix_characters")
	charQuery:Where("id", charID)
	charQuery:Where("schema", Schema.folder)
	charQuery:Execute()

	local dataQuery = mysql:Delete("ix_characters_data")
	dataQuery:Where("id", charID)
	dataQuery:Execute()

	if (ix.crew and istable(ix.crew.list)) then
		for _, crew in pairs(ix.crew.list) do
			crew:StoryDropMember(charID)
		end
	end

	ix.storyadmin.ClearTrails(charID)

	local responsible = IsValid(owner) and owner or actor

	if (IsValid(responsible)) then
		SafeHook("CharacterDeleted", responsible, charID, wasCurrent or false)
	end

	if (wasCurrent) then
		owner:SetNetVar("char", nil)
		owner:KillSilent()
		owner:StripAmmo()
	end
end

netstream.Hook("ixStoryAdminCharDelete", function(client, ids)
	if (!Gate(client)) then
		return
	end

	ids = istable(ids) and ids or {ids}

	for _, raw in ipairs(ids) do
		local charID = tonumber(raw)

		if (charID) then
			local name = Describe(charID)

			ix.storyadmin.DeleteCharacter(charID, client)
			ix.log.Add(client, "storyAdminCharDelete", name, charID)
		end
	end

	Refresh(client)
end)

netstream.Hook("ixStoryAdminWipeAccount", function(client, steamID)
	if (!Gate(client) or !isstring(steamID) or !steamID:match("^%d+$")) then
		return
	end

	local account = (ix.storyadmin.roster.byAccount or {})[steamID]
	local nick = account and account.nick or steamID
	local wiped = 0

	for _, target in player.Iterator() do
		if (target:SteamID64() == steamID) then
			target.ixCharList = {}
			target:SetNetVar("char", nil)
			netstream.Start(target, "charInfo", {}, {})
			target:Kick("Your player data was wiped by an administrator.")
		end
	end

	for _, entry in ipairs(account and account.characters or {}) do
		local charID = tonumber(entry.charID)

		if (charID) then
			ix.storyadmin.DeleteCharacter(charID, client)
			wiped = wiped + 1
		end
	end

	local drop = mysql:Delete("ix_players")
	drop:Where("steamid", steamID)
	drop:Execute()

	ix.log.Add(client, "storyAdminWipeAccount", nick, steamID, wiped)
	Refresh(client)
end)

netstream.Hook("ixStoryAdminCrewMember", function(client, crewID, charID, action, value)
	if (!Gate(client)) then
		return
	end

	charID = tonumber(charID)

	local crew = (ix.crew and istable(ix.crew.list) and isstring(crewID)) and ix.crew.list[crewID] or nil
	if (!crew or !charID or !isstring(action) or !crew:GetMember(charID)) then
		return
	end

	local name = Describe(charID)
	local detail = tostring(value or "-")

	if (action == "setLeader") then
		crew:SetLeader(charID)
	elseif (action == "setRank") then
		if (!crew:StorySetMemberRank(charID, value)) then
			return
		end
	elseif (action == "kick") then
		crew:StoryKickMember(charID)
	else
		return
	end

	crew:StoryUpdateDB()

	ix.log.Add(client, "storyAdminCrewMember", crewID, name, action, detail)
	Refresh(client)
end)
