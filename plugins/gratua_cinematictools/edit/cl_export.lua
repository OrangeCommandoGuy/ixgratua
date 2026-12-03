local file_IsDir = file.IsDir
local file_CreateDir = file.CreateDir
local istable = istable
local file_Write = file.Write
local ix = ix
local file_Exists = file.Exists
local file_Find = file.Find
local ipairs = ipairs
local string_sub = string.sub
local table_sort = table.sort
local file_Read = file.Read

ix.cinematic = ix.cinematic or {}

ix.cinematic.export = ix.cinematic.export or {}

function ix.cinematic.export.EnsureDir()
	if (!file_IsDir(ix.cinematic.export.DIR, "DATA")) then
		file_CreateDir(ix.cinematic.export.DIR)
	end
end

function ix.cinematic.export.Write(tl)
	if (!istable(tl)) then return nil, "no scene" end

	local path = ix.cinematic.export.PathFor(tl.uniqueID)
	if (!path) then return nil, "scene id cannot be written to a file" end

	ix.cinematic.export.EnsureDir()
	file_Write(path, ix.cinematic.timeline.ToJSON(tl, true))

	if (!file_Exists(path, "DATA")) then return nil, "write failed" end

	return path
end

function ix.cinematic.export.List()
	ix.cinematic.export.EnsureDir()

	local files = file_Find(ix.cinematic.export.DIR.."/*"..ix.cinematic.export.EXT, "DATA")
	local out = {}

	for _, name in ipairs(files or {}) do
		out[#out + 1] = string_sub(name, 1, #name - #ix.cinematic.export.EXT)
	end

	table_sort(out)

	return out
end

function ix.cinematic.export.Read(id)
	local path = ix.cinematic.export.PathFor(id)
	if (!path) then return nil, "bad name" end
	if (!file_Exists(path, "DATA")) then return nil, "no such export" end

	local raw = file_Read(path, "DATA")
	if (!raw or raw == "") then return nil, "export is empty" end

	local tl = ix.cinematic.timeline.FromJSON(raw)
	if (!tl) then return nil, "export is not a readable scene" end

	local info, err = ix.cinematic.export.Describe(tl)
	if (!info) then return nil, err end

	local result = ix.cinematic.timeline.Validate(tl)
	if (!result.ok) then return nil, result.errors[1] or "invalid scene" end

	return tl, info
end

function ix.cinematic.export.FullPath(id)
	local path = ix.cinematic.export.PathFor(id)

	return path and ("garrysmod/data/"..path) or nil
end
