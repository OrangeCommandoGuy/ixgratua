local isstring = isstring
local string_lower = string.lower
local string_Trim = string.Trim
local string_gsub = string.gsub
local istable = istable

ix.cinematic = ix.cinematic or {}

ix.cinematic.export = ix.cinematic.export or {}

ix.cinematic.export.DIR = "ixcinematics"
ix.cinematic.export.EXT = ".json"

function ix.cinematic.export.SafeName(id)
	if (!isstring(id)) then return nil end

	id = string_lower(string_Trim(id))
	id = string_gsub(id, "[^%w_%-]", "_")
	id = string_gsub(id, "_+", "_")
	id = string_gsub(id, "^_+", "")
	id = string_gsub(id, "_+$", "")

	if (id == "" or #id > 64) then return nil end

	return id
end

function ix.cinematic.export.PathFor(id)
	local name = ix.cinematic.export.SafeName(id)
	if (!name) then return nil end

	return ix.cinematic.export.DIR.."/"..name..ix.cinematic.export.EXT
end

function ix.cinematic.export.Describe(tl)
	if (!istable(tl)) then return nil, "not a document" end
	if (!tl.uniqueID or tl.uniqueID == "") then return nil, "document has no id" end

	local objects, tracks = #(tl.objects or {}), #(tl.tracks or {})

	return {
		uniqueID = tl.uniqueID,
		map = tl.map or "nomap",
		objects = objects,
		tracks = tracks,
		duration = tl.duration or 0
	}
end
