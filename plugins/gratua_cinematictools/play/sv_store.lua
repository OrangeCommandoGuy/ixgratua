local string_lower = string.lower
local string_Trim = string.Trim
local tostring = tostring
local string_gsub = string.gsub
local ErrorNoHalt = ErrorNoHalt
local table_remove = table.remove
local ix = ix
local pairs = pairs
local table_sort = table.sort
local istable = istable
local isstring = isstring
local netstream = netstream

ix.cinematic = ix.cinematic or {}

ix.cinematic.store = ix.cinematic.store or {}

ix.cinematic.store.DATA_KEY = "ixCineScenes"
ix.cinematic.store.MAX_JSON = 2 * 1024 * 1024

ix.cinematic.store.list = ix.cinematic.store.list or {}

local ARCHIVE_VERSION = 1
local MAX_SCENES = 1000
local MAX_ARCHIVE_BYTES = 24 * 1024 * 1024
local ARCHIVE_PATH = "helix/"..ix.cinematic.store.DATA_KEY..".txt"
local SCENE_PREFIX = "s_"

local function SanitiseID(id)
	id = string_lower(string_Trim(tostring(id or "")))
	id = string_gsub(id, "[^%w_]", "_")
	return (id != "") and id or nil
end

function ix.cinematic.store.Sanitise(tl)
	local scene = ix.cinematic.session

	for i = #(tl.objects or {}), 1, -1 do
		local obj = tl.objects[i]
		local class = obj.class

		if (obj.kind != "camera" and class and !scene.IsAllowedClass(class)) then
			ErrorNoHalt("[cinematic] store rejected disallowed class '"..tostring(class)..
				"' on object '"..tostring(obj.id).."'\n")
			table_remove(tl.objects, i)
		end
	end

	return tl
end

function ix.cinematic.store.Meta(tl)
	return {
		uniqueID = tl.uniqueID,
		name = tl.name or tl.uniqueID,
		map = tl.map or "nomap",
		duration = tl.duration or ix.cinematic.timeline.ComputeDuration(tl),
		objects = #(tl.objects or {}),
		tracks = #(tl.tracks or {})
	}
end

function ix.cinematic.store.Index()
	local out = {}

	for id, tl in pairs(ix.cinematic.store.list) do
		out[#out + 1] = ix.cinematic.store.Meta(tl)
	end

	table_sort(out, function(a, b) return a.uniqueID < b.uniqueID end)

	return out
end

local function ValidateScene(id, timeline)
	if (!istable(timeline) or SanitiseID(timeline.uniqueID) != id) then return false, "invalid scene id" end

	local result = ix.cinematic.timeline.Validate(timeline)
	return result.ok, result.errors[1]
end

local function PackArchive(id, replacement)
	local raw = {format = ARCHIVE_VERSION, scenes = {}}
	local bytes, count = 0, 0
	local function Pack(key, timeline)
		local json = ix.cinematic.timeline.ToJSON(timeline)
		local decoded = isstring(json) and ix.cinematic.timeline.FromJSON(json)
		if (!ValidateScene(key, decoded)) then return false end

		bytes, count = bytes + #json + #key, count + 1
		if (bytes > MAX_ARCHIVE_BYTES or count > MAX_SCENES) then return false end

		raw.scenes[SCENE_PREFIX..key] = json
		return true
	end

	for key, timeline in pairs(ix.cinematic.store.list) do
		if (key != id and !Pack(key, timeline)) then return end
	end
	if (replacement and !Pack(id, replacement)) then return end

	return raw
end

local function ReadArchive()
	local ok, archive = pcall(ix.data.Get, ix.cinematic.store.DATA_KEY, nil, true, true, true)
	if (ok and istable(archive)) then return archive, true end

	return nil, ok and !file.Exists(ARCHIVE_PATH, "DATA")
end

local function VerifyArchive(expected)
	local actual = ReadArchive()
	if (!actual or actual.format != expected.format or !istable(actual.scenes)) then return false end
	if (table.Count(actual.scenes) != table.Count(expected.scenes)) then return false end

	for id, json in pairs(expected.scenes) do
		if (actual.scenes[id] != json) then return false end
	end

	return true
end

local function EntriesOf(raw)
	if (!raw) then return {} end
	if (!isnumber(raw.format)) then return raw, false end
	if (raw.format == ARCHIVE_VERSION and istable(raw.scenes)) then return raw.scenes, true end
end

local function EntryID(key, value, packed)
	if (!packed) then return istable(value) and SanitiseID(value.uniqueID) end
	if (!isstring(key) or key:sub(1, #SCENE_PREFIX) != SCENE_PREFIX) then return end

	return SanitiseID(key:sub(#SCENE_PREFIX + 1))
end

local function MatchesLoadedIDs(raw)
	local entries, packed = EntriesOf(raw)
	local list = ix.cinematic.store.list
	if (!entries or table.Count(entries) != table.Count(list)) then return false end

	local found = {}
	for key, value in pairs(entries) do
		local id = EntryID(key, value, packed)
		if (!id or !list[id] or found[id]) then return false end

		found[id] = true
	end

	return true
end

local function WriteArchive(raw)
	local prior, readable = ReadArchive()
	if (!readable or !MatchesLoadedIDs(prior)) then return false end

	local ok = pcall(ix.data.Set, ix.cinematic.store.DATA_KEY, raw, true, true)
	if (ok and VerifyArchive(raw)) then return true end

	if (prior) then
		pcall(ix.data.Set, ix.cinematic.store.DATA_KEY, prior, true, true)
	else
		pcall(ix.data.Delete, ix.cinematic.store.DATA_KEY, true, true)
	end

	return false
end

function ix.cinematic.store.Flush()
	local raw = PackArchive()
	return raw != nil and WriteArchive(raw)
end

function ix.cinematic.store.Save(tl, createOnly)
	local id = SanitiseID(tl and tl.uniqueID)
	if (!id) then return nil, "missing id" end
	if (createOnly and ix.cinematic.store.list[id]) then return nil, "scene already exists" end

	local valid, reason = ValidateScene(id, tl)
	if (!valid) then return nil, reason end

	tl.uniqueID = id
	local clean = ix.cinematic.store.Sanitise(tl)
	valid, reason = ValidateScene(id, clean)
	if (!valid) then return nil, reason end

	local nextArchive = PackArchive(id, clean)
	if (!nextArchive or !WriteArchive(nextArchive)) then return nil, "archive write not confirmed" end

	ix.cinematic.store.list[id] = clean

	return id
end

function ix.cinematic.store.Delete(id)
	id = SanitiseID(id)
	if (!id or !ix.cinematic.store.list[id]) then return false end

	local nextArchive = PackArchive(id)
	if (!nextArchive or !WriteArchive(nextArchive)) then return false end

	ix.cinematic.store.list[id] = nil

	return true
end

function ix.cinematic.store.Get(id)
	return ix.cinematic.store.list[SanitiseID(id) or ""]
end

function ix.cinematic.store.Load()
	local raw, readable = ReadArchive()
	if (!readable) then
		ErrorNoHalt("[cinematic] archive could not be read; existing bytes were not replaced\n")
		return 0
	end

	local entries, packed = EntriesOf(raw)
	if (!entries) then return 0 end

	local loaded = {}
	local count = 0
	for key, value in pairs(entries) do
		local id = EntryID(key, value, packed)
		local tl = value
		if (packed) then tl = isstring(value) and ix.cinematic.timeline.FromJSON(value) end

		if (!id or loaded[id]) then continue end

		local valid, reason = ValidateScene(id, tl)
		if (!valid) then
			ErrorNoHalt("[cinematic] stored scene '"..id.."' failed validation: "..tostring(reason).."\n")
			continue
		end

		local clean = ix.cinematic.store.Sanitise(tl)
		valid, reason = ValidateScene(id, clean)
		if (!valid) then
			ErrorNoHalt("[cinematic] sanitised scene '"..id.."' failed validation: "..tostring(reason).."\n")
			continue
		end

		loaded[id] = clean
		count = count + 1
	end

	ix.cinematic.store.list = loaded
	return count
end

local function Gate(client)
	return ix.cinematic.CanManage and ix.cinematic.CanManage(client)
end

local function Decode(json)
	if (!isstring(json) or #json == 0 or #json > ix.cinematic.store.MAX_JSON) then return nil end
	return ix.cinematic.timeline.FromJSON(json)
end

netstream.Hook("ixCineStoreSave", function(client, json)
	if (!Gate(client)) then return end

	local tl = Decode(json)
	if (!tl) then
		client:ChatPrint(L("cineSaveRejectedUnreadable", client))
		return
	end

	local id, err = ix.cinematic.store.Save(tl)
	if (!id) then
		client:ChatPrint(L("cineSaveRejected", client, tostring(err)))
		return
	end

	client:ChatPrint(L("cineSaved", client, id))
	netstream.Start(client, "ixCineStoreIndex", ix.cinematic.store.Index())
end)

netstream.Hook("ixCineStoreDelete", function(client, id)
	if (!Gate(client)) then return end

	if (ix.cinematic.store.Delete(id)) then
		client:ChatPrint(L("cineDeleted", client, tostring(id)))
	end

	netstream.Start(client, "ixCineStoreIndex", ix.cinematic.store.Index())
end)

netstream.Hook("ixCineStoreList", function(client)
	if (!Gate(client)) then return end

	netstream.Start(client, "ixCineStoreIndex", ix.cinematic.store.Index())
end)

netstream.Hook("ixCineStoreOpen", function(client, id)
	if (!Gate(client)) then return end

	local tl = ix.cinematic.store.Get(id)
	if (!tl) then return end
	netstream.Start(client, "ixCineOpen", ix.cinematic.timeline.ToJSON(tl))
end)
