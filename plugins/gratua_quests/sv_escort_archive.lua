local DATA_KEY = "ixquestescorts"
local BACKUP_KEY = "ixquestescortrecovery"
local STORAGE = "questEscortEditorStorage"
local INDETERMINATE = "questEscortEditorIndeterminate"

local writing = false

function ix.quest.EscortDataEqual(a, b)
	if (isvector(a)) then return isvector(b) and a.x == b.x and a.y == b.y and a.z == b.z end
	if (isangle(a)) then return isangle(b) and a.p == b.p and a.y == b.y and a.r == b.r end
	if (!istable(a)) then return a == b end
	if (!istable(b) or isvector(b) or isangle(b)) then return false end

	for key, value in pairs(a) do
		if (!ix.quest.EscortDataEqual(value, b[key])) then return false end
	end

	for key in pairs(b) do
		if (a[key] == nil) then return false end
	end

	return true
end

local function ArchivePath(key)
	return string.lower("helix/"..Schema.folder.."/"..game.GetMap().."/"..key..".txt")
end

local function Read(key)
	local success, value = pcall(ix.data.Get, key, false, false, false, true)
	if (!success) then return nil, false end
	if (istable(value)) then return value, true end

	if (value == false) then
		local checked, exists = pcall(file.Exists, ArchivePath(key), "DATA")
		if (checked and exists == false) then return nil, true end
	end

	return nil, false
end

local function Unpack(encoded)
	if (!isstring(encoded) or encoded == "") then return end

	local success, decoded = pcall(util.JSONToTable, encoded)
	if (success and istable(decoded) and istable(decoded[1])) then return decoded[1] end
end

local function Encode(data)
	local success, encoded = pcall(util.TableToJSON, {data})
	if (!success) then return end

	return encoded, Unpack(encoded)
end

local function WriteChecked(key, data, expected)
	pcall(ix.data.Set, key, data, false, false)
	local stored = Read(key)

	return ix.quest.EscortDataEqual(expected, stored)
end

local function RestorePrevious(before, candidate)
	local canonical, readable = Read(DATA_KEY)
	if (!readable) then return false end

	canonical = canonical or {}
	if (ix.quest.EscortDataEqual(before, canonical)) then return true end
	if (!ix.quest.EscortDataEqual(candidate, canonical)) then return false end

	return WriteChecked(DATA_KEY, before, before)
end

function ix.quest.ReadEscortArchive()
	local canonical, readable = Read(DATA_KEY)
	if (canonical) then return canonical, true end

	local backup, checked = Read(BACKUP_KEY)
	local previous = backup and Unpack(backup.before)
	if (previous and next(previous) != nil) then return previous, false end
	if (readable and checked and (!backup or previous)) then return {}, true end

	return nil, false
end

local function Commit(tag, definition)
	local _, expected = Encode(ix.quest.PackEscorts())
	if (!expected) then return false, STORAGE end

	local before, readable = Read(DATA_KEY)
	if (!readable or !ix.quest.EscortDataEqual(expected, before or {})) then return false, STORAGE end

	local packed = ix.quest.PackEscorts(tag, definition)
	local _, candidate = Encode(packed)
	if (!candidate) then return false, STORAGE end

	if (before) then
		local encoded, copy = Encode(before)
		if (!ix.quest.EscortDataEqual(before, copy)) then return false, STORAGE end

		local backup = {before = encoded}
		if (!WriteChecked(BACKUP_KEY, backup, backup)) then return false, STORAGE end
	end

	local current, currentReadable = Read(DATA_KEY)
	if (!currentReadable or !ix.quest.EscortDataEqual(before, current)) then
		return false, STORAGE
	end

	if (!WriteChecked(DATA_KEY, packed, candidate)) then
		local rolledBack = RestorePrevious(before or {}, candidate)

		return false, rolledBack and STORAGE or INDETERMINATE
	end

	ix.quest.escortPlacements[tag] = definition

	return true
end

function ix.quest.CommitEscortPlacement(tag, definition)
	if (ix.quest.escortArchiveBlocked) then return false, INDETERMINATE end
	if (writing) then return false, STORAGE end

	writing = true
	local executed, committed, reason = pcall(Commit, tag, definition)
	writing = false

	if (!executed or reason == INDETERMINATE) then
		ix.quest.escortArchiveBlocked = true

		return false, INDETERMINATE
	end

	return committed, reason
end
