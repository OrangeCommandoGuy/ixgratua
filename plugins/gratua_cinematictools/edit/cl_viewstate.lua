local file_Read = file.Read
local util_JSONToTable = util.JSONToTable
local istable = istable
local file_IsDir = file.IsDir
local file_CreateDir = file.CreateDir
local file_Write = file.Write
local util_TableToJSON = util.TableToJSON
local isstring = isstring
local tonumber = tonumber
local os_time = os.time
local pairs = pairs
local table_sort = table.sort
local Vector = Vector
local Angle = Angle
local math_Clamp = math.Clamp

ix.cinematic = ix.cinematic or {}

ix.cinematic.viewstate = ix.cinematic.viewstate or {}

ix.cinematic.viewstate.DIR = "ixcinematics"
ix.cinematic.viewstate.MAX_ENTRIES = 64

function ix.cinematic.viewstate.File()
	local dir = (ix.cinematic.export and ix.cinematic.export.DIR) or ix.cinematic.viewstate.DIR

	return dir.."/camview.json"
end

ix.cinematic.viewstate.cache = ix.cinematic.viewstate.cache or nil

function ix.cinematic.viewstate.Load()
	if (ix.cinematic.viewstate.cache) then return ix.cinematic.viewstate.cache end

	local raw = file_Read(ix.cinematic.viewstate.File(), "DATA")
	local decoded = raw and util_JSONToTable(raw)
	ix.cinematic.viewstate.cache = istable(decoded) and decoded or {}

	return ix.cinematic.viewstate.cache
end

function ix.cinematic.viewstate.Flush()
	if (!ix.cinematic.viewstate.cache) then return end

	local dir = (ix.cinematic.export and ix.cinematic.export.DIR) or ix.cinematic.viewstate.DIR
	if (!file_IsDir(dir, "DATA")) then
		file_CreateDir(dir)
	end

	file_Write(ix.cinematic.viewstate.File(), util_TableToJSON(ix.cinematic.viewstate.cache))
end

function ix.cinematic.viewstate.Save(sceneID, pos, ang, fov)
	if (!isstring(sceneID) or sceneID == "" or !pos) then return false end

	local store = ix.cinematic.viewstate.Load()
	store[sceneID] = {
		pos = {x = pos.x, y = pos.y, z = pos.z},
		ang = {p = ang and ang.p or 0, y = ang and ang.y or 0, r = 0},
		fov = tonumber(fov) or 75,
		at = os_time()
	}

	local ids = {}

	for id, entry in pairs(store) do
		ids[#ids + 1] = {id = id, at = entry.at or 0}
	end

	if (#ids > ix.cinematic.viewstate.MAX_ENTRIES) then
		table_sort(ids, function(a, b) return a.at > b.at end)

		for i = ix.cinematic.viewstate.MAX_ENTRIES + 1, #ids do
			store[ids[i].id] = nil
		end
	end

	ix.cinematic.viewstate.Flush()

	return true
end

function ix.cinematic.viewstate.Get(sceneID)
	if (!isstring(sceneID) or sceneID == "") then return nil end

	return ix.cinematic.viewstate.Load()[sceneID]
end

function ix.cinematic.viewstate.Restore(sceneID)
	local entry = ix.cinematic.viewstate.Get(sceneID)
	if (!entry or !entry.pos) then return false end

	local FC = ix.cinematic.flycam
	if (!FC) then return false end

	FC.pos = Vector(entry.pos.x, entry.pos.y, entry.pos.z)
	FC.ang = Angle(entry.ang and entry.ang.p or 0, entry.ang and entry.ang.y or 0, 0)
	FC.fov = math_Clamp(tonumber(entry.fov) or 75, 5, 140)

	return true
end

function ix.cinematic.viewstate.Capture(sceneID)
	local FC = ix.cinematic.flycam
	if (!FC or !FC.pos) then return false end

	return ix.cinematic.viewstate.Save(sceneID, FC.pos, FC.ang, FC.fov)
end
